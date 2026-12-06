"exec" "/usr/bin/python3" "-I" "$0" "$@"
"""Lets the app build for the arm64 iOS simulator despite ML Kit.

ML Kit ships fat frameworks whose arm64 slice is tagged for devices only, so the
Podfile excludes arm64 from simulator builds. iOS 26 simulators are arm64 only,
which leaves no simulator able to run the app. This retags the arm64 objects as
iossim (same-size field, nothing moves) and lifts the exclusion in the
generated Pods project. Local only: ios/Pods is gitignored.

  scripts/ios/mlkit_sim_arm64.py patch    before a simulator build
  scripts/ios/mlkit_sim_arm64.py restore  before any device or TestFlight build

Optional: --pods DIR (default ios/Pods next to this script's app).
"""
import os
import shutil
import struct
import subprocess
import sys
import tempfile

LC_BUILD_VERSION = 0x32
PLATFORM_IOS = 2
PLATFORM_IOSSIMULATOR = 7
MH_MAGIC_64 = 0xFEEDFACF
CPU_TYPE_ARM64 = 0x0100000C
MH_OBJECT = 1
BACKUP = ".device-original"
EXCLUSION = '"EXCLUDED_ARCHS[sdk=iphonesimulator*]" = arm64;'
XCCONFIG_EXCLUSION = "EXCLUDED_ARCHS[sdk=iphonesimulator*] = arm64"


def frameworks(pods):
    for pod in sorted(os.listdir(pods)):
        if not (pod.startswith("MLKit") or pod == "MLImage"):
            continue
        fdir = os.path.join(pods, pod, "Frameworks")
        if not os.path.isdir(fdir):
            continue
        for fw in sorted(os.listdir(fdir)):
            if fw.endswith(".framework"):
                binary = os.path.join(fdir, fw, fw[: -len(".framework")])
                if os.path.isfile(binary):
                    yield binary


def xcconfigs(pods):
    root = os.path.join(pods, "Target Support Files")
    if not os.path.isdir(root):
        return
    for dirpath, _, files in os.walk(root):
        for name in sorted(files):
            if name.endswith(".xcconfig"):
                yield os.path.join(dirpath, name)


def retag(data):
    """Flips platform iOS to iOS simulator in every arm64 Mach-O found in data."""
    buf = bytearray(data)
    patched = 0
    magic = struct.pack("<I", MH_MAGIC_64)
    pos = buf.find(magic)
    while pos != -1:
        if pos + 32 <= len(buf):
            _, cputype, _, filetype, ncmds, sizeofcmds, _, _ = struct.unpack_from("<IiIIIIII", buf, pos)
            if cputype == CPU_TYPE_ARM64 and filetype == MH_OBJECT and 0 < ncmds < 512 and pos + 32 + sizeofcmds <= len(buf):
                # Only a header whose load commands add up exactly is a real one.
                off = pos + 32
                targets = []
                for _ in range(ncmds):
                    cmd, size = struct.unpack_from("<II", buf, off)
                    if size < 8 or off + size > pos + 32 + sizeofcmds:
                        targets = None
                        break
                    if cmd == LC_BUILD_VERSION and struct.unpack_from("<I", buf, off + 8)[0] == PLATFORM_IOS:
                        targets.append(off + 8)
                    off += size
                if targets is not None and off == pos + 32 + sizeofcmds:
                    for t in targets:
                        struct.pack_into("<I", buf, t, PLATFORM_IOSSIMULATOR)
                    patched += len(targets)
        pos = buf.find(magic, pos + 4)
    return bytes(buf), patched


def run(*args):
    subprocess.run(args, check=True, capture_output=True)


def patch(pods):
    total = 0
    for binary in frameworks(pods):
        original = binary + BACKUP
        if not os.path.exists(original):
            shutil.copy2(binary, original)
        with tempfile.TemporaryDirectory() as tmp:
            arm = os.path.join(tmp, "arm64")
            x86 = os.path.join(tmp, "x86_64")
            run("lipo", "-thin", "arm64", original, "-output", arm)
            run("lipo", "-thin", "x86_64", original, "-output", x86)
            with open(arm, "rb") as f:
                data, n = retag(f.read())
            with open(arm, "wb") as f:
                f.write(data)
            run("lipo", "-create", x86, arm, "-output", binary)
        total += n
        print(f"  {os.path.basename(binary)}: {n} object(s) retagged")
    pbx = os.path.join(pods, "Pods.xcodeproj", "project.pbxproj")
    with open(pbx) as f:
        text = f.read()
    lifted = text.count(EXCLUSION)
    if lifted:
        if not os.path.exists(pbx + BACKUP):
            shutil.copy2(pbx, pbx + BACKUP)
        with open(pbx, "w") as f:
            f.write(text.replace(EXCLUSION, ""))
    # CocoaPods also copies the exclusion into the xcconfigs it generates.
    for cfg in xcconfigs(pods):
        with open(cfg) as f:
            lines = f.read().split("\n")
        kept = [l for l in lines if l.strip() != XCCONFIG_EXCLUSION]
        if len(kept) != len(lines):
            if not os.path.exists(cfg + BACKUP):
                shutil.copy2(cfg, cfg + BACKUP)
            with open(cfg, "w") as f:
                f.write("\n".join(kept))
            lifted += len(lines) - len(kept)
    print(f"patched: {total} object(s), {lifted} simulator exclusion(s) lifted")


def restore(pods):
    restored = 0
    for binary in frameworks(pods):
        if os.path.exists(binary + BACKUP):
            shutil.move(binary + BACKUP, binary)
            restored += 1
    pbx = os.path.join(pods, "Pods.xcodeproj", "project.pbxproj")
    for path in [pbx] + list(xcconfigs(pods)):
        if os.path.exists(path + BACKUP):
            shutil.move(path + BACKUP, path)
            restored += 1
    print(f"restored: {restored} file(s)")


def main(argv):
    if not argv or argv[0] not in ("patch", "restore"):
        print(__doc__)
        return 2
    pods = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "ios", "Pods")
    if "--pods" in argv:
        pods = argv[argv.index("--pods") + 1]
    pods = os.path.abspath(pods)
    if not os.path.isdir(pods):
        print(f"no Pods directory at {pods}")
        return 1
    (patch if argv[0] == "patch" else restore)(pods)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_theme.dart';
import '../../app/app_spacing.dart';
import '../../application/auth/auth_notifier.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../domain/auth/otp.dart';
import '../../domain/auth/otp_request_error.dart';
import '../auth/otp_resend_cooldown.dart';
import '../shared/app_sheet.dart';
import '../shared/phone_field.dart';

/// Opens the sheet that adds or replaces the account's phone number. Resolves
/// to true once the number is saved.
Future<bool> showChangePhoneSheet(BuildContext context) async {
  final saved = await showAppSheet<bool>(
    context: context,
    useSafeArea: false,
    isScrollControlled: true,
    backgroundColor: context.oc.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppSpacing.radiusXLarge),
      ),
    ),
    builder: (_) => const ChangePhoneSheet(),
  );
  return saved ?? false;
}

enum _Step { reauthPassword, reauthCode, enterPhone, enterCode }

/// Proves the account if the session is old, then verifies the new number
/// with a code before the server saves it.
class ChangePhoneSheet extends ConsumerStatefulWidget {
  const ChangePhoneSheet({super.key});

  @override
  ConsumerState<ChangePhoneSheet> createState() => _ChangePhoneSheetState();
}

class _ChangePhoneSheetState extends ConsumerState<ChangePhoneSheet>
    with OtpResendCooldown<ChangePhoneSheet> {
  final _passwordCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  _Step _step = _Step.enterPhone;
  String? _newPhone;
  String? _error;
  bool _busy = false;

  AuthNotifier get _auth => ref.read(authNotifierProvider.notifier);

  String? get _currentPhone {
    final s = ref.read(authNotifierProvider).valueOrNull;
    final phone = s is AuthAuthenticated ? s.user.phoneE164 : null;
    return (phone == null || phone.isEmpty) ? null : phone;
  }

  /// Opens the field on the account's country, not on the field's default.
  String? get _homeDialCode {
    final s = ref.read(authNotifierProvider).valueOrNull;
    if (s is! AuthAuthenticated) return null;
    return switch (s.user.country) {
      'SN' => '+221',
      'FR' => '+33',
      _ => null,
    };
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  /// Sends a code to [phone], then shows [next] with the countdown running.
  Future<bool> _sendCode(String phone, _Step next) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final outcome = await _auth.requestPhoneOtp(phone);
      if (!mounted) return false;
      _codeCtrl.clear();
      setState(() => _step = next);
      startResendCooldown(outcome.retryAfterSeconds);
      return true;
    } on OtpRequestError catch (e) {
      startResendCooldown(e.retryAfterSeconds);
      _fail(otpRequestErrorMessage(l10n, e));
    } catch (_) {
      _fail(l10n.errorGeneral);
    }
    return false;
  }

  Future<void> _submitPhone() => _run(() async {
    final l10n = AppLocalizations.of(context)!;
    final phone = _newPhone;
    if (phone == null || phone.isEmpty) {
      _fail(l10n.signInErrorEmptyFields);
      return;
    }
    final invalid = PhoneField.validate(l10n, phone);
    if (invalid != null) {
      _fail(invalid);
      return;
    }
    if (phone == _currentPhone) {
      _fail(l10n.phoneChangeSame);
      return;
    }
    // Proving the account first spares a code sent to the new number for
    // nothing.
    if (await _auth.needsRecentLogin()) {
      if (_auth.hasPasswordSignIn) {
        _passwordCtrl.clear();
        if (mounted) setState(() => _step = _Step.reauthPassword);
        return;
      }
      final current = _currentPhone;
      if (current != null) {
        await _sendCode(current, _Step.reauthCode);
        return;
      }
    }
    await _sendCode(phone, _Step.enterCode);
  });

  Future<void> _submitPassword() => _run(() async {
    final l10n = AppLocalizations.of(context)!;
    if (_passwordCtrl.text.isEmpty) {
      _fail(l10n.signInErrorEmptyFields);
      return;
    }
    try {
      await _auth.reauthenticateWithPassword(_passwordCtrl.text);
    } on FirebaseAuthException catch (e) {
      _fail(
        e.code == 'too-many-requests'
            ? l10n.authErrorTooManyRequests
            : l10n.reauthPasswordWrong,
      );
      return;
    } catch (_) {
      _fail(l10n.errorGeneral);
      return;
    }
    await _sendCode(_newPhone!, _Step.enterCode);
  });

  Future<void> _submitCode() => _run(() async {
    final l10n = AppLocalizations.of(context)!;
    final code = _codeCtrl.text.trim();
    if (code.length != otpCodeLength) {
      _fail(l10n.authErrorInvalidOtp);
      return;
    }
    if (_step == _Step.reauthCode) {
      try {
        await _auth.phoneSignInWithOtp(_currentPhone!, code);
      } on InvalidOtpException {
        _fail(l10n.authErrorInvalidOtp);
        return;
      } catch (_) {
        _fail(l10n.errorGeneral);
        return;
      }
      await _sendCode(_newPhone!, _Step.enterCode);
      return;
    }
    try {
      await _auth.changeMyPhone(_newPhone!, code);
      if (mounted) Navigator.of(context).pop(true);
    } on InvalidOtpException {
      _fail(l10n.authErrorInvalidOtp);
    } on PhoneTakenException {
      _fail(l10n.authErrorPhoneTaken);
    } on SamePhoneException {
      _fail(l10n.phoneChangeSame);
    } on RecentLoginRequiredException {
      // The session aged while the code was typed: prove it, then retry.
      if (_auth.hasPasswordSignIn) {
        _passwordCtrl.clear();
        if (mounted) setState(() => _step = _Step.reauthPassword);
      } else if (_currentPhone != null) {
        await _sendCode(_currentPhone!, _Step.reauthCode);
      }
    } catch (_) {
      _fail(l10n.errorGeneral);
    }
  });

  Future<void> _resend() => _run(() async {
    final phone = _step == _Step.reauthCode ? _currentPhone : _newPhone;
    if (phone != null) await _sendCode(phone, _step);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final text = Theme.of(context).textTheme;
    final adding = _currentPhone == null;
    final reauth = _step == _Step.reauthPassword || _step == _Step.reauthCode;
    final title = reauth
        ? l10n.reauthTitle
        : (adding ? l10n.phoneChangeAdd : l10n.phoneChangeTitle);

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: oc.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
            child: Text(title, style: text.titleLarge),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _intro(l10n),
                    style: text.bodyMedium?.copyWith(color: oc.secondaryText),
                  ),
                  const SizedBox(height: 20),
                  ..._fields(l10n),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      key: const Key('change-phone-error'),
                      style: text.bodySmall?.copyWith(color: oc.error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _primaryAction,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_primaryLabel(l10n)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _intro(AppLocalizations l10n) => switch (_step) {
    _Step.enterPhone => l10n.phoneChangeIntro,
    _Step.reauthPassword => l10n.reauthPasswordIntro,
    _Step.reauthCode => l10n.reauthCodeIntro(_currentPhone ?? ''),
    _Step.enterCode => l10n.phoneOtpSentTo(_newPhone ?? ''),
  };

  VoidCallback get _primaryAction => switch (_step) {
    _Step.enterPhone => _submitPhone,
    _Step.reauthPassword => _submitPassword,
    _Step.reauthCode || _Step.enterCode => _submitCode,
  };

  String _primaryLabel(AppLocalizations l10n) => switch (_step) {
    _Step.enterPhone => l10n.phoneOtpSendCode,
    _Step.reauthPassword => l10n.reauthConfirm,
    _Step.reauthCode || _Step.enterCode => l10n.phoneOtpVerify,
  };

  List<Widget> _fields(AppLocalizations l10n) {
    switch (_step) {
      case _Step.enterPhone:
        return [
          PhoneField(
            initialValue: _newPhone ?? _homeDialCode,
            onChanged: (v) => _newPhone = v,
            textInputAction: TextInputAction.done,
            onSubmitted: _submitPhone,
          ),
        ];
      case _Step.reauthPassword:
        return [
          TextField(
            key: const Key('reauth-password'),
            controller: _passwordCtrl,
            obscureText: true,
            autofocus: true,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submitPassword(),
            decoration: InputDecoration(
              hintText: l10n.signInPasswordHint,
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
            ),
          ),
        ];
      case _Step.reauthCode:
      case _Step.enterCode:
        return [
          TextField(
            key: const Key('change-phone-code'),
            controller: _codeCtrl,
            keyboardType: TextInputType.number,
            autofocus: true,
            autofillHints: const [AutofillHints.oneTimeCode],
            textInputAction: TextInputAction.done,
            // iOS shows no return key on a numeric keyboard: submit at length.
            onChanged: (v) {
              if (v.trim().length == otpCodeLength && !_busy) _submitCode();
            },
            onSubmitted: (_) => _submitCode(),
            decoration: InputDecoration(
              hintText: l10n.phoneOtpHint,
              prefixIcon: const Icon(Icons.sms_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (_step == _Step.enterCode)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          clearResendCooldown();
                          setState(() {
                            _step = _Step.enterPhone;
                            _error = null;
                          });
                        },
                  child: Text(l10n.phoneOtpEditNumber),
                ),
              const Spacer(),
              TextButton(
                onPressed: (_busy || !canResendOtp) ? null : _resend,
                child: Text(
                  canResendOtp
                      ? l10n.phoneOtpResend
                      : otpResendCountdownLabel(l10n, resendCooldownSeconds),
                ),
              ),
            ],
          ),
        ];
    }
  }
}

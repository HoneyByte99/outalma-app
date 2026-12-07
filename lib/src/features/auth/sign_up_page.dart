import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../../application/onboarding/onboarding_provider.dart';
import '../../application/auth/auth_notifier.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/theme/theme_provider.dart';
import '../../domain/auth/account_country.dart';
import '../../domain/auth/otp.dart';
import '../../domain/auth/otp_request_error.dart';
import '../../domain/enums/gender.dart';
import '../../../l10n/app_localizations.dart';
import 'auth_prompt.dart';
import '../shared/app_logo.dart';
import '../shared/phone_field.dart';
import 'otp_resend_cooldown.dart';

// ---------------------------------------------------------------------------
// Auth mode + phone step enums
// ---------------------------------------------------------------------------

enum _AuthMode { mail, phone }

enum _PhoneStep { enterDetails, enterOtp }

class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key});

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage>
    with OtpResendCooldown<SignUpPage> {
  _AuthMode _mode = _AuthMode.mail;
  _PhoneStep _phoneStep = _PhoneStep.enterDetails;

  // Shared
  final _nameController = TextEditingController();

  // Email fields
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordConfirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscurePasswordConfirm = true;

  // Phone fields
  String? _phoneE164;
  final _otpController = TextEditingController();

  /// Set when the number was verified on the sign-in screen: the account is
  /// created with this proof, without a second code.
  String? _signUpTicket;

  bool _loading = false;
  bool _termsAccepted = false;

  /// Declared gender. Mandatory on BOTH sign-up paths, so it starts null and
  /// no value is pre-selected: a pre-selected control collects the default,
  /// not a declaration.
  Gender? _gender;

  /// Consent must precede account creation (legal/RGPD). Returns false (and
  /// shows an error) when the user hasn't accepted the terms.
  /// The onboarding already collected the consent on this device.
  bool get _consentGivenAtOpening => ref.read(onboardingDoneProvider);

  bool _ensureTermsAccepted() {
    if (_termsAccepted || _consentGivenAtOpening) return true;
    _showError(AppLocalizations.of(context)!.introTermsRequired);
    return false;
  }

  /// The gender is mandatory. Returns false (and shows an error) when the user
  /// submitted without choosing. Its own message rather than the generic
  /// "fill in all required fields": a segmented control is not a field the eye
  /// reads as empty, so the error has to name what is missing.
  bool _ensureGenderChosen() {
    if (_gender != null) return true;
    _showError(AppLocalizations.of(context)!.signUpGenderRequired);
    return false;
  }

  @override
  void initState() {
    super.initState();
    final verified = ref.read(pendingVerifiedPhoneProvider);
    if (verified != null) {
      _mode = _AuthMode.phone;
      _phoneE164 = verified.phoneE164;
      _signUpTicket = verified.signUpTicket;
      Future.microtask(() {
        if (mounted) {
          ref.read(pendingVerifiedPhoneProvider.notifier).state = null;
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordConfirmController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Email sign-up: password + one-time verification email
  // ---------------------------------------------------------------------------

  Future<void> _signUpEmail() async {
    final l10n = AppLocalizations.of(context)!;
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      _showError(l10n.signUpErrorEmptyFields);
      return;
    }
    if (password.length < 6) {
      _showError(l10n.signUpErrorPasswordTooShort);
      return;
    }
    if (password != _passwordConfirmController.text) {
      _showError(l10n.signUpErrorPasswordMismatch);
      return;
    }
    if (!_ensureGenderChosen()) return;
    if (!_ensureTermsAccepted()) return;

    setState(() => _loading = true);
    try {
      await ref
          .read(authNotifierProvider.notifier)
          .signUpWithEmailPassword(
            displayName: name,
            email: email,
            password: password,
            gender: _gender!,
            country: accountCountryForRegion(
              WidgetsBinding.instance.platformDispatcher.locale.countryCode,
            ),
          );
      // authStateChanges fires; router redirects to /home. The verification
      // mail has been dispatched and can be re-sent from the profile screen.
      TextInput.finishAutofillContext();
    } on FirebaseAuthException catch (e) {
      _showError(_mapFirebaseError(e.code));
    } catch (_) {
      _showError(l10n.errorGeneral);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Phone sign-up: OTP flow (Twilio Verify backend)
  // ---------------------------------------------------------------------------

  /// Step 1: validate name + phone, request an OTP, transition to step 2.
  Future<void> _requestOtp() async {
    final l10n = AppLocalizations.of(context)!;
    final name = _nameController.text.trim();
    final phone = _phoneE164;

    if (name.isEmpty || phone == null || phone.isEmpty) {
      _showError(l10n.signUpErrorEmptyFields);
      return;
    }
    final phoneError = PhoneField.validate(l10n, phone);
    if (phoneError != null) {
      _showError(phoneError);
      return;
    }
    // Gated HERE, on the details step, not on the OTP step: the control is on
    // this screen, and letting an SMS go out before the form is complete would
    // spend a Twilio message on a sign-up that cannot conclude.
    if (!_ensureGenderChosen()) return;
    if (!_ensureTermsAccepted()) return;

    setState(() => _loading = true);
    try {
      final outcome = await ref
          .read(authNotifierProvider.notifier)
          .requestPhoneOtp(phone);
      if (!mounted) return;
      setState(() {
        _phoneStep = _PhoneStep.enterOtp;
        _otpController.clear();
      });
      // The brake: the button stays disabled for exactly as long as the server
      // says a resend would be refused, so the app stops manufacturing the
      // refusals the guard exists to absorb.
      startResendCooldown(outcome.retryAfterSeconds);
    } on OtpRequestError catch (e) {
      // A refusal also carries a delay: honour it, otherwise the next tap walks
      // straight back into the same wall.
      startResendCooldown(e.retryAfterSeconds);
      _showError(otpRequestErrorMessage(l10n, e));
    } catch (_) {
      _showError(l10n.errorGeneral);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Step 2: verify the code; on success creates the account server-side and
  /// signs the user in via custom token.
  Future<void> _verifyAndSignUp() async {
    final l10n = AppLocalizations.of(context)!;
    final name = _nameController.text.trim();
    final phone = _phoneE164;
    final code = _otpController.text.trim();

    if (name.isEmpty || phone == null || code.isEmpty) {
      _showError(l10n.signUpErrorEmptyFields);
      return;
    }
    // Belt and braces. _requestOtp already refused to send a code without a
    // gender, so this can only fire if that gate is ever removed. It sends the
    // user back to the step that carries the control rather than failing on a
    // screen where the missing field is not even visible.
    final gender = _gender;
    if (gender == null) {
      _showError(l10n.signUpGenderRequired);
      _editDetails();
      return;
    }

    setState(() => _loading = true);
    try {
      await ref
          .read(authNotifierProvider.notifier)
          .phoneSignUpWithOtp(
            phoneE164: phone,
            code: code,
            displayName: name,
            country: accountCountryForPhone(phone),
            gender: gender,
          );
      // authStateChanges handles redirect.
    } on InvalidOtpException {
      _showError(l10n.authErrorInvalidOtp);
    } on PhoneTakenException {
      _showError(l10n.authErrorPhoneTaken);
    } catch (_) {
      _showError(l10n.errorGeneral);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Creates the account for the number verified on the sign-in screen.
  Future<void> _signUpWithTicket() async {
    final l10n = AppLocalizations.of(context)!;
    final name = _nameController.text.trim();
    final phone = _phoneE164;
    final ticket = _signUpTicket;
    if (phone == null || ticket == null) return;
    if (name.isEmpty) {
      _showError(l10n.signUpErrorEmptyFields);
      return;
    }
    if (!_ensureGenderChosen()) return;
    if (!_ensureTermsAccepted()) return;

    setState(() => _loading = true);
    try {
      await ref
          .read(authNotifierProvider.notifier)
          .phoneSignUpWithOtp(
            phoneE164: phone,
            signUpTicket: ticket,
            displayName: name,
            country: accountCountryForPhone(phone),
            gender: _gender!,
          );
    } on InvalidOtpException {
      // The proof expired: fall back to a fresh code on the same number.
      setState(() => _signUpTicket = null);
      _showError(l10n.authErrorInvalidOtp);
    } on PhoneTakenException {
      _showError(l10n.authErrorPhoneTaken);
    } catch (_) {
      _showError(l10n.errorGeneral);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _editDetails() {
    // Back on the details step there is no resend button to gate, and a running
    // timer would keep rebuilding a screen that no longer shows it.
    clearResendCooldown();
    setState(() {
      _phoneStep = _PhoneStep.enterDetails;
      _otpController.clear();
    });
  }

  VoidCallback? _ctaAction() {
    if (_mode == _AuthMode.mail) return _signUpEmail;
    if (_signUpTicket != null) return _signUpWithTicket;
    return _phoneStep == _PhoneStep.enterDetails
        ? _requestOtp
        : _verifyAndSignUp;
  }

  String _ctaLabel(AppLocalizations l10n) {
    if (_mode == _AuthMode.mail || _signUpTicket != null) {
      return l10n.signUpButton;
    }
    return _phoneStep == _PhoneStep.enterDetails
        ? l10n.phoneOtpSendCode
        : l10n.signUpButton;
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  String _mapFirebaseError(String code) {
    final l10n = AppLocalizations.of(context)!;
    return switch (code) {
      'email-already-in-use' => l10n.authErrorEmailAlreadyInUse,
      'invalid-email' => l10n.authErrorInvalidEmail,
      'weak-password' => l10n.authErrorWeakPassword,
      _ => l10n.authErrorSignUpFailed,
    };
  }

  @override
  Widget build(BuildContext context) {
    leaveAuthScreenOnSignIn(ref, context);
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: oc.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          // Back to the sign-in it was opened from, or to one when opened directly.
          leading: IconButton(
            icon: const BackButtonIcon(),
            tooltip: l10n.signUpSignIn,
            onPressed: () => _backToSignIn(context),
          ),
          actions: const [_ThemeToggleButton(), SizedBox(width: 8)],
        ),
        body: SafeArea(
          top: true,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 16),

                // ---- Logo ----
                _AuthLogo(),
                const SizedBox(height: 32),

                // ---- Heading ----
                Text(
                  l10n.signUpTitle,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.signUpSubtitle,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: oc.secondaryText),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),

                // ---- Mail / Phone toggle ----
                _AuthModeToggle(
                  mode: _mode,
                  onChanged: (m) => setState(() => _mode = m),
                ),
                const SizedBox(height: 28),

                // ---- Mode-specific fields ----
                if (_mode == _AuthMode.mail) ...[
                  // Name + email + password
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    decoration: InputDecoration(
                      hintText: l10n.signUpNameHint,
                      prefixIcon: const Icon(
                        Icons.person_outline_rounded,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Mandatory, and on THIS path as well as the phone one: a
                  // field collected on a single path leaves half the corpus
                  // without an answer, which is the hole this closes.
                  GenderSelector(
                    value: _gender,
                    onChanged: (g) => setState(() => _gender = g),
                  ),
                  const SizedBox(height: 12),
                  AutofillGroup(
                    // Saved to Apple Passwords only once the server accepted them.
                    onDisposeAction: AutofillContextAction.cancel,
                    child: Column(
                      children: [
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          // username, not email: the account half of a saved password.
                          autofillHints: const [AutofillHints.username],
                          decoration: InputDecoration(
                            hintText: l10n.signInEmailHint,
                            prefixIcon: const Icon(
                              Icons.email_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.next,
                          // newPassword, not password: this is account creation,
                          // so the OS should offer to generate/save a new one
                          // rather than autofill an existing credential.
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: InputDecoration(
                            hintText: l10n.signUpPasswordHint,
                            helperText: l10n.signUpPasswordHelper,
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: oc.icons,
                                size: 20,
                              ),
                              tooltip: _obscurePassword
                                  ? l10n.signUpShowPassword
                                  : l10n.signUpHidePassword,
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordConfirmController,
                          obscureText: _obscurePasswordConfirm,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          onSubmitted: (_) => _signUpEmail(),
                          decoration: InputDecoration(
                            hintText: l10n.signUpPasswordConfirmHint,
                            prefixIcon: const Icon(
                              Icons.lock_reset_outlined,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePasswordConfirm
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: oc.icons,
                                size: 20,
                              ),
                              tooltip: _obscurePasswordConfirm
                                  ? l10n.signUpShowPassword
                                  : l10n.signUpHidePassword,
                              onPressed: () => setState(
                                () => _obscurePasswordConfirm =
                                    !_obscurePasswordConfirm,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: oc.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.mark_email_read_outlined,
                          color: oc.primary,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.signUpVerificationNotice,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (_phoneStep == _PhoneStep.enterDetails) ...[
                  // Step 1: name + phone
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    decoration: InputDecoration(
                      hintText: l10n.signUpNameHint,
                      prefixIcon: const Icon(
                        Icons.person_outline_rounded,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // The same control, on the phone path. Step 1, because the
                  // OTP step has no room for a form and because _requestOtp
                  // refuses to spend an SMS on an incomplete sign-up.
                  GenderSelector(
                    value: _gender,
                    onChanged: (g) => setState(() => _gender = g),
                  ),
                  const SizedBox(height: 12),
                  if (_signUpTicket != null)
                    Container(
                      key: const Key('sign-up-verified-phone'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: oc.inputFill,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: oc.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 18,
                            color: oc.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _phoneE164 ?? '',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => setState(() => _signUpTicket = null),
                            child: Text(l10n.phoneOtpEditNumber),
                          ),
                        ],
                      ),
                    )
                  else
                    PhoneField(
                      initialValue: _phoneE164,
                      onChanged: (v) => setState(() => _phoneE164 = v),
                    ),
                ] else ...[
                  // Step 2: OTP code
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: oc.inputFill,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: oc.border),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.phone_outlined, size: 18, color: oc.icons),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _phoneE164 ?? '',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        TextButton(
                          onPressed: _loading ? null : _editDetails,
                          child: Text(l10n.phoneOtpEditNumber),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    // iOS renders no return key at all on a numeric keyboard,
                    // so onSubmitted below never fires there: like the SMS
                    // code screens Amath pointed at (WhatsApp and friends),
                    // the code submits itself the instant it reaches its
                    // expected length. textInputAction/onSubmitted stay only
                    // as the fallback some Android numeric IMEs still expose.
                    textInputAction: TextInputAction.done,
                    onChanged: (value) {
                      if (value.trim().length == otpCodeLength && !_loading) {
                        _verifyAndSignUp();
                      }
                    },
                    onSubmitted: (_) => _verifyAndSignUp(),
                    decoration: InputDecoration(
                      hintText: l10n.phoneOtpHint,
                      prefixIcon: const Icon(Icons.sms_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _loading || !canResendOtp ? null : _requestOtp,
                      child: Text(
                        canResendOtp
                            ? l10n.phoneOtpResend
                            : otpResendCountdownLabel(
                                l10n,
                                resendCooldownSeconds,
                              ),
                      ),
                    ),
                  ),
                ],

                // ---- Consent (must precede account creation) ----
                // Given once: at the opening of the app on this device.
                if ((_mode == _AuthMode.mail ||
                        _phoneStep == _PhoneStep.enterDetails) &&
                    _consentGivenAtOpening) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.signUpTermsAlreadyAccepted,
                    key: const Key('sign-up-terms-already-accepted'),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                  ),
                ] else if (_mode == _AuthMode.mail ||
                    _phoneStep == _PhoneStep.enterDetails) ...[
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: _termsAccepted,
                        onChanged: (v) =>
                            setState(() => _termsAccepted = v ?? false),
                        activeColor: oc.primary,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.introTermsAccept,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: oc.primaryText),
                            ),
                            Wrap(
                              spacing: 12,
                              children: [
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 36),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () => context.push('/legal/terms'),
                                  child: Text(l10n.legalReadTerms),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 36),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () =>
                                      context.push('/legal/privacy'),
                                  child: Text(l10n.legalReadPrivacy),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 28),

                // ---- CTA ----
                _loading
                    ? const Center(
                        child: SizedBox(
                          height: 48,
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _ctaAction(),
                          child: Text(_ctaLabel(l10n)),
                        ),
                      ),
                const SizedBox(height: 24),

                // ---- Footer link ----
                Text.rich(
                  TextSpan(
                    text: l10n.signUpHaveAccount,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: oc.secondaryText),
                    children: [
                      TextSpan(
                        text: l10n.signUpSignIn,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: oc.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => _backToSignIn(context),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Gender control - mandatory, two values, one tap
// ---------------------------------------------------------------------------

/// The declared gender, as a segmented control rather than a text input.
///
/// A typed field would collect "H", "homme", "F", "Femme", "masculin" and a
/// dozen spellings for the same two answers, and every one of them would have
/// to be normalised before the pictogram could be drawn. Two buttons collect
/// the enum directly.
///
/// [value] starts null and NOTHING is preselected. Preselecting one of the two
/// would harvest a default from everybody who did not look, which is not a
/// declaration, and the pictogram this feeds is shown publicly beside a real
/// person's name.
@visibleForTesting
class GenderSelector extends StatelessWidget {
  const GenderSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final Gender? value;
  final ValueChanged<Gender> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.signUpGenderLabel,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: oc.secondaryText),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: oc.inputFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: oc.border),
          ),
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              _option(context, Gender.male, Icons.man, l10n.genderMale),
              _option(context, Gender.female, Icons.woman, l10n.genderFemale),
            ],
          ),
        ),
      ],
    );
  }

  Widget _option(
    BuildContext context,
    Gender gender,
    IconData icon,
    String label,
  ) {
    final oc = context.oc;
    final isActive = value == gender;

    return Expanded(
      // inMutuallyExclusiveGroup + selected is what makes a screen reader
      // announce "selected"/"not selected" on a pair of plain containers; a
      // GestureDetector alone announces neither, and the control carries a
      // mandatory answer.
      child: Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        selected: isActive,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => onChanged(gender),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: isActive ? oc.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isActive ? context.oc.onFill : oc.secondaryText,
                ),
                const SizedBox(width: 8),
                // The word IS printed here, unlike on the catalogue card: this
                // is the moment the person answers, and an answer must not be
                // guessed from a glyph.
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isActive ? context.oc.onFill : oc.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mail / Phone toggle widget
// ---------------------------------------------------------------------------

class _AuthModeToggle extends StatelessWidget {
  const _AuthModeToggle({required this.mode, required this.onChanged});

  final _AuthMode mode;
  final ValueChanged<_AuthMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;

    return Container(
      decoration: BoxDecoration(
        color: oc.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: oc.border),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _buildTab(
            context,
            icon: Icons.email_outlined,
            label: l10n.authTabEmail,
            isActive: mode == _AuthMode.mail,
            onTap: () => onChanged(_AuthMode.mail),
          ),
          _buildTab(
            context,
            icon: Icons.phone_outlined,
            label: l10n.authTabPhone,
            isActive: mode == _AuthMode.phone,
            onTap: () => onChanged(_AuthMode.phone),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final oc = context.oc;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? oc.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: isActive ? context.oc.onFill : oc.secondaryText,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isActive ? context.oc.onFill : oc.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthLogo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const AppLogo(height: 160);
  }
}

// ---------------------------------------------------------------------------
// Theme toggle button: cycles system → light → dark
// ---------------------------------------------------------------------------

class _ThemeToggleButton extends ConsumerWidget {
  const _ThemeToggleButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final current = ref.watch(themeModeProvider);

    final (icon, next, label) = switch (current) {
      ThemeMode.light => (
        Icons.dark_mode_outlined,
        ThemeMode.dark,
        l10n.themeDark,
      ),
      ThemeMode.dark => (
        Icons.brightness_auto_outlined,
        ThemeMode.system,
        l10n.themeAuto,
      ),
      _ => (Icons.light_mode_outlined, ThemeMode.light, l10n.themeLight),
    };

    return Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => ref.read(themeModeProvider.notifier).setThemeMode(next),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: oc.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: oc.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: oc.primaryText),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: oc.primaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _backToSignIn(BuildContext context) {
  if (Navigator.of(context).canPop()) {
    Navigator.of(context).pop();
  } else {
    context.go(authRouteWithRedirect(context, AppRoutes.signIn));
  }
}

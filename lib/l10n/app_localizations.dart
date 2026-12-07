import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navBookings.
  ///
  /// In en, this message translates to:
  /// **'Bookings'**
  String get navBookings;

  /// No description provided for @navChats.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get navChats;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @navMissions.
  ///
  /// In en, this message translates to:
  /// **'Missions'**
  String get navMissions;

  /// No description provided for @navNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get navNotifications;

  /// No description provided for @tooltipNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get tooltipNotifications;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get themeAuto;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @errorGeneral.
  ///
  /// In en, this message translates to:
  /// **'An error occurred. Please try again.'**
  String get errorGeneral;

  /// No description provided for @errorLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading error'**
  String get errorLoading;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Connection error'**
  String get errorNetwork;

  /// No description provided for @signInWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome back!'**
  String get signInWelcome;

  /// No description provided for @signInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to access your services.'**
  String get signInSubtitle;

  /// No description provided for @signInEmailHint.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get signInEmailHint;

  /// No description provided for @signInPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get signInPasswordHint;

  /// No description provided for @signInForgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get signInForgotPassword;

  /// No description provided for @signInForgotEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email to reset your password.'**
  String get signInForgotEnterEmail;

  /// No description provided for @signInForgotEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Reset email sent.'**
  String get signInForgotEmailSent;

  /// No description provided for @signInForgotEmailError.
  ///
  /// In en, this message translates to:
  /// **'Could not send email. Check the address.'**
  String get signInForgotEmailError;

  /// No description provided for @signInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInButton;

  /// No description provided for @signInNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account? '**
  String get signInNoAccount;

  /// No description provided for @signInRegister.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signInRegister;

  /// No description provided for @signInErrorEmptyFields.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all fields.'**
  String get signInErrorEmptyFields;

  /// No description provided for @authErrorInvalidCredential.
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get authErrorInvalidCredential;

  /// No description provided for @authErrorAccountDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get authErrorAccountDisabled;

  /// No description provided for @authErrorTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again later.'**
  String get authErrorTooManyRequests;

  /// No description provided for @authErrorSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign in failed. Check your credentials.'**
  String get authErrorSignInFailed;

  /// No description provided for @signUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get signUpTitle;

  /// No description provided for @signUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Join Outalma and access home services.'**
  String get signUpSubtitle;

  /// No description provided for @signUpNameHint.
  ///
  /// In en, this message translates to:
  /// **'Your full name'**
  String get signUpNameHint;

  /// No description provided for @signUpPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get signUpPasswordHint;

  /// No description provided for @signUpPasswordHelper.
  ///
  /// In en, this message translates to:
  /// **'At least 6 characters'**
  String get signUpPasswordHelper;

  /// No description provided for @signUpPasswordConfirmHint.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get signUpPasswordConfirmHint;

  /// No description provided for @signUpShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get signUpShowPassword;

  /// No description provided for @signUpHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get signUpHidePassword;

  /// No description provided for @signUpErrorPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get signUpErrorPasswordMismatch;

  /// No description provided for @emailVerifyBanner.
  ///
  /// In en, this message translates to:
  /// **'Verify your email address.'**
  String get emailVerifyBanner;

  /// No description provided for @emailVerifyResend.
  ///
  /// In en, this message translates to:
  /// **'Resend'**
  String get emailVerifyResend;

  /// No description provided for @emailVerifySent.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent.'**
  String get emailVerifySent;

  /// No description provided for @emailVerifyError.
  ///
  /// In en, this message translates to:
  /// **'Could not send. Try again later.'**
  String get emailVerifyError;

  /// No description provided for @signUpButton.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signUpButton;

  /// No description provided for @signUpHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get signUpHaveAccount;

  /// No description provided for @signUpSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signUpSignIn;

  /// No description provided for @signUpErrorEmptyFields.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all required fields.'**
  String get signUpErrorEmptyFields;

  /// No description provided for @signUpErrorPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters.'**
  String get signUpErrorPasswordTooShort;

  /// Label above the mandatory two-option gender control on the sign-up screen.
  ///
  /// In en, this message translates to:
  /// **'You are'**
  String get signUpGenderLabel;

  /// Error shown when the sign-up form is submitted without a gender.
  ///
  /// In en, this message translates to:
  /// **'Please indicate whether you are a man or a woman.'**
  String get signUpGenderRequired;

  /// The male value of the declared gender. Also the accessibility label and tooltip of the pictogram, which shows no text of its own.
  ///
  /// In en, this message translates to:
  /// **'Man'**
  String get genderMale;

  /// The female value of the declared gender. Also the accessibility label and tooltip of the pictogram, which shows no text of its own.
  ///
  /// In en, this message translates to:
  /// **'Woman'**
  String get genderFemale;

  /// No description provided for @authErrorEmailAlreadyInUse.
  ///
  /// In en, this message translates to:
  /// **'This email is already in use.'**
  String get authErrorEmailAlreadyInUse;

  /// No description provided for @authErrorInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Invalid email address.'**
  String get authErrorInvalidEmail;

  /// No description provided for @authErrorWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Password too weak (min. 6 characters).'**
  String get authErrorWeakPassword;

  /// No description provided for @authErrorSignUpFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign up failed. Check your information.'**
  String get authErrorSignUpFailed;

  /// No description provided for @authErrorPhoneTaken.
  ///
  /// In en, this message translates to:
  /// **'This phone number is already in use.'**
  String get authErrorPhoneTaken;

  /// No description provided for @authErrorInvalidOtp.
  ///
  /// In en, this message translates to:
  /// **'Invalid or expired code.'**
  String get authErrorInvalidOtp;

  /// No description provided for @authErrorOtpSend.
  ///
  /// In en, this message translates to:
  /// **'Could not send the code. Please retry.'**
  String get authErrorOtpSend;

  /// No description provided for @phoneOtpSendCode.
  ///
  /// In en, this message translates to:
  /// **'Get code'**
  String get phoneOtpSendCode;

  /// No description provided for @phoneOtpVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get phoneOtpVerify;

  /// No description provided for @phoneOtpHint.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get phoneOtpHint;

  /// No description provided for @phoneOtpResend.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get phoneOtpResend;

  /// No description provided for @phoneOtpEditNumber.
  ///
  /// In en, this message translates to:
  /// **'Edit number'**
  String get phoneOtpEditNumber;

  /// No description provided for @phoneOtpSentTo.
  ///
  /// In en, this message translates to:
  /// **'Code sent to {phone}'**
  String phoneOtpSentTo(String phone);

  /// No description provided for @phoneOtpNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Number verified. Just finish creating your account.'**
  String get phoneOtpNoAccount;

  /// No description provided for @signUpVerificationNotice.
  ///
  /// In en, this message translates to:
  /// **'After signing up, a verification email will be sent. Tap the link in your inbox to confirm your address.'**
  String get signUpVerificationNotice;

  /// No description provided for @signUpVerificationResent.
  ///
  /// In en, this message translates to:
  /// **'Verification email re-sent.'**
  String get signUpVerificationResent;

  /// No description provided for @homeGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}'**
  String homeGreeting(String name);

  /// No description provided for @homeGreetingNoName.
  ///
  /// In en, this message translates to:
  /// **'Hello'**
  String get homeGreetingNoName;

  /// No description provided for @homeSearchPrompt.
  ///
  /// In en, this message translates to:
  /// **'What are you looking for?'**
  String get homeSearchPrompt;

  /// No description provided for @homeSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search for a service…'**
  String get homeSearchHint;

  /// No description provided for @homeSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”'**
  String homeSearchEmpty(String query);

  /// No description provided for @categoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get categoryAll;

  /// No description provided for @categoryMenage.
  ///
  /// In en, this message translates to:
  /// **'Cleaning'**
  String get categoryMenage;

  /// No description provided for @categoryPlomberie.
  ///
  /// In en, this message translates to:
  /// **'Plumbing'**
  String get categoryPlomberie;

  /// No description provided for @categoryJardinage.
  ///
  /// In en, this message translates to:
  /// **'Gardening'**
  String get categoryJardinage;

  /// No description provided for @categoryElectricite.
  ///
  /// In en, this message translates to:
  /// **'Electricity'**
  String get categoryElectricite;

  /// No description provided for @categoryPeinture.
  ///
  /// In en, this message translates to:
  /// **'Painting'**
  String get categoryPeinture;

  /// No description provided for @categoryBricolage.
  ///
  /// In en, this message translates to:
  /// **'Handyman'**
  String get categoryBricolage;

  /// No description provided for @categoryGardeEnfants.
  ///
  /// In en, this message translates to:
  /// **'Childcare'**
  String get categoryGardeEnfants;

  /// No description provided for @categoryCuisine.
  ///
  /// In en, this message translates to:
  /// **'Cooking'**
  String get categoryCuisine;

  /// No description provided for @categoryRepassage.
  ///
  /// In en, this message translates to:
  /// **'Ironing'**
  String get categoryRepassage;

  /// No description provided for @servicesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No listings\nright now'**
  String get servicesEmpty;

  /// No description provided for @homeCategoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No {category} listings\nyet'**
  String homeCategoryEmpty(String category);

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @modeClient.
  ///
  /// In en, this message translates to:
  /// **'Client'**
  String get modeClient;

  /// No description provided for @modeProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get modeProvider;

  /// No description provided for @modeClientActivated.
  ///
  /// In en, this message translates to:
  /// **'Client mode activated'**
  String get modeClientActivated;

  /// No description provided for @modeProviderActivated.
  ///
  /// In en, this message translates to:
  /// **'Provider mode activated'**
  String get modeProviderActivated;

  /// No description provided for @modeBadgeTapToSwitch.
  ///
  /// In en, this message translates to:
  /// **'Tap to switch mode'**
  String get modeBadgeTapToSwitch;

  /// No description provided for @verifiedBadgeLabel.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get verifiedBadgeLabel;

  /// No description provided for @serviceZonesLabel.
  ///
  /// In en, this message translates to:
  /// **'Service areas'**
  String get serviceZonesLabel;

  /// No description provided for @serviceViewOnMap.
  ///
  /// In en, this message translates to:
  /// **'View on map'**
  String get serviceViewOnMap;

  /// No description provided for @reportDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get reportDetailsLabel;

  /// No description provided for @reportDetailsHint.
  ///
  /// In en, this message translates to:
  /// **'Add information that will help our moderation team…'**
  String get reportDetailsHint;

  /// No description provided for @dashboardStatsUpcomingWeek.
  ///
  /// In en, this message translates to:
  /// **'Upcoming this week'**
  String get dashboardStatsUpcomingWeek;

  /// No description provided for @dashboardStatsThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Bookings this month'**
  String get dashboardStatsThisMonth;

  /// No description provided for @dashboardStatsAcceptanceRate.
  ///
  /// In en, this message translates to:
  /// **'Acceptance rate'**
  String get dashboardStatsAcceptanceRate;

  /// No description provided for @locationTitle.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get locationTitle;

  /// No description provided for @locationAllAreas.
  ///
  /// In en, this message translates to:
  /// **'All of Senegal'**
  String get locationAllAreas;

  /// No description provided for @locationValidate.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get locationValidate;

  /// No description provided for @locationUseMyPosition.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get locationUseMyPosition;

  /// No description provided for @locationPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied'**
  String get locationPermissionDenied;

  /// No description provided for @locationServiceDisabled.
  ///
  /// In en, this message translates to:
  /// **'Enable location services in settings'**
  String get locationServiceDisabled;

  /// No description provided for @locationGeoError.
  ///
  /// In en, this message translates to:
  /// **'Could not get your location'**
  String get locationGeoError;

  /// No description provided for @locationSearchHint.
  ///
  /// In en, this message translates to:
  /// **'City or address'**
  String get locationSearchHint;

  /// No description provided for @locationSaveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Save this address'**
  String get locationSaveTooltip;

  /// No description provided for @locationRadius.
  ///
  /// In en, this message translates to:
  /// **'Radius'**
  String get locationRadius;

  /// No description provided for @locationAddressName.
  ///
  /// In en, this message translates to:
  /// **'Address name'**
  String get locationAddressName;

  /// No description provided for @locationAddressHint.
  ///
  /// In en, this message translates to:
  /// **'E.g. Home, Office…'**
  String get locationAddressHint;

  /// No description provided for @locationMyAddresses.
  ///
  /// In en, this message translates to:
  /// **'My addresses'**
  String get locationMyAddresses;

  /// No description provided for @locationSaved.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" saved'**
  String locationSaved(String name);

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileMyReviews.
  ///
  /// In en, this message translates to:
  /// **'My reviews'**
  String get profileMyReviews;

  /// No description provided for @profileActiveMode.
  ///
  /// In en, this message translates to:
  /// **'Active mode'**
  String get profileActiveMode;

  /// No description provided for @profileInformation.
  ///
  /// In en, this message translates to:
  /// **'Information'**
  String get profileInformation;

  /// No description provided for @profileAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get profileAppearance;

  /// No description provided for @profileAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get profileAccount;

  /// No description provided for @profileErrorUpload.
  ///
  /// In en, this message translates to:
  /// **'Could not upload the photo. Please try again.'**
  String get profileErrorUpload;

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile updated.'**
  String get profileSaved;

  /// No description provided for @profileSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Please try again.'**
  String get profileSaveError;

  /// No description provided for @profileLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get profileLanguage;

  /// No description provided for @fieldEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get fieldEmail;

  /// No description provided for @fieldFullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fieldFullName;

  /// No description provided for @fieldPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get fieldPhone;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required field'**
  String get fieldRequired;

  /// No description provided for @fieldCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get fieldCountry;

  /// No description provided for @modeClientSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Book services'**
  String get modeClientSubtitle;

  /// No description provided for @modeProviderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage my missions'**
  String get modeProviderSubtitle;

  /// No description provided for @modeSwitchError.
  ///
  /// In en, this message translates to:
  /// **'Could not switch mode. Please try again.'**
  String get modeSwitchError;

  /// No description provided for @modeSwitchConfirmToProvider.
  ///
  /// In en, this message translates to:
  /// **'Switch to provider mode?'**
  String get modeSwitchConfirmToProvider;

  /// No description provided for @modeSwitchConfirmToClient.
  ///
  /// In en, this message translates to:
  /// **'Switch to client mode?'**
  String get modeSwitchConfirmToClient;

  /// No description provided for @modeSwitchConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The tabs, bookings and conversations shown change. You can switch back at any time with this same button.'**
  String get modeSwitchConfirmBody;

  /// No description provided for @modeSwitchConfirmCta.
  ///
  /// In en, this message translates to:
  /// **'Switch mode'**
  String get modeSwitchConfirmCta;

  /// No description provided for @signOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutTitle;

  /// No description provided for @signOutContent.
  ///
  /// In en, this message translates to:
  /// **'You will need to enter your credentials to sign back in.'**
  String get signOutContent;

  /// No description provided for @signOutButton.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOutButton;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @reviewsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No reviews received yet'**
  String get reviewsEmpty;

  /// No description provided for @reviewsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get reviewsTitle;

  /// No description provided for @reviewsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No reviews} =1{1 review} other{{count} reviews}}'**
  String reviewsCount(int count);

  /// No description provided for @dashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboardTitle;

  /// No description provided for @dashboardMyServices.
  ///
  /// In en, this message translates to:
  /// **'My listings'**
  String get dashboardMyServices;

  /// No description provided for @dashboardAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get dashboardAdd;

  /// No description provided for @dashboardActivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Activate your profile'**
  String get dashboardActivateTitle;

  /// No description provided for @dashboardActivateBody.
  ///
  /// In en, this message translates to:
  /// **'A few details to start receiving requests.'**
  String get dashboardActivateBody;

  /// No description provided for @dashboardActivateButton.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get dashboardActivateButton;

  /// No description provided for @dashboardCompleteProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Complete your profile'**
  String get dashboardCompleteProfileTitle;

  /// No description provided for @dashboardCompleteProfileBody.
  ///
  /// In en, this message translates to:
  /// **'Add your bio and service area to build client trust.'**
  String get dashboardCompleteProfileBody;

  /// No description provided for @hubFallbackName.
  ///
  /// In en, this message translates to:
  /// **'My profile'**
  String get hubFallbackName;

  /// No description provided for @hubEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get hubEditProfile;

  /// No description provided for @hubAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get hubAvailable;

  /// No description provided for @hubPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get hubPaused;

  /// No description provided for @hubAvailableSub.
  ///
  /// In en, this message translates to:
  /// **'Clients can book you'**
  String get hubAvailableSub;

  /// No description provided for @hubPausedSub.
  ///
  /// In en, this message translates to:
  /// **'Your listings are hidden'**
  String get hubPausedSub;

  /// No description provided for @hubNoServicesHint.
  ///
  /// In en, this message translates to:
  /// **'Publish a listing to become available'**
  String get hubNoServicesHint;

  /// No description provided for @hubSemanticsOn.
  ///
  /// In en, this message translates to:
  /// **'Available. Tap to pause.'**
  String get hubSemanticsOn;

  /// No description provided for @hubSemanticsOff.
  ///
  /// In en, this message translates to:
  /// **'Paused. Tap to become available.'**
  String get hubSemanticsOff;

  /// No description provided for @hubResumed.
  ///
  /// In en, this message translates to:
  /// **'You\'re available again'**
  String get hubResumed;

  /// No description provided for @hubToggleError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update your availability. Try again.'**
  String get hubToggleError;

  /// No description provided for @hubPauseTitle.
  ///
  /// In en, this message translates to:
  /// **'Pause your activity?'**
  String get hubPauseTitle;

  /// No description provided for @hubPauseBody.
  ///
  /// In en, this message translates to:
  /// **'Your {count} listings will be hidden from clients. Resume whenever you want.'**
  String hubPauseBody(int count);

  /// No description provided for @hubPauseBodyNoCount.
  ///
  /// In en, this message translates to:
  /// **'Your listings will be hidden from clients. Resume whenever you want.'**
  String get hubPauseBodyNoCount;

  /// No description provided for @hubPauseCta.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get hubPauseCta;

  /// No description provided for @serviceMaskedPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get serviceMaskedPaused;

  /// No description provided for @serviceEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No listings published'**
  String get serviceEmptyTitle;

  /// No description provided for @serviceEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Create your first listing to start receiving requests.'**
  String get serviceEmptyBody;

  /// No description provided for @serviceCreate.
  ///
  /// In en, this message translates to:
  /// **'Create a listing'**
  String get serviceCreate;

  /// No description provided for @published.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get published;

  /// No description provided for @notPublished.
  ///
  /// In en, this message translates to:
  /// **'Unpublished'**
  String get notPublished;

  /// No description provided for @serviceStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get serviceStatusPending;

  /// No description provided for @serviceStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get serviceStatusRejected;

  /// No description provided for @serviceActive.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get serviceActive;

  /// No description provided for @serviceInactive.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get serviceInactive;

  /// No description provided for @serviceToggleActivate.
  ///
  /// In en, this message translates to:
  /// **'Bring {title} online'**
  String serviceToggleActivate(String title);

  /// No description provided for @serviceToggleDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Take {title} offline'**
  String serviceToggleDeactivate(String title);

  /// No description provided for @serviceDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get serviceDelete;

  /// No description provided for @serviceDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this listing?'**
  String get serviceDeleteTitle;

  /// No description provided for @serviceDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This listing will be permanently removed.'**
  String get serviceDeleteBody;

  /// No description provided for @serviceDeleted.
  ///
  /// In en, this message translates to:
  /// **'Listing deleted'**
  String get serviceDeleted;

  /// No description provided for @ratingNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get ratingNew;

  /// No description provided for @ratingFromClients.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{· 1 client review} other{· {count} client reviews}}'**
  String ratingFromClients(int count);

  /// No description provided for @ratingFloorHintClients.
  ///
  /// In en, this message translates to:
  /// **'· fewer than {count} client reviews'**
  String ratingFloorHintClients(int count);

  /// No description provided for @ratingFloorHint.
  ///
  /// In en, this message translates to:
  /// **'· fewer than {count} reviews'**
  String ratingFloorHint(int count);

  /// No description provided for @reviewsAllReceived.
  ///
  /// In en, this message translates to:
  /// **'All reviews received'**
  String get reviewsAllReceived;

  /// No description provided for @tooltipProviderProfile.
  ///
  /// In en, this message translates to:
  /// **'My provider profile'**
  String get tooltipProviderProfile;

  /// No description provided for @bookingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookings'**
  String get bookingsTitle;

  /// No description provided for @tabActive.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get tabActive;

  /// No description provided for @tabDone.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get tabDone;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get statusAccepted;

  /// No description provided for @statusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get statusInProgress;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusDone;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @bookingsActiveEmpty.
  ///
  /// In en, this message translates to:
  /// **'No upcoming bookings'**
  String get bookingsActiveEmpty;

  /// No description provided for @bookingsDoneEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your history is empty'**
  String get bookingsDoneEmpty;

  /// No description provided for @bookingsExploreCta.
  ///
  /// In en, this message translates to:
  /// **'Browse listings'**
  String get bookingsExploreCta;

  /// No description provided for @bookingNoDateToday.
  ///
  /// In en, this message translates to:
  /// **'No bookings on this day'**
  String get bookingNoDateToday;

  /// No description provided for @bookingNoUpcoming.
  ///
  /// In en, this message translates to:
  /// **'No upcoming bookings'**
  String get bookingNoUpcoming;

  /// No description provided for @bookingRequestedAt.
  ///
  /// In en, this message translates to:
  /// **'Request from {date}'**
  String bookingRequestedAt(String date);

  /// No description provided for @bookingScheduledAt.
  ///
  /// In en, this message translates to:
  /// **'Scheduled: {datetime}'**
  String bookingScheduledAt(String datetime);

  /// No description provided for @bookingDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking details'**
  String get bookingDetailTitle;

  /// No description provided for @bookingService.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get bookingService;

  /// No description provided for @bookingMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get bookingMessage;

  /// No description provided for @bookingNoMessage.
  ///
  /// In en, this message translates to:
  /// **'No message'**
  String get bookingNoMessage;

  /// No description provided for @bookingSchedule.
  ///
  /// In en, this message translates to:
  /// **'Time slot'**
  String get bookingSchedule;

  /// No description provided for @bookingScheduleUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get bookingScheduleUnspecified;

  /// No description provided for @bookingAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get bookingAddress;

  /// No description provided for @bookingAddressUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get bookingAddressUnspecified;

  /// No description provided for @bookingDistanceEstimate.
  ///
  /// In en, this message translates to:
  /// **'Estimated distance: ~{km} km'**
  String bookingDistanceEstimate(String km);

  /// Service card: the closest intervention zone and its distance from the active location filter.
  ///
  /// In en, this message translates to:
  /// **'{label} · {km} km'**
  String serviceZoneWithDistance(String label, String km);

  /// Service card: the first intervention zone plus how many others the service covers.
  ///
  /// In en, this message translates to:
  /// **'{label} +{count}'**
  String serviceZoneWithMore(String label, int count);

  /// Service card: the distance part of the location line ALONE, rendered in its own box beside the zone name so the ellipsis can never eat it. Keep it identical to the tail of serviceZoneWithDistance, which is the same line assembled for screen readers.
  ///
  /// In en, this message translates to:
  /// **'· {km} km'**
  String serviceZoneDistancePart(String km);

  /// Service card: the count of other zones ALONE, rendered in its own box beside the zone name so the ellipsis can never eat it. Keep it identical to the tail of serviceZoneWithMore.
  ///
  /// In en, this message translates to:
  /// **'+{count}'**
  String serviceZoneMorePart(int count);

  /// No description provided for @bookingOpenDirections.
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get bookingOpenDirections;

  /// No description provided for @bookingContact.
  ///
  /// In en, this message translates to:
  /// **'Contact details'**
  String get bookingContact;

  /// No description provided for @bookingCallAction.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get bookingCallAction;

  /// No description provided for @bookingWhatsappAction.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get bookingWhatsappAction;

  /// No description provided for @bookingPhoneCopied.
  ///
  /// In en, this message translates to:
  /// **'Number copied'**
  String get bookingPhoneCopied;

  /// No description provided for @bookingAddPhoneInProfile.
  ///
  /// In en, this message translates to:
  /// **'Add your phone number to share it.'**
  String get bookingAddPhoneInProfile;

  /// No description provided for @bookingSharePhoneError.
  ///
  /// In en, this message translates to:
  /// **'Could not share phone number.'**
  String get bookingSharePhoneError;

  /// No description provided for @bookingOtherPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s number'**
  String bookingOtherPhoneLabel(String name);

  /// No description provided for @bookingOtherPhoneNotShared.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s number: not shared yet'**
  String bookingOtherPhoneNotShared(String name);

  /// No description provided for @bookingSharePhoneWith.
  ///
  /// In en, this message translates to:
  /// **'Share my number with {name}'**
  String bookingSharePhoneWith(String name);

  /// No description provided for @bookingSharePhoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Share your number?'**
  String get bookingSharePhoneTitle;

  /// No description provided for @bookingSharePhoneBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will see your number, {phone}, on this booking and can call you or message you on WhatsApp. You can stop sharing at any time.'**
  String bookingSharePhoneBody(String name, String phone);

  /// No description provided for @bookingSharePhoneConfirm.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get bookingSharePhoneConfirm;

  /// No description provided for @bookingPhoneSharedWith.
  ///
  /// In en, this message translates to:
  /// **'Your number is shared with {name}'**
  String bookingPhoneSharedWith(String name);

  /// No description provided for @bookingStopSharingPhone.
  ///
  /// In en, this message translates to:
  /// **'Stop sharing'**
  String get bookingStopSharingPhone;

  /// No description provided for @bookingPhoneUnshared.
  ///
  /// In en, this message translates to:
  /// **'Your number is no longer shared.'**
  String get bookingPhoneUnshared;

  /// No description provided for @bookingUnsharePhoneError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t stop sharing.'**
  String get bookingUnsharePhoneError;

  /// No description provided for @bookingOtherPartyFallback.
  ///
  /// In en, this message translates to:
  /// **'the other person'**
  String get bookingOtherPartyFallback;

  /// No description provided for @bookingOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Open conversation'**
  String get bookingOpenChat;

  /// No description provided for @bookingReviewSent.
  ///
  /// In en, this message translates to:
  /// **'Review sent, thank you!'**
  String get bookingReviewSent;

  /// No description provided for @bookingLeaveReview.
  ///
  /// In en, this message translates to:
  /// **'Leave a review'**
  String get bookingLeaveReview;

  /// No description provided for @bookingTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get bookingTimeline;

  /// No description provided for @timelineRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get timelineRequestSent;

  /// No description provided for @timelineAccepted.
  ///
  /// In en, this message translates to:
  /// **'Request accepted'**
  String get timelineAccepted;

  /// No description provided for @timelineRejected.
  ///
  /// In en, this message translates to:
  /// **'Request rejected'**
  String get timelineRejected;

  /// No description provided for @timelineInProgress.
  ///
  /// In en, this message translates to:
  /// **'Service in progress'**
  String get timelineInProgress;

  /// No description provided for @timelineCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get timelineCancelled;

  /// No description provided for @timelineDone.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get timelineDone;

  /// No description provided for @timelinePendingResponse.
  ///
  /// In en, this message translates to:
  /// **'Waiting for response'**
  String get timelinePendingResponse;

  /// No description provided for @timelineUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming service'**
  String get timelineUpcoming;

  /// No description provided for @bookingNotFound.
  ///
  /// In en, this message translates to:
  /// **'Booking not found'**
  String get bookingNotFound;

  /// No description provided for @bookingTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking'**
  String get bookingTitle;

  /// No description provided for @bookingReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get bookingReport;

  /// No description provided for @bookingViewProviderProfile.
  ///
  /// In en, this message translates to:
  /// **'View profile'**
  String get bookingViewProviderProfile;

  /// No description provided for @bookingViewClientReviews.
  ///
  /// In en, this message translates to:
  /// **'View reviews'**
  String get bookingViewClientReviews;

  /// No description provided for @providerProfileUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Profile unavailable'**
  String get providerProfileUnavailable;

  /// No description provided for @bookingAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get bookingAccept;

  /// No description provided for @bookingReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get bookingReject;

  /// No description provided for @bookingAccepted.
  ///
  /// In en, this message translates to:
  /// **'Request accepted'**
  String get bookingAccepted;

  /// No description provided for @bookingRejected.
  ///
  /// In en, this message translates to:
  /// **'Request rejected'**
  String get bookingRejected;

  /// No description provided for @bookingAcceptError.
  ///
  /// In en, this message translates to:
  /// **'Error while accepting.'**
  String get bookingAcceptError;

  /// No description provided for @bookingRejectError.
  ///
  /// In en, this message translates to:
  /// **'Error while rejecting.'**
  String get bookingRejectError;

  /// No description provided for @bookingStartService.
  ///
  /// In en, this message translates to:
  /// **'Start service'**
  String get bookingStartService;

  /// No description provided for @bookingStartOpensAt.
  ///
  /// In en, this message translates to:
  /// **'You can start one hour before the appointment: {datetime} ({zone}).'**
  String bookingStartOpensAt(String datetime, String zone);

  /// No description provided for @bookingStartTooEarly.
  ///
  /// In en, this message translates to:
  /// **'Too early to start: you can start one hour before the appointment.'**
  String get bookingStartTooEarly;

  /// No description provided for @bookingStartConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Start the service?'**
  String get bookingStartConfirmTitle;

  /// No description provided for @bookingStartConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'The client will be told the service has started. This cannot be undone.'**
  String get bookingStartConfirmContent;

  /// No description provided for @bookingStartConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get bookingStartConfirmButton;

  /// No description provided for @bookingServiceStarted.
  ///
  /// In en, this message translates to:
  /// **'Service started'**
  String get bookingServiceStarted;

  /// No description provided for @bookingStartError.
  ///
  /// In en, this message translates to:
  /// **'Error while starting.'**
  String get bookingStartError;

  /// No description provided for @bookingCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel the request?'**
  String get bookingCancelTitle;

  /// No description provided for @bookingCancelContent.
  ///
  /// In en, this message translates to:
  /// **'This action is irreversible.'**
  String get bookingCancelContent;

  /// No description provided for @bookingCancelAcceptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel the booking?'**
  String get bookingCancelAcceptedTitle;

  /// No description provided for @bookingCancelAcceptedContent.
  ///
  /// In en, this message translates to:
  /// **'The other party will be notified. This action is irreversible.'**
  String get bookingCancelAcceptedContent;

  /// No description provided for @bookingCancelYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, cancel'**
  String get bookingCancelYes;

  /// No description provided for @bookingCancelNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get bookingCancelNo;

  /// No description provided for @bookingCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel request'**
  String get bookingCancelButton;

  /// No description provided for @bookingCancelReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get bookingCancelReasonHint;

  /// No description provided for @bookingCancelError.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel. Please try again.'**
  String get bookingCancelError;

  /// No description provided for @bookingCancelSuccess.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled.'**
  String get bookingCancelSuccess;

  /// No description provided for @bookingConfirmDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm completion?'**
  String get bookingConfirmDoneTitle;

  /// No description provided for @bookingConfirmDoneContent.
  ///
  /// In en, this message translates to:
  /// **'By confirming, the service will be marked as completed. You can then leave a review.'**
  String get bookingConfirmDoneContent;

  /// No description provided for @bookingConfirmDoneButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm service completion'**
  String get bookingConfirmDoneButton;

  /// No description provided for @bookingDoneSuccess.
  ///
  /// In en, this message translates to:
  /// **'Service completed!'**
  String get bookingDoneSuccess;

  /// No description provided for @bookingDoneError.
  ///
  /// In en, this message translates to:
  /// **'Error while confirming.'**
  String get bookingDoneError;

  /// No description provided for @bookingRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Request this service'**
  String get bookingRequestTitle;

  /// No description provided for @bookingStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Describe your need'**
  String get bookingStep1Title;

  /// No description provided for @bookingStep1Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Give details to help the provider understand your request.'**
  String get bookingStep1Subtitle;

  /// No description provided for @bookingStep1Hint.
  ///
  /// In en, this message translates to:
  /// **'E.g. I need a full cleaning of my apartment…'**
  String get bookingStep1Hint;

  /// No description provided for @bookingDefaultMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello, I am interested in your service “{serviceTitle}”. Could you contact me to arrange an appointment? Thank you!'**
  String bookingDefaultMessage(String serviceTitle);

  /// No description provided for @bookingStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Preferred date and time'**
  String get bookingStep2Title;

  /// No description provided for @bookingStep2Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a day, then a free time.'**
  String get bookingStep2Subtitle;

  /// No description provided for @bookingStep2PickDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a date'**
  String get bookingStep2PickDate;

  /// No description provided for @bookingStep2PickTime.
  ///
  /// In en, this message translates to:
  /// **'Choose a time'**
  String get bookingStep2PickTime;

  /// No description provided for @bookingPickSlot.
  ///
  /// In en, this message translates to:
  /// **'Choose an available time'**
  String get bookingPickSlot;

  /// Shown next to an appointment time: appointments are in the service location's time, always Senegal.
  ///
  /// In en, this message translates to:
  /// **'Dakar time'**
  String get serviceTimeZoneHint;

  /// No description provided for @bookingNoSlots.
  ///
  /// In en, this message translates to:
  /// **'No free slots that day. Try another date.'**
  String get bookingNoSlots;

  /// No description provided for @bookingSlotTaken.
  ///
  /// In en, this message translates to:
  /// **'This time was just booked. Please choose another one.'**
  String get bookingSlotTaken;

  /// No description provided for @bookingNoAvailability.
  ///
  /// In en, this message translates to:
  /// **'This provider has no free time in the next 90 days.'**
  String get bookingNoAvailability;

  /// No description provided for @bookingAvailabilityError.
  ///
  /// In en, this message translates to:
  /// **'Could not load the availability. Check your connection and try again.'**
  String get bookingAvailabilityError;

  /// No description provided for @bookingDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard the request?'**
  String get bookingDiscardTitle;

  /// No description provided for @bookingDiscardContent.
  ///
  /// In en, this message translates to:
  /// **'Your message, time and address will be lost.'**
  String get bookingDiscardContent;

  /// No description provided for @bookingDiscardKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get bookingDiscardKeep;

  /// No description provided for @bookingDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get bookingDiscardConfirm;

  /// No description provided for @bookingProviderUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This provider is currently unavailable.'**
  String get bookingProviderUnavailable;

  /// No description provided for @bookingAddressNotInSenegal.
  ///
  /// In en, this message translates to:
  /// **'The service must take place in Senegal. Please choose an address in Senegal.'**
  String get bookingAddressNotInSenegal;

  /// No description provided for @bookingAddressOutsideZones.
  ///
  /// In en, this message translates to:
  /// **'This provider does not serve this address. Zones covered: {zones}.'**
  String bookingAddressOutsideZones(String zones);

  /// No description provided for @bookingSaveAddress.
  ///
  /// In en, this message translates to:
  /// **'Save this address'**
  String get bookingSaveAddress;

  /// No description provided for @marketplaceDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Outalma only connects clients and independent providers. Any agreement and payment is made directly between you, outside the app and at your own risk. Always check who you are dealing with.'**
  String get marketplaceDisclaimer;

  /// No description provided for @bookingStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Service address'**
  String get bookingStep3Title;

  /// No description provided for @bookingStep3Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Where should the provider intervene?'**
  String get bookingStep3Subtitle;

  /// No description provided for @bookingStep3Hint.
  ///
  /// In en, this message translates to:
  /// **'E.g. Rue 10, Point E, Dakar'**
  String get bookingStep3Hint;

  /// No description provided for @bookingAddressRequiredHint.
  ///
  /// In en, this message translates to:
  /// **'Address required: the provider always travels to the service location.'**
  String get bookingAddressRequiredHint;

  /// No description provided for @bookingAddressNotResolved.
  ///
  /// In en, this message translates to:
  /// **'Address not found. Choose a suggestion from the list or use your location.'**
  String get bookingAddressNotResolved;

  /// No description provided for @bookingBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get bookingBack;

  /// No description provided for @bookingContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get bookingContinue;

  /// No description provided for @bookingSend.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get bookingSend;

  /// No description provided for @bookingVoiceMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get bookingVoiceMessageLabel;

  /// No description provided for @chatPhotoMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get chatPhotoMessageLabel;

  /// No description provided for @bookingRecordPrompt.
  ///
  /// In en, this message translates to:
  /// **'Tap to record'**
  String get bookingRecordPrompt;

  /// No description provided for @bookingDeleteRecording.
  ///
  /// In en, this message translates to:
  /// **'Delete recording'**
  String get bookingDeleteRecording;

  /// No description provided for @bookingVoicePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission denied. Check your settings.'**
  String get bookingVoicePermissionDenied;

  /// No description provided for @bookingVoiceUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Voice message upload failed. Please try again.'**
  String get bookingVoiceUploadFailed;

  /// No description provided for @bookingVoicePlayLabel.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get bookingVoicePlayLabel;

  /// No description provided for @bookingVoiceStopLabel.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get bookingVoiceStopLabel;

  /// No description provided for @bookingSentSuccess.
  ///
  /// In en, this message translates to:
  /// **'Request sent successfully ✓'**
  String get bookingSentSuccess;

  /// No description provided for @bookingConflictBusy.
  ///
  /// In en, this message translates to:
  /// **'The provider already has an appointment at this time.'**
  String get bookingConflictBusy;

  /// No description provided for @bookingConflictUnavailableDay.
  ///
  /// In en, this message translates to:
  /// **'The provider is unavailable on this day.'**
  String get bookingConflictUnavailableDay;

  /// No description provided for @bookingConflictUnavailableSlot.
  ///
  /// In en, this message translates to:
  /// **'The provider is unavailable at this time slot.'**
  String get bookingConflictUnavailableSlot;

  /// No description provided for @messagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get messagesTitle;

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'No conversations'**
  String get chatEmpty;

  /// No description provided for @chatEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'A conversation opens once the provider accepts a booking.'**
  String get chatEmptySubtitle;

  /// No description provided for @chatEmptySubtitleProvider.
  ///
  /// In en, this message translates to:
  /// **'A conversation opens once you accept a booking.'**
  String get chatEmptySubtitleProvider;

  /// No description provided for @chatActiveEmpty.
  ///
  /// In en, this message translates to:
  /// **'No active conversations'**
  String get chatActiveEmpty;

  /// No description provided for @chatDoneEmpty.
  ///
  /// In en, this message translates to:
  /// **'No past conversations'**
  String get chatDoneEmpty;

  /// No description provided for @chatStartConversation.
  ///
  /// In en, this message translates to:
  /// **'Start the conversation'**
  String get chatStartConversation;

  /// No description provided for @chatYou.
  ///
  /// In en, this message translates to:
  /// **'You: '**
  String get chatYou;

  /// No description provided for @chatLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load messages.'**
  String get chatLoadError;

  /// No description provided for @chatConversation.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get chatConversation;

  /// No description provided for @chatTyping.
  ///
  /// In en, this message translates to:
  /// **'Type a message…'**
  String get chatTyping;

  /// No description provided for @chatSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// No description provided for @chatErrorSend.
  ///
  /// In en, this message translates to:
  /// **'Could not send.'**
  String get chatErrorSend;

  /// No description provided for @chatTabActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get chatTabActive;

  /// No description provided for @chatTabDone.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get chatTabDone;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsReadAll.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notificationsReadAll;

  /// No description provided for @notificationsClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get notificationsClearAll;

  /// No description provided for @notificationsClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear these notifications?'**
  String get notificationsClearTitle;

  /// No description provided for @notificationsClearBody.
  ///
  /// In en, this message translates to:
  /// **'They leave the list. Your conversations and bookings stay as they are.'**
  String get notificationsClearBody;

  /// No description provided for @notificationsClearCta.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get notificationsClearCta;

  /// No description provided for @notificationDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get notificationDelete;

  /// No description provided for @notificationTargetGone.
  ///
  /// In en, this message translates to:
  /// **'This content no longer exists.'**
  String get notificationTargetGone;

  /// No description provided for @notificationsUnreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String notificationsUnreadCount(int count);

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications'**
  String get notificationsEmpty;

  /// No description provided for @notificationsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'You will be notified here\nwhen something happens.'**
  String get notificationsEmptySubtitle;

  /// No description provided for @notificationsError.
  ///
  /// In en, this message translates to:
  /// **'Could not load notifications.'**
  String get notificationsError;

  /// No description provided for @notificationTimeNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get notificationTimeNow;

  /// No description provided for @notificationTimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String notificationTimeMinutes(int count);

  /// No description provided for @notificationTimeHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago'**
  String notificationTimeHours(int count);

  /// No description provided for @notificationTimeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get notificationTimeYesterday;

  /// No description provided for @notificationTimeDays.
  ///
  /// In en, this message translates to:
  /// **'{count} days ago'**
  String notificationTimeDays(int count);

  /// No description provided for @inboxTitle.
  ///
  /// In en, this message translates to:
  /// **'Missions'**
  String get inboxTitle;

  /// No description provided for @inboxCalendarTooltip.
  ///
  /// In en, this message translates to:
  /// **'My calendar'**
  String get inboxCalendarTooltip;

  /// No description provided for @calendarFullDay.
  ///
  /// In en, this message translates to:
  /// **'All day'**
  String get calendarFullDay;

  /// No description provided for @calendarBlockAction.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get calendarBlockAction;

  /// No description provided for @calendarBlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Block time off'**
  String get calendarBlockTitle;

  /// No description provided for @calendarBlockReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get calendarBlockReason;

  /// No description provided for @calendarBlockSaved.
  ///
  /// In en, this message translates to:
  /// **'Time off saved'**
  String get calendarBlockSaved;

  /// No description provided for @calendarBlockDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get calendarBlockDuration;

  /// No description provided for @calendarBlockDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String calendarBlockDays(int count);

  /// No description provided for @calendarLegendBooking.
  ///
  /// In en, this message translates to:
  /// **'Booking'**
  String get calendarLegendBooking;

  /// No description provided for @calendarLegendBlocked.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get calendarLegendBlocked;

  /// No description provided for @calendarDeleteSlotTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this block?'**
  String get calendarDeleteSlotTitle;

  /// No description provided for @calendarDeleteSlotBody.
  ///
  /// In en, this message translates to:
  /// **'This time will become bookable again.'**
  String get calendarDeleteSlotBody;

  /// No description provided for @calendarDeleteSlotConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get calendarDeleteSlotConfirm;

  /// No description provided for @inboxTabRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get inboxTabRequests;

  /// No description provided for @inboxTabActive.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get inboxTabActive;

  /// No description provided for @inboxTabCompleted.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get inboxTabCompleted;

  /// No description provided for @inboxEmptyRequests.
  ///
  /// In en, this message translates to:
  /// **'No pending requests'**
  String get inboxEmptyRequests;

  /// No description provided for @inboxEmptyRequestsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New client requests will appear here.'**
  String get inboxEmptyRequestsSubtitle;

  /// No description provided for @inboxEmptyActive.
  ///
  /// In en, this message translates to:
  /// **'No upcoming missions'**
  String get inboxEmptyActive;

  /// No description provided for @inboxEmptyActiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Accepted missions will appear here.'**
  String get inboxEmptyActiveSubtitle;

  /// No description provided for @inboxEmptyCompleted.
  ///
  /// In en, this message translates to:
  /// **'Your history is empty'**
  String get inboxEmptyCompleted;

  /// No description provided for @inboxEmptyCompletedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Finished, declined or cancelled missions appear here.'**
  String get inboxEmptyCompletedSubtitle;

  /// No description provided for @inboxLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load data.'**
  String get inboxLoadError;

  /// No description provided for @inboxOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Open conversation'**
  String get inboxOpenChat;

  /// No description provided for @inboxMoreDetails.
  ///
  /// In en, this message translates to:
  /// **'More details'**
  String get inboxMoreDetails;

  /// No description provided for @reviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave a review'**
  String get reviewTitle;

  /// No description provided for @reviewEvaluateProvider.
  ///
  /// In en, this message translates to:
  /// **'Rate the provider'**
  String get reviewEvaluateProvider;

  /// No description provided for @reviewEvaluateClient.
  ///
  /// In en, this message translates to:
  /// **'Rate the client'**
  String get reviewEvaluateClient;

  /// No description provided for @reviewHelp.
  ///
  /// In en, this message translates to:
  /// **'Your review helps the community build trust.'**
  String get reviewHelp;

  /// No description provided for @reviewRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get reviewRating;

  /// No description provided for @reviewRatingHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a star to rate.'**
  String get reviewRatingHint;

  /// No description provided for @reviewComment.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get reviewComment;

  /// No description provided for @reviewCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Share your experience…'**
  String get reviewCommentHint;

  /// No description provided for @reviewSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit review'**
  String get reviewSubmit;

  /// No description provided for @reviewError.
  ///
  /// In en, this message translates to:
  /// **'Could not submit review.'**
  String get reviewError;

  /// No description provided for @reviewBookingNotFound.
  ///
  /// In en, this message translates to:
  /// **'Booking not found.'**
  String get reviewBookingNotFound;

  /// No description provided for @reviewOnlyAfterDone.
  ///
  /// In en, this message translates to:
  /// **'Review available only after service completion.'**
  String get reviewOnlyAfterDone;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get reportTitle;

  /// No description provided for @reportQuestion.
  ///
  /// In en, this message translates to:
  /// **'Why are you reporting?'**
  String get reportQuestion;

  /// No description provided for @reportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your report is anonymous and will be reviewed by our team.'**
  String get reportSubtitle;

  /// No description provided for @reportSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit report'**
  String get reportSubmit;

  /// No description provided for @reportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Report submitted. Thank you.'**
  String get reportSuccess;

  /// No description provided for @reportError.
  ///
  /// In en, this message translates to:
  /// **'Could not submit report.'**
  String get reportError;

  /// No description provided for @reportReason1.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate behaviour'**
  String get reportReason1;

  /// No description provided for @reportReason2.
  ///
  /// In en, this message translates to:
  /// **'Fake profile or scam'**
  String get reportReason2;

  /// No description provided for @reportReason3.
  ///
  /// In en, this message translates to:
  /// **'Service not performed'**
  String get reportReason3;

  /// No description provided for @reportReason4.
  ///
  /// In en, this message translates to:
  /// **'Offensive content'**
  String get reportReason4;

  /// No description provided for @reportReason5.
  ///
  /// In en, this message translates to:
  /// **'Harassment'**
  String get reportReason5;

  /// No description provided for @reportReason6.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get reportReason6;

  /// No description provided for @serviceDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get serviceDescription;

  /// No description provided for @serviceProviderLabel.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get serviceProviderLabel;

  /// No description provided for @serviceViewProfile.
  ///
  /// In en, this message translates to:
  /// **'View profile'**
  String get serviceViewProfile;

  /// No description provided for @servicePhotoCounter.
  ///
  /// In en, this message translates to:
  /// **'Photo {current} of {total}'**
  String servicePhotoCounter(int current, int total);

  /// No description provided for @serviceBook.
  ///
  /// In en, this message translates to:
  /// **'Request this service'**
  String get serviceBook;

  /// No description provided for @serviceEditListing.
  ///
  /// In en, this message translates to:
  /// **'Edit this listing'**
  String get serviceEditListing;

  /// No description provided for @serviceNotFound.
  ///
  /// In en, this message translates to:
  /// **'Listing not found'**
  String get serviceNotFound;

  /// No description provided for @seeMore.
  ///
  /// In en, this message translates to:
  /// **'See more'**
  String get seeMore;

  /// No description provided for @seeLess.
  ///
  /// In en, this message translates to:
  /// **'See less'**
  String get seeLess;

  /// No description provided for @onboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Become a provider'**
  String get onboardingTitle;

  /// No description provided for @onboardingEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit my profile'**
  String get onboardingEditTitle;

  /// No description provided for @onboardingHeadline.
  ///
  /// In en, this message translates to:
  /// **'Offer your services'**
  String get onboardingHeadline;

  /// No description provided for @onboardingEditHeadline.
  ///
  /// In en, this message translates to:
  /// **'Your provider profile'**
  String get onboardingEditHeadline;

  /// No description provided for @onboardingBody.
  ///
  /// In en, this message translates to:
  /// **'Create your provider profile in seconds. You can then publish your services and receive requests.'**
  String get onboardingBody;

  /// No description provided for @onboardingEditBody.
  ///
  /// In en, this message translates to:
  /// **'Update your introduction and working hours.'**
  String get onboardingEditBody;

  /// No description provided for @onboardingBio.
  ///
  /// In en, this message translates to:
  /// **'Introduction (optional)'**
  String get onboardingBio;

  /// No description provided for @onboardingBioHint.
  ///
  /// In en, this message translates to:
  /// **'E.g. Plumber with 10 years of experience, available in Dakar…'**
  String get onboardingBioHint;

  /// No description provided for @onboardingActivate.
  ///
  /// In en, this message translates to:
  /// **'Activate my provider profile'**
  String get onboardingActivate;

  /// No description provided for @onboardingSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get onboardingSave;

  /// No description provided for @onboardingHours.
  ///
  /// In en, this message translates to:
  /// **'Working hours'**
  String get onboardingHours;

  /// No description provided for @onboardingHoursHint.
  ///
  /// In en, this message translates to:
  /// **'Clients can only book time slots within this window.'**
  String get onboardingHoursHint;

  /// No description provided for @onboardingHoursStart.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get onboardingHoursStart;

  /// No description provided for @onboardingHoursEnd.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get onboardingHoursEnd;

  /// No description provided for @onboardingError.
  ///
  /// In en, this message translates to:
  /// **'Could not activate profile. Please try again.'**
  String get onboardingError;

  /// No description provided for @serviceFormCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'New listing'**
  String get serviceFormCreateTitle;

  /// No description provided for @serviceFormEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit listing'**
  String get serviceFormEditTitle;

  /// No description provided for @serviceFormTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Listing title'**
  String get serviceFormTitleLabel;

  /// No description provided for @serviceFormTitleHint.
  ///
  /// In en, this message translates to:
  /// **'E.g. Full apartment cleaning'**
  String get serviceFormTitleHint;

  /// No description provided for @serviceFormTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Title required'**
  String get serviceFormTitleRequired;

  /// No description provided for @serviceFormCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get serviceFormCategory;

  /// No description provided for @serviceFormDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get serviceFormDescription;

  /// No description provided for @serviceFormDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Describe what you offer…'**
  String get serviceFormDescriptionHint;

  /// No description provided for @serviceFormPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get serviceFormPrice;

  /// No description provided for @serviceFormPriceRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get serviceFormPriceRequired;

  /// No description provided for @serviceFormPriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get serviceFormPriceInvalid;

  /// No description provided for @serviceFormZones.
  ///
  /// In en, this message translates to:
  /// **'Service areas *'**
  String get serviceFormZones;

  /// No description provided for @serviceFormZonesRequired.
  ///
  /// In en, this message translates to:
  /// **'Add at least one service area.'**
  String get serviceFormZonesRequired;

  /// No description provided for @serviceFormPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish this listing'**
  String get serviceFormPublish;

  /// No description provided for @serviceFormPublishSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Visible to clients'**
  String get serviceFormPublishSubtitle;

  /// No description provided for @serviceFormSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get serviceFormSave;

  /// No description provided for @serviceFormCreate.
  ///
  /// In en, this message translates to:
  /// **'Create listing'**
  String get serviceFormCreate;

  /// No description provided for @serviceFormPhotoError.
  ///
  /// In en, this message translates to:
  /// **'Could not upload photo. Please try again.'**
  String get serviceFormPhotoError;

  /// No description provided for @serviceFormPhotoAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a photo (optional)'**
  String get serviceFormPhotoAdd;

  /// No description provided for @serviceFormPhotoMax.
  ///
  /// In en, this message translates to:
  /// **'You can add up to {max} photos.'**
  String serviceFormPhotoMax(int max);

  /// No description provided for @serviceFormPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max} photos'**
  String serviceFormPhotoCount(int count, int max);

  /// No description provided for @serviceFormSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Please try again.'**
  String get serviceFormSaveError;

  /// No description provided for @serviceFormPublishNeedsProfile.
  ///
  /// In en, this message translates to:
  /// **'Complete your provider profile before publishing. You can save it as a draft for now.'**
  String get serviceFormPublishNeedsProfile;

  /// No description provided for @zoneAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add area'**
  String get zoneAddTitle;

  /// No description provided for @zoneEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit area'**
  String get zoneEditTitle;

  /// No description provided for @zoneAddressHint.
  ///
  /// In en, this message translates to:
  /// **'City or address'**
  String get zoneAddressHint;

  /// No description provided for @zoneSelectError.
  ///
  /// In en, this message translates to:
  /// **'Select an address from suggestions'**
  String get zoneSelectError;

  /// No description provided for @zoneLocateError.
  ///
  /// In en, this message translates to:
  /// **'Could not locate this address.'**
  String get zoneLocateError;

  /// No description provided for @zoneConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Connection required to add an area.'**
  String get zoneConnectionError;

  /// No description provided for @zoneRadius.
  ///
  /// In en, this message translates to:
  /// **'Service radius'**
  String get zoneRadius;

  /// No description provided for @zoneNone.
  ///
  /// In en, this message translates to:
  /// **'No areas added'**
  String get zoneNone;

  /// No description provided for @zoneAdd.
  ///
  /// In en, this message translates to:
  /// **'Add an area'**
  String get zoneAdd;

  /// No description provided for @priceHourly.
  ///
  /// In en, this message translates to:
  /// **'per hour'**
  String get priceHourly;

  /// No description provided for @priceFixed.
  ///
  /// In en, this message translates to:
  /// **'flat fee'**
  String get priceFixed;

  /// No description provided for @priceDaily.
  ///
  /// In en, this message translates to:
  /// **'per day'**
  String get priceDaily;

  /// No description provided for @priceMonthly.
  ///
  /// In en, this message translates to:
  /// **'per month'**
  String get priceMonthly;

  /// No description provided for @priceUnitHourly.
  ///
  /// In en, this message translates to:
  /// **'/h'**
  String get priceUnitHourly;

  /// No description provided for @priceUnitDaily.
  ///
  /// In en, this message translates to:
  /// **'/day'**
  String get priceUnitDaily;

  /// No description provided for @priceUnitMonthly.
  ///
  /// In en, this message translates to:
  /// **'/mo'**
  String get priceUnitMonthly;

  /// No description provided for @serviceFormBillingMode.
  ///
  /// In en, this message translates to:
  /// **'Billing mode'**
  String get serviceFormBillingMode;

  /// No description provided for @serviceFormExtraTasks.
  ///
  /// In en, this message translates to:
  /// **'Additional tasks covered'**
  String get serviceFormExtraTasks;

  /// No description provided for @serviceFormExtraTasksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Up to three tasks beyond the main one'**
  String get serviceFormExtraTasksSubtitle;

  /// No description provided for @serviceFormExtraTasksMax.
  ///
  /// In en, this message translates to:
  /// **'Three additional tasks at most.'**
  String get serviceFormExtraTasksMax;

  /// No description provided for @serviceFormPriceRange.
  ///
  /// In en, this message translates to:
  /// **'Allowed range: {min} to {max} F CFA'**
  String serviceFormPriceRange(String min, String max);

  /// No description provided for @serviceFormPriceOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'The price must be between {min} and {max} F CFA.'**
  String serviceFormPriceOutOfRange(String min, String max);

  /// No description provided for @serviceFormPriceMonthlyMin.
  ///
  /// In en, this message translates to:
  /// **'Monthly minimum'**
  String get serviceFormPriceMonthlyMin;

  /// No description provided for @serviceFormPriceMonthlyMax.
  ///
  /// In en, this message translates to:
  /// **'Monthly maximum'**
  String get serviceFormPriceMonthlyMax;

  /// No description provided for @serviceFormMonthlyMaxBelowMin.
  ///
  /// In en, this message translates to:
  /// **'The maximum must be greater than or equal to the minimum.'**
  String get serviceFormMonthlyMaxBelowMin;

  /// No description provided for @serviceFormPricingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The pricing grid is unavailable. Retry.'**
  String get serviceFormPricingUnavailable;

  /// No description provided for @photoAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a photo (optional)'**
  String get photoAdd;

  /// No description provided for @zoneRadiusLabel.
  ///
  /// In en, this message translates to:
  /// **'Radius: {radius}'**
  String zoneRadiusLabel(String radius);

  /// No description provided for @zoneValidate.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get zoneValidate;

  /// No description provided for @zoneModify.
  ///
  /// In en, this message translates to:
  /// **'Modify'**
  String get zoneModify;

  /// No description provided for @phoneAuthTitle.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneAuthTitle;

  /// No description provided for @phoneAuthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your number to receive a verification code via SMS.'**
  String get phoneAuthSubtitle;

  /// No description provided for @phoneAuthButton.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get phoneAuthButton;

  /// No description provided for @phoneAuthWithNumber.
  ///
  /// In en, this message translates to:
  /// **'Continue with a phone number'**
  String get phoneAuthWithNumber;

  /// No description provided for @phoneAuthOrWith.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get phoneAuthOrWith;

  /// No description provided for @phoneAuthWebUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Phone sign-in is only available on the mobile app.'**
  String get phoneAuthWebUnsupported;

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'Verification code'**
  String get otpTitle;

  /// No description provided for @otpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A code was sent to {phone}'**
  String otpSubtitle(String phone);

  /// No description provided for @otpHint.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get otpHint;

  /// No description provided for @otpVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get otpVerify;

  /// No description provided for @otpResendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String otpResendIn(int seconds);

  /// No description provided for @otpResendInMinutes.
  ///
  /// In en, this message translates to:
  /// **'Resend in {minutes} min'**
  String otpResendInMinutes(int minutes);

  /// No description provided for @otpResend.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get otpResend;

  /// No description provided for @otpErrorTooSoon.
  ///
  /// In en, this message translates to:
  /// **'Too soon. Try again in {seconds}s.'**
  String otpErrorTooSoon(int seconds);

  /// No description provided for @otpErrorQuotaExceeded.
  ///
  /// In en, this message translates to:
  /// **'Too many codes requested for this number. Try again in {minutes} min.'**
  String otpErrorQuotaExceeded(int minutes);

  /// No description provided for @otpErrorPrefixNotServed.
  ///
  /// In en, this message translates to:
  /// **'This country is not served yet. Pick another dial code.'**
  String get otpErrorPrefixNotServed;

  /// No description provided for @otpErrorServiceClosed.
  ///
  /// In en, this message translates to:
  /// **'Code sending is paused for now. Please try again later.'**
  String get otpErrorServiceClosed;

  /// No description provided for @otpErrorInvalidPhone.
  ///
  /// In en, this message translates to:
  /// **'This number is not valid. Please check it.'**
  String get otpErrorInvalidPhone;

  /// No description provided for @otpErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Connection lost. Check your network and try again.'**
  String get otpErrorNetwork;

  /// No description provided for @otpError.
  ///
  /// In en, this message translates to:
  /// **'Incorrect code. Please try again.'**
  String get otpError;

  /// No description provided for @otpPhoneError.
  ///
  /// In en, this message translates to:
  /// **'Could not send code. Check the number.'**
  String get otpPhoneError;

  /// No description provided for @phoneNameTitle.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get phoneNameTitle;

  /// No description provided for @phoneNameSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This name will be visible to other users.'**
  String get phoneNameSubtitle;

  /// No description provided for @phoneNameHint.
  ///
  /// In en, this message translates to:
  /// **'First and last name'**
  String get phoneNameHint;

  /// No description provided for @phoneNameButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get phoneNameButton;

  /// No description provided for @phoneNameError.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Please try again.'**
  String get phoneNameError;

  /// No description provided for @langSystem.
  ///
  /// In en, this message translates to:
  /// **'System (device)'**
  String get langSystem;

  /// No description provided for @langFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get langFrench;

  /// No description provided for @langEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langEnglish;

  /// No description provided for @switchModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a mode'**
  String get switchModeTitle;

  /// No description provided for @switchModeHeading.
  ///
  /// In en, this message translates to:
  /// **'Your active mode'**
  String get switchModeHeading;

  /// No description provided for @switchModeDescription.
  ///
  /// In en, this message translates to:
  /// **'Switch between client and provider mode at any time.'**
  String get switchModeDescription;

  /// No description provided for @switchModeThemeDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the app theme.'**
  String get switchModeThemeDescription;

  /// No description provided for @themeSystemSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Follows your device preferences'**
  String get themeSystemSubtitle;

  /// No description provided for @themeLightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Always in light mode'**
  String get themeLightSubtitle;

  /// No description provided for @themeDarkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Always in dark mode'**
  String get themeDarkSubtitle;

  /// No description provided for @chatRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording in progress…'**
  String get chatRecording;

  /// No description provided for @chatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Coordinate the service details here.'**
  String get chatSubtitle;

  /// No description provided for @chatBookingCardLabel.
  ///
  /// In en, this message translates to:
  /// **'Booking'**
  String get chatBookingCardLabel;

  /// No description provided for @chatBookingSeeDetails.
  ///
  /// In en, this message translates to:
  /// **'See booking'**
  String get chatBookingSeeDetails;

  /// No description provided for @chatBookingVoiceAttached.
  ///
  /// In en, this message translates to:
  /// **'Voice note attached to the request'**
  String get chatBookingVoiceAttached;

  /// No description provided for @chatMicError.
  ///
  /// In en, this message translates to:
  /// **'Could not activate microphone.'**
  String get chatMicError;

  /// No description provided for @chatMicPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone access to send a voice message.'**
  String get chatMicPermission;

  /// No description provided for @notifDisabledBanner.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications so you don\'t miss anything.'**
  String get notifDisabledBanner;

  /// No description provided for @notifEnableAction.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get notifEnableAction;

  /// No description provided for @micEnableAction.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get micEnableAction;

  /// No description provided for @bookingVoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get bookingVoiceMessage;

  /// No description provided for @chatMissionEndedBanner.
  ///
  /// In en, this message translates to:
  /// **'Mission completed. Conversation is read-only.'**
  String get chatMissionEndedBanner;

  /// No description provided for @chatBookingCancelledBanner.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled. Conversation is read-only.'**
  String get chatBookingCancelledBanner;

  /// No description provided for @chatVoiceError.
  ///
  /// In en, this message translates to:
  /// **'Could not send voice message.'**
  String get chatVoiceError;

  /// No description provided for @chatVoiceSending.
  ///
  /// In en, this message translates to:
  /// **'Sending voice message…'**
  String get chatVoiceSending;

  /// No description provided for @chatFileError.
  ///
  /// In en, this message translates to:
  /// **'Could not send file.'**
  String get chatFileError;

  /// No description provided for @chatAddCaption.
  ///
  /// In en, this message translates to:
  /// **'Add a message…'**
  String get chatAddCaption;

  /// No description provided for @chatGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get chatGallery;

  /// No description provided for @reviewsLabel.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get reviewsLabel;

  /// No description provided for @servicesOffered.
  ///
  /// In en, this message translates to:
  /// **'Listings'**
  String get servicesOffered;

  /// No description provided for @bookingAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Service address'**
  String get bookingAddressLabel;

  /// No description provided for @introSlide1Title.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Outalma'**
  String get introSlide1Title;

  /// No description provided for @introSlide1Body.
  ///
  /// In en, this message translates to:
  /// **'Find the best service providers near you, quickly and with confidence.'**
  String get introSlide1Body;

  /// No description provided for @introSlide2Title.
  ///
  /// In en, this message translates to:
  /// **'Book in seconds'**
  String get introSlide2Title;

  /// No description provided for @introSlide2Body.
  ///
  /// In en, this message translates to:
  /// **'Pick a service, choose a time slot, and confirm in just a few taps.'**
  String get introSlide2Body;

  /// No description provided for @introSlide3Title.
  ///
  /// In en, this message translates to:
  /// **'Track in real time'**
  String get introSlide3Title;

  /// No description provided for @introSlide3Body.
  ///
  /// In en, this message translates to:
  /// **'Stay informed at every step: confirmation, travel, and service completion.'**
  String get introSlide3Body;

  /// No description provided for @introSlide4Title.
  ///
  /// In en, this message translates to:
  /// **'Ready to start'**
  String get introSlide4Title;

  /// No description provided for @introSlide4Body.
  ///
  /// In en, this message translates to:
  /// **'See how Outalma works, then accept our terms to get started.'**
  String get introSlide4Body;

  /// No description provided for @introTermsAccept.
  ///
  /// In en, this message translates to:
  /// **'I accept the terms of use'**
  String get introTermsAccept;

  /// No description provided for @introNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get introNext;

  /// No description provided for @introGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get introGetStarted;

  /// No description provided for @introTermsRequired.
  ///
  /// In en, this message translates to:
  /// **'Please accept the terms to continue.'**
  String get introTermsRequired;

  /// No description provided for @legalReadTerms.
  ///
  /// In en, this message translates to:
  /// **'Read the terms of use'**
  String get legalReadTerms;

  /// No description provided for @legalReadPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Read the privacy policy'**
  String get legalReadPrivacy;

  /// No description provided for @legalTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get legalTermsTitle;

  /// No description provided for @legalPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get legalPrivacyTitle;

  /// No description provided for @legalDocUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Document unavailable.'**
  String get legalDocUnavailable;

  /// No description provided for @legalLastUpdatedPrefix.
  ///
  /// In en, this message translates to:
  /// **'Last updated'**
  String get legalLastUpdatedPrefix;

  /// No description provided for @legalFallbackNotice.
  ///
  /// In en, this message translates to:
  /// **'This document isn\'t available in your language yet. You\'re viewing the French version.'**
  String get legalFallbackNotice;

  /// No description provided for @introSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get introSkip;

  /// No description provided for @authTabEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authTabEmail;

  /// No description provided for @authTabPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get authTabPhone;

  /// No description provided for @locationMyPosition.
  ///
  /// In en, this message translates to:
  /// **'My location'**
  String get locationMyPosition;

  /// No description provided for @chatUnsupportedFormat.
  ///
  /// In en, this message translates to:
  /// **'Unsupported format'**
  String get chatUnsupportedFormat;

  /// No description provided for @chatHoldToRecord.
  ///
  /// In en, this message translates to:
  /// **'Hold to record'**
  String get chatHoldToRecord;

  /// No description provided for @chatSlideToCancel.
  ///
  /// In en, this message translates to:
  /// **'Slide to cancel'**
  String get chatSlideToCancel;

  /// No description provided for @chatReleaseToCancel.
  ///
  /// In en, this message translates to:
  /// **'Release to cancel'**
  String get chatReleaseToCancel;

  /// No description provided for @chatTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get chatTakePhoto;

  /// No description provided for @legalSection.
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get legalSection;

  /// No description provided for @accountDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get accountDeleteTitle;

  /// No description provided for @accountDeleteWarning.
  ///
  /// In en, this message translates to:
  /// **'This action is permanent and irreversible. Your profile, services and personal information will be deleted.'**
  String get accountDeleteWarning;

  /// No description provided for @accountDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get accountDeleteConfirm;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get accountDeleted;

  /// No description provided for @blockUser.
  ///
  /// In en, this message translates to:
  /// **'Block this user'**
  String get blockUser;

  /// No description provided for @unblockUser.
  ///
  /// In en, this message translates to:
  /// **'Unblock this user'**
  String get unblockUser;

  /// No description provided for @blockUserConfirm.
  ///
  /// In en, this message translates to:
  /// **'Block this user? You will no longer see their messages and they can no longer contact you.'**
  String get blockUserConfirm;

  /// No description provided for @userBlocked.
  ///
  /// In en, this message translates to:
  /// **'User blocked'**
  String get userBlocked;

  /// No description provided for @userUnblocked.
  ///
  /// In en, this message translates to:
  /// **'User unblocked'**
  String get userUnblocked;

  /// No description provided for @chatBlockedBanner.
  ///
  /// In en, this message translates to:
  /// **'You have blocked this user. Unblock to chat again.'**
  String get chatBlockedBanner;

  /// No description provided for @blockedUsersTitle.
  ///
  /// In en, this message translates to:
  /// **'Blocked accounts'**
  String get blockedUsersTitle;

  /// No description provided for @blockedUsersEmpty.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t blocked anyone.'**
  String get blockedUsersEmpty;

  /// No description provided for @blockedUsersEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'You can block someone from a conversation.'**
  String get blockedUsersEmptyHint;

  /// No description provided for @blockedUserUnknown.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get blockedUserUnknown;

  /// No description provided for @bookingModeText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get bookingModeText;

  /// No description provided for @bookingModeVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get bookingModeVoice;

  /// No description provided for @reviewStarLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} star{count, plural, one{} other{s}}'**
  String reviewStarLabel(int count);

  /// No description provided for @chatReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get chatReply;

  /// No description provided for @chatCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get chatCopy;

  /// No description provided for @chatCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get chatCopied;

  /// No description provided for @chatDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get chatDelete;

  /// No description provided for @chatReportMessage.
  ///
  /// In en, this message translates to:
  /// **'Report this message'**
  String get chatReportMessage;

  /// No description provided for @chatDeletedMessage.
  ///
  /// In en, this message translates to:
  /// **'Message deleted'**
  String get chatDeletedMessage;

  /// No description provided for @chatReplyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to'**
  String get chatReplyingTo;

  /// No description provided for @chatEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get chatEdit;

  /// No description provided for @chatEditing.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get chatEditing;

  /// No description provided for @chatEdited.
  ///
  /// In en, this message translates to:
  /// **'edited'**
  String get chatEdited;

  /// No description provided for @chatDateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get chatDateToday;

  /// No description provided for @chatDateYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get chatDateYesterday;

  /// No description provided for @chatLoadOlder.
  ///
  /// In en, this message translates to:
  /// **'Show older messages'**
  String get chatLoadOlder;

  /// No description provided for @zoneSheetEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit area'**
  String get zoneSheetEditTitle;

  /// No description provided for @zoneSheetAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add an area'**
  String get zoneSheetAddTitle;

  /// No description provided for @zoneCityOrAddress.
  ///
  /// In en, this message translates to:
  /// **'City or address'**
  String get zoneCityOrAddress;

  /// No description provided for @zoneEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get zoneEdit;

  /// No description provided for @serviceFormPhotoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get serviceFormPhotoRemove;

  /// No description provided for @serviceFormPhotoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Photo removed'**
  String get serviceFormPhotoRemoved;

  /// No description provided for @serviceFormPhotoUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get serviceFormPhotoUndo;

  /// Public identity trust state shown to clients.
  ///
  /// In en, this message translates to:
  /// **'Verified profile'**
  String get trustVerifiedLabel;

  /// Public identity trust state shown to clients.
  ///
  /// In en, this message translates to:
  /// **'Verification under way'**
  String get trustPendingLabel;

  /// Public identity trust state shown to clients.
  ///
  /// In en, this message translates to:
  /// **'Identity not verified'**
  String get trustUnverifiedLabel;

  /// No description provided for @identityCaptureRectoTitle.
  ///
  /// In en, this message translates to:
  /// **'Front of the ID'**
  String get identityCaptureRectoTitle;

  /// No description provided for @identityCaptureVersoTitle.
  ///
  /// In en, this message translates to:
  /// **'Back of the ID'**
  String get identityCaptureVersoTitle;

  /// No description provided for @identityCaptureRectoInstruction.
  ///
  /// In en, this message translates to:
  /// **'Place the front of your card inside the frame, flat and readable.'**
  String get identityCaptureRectoInstruction;

  /// No description provided for @identityCaptureVersoInstruction.
  ///
  /// In en, this message translates to:
  /// **'Place the back of your card inside the frame, flat and readable.'**
  String get identityCaptureVersoInstruction;

  /// No description provided for @identityCaptureButton.
  ///
  /// In en, this message translates to:
  /// **'Take the photo'**
  String get identityCaptureButton;

  /// No description provided for @identityCaptureRetake.
  ///
  /// In en, this message translates to:
  /// **'Retake'**
  String get identityCaptureRetake;

  /// No description provided for @identityCaptureUse.
  ///
  /// In en, this message translates to:
  /// **'Use this photo'**
  String get identityCaptureUse;

  /// No description provided for @identityCaptureBlurry.
  ///
  /// In en, this message translates to:
  /// **'Photo too blurry. Steady the device and move closer to the document.'**
  String get identityCaptureBlurry;

  /// No description provided for @identityCaptureNoText.
  ///
  /// In en, this message translates to:
  /// **'No readable text detected. Line up your ID card inside the frame.'**
  String get identityCaptureNoText;

  /// No description provided for @identityCaptureSendAnyway.
  ///
  /// In en, this message translates to:
  /// **'Send anyway, a human will review it'**
  String get identityCaptureSendAnyway;

  /// No description provided for @identityCaptureAutoHint.
  ///
  /// In en, this message translates to:
  /// **'The photo is taken automatically.'**
  String get identityCaptureAutoHint;

  /// No description provided for @identityCaptureSearching.
  ///
  /// In en, this message translates to:
  /// **'Place the card inside the frame.'**
  String get identityCaptureSearching;

  /// No description provided for @identityCaptureFlipCard.
  ///
  /// In en, this message translates to:
  /// **'Turn the card over.'**
  String get identityCaptureFlipCard;

  /// No description provided for @identityCaptureMoving.
  ///
  /// In en, this message translates to:
  /// **'Hold the card still.'**
  String get identityCaptureMoving;

  /// No description provided for @identityCaptureHoldStill.
  ///
  /// In en, this message translates to:
  /// **'Stay still, the photo is coming.'**
  String get identityCaptureHoldStill;

  /// No description provided for @identityCaptureRefused.
  ///
  /// In en, this message translates to:
  /// **'Photo not kept. Frame the card again.'**
  String get identityCaptureRefused;

  /// No description provided for @identityCaptureManualHint.
  ///
  /// In en, this message translates to:
  /// **'You can also take the photo yourself.'**
  String get identityCaptureManualHint;

  /// No description provided for @identityCaptureNoDocument.
  ///
  /// In en, this message translates to:
  /// **'Place your ID card inside the frame.'**
  String get identityCaptureNoDocument;

  /// No description provided for @identityCaptureTooSmall.
  ///
  /// In en, this message translates to:
  /// **'Bring the card closer.'**
  String get identityCaptureTooSmall;

  /// No description provided for @identityCaptureTooClose.
  ///
  /// In en, this message translates to:
  /// **'Move the card back a little.'**
  String get identityCaptureTooClose;

  /// No description provided for @identityStepProgress.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String identityStepProgress(int current, int total);

  /// No description provided for @identityPermissionDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera not allowed'**
  String get identityPermissionDeniedTitle;

  /// No description provided for @identityPermissionDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'Outalma needs the camera to photograph your ID. Allow camera access to continue.'**
  String get identityPermissionDeniedBody;

  /// No description provided for @identityOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get identityOpenSettings;

  /// No description provided for @identityCameraUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera unavailable'**
  String get identityCameraUnavailableTitle;

  /// No description provided for @identityCameraUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'No usable camera on this device. The verification journey runs on a phone.'**
  String get identityCameraUnavailableBody;

  /// No description provided for @identityRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get identityRetry;

  /// No description provided for @identitySelfieTitle.
  ///
  /// In en, this message translates to:
  /// **'Verification selfie'**
  String get identitySelfieTitle;

  /// No description provided for @identityLivenessWaitingFace.
  ///
  /// In en, this message translates to:
  /// **'Place your face inside the frame.'**
  String get identityLivenessWaitingFace;

  /// No description provided for @identityLivenessMultipleFaces.
  ///
  /// In en, this message translates to:
  /// **'Only one face must be visible.'**
  String get identityLivenessMultipleFaces;

  /// No description provided for @identityLivenessTurnHead.
  ///
  /// In en, this message translates to:
  /// **'Slowly turn your head to the side.'**
  String get identityLivenessTurnHead;

  /// No description provided for @identityLivenessReturnToFront.
  ///
  /// In en, this message translates to:
  /// **'Now face the lens again.'**
  String get identityLivenessReturnToFront;

  /// No description provided for @identityLivenessReady.
  ///
  /// In en, this message translates to:
  /// **'Hold still.'**
  String get identityLivenessReady;

  /// No description provided for @identityLivenessExpired.
  ///
  /// In en, this message translates to:
  /// **'The challenge timed out. Let\'s start over.'**
  String get identityLivenessExpired;

  /// No description provided for @identityLivenessRetryDifferent.
  ///
  /// In en, this message translates to:
  /// **'Let\'s retry: slowly turn your head to the side, then face the lens again.'**
  String get identityLivenessRetryDifferent;

  /// No description provided for @identityLivenessFaceGuideLabel.
  ///
  /// In en, this message translates to:
  /// **'Demonstration of the head movement to perform.'**
  String get identityLivenessFaceGuideLabel;

  /// No description provided for @identityLivenessSupportTitle.
  ///
  /// In en, this message translates to:
  /// **'Need a hand?'**
  String get identityLivenessSupportTitle;

  /// No description provided for @identityLivenessSupportBody.
  ///
  /// In en, this message translates to:
  /// **'The challenge did not complete after several tries. Contact support to finish your verification.'**
  String get identityLivenessSupportBody;

  /// No description provided for @identityContactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get identityContactSupport;

  /// No description provided for @identityRecapTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your photos'**
  String get identityRecapTitle;

  /// No description provided for @identityRecapBody.
  ///
  /// In en, this message translates to:
  /// **'These three images will be sent for verification.'**
  String get identityRecapBody;

  /// No description provided for @identityRecapConfirm.
  ///
  /// In en, this message translates to:
  /// **'Send for verification'**
  String get identityRecapConfirm;

  /// No description provided for @identityDepositUploading.
  ///
  /// In en, this message translates to:
  /// **'Sending your photos…'**
  String get identityDepositUploading;

  /// No description provided for @identityDepositSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Finalising…'**
  String get identityDepositSubmitting;

  /// No description provided for @identityDepositSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Photos sent'**
  String get identityDepositSuccessTitle;

  /// No description provided for @identityDepositSuccessBody.
  ///
  /// In en, this message translates to:
  /// **'Your file is being reviewed. You will be notified of the decision.'**
  String get identityDepositSuccessBody;

  /// No description provided for @identityDepositAlreadySubmitted.
  ///
  /// In en, this message translates to:
  /// **'This submission was already recorded.'**
  String get identityDepositAlreadySubmitted;

  /// No description provided for @identityErrorBatchInvalid.
  ///
  /// In en, this message translates to:
  /// **'The upload did not complete. Retake your photos.'**
  String get identityErrorBatchInvalid;

  /// No description provided for @identityErrorObjectsMissing.
  ///
  /// In en, this message translates to:
  /// **'Your photos did not arrive. Retake the capture.'**
  String get identityErrorObjectsMissing;

  /// No description provided for @identityErrorBatchStale.
  ///
  /// In en, this message translates to:
  /// **'Your photos waited too long. Retake the capture.'**
  String get identityErrorBatchStale;

  /// No description provided for @identityErrorAccountMissing.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please sign in again.'**
  String get identityErrorAccountMissing;

  /// No description provided for @identityErrorPendingExists.
  ///
  /// In en, this message translates to:
  /// **'A file is already under review.'**
  String get identityErrorPendingExists;

  /// No description provided for @identityErrorAlreadyVerified.
  ///
  /// In en, this message translates to:
  /// **'Your identity is already verified.'**
  String get identityErrorAlreadyVerified;

  /// No description provided for @identityErrorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many recent submissions. Try again later.'**
  String get identityErrorRateLimited;

  /// No description provided for @identityErrorRateLimitedWithDelay.
  ///
  /// In en, this message translates to:
  /// **'Too many recent submissions. Try again in {duration}.'**
  String identityErrorRateLimitedWithDelay(String duration);

  /// No description provided for @identityErrorStorageDenied.
  ///
  /// In en, this message translates to:
  /// **'The upload was refused. Retake your photos.'**
  String get identityErrorStorageDenied;

  /// No description provided for @identityErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Connection interrupted. You can resume.'**
  String get identityErrorNetwork;

  /// No description provided for @identityErrorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get identityErrorUnknown;

  /// No description provided for @identityDurationHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String identityDurationHours(int hours);

  /// No description provided for @identityDurationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String identityDurationMinutes(int minutes);

  /// No description provided for @identityDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get identityDone;

  /// No description provided for @identityGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity'**
  String get identityGuideTitle;

  /// No description provided for @identityGuideStepRecto.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get identityGuideStepRecto;

  /// No description provided for @identityGuideStepVerso.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get identityGuideStepVerso;

  /// No description provided for @identityGuideStepSelfie.
  ///
  /// In en, this message translates to:
  /// **'Selfie'**
  String get identityGuideStepSelfie;

  /// No description provided for @identityGuideWhy.
  ///
  /// In en, this message translates to:
  /// **'A verified profile earns client trust. The badge shows you are who you say you are.'**
  String get identityGuideWhy;

  /// No description provided for @identityGuideNext.
  ///
  /// In en, this message translates to:
  /// **'A member of our team reviews your file within 48 hours. You can keep offering your services in the meantime.'**
  String get identityGuideNext;

  /// No description provided for @identityGuideHave.
  ///
  /// In en, this message translates to:
  /// **'Have your CEDEAO ID card ready, in a well-lit spot. Allow about two minutes. Your photos are not kept on the phone.'**
  String get identityGuideHave;

  /// No description provided for @identityGuideStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get identityGuideStart;

  /// No description provided for @identityGuideConsentHint.
  ///
  /// In en, this message translates to:
  /// **'Tick the box to continue'**
  String get identityGuideConsentHint;

  /// No description provided for @identityGuideMention1.
  ///
  /// In en, this message translates to:
  /// **'We collect a photo of the front and back of your ID card, and a selfie.'**
  String get identityGuideMention1;

  /// No description provided for @identityGuideMention2.
  ///
  /// In en, this message translates to:
  /// **'They are used only to check that you are the person offering services on Outalma.'**
  String get identityGuideMention2;

  /// No description provided for @identityGuideMention3.
  ///
  /// In en, this message translates to:
  /// **'Only authorised members of the Outalma team can view them. No client and no other provider has access.'**
  String get identityGuideMention3;

  /// No description provided for @identityGuideMention4.
  ///
  /// In en, this message translates to:
  /// **'They are kept until you delete your account.'**
  String get identityGuideMention4;

  /// No description provided for @identityGuideMention5.
  ///
  /// In en, this message translates to:
  /// **'You can delete your account at any time from your settings.'**
  String get identityGuideMention5;

  /// No description provided for @identityGuideMention6.
  ///
  /// In en, this message translates to:
  /// **'We reply within 48 hours. You can keep offering your services in the meantime.'**
  String get identityGuideMention6;

  /// No description provided for @identityConsentCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I have read the above and I agree to send my ID document and my selfie to Outalma for verification.'**
  String get identityConsentCheckbox;

  /// No description provided for @identityConsentTermsLink.
  ///
  /// In en, this message translates to:
  /// **'Read the terms of use'**
  String get identityConsentTermsLink;

  /// No description provided for @identityStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Identity verification'**
  String get identityStatusTitle;

  /// No description provided for @identityStatusNoneBody.
  ///
  /// In en, this message translates to:
  /// **'Get the “Verified profile” badge so clients can trust you before booking.'**
  String get identityStatusNoneBody;

  /// No description provided for @identityStatusStartCta.
  ///
  /// In en, this message translates to:
  /// **'Verify my identity'**
  String get identityStatusStartCta;

  /// No description provided for @identityStatusRestartCta.
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get identityStatusRestartCta;

  /// No description provided for @identityStatusPendingBody.
  ///
  /// In en, this message translates to:
  /// **'Submitted on {date}, reply within 48 hours. You will be notified of the decision.'**
  String identityStatusPendingBody(String date);

  /// No description provided for @identityStatusPendingBodyNoDate.
  ///
  /// In en, this message translates to:
  /// **'Your file is under review, reply within 48 hours. You will be notified of the decision.'**
  String get identityStatusPendingBodyNoDate;

  /// No description provided for @identityStatusVerifiedBody.
  ///
  /// In en, this message translates to:
  /// **'Verified since {date}.'**
  String identityStatusVerifiedBody(String date);

  /// No description provided for @identityStatusVerifiedBodyNoDate.
  ///
  /// In en, this message translates to:
  /// **'Your profile is verified.'**
  String get identityStatusVerifiedBodyNoDate;

  /// No description provided for @identityStatusRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Verification refused'**
  String get identityStatusRejectedTitle;

  /// No description provided for @identityStatusRevokedTitle.
  ///
  /// In en, this message translates to:
  /// **'Verification withdrawn'**
  String get identityStatusRevokedTitle;

  /// No description provided for @identityStatusPriorityNote.
  ///
  /// In en, this message translates to:
  /// **'Your next file will be handled as a priority.'**
  String get identityStatusPriorityNote;

  /// No description provided for @identityStatusNoReason.
  ///
  /// In en, this message translates to:
  /// **'No reason was provided. You can start again.'**
  String get identityStatusNoReason;

  /// No description provided for @identityStatusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'State unavailable'**
  String get identityStatusUnavailable;

  /// No description provided for @identityWebOnlyMobile.
  ///
  /// In en, this message translates to:
  /// **'Identity verification is done from the Outalma mobile app.'**
  String get identityWebOnlyMobile;

  /// No description provided for @identityWebBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get identityWebBack;

  /// No description provided for @identitySupportReference.
  ///
  /// In en, this message translates to:
  /// **'Your reference: {reference}'**
  String identitySupportReference(String reference);

  /// No description provided for @hubIdentityVerifiedSub.
  ///
  /// In en, this message translates to:
  /// **'Your profile is verified'**
  String get hubIdentityVerifiedSub;

  /// No description provided for @hubIdentityPendingSub.
  ///
  /// In en, this message translates to:
  /// **'Reply within 48 hours'**
  String get hubIdentityPendingSub;

  /// No description provided for @hubIdentityVerifyCta.
  ///
  /// In en, this message translates to:
  /// **'Verify my identity'**
  String get hubIdentityVerifyCta;

  /// No description provided for @hubIdentityVerifySub.
  ///
  /// In en, this message translates to:
  /// **'Get the “Verified profile” badge'**
  String get hubIdentityVerifySub;

  /// No description provided for @hubIdentityActionRequiredSub.
  ///
  /// In en, this message translates to:
  /// **'Action required: restart verification'**
  String get hubIdentityActionRequiredSub;

  /// No description provided for @profileIdentitySection.
  ///
  /// In en, this message translates to:
  /// **'Identity verification'**
  String get profileIdentitySection;

  /// No description provided for @calendarFormatMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get calendarFormatMonth;

  /// No description provided for @calendarFormatTwoWeeks.
  ///
  /// In en, this message translates to:
  /// **'2 weeks'**
  String get calendarFormatTwoWeeks;

  /// No description provided for @calendarDayBookings.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 booking} other{{count} bookings}}'**
  String calendarDayBookings(int count);

  /// No description provided for @calendarPreviousPeriod.
  ///
  /// In en, this message translates to:
  /// **'Previous period'**
  String get calendarPreviousPeriod;

  /// No description provided for @calendarNextPeriod.
  ///
  /// In en, this message translates to:
  /// **'Next period'**
  String get calendarNextPeriod;

  /// No description provided for @serviceSeeReviews.
  ///
  /// In en, this message translates to:
  /// **'See reviews'**
  String get serviceSeeReviews;

  /// No description provided for @homeGuestGreeting.
  ///
  /// In en, this message translates to:
  /// **'Find a trusted provider near you'**
  String get homeGuestGreeting;

  /// No description provided for @guestSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get guestSignIn;

  /// No description provided for @authPromptBenefits.
  ///
  /// In en, this message translates to:
  /// **'An account lets you book, exchange messages with your provider and follow your requests.'**
  String get authPromptBenefits;

  /// No description provided for @authPromptKeepBrowsing.
  ///
  /// In en, this message translates to:
  /// **'Keep browsing without an account'**
  String get authPromptKeepBrowsing;

  /// No description provided for @bookingRequiresLogin.
  ///
  /// In en, this message translates to:
  /// **'Create an account to request this service'**
  String get bookingRequiresLogin;

  /// No description provided for @guestLockedSectionLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to open this section'**
  String get guestLockedSectionLogin;

  /// No description provided for @introContinueAsGuest.
  ///
  /// In en, this message translates to:
  /// **'Browse without an account'**
  String get introContinueAsGuest;

  /// No description provided for @introAlreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get introAlreadyHaveAccount;

  /// No description provided for @avatarSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile picture'**
  String get avatarSheetTitle;

  /// No description provided for @avatarPreviewLabel.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get avatarPreviewLabel;

  /// No description provided for @avatarImportPhoto.
  ///
  /// In en, this message translates to:
  /// **'Import a photo'**
  String get avatarImportPhoto;

  /// No description provided for @avatarRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove, back to initials'**
  String get avatarRemove;

  /// No description provided for @avatarSkinToneLabel.
  ///
  /// In en, this message translates to:
  /// **'Skin tone'**
  String get avatarSkinToneLabel;

  /// No description provided for @avatarSectionAnimals.
  ///
  /// In en, this message translates to:
  /// **'Animals'**
  String get avatarSectionAnimals;

  /// No description provided for @avatarErrorSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save your choice. Please try again.'**
  String get avatarErrorSave;

  /// No description provided for @profileChangeAvatarA11y.
  ///
  /// In en, this message translates to:
  /// **'Change profile picture'**
  String get profileChangeAvatarA11y;

  /// No description provided for @avatarItemLabel.
  ///
  /// In en, this message translates to:
  /// **'Avatar {index} of {total}'**
  String avatarItemLabel(int index, int total);

  /// No description provided for @avatarAnimalLabel.
  ///
  /// In en, this message translates to:
  /// **'Animal {index} of {total}'**
  String avatarAnimalLabel(int index, int total);

  /// No description provided for @avatarSkinToneItem.
  ///
  /// In en, this message translates to:
  /// **'Skin tone {index} of {total}'**
  String avatarSkinToneItem(int index, int total);

  /// No description provided for @sheetClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get sheetClose;

  /// No description provided for @countryPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Country code'**
  String get countryPickerTitle;

  /// No description provided for @countryPickerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search a country…'**
  String get countryPickerSearchHint;

  /// No description provided for @phoneFieldHint.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneFieldHint;

  /// No description provided for @phoneFieldTooShort.
  ///
  /// In en, this message translates to:
  /// **'Number too short'**
  String get phoneFieldTooShort;

  /// No description provided for @phoneFieldTooLong.
  ///
  /// In en, this message translates to:
  /// **'Number too long'**
  String get phoneFieldTooLong;

  /// No description provided for @countryNameFR.
  ///
  /// In en, this message translates to:
  /// **'France'**
  String get countryNameFR;

  /// No description provided for @countryNameSN.
  ///
  /// In en, this message translates to:
  /// **'Senegal'**
  String get countryNameSN;

  /// No description provided for @countryNameBE.
  ///
  /// In en, this message translates to:
  /// **'Belgium'**
  String get countryNameBE;

  /// No description provided for @countryNameCH.
  ///
  /// In en, this message translates to:
  /// **'Switzerland'**
  String get countryNameCH;

  /// No description provided for @countryNameLU.
  ///
  /// In en, this message translates to:
  /// **'Luxembourg'**
  String get countryNameLU;

  /// No description provided for @countryNameMA.
  ///
  /// In en, this message translates to:
  /// **'Morocco'**
  String get countryNameMA;

  /// No description provided for @countryNameDZ.
  ///
  /// In en, this message translates to:
  /// **'Algeria'**
  String get countryNameDZ;

  /// No description provided for @countryNameTN.
  ///
  /// In en, this message translates to:
  /// **'Tunisia'**
  String get countryNameTN;

  /// No description provided for @countryNameCI.
  ///
  /// In en, this message translates to:
  /// **'Côte d\'Ivoire'**
  String get countryNameCI;

  /// No description provided for @countryNameML.
  ///
  /// In en, this message translates to:
  /// **'Mali'**
  String get countryNameML;

  /// No description provided for @countryNameGN.
  ///
  /// In en, this message translates to:
  /// **'Guinea'**
  String get countryNameGN;

  /// No description provided for @countryNameBF.
  ///
  /// In en, this message translates to:
  /// **'Burkina Faso'**
  String get countryNameBF;

  /// No description provided for @countryNameNE.
  ///
  /// In en, this message translates to:
  /// **'Niger'**
  String get countryNameNE;

  /// No description provided for @countryNameTG.
  ///
  /// In en, this message translates to:
  /// **'Togo'**
  String get countryNameTG;

  /// No description provided for @countryNameBJ.
  ///
  /// In en, this message translates to:
  /// **'Benin'**
  String get countryNameBJ;

  /// No description provided for @countryNameCM.
  ///
  /// In en, this message translates to:
  /// **'Cameroon'**
  String get countryNameCM;

  /// No description provided for @countryNameGB.
  ///
  /// In en, this message translates to:
  /// **'United Kingdom'**
  String get countryNameGB;

  /// No description provided for @countryNameDE.
  ///
  /// In en, this message translates to:
  /// **'Germany'**
  String get countryNameDE;

  /// No description provided for @countryNameES.
  ///
  /// In en, this message translates to:
  /// **'Spain'**
  String get countryNameES;

  /// No description provided for @countryNameIT.
  ///
  /// In en, this message translates to:
  /// **'Italy'**
  String get countryNameIT;

  /// No description provided for @countryNamePT.
  ///
  /// In en, this message translates to:
  /// **'Portugal'**
  String get countryNamePT;

  /// No description provided for @countryNameUS.
  ///
  /// In en, this message translates to:
  /// **'United States'**
  String get countryNameUS;

  /// No description provided for @countryNameCA.
  ///
  /// In en, this message translates to:
  /// **'Canada'**
  String get countryNameCA;

  /// No description provided for @phoneChangeAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a number'**
  String get phoneChangeAdd;

  /// No description provided for @phoneChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get phoneChangeTitle;

  /// No description provided for @phoneChangeIntro.
  ///
  /// In en, this message translates to:
  /// **'We\'ll text a code to this number to check it\'s yours.'**
  String get phoneChangeIntro;

  /// No description provided for @phoneChangeSaved.
  ///
  /// In en, this message translates to:
  /// **'Number updated'**
  String get phoneChangeSaved;

  /// No description provided for @phoneChangeSame.
  ///
  /// In en, this message translates to:
  /// **'This is already your number.'**
  String get phoneChangeSame;

  /// No description provided for @reauthTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm it\'s you'**
  String get reauthTitle;

  /// No description provided for @reauthPasswordIntro.
  ///
  /// In en, this message translates to:
  /// **'To protect your account, enter your password.'**
  String get reauthPasswordIntro;

  /// No description provided for @reauthCodeIntro.
  ///
  /// In en, this message translates to:
  /// **'To protect your account, enter the code sent to {phone}.'**
  String reauthCodeIntro(String phone);

  /// No description provided for @reauthConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get reauthConfirm;

  /// No description provided for @reauthPasswordWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong password.'**
  String get reauthPasswordWrong;

  /// No description provided for @bookingAddPhoneAction.
  ///
  /// In en, this message translates to:
  /// **'Add my number'**
  String get bookingAddPhoneAction;

  /// No description provided for @reviewAbout.
  ///
  /// In en, this message translates to:
  /// **'Your review of {name}'**
  String reviewAbout(String name);

  /// No description provided for @reviewClosed.
  ///
  /// In en, this message translates to:
  /// **'Reviews close 14 days after the service.'**
  String get reviewClosed;

  /// No description provided for @bookingYourReview.
  ///
  /// In en, this message translates to:
  /// **'Your review'**
  String get bookingYourReview;

  /// No description provided for @bookingRejectTitle.
  ///
  /// In en, this message translates to:
  /// **'Decline the request?'**
  String get bookingRejectTitle;

  /// No description provided for @bookingRejectContent.
  ///
  /// In en, this message translates to:
  /// **'The client will be told and can pick another slot or provider.'**
  String get bookingRejectContent;

  /// No description provided for @bookingRejectReasonHint.
  ///
  /// In en, this message translates to:
  /// **'A word for the client (optional)'**
  String get bookingRejectReasonHint;

  /// No description provided for @bookingAcceptExpired.
  ///
  /// In en, this message translates to:
  /// **'The slot has passed: this request can no longer be accepted.'**
  String get bookingAcceptExpired;

  /// No description provided for @timelineAutoClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed automatically'**
  String get timelineAutoClosed;

  /// No description provided for @timelineExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired without a reply'**
  String get timelineExpired;

  /// No description provided for @statusLineRequested.
  ///
  /// In en, this message translates to:
  /// **'Your request is waiting for the provider\'s answer.'**
  String get statusLineRequested;

  /// No description provided for @statusLineRequestedProvider.
  ///
  /// In en, this message translates to:
  /// **'Answer before the slot, or the request expires.'**
  String get statusLineRequestedProvider;

  /// No description provided for @statusLineRequestedLate.
  ///
  /// In en, this message translates to:
  /// **'The slot passed without an answer: the request will be cancelled.'**
  String get statusLineRequestedLate;

  /// No description provided for @statusLineRequestedProviderLate.
  ///
  /// In en, this message translates to:
  /// **'The slot has passed: you can only decline, the request will expire.'**
  String get statusLineRequestedProviderLate;

  /// No description provided for @statusLineAccepted.
  ///
  /// In en, this message translates to:
  /// **'Booking confirmed. The provider will start on the day.'**
  String get statusLineAccepted;

  /// No description provided for @statusLineAcceptedProvider.
  ///
  /// In en, this message translates to:
  /// **'Booking confirmed. Start the service on the day.'**
  String get statusLineAcceptedProvider;

  /// No description provided for @statusLineInProgress.
  ///
  /// In en, this message translates to:
  /// **'Service under way. Confirm the end once the work is done.'**
  String get statusLineInProgress;

  /// No description provided for @statusLineInProgressProvider.
  ///
  /// In en, this message translates to:
  /// **'Service under way. The client will confirm the end.'**
  String get statusLineInProgressProvider;

  /// No description provided for @statusLineDone.
  ///
  /// In en, this message translates to:
  /// **'Service completed.'**
  String get statusLineDone;

  /// No description provided for @statusLineRejected.
  ///
  /// In en, this message translates to:
  /// **'The provider could not take this request.'**
  String get statusLineRejected;

  /// No description provided for @statusLineCancelled.
  ///
  /// In en, this message translates to:
  /// **'This booking is cancelled.'**
  String get statusLineCancelled;

  /// No description provided for @statusLineRejectedProvider.
  ///
  /// In en, this message translates to:
  /// **'You declined this request.'**
  String get statusLineRejectedProvider;

  /// No description provided for @statusLineCancelledByYou.
  ///
  /// In en, this message translates to:
  /// **'You cancelled this booking.'**
  String get statusLineCancelledByYou;

  /// No description provided for @statusLineCancelledByClient.
  ///
  /// In en, this message translates to:
  /// **'The client cancelled this booking.'**
  String get statusLineCancelledByClient;

  /// No description provided for @statusLineCancelledByProvider.
  ///
  /// In en, this message translates to:
  /// **'The provider cancelled this booking.'**
  String get statusLineCancelledByProvider;

  /// No description provided for @statusLineExpired.
  ///
  /// In en, this message translates to:
  /// **'The slot passed without an answer: the request is cancelled.'**
  String get statusLineExpired;

  /// No description provided for @bookingSectionPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for an answer'**
  String get bookingSectionPending;

  /// No description provided for @bookingSectionConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get bookingSectionConfirmed;

  /// No description provided for @notifPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Get notified?'**
  String get notifPromptTitle;

  /// No description provided for @notifPromptAllow.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications'**
  String get notifPromptAllow;

  /// No description provided for @notifPromptLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get notifPromptLater;

  /// No description provided for @notifPromptClient.
  ///
  /// In en, this message translates to:
  /// **'Get the provider\'s answer as soon as it comes, then your booking\'s messages and reminders.'**
  String get notifPromptClient;

  /// No description provided for @notifPromptProvider.
  ///
  /// In en, this message translates to:
  /// **'Know as soon as a client sends you a request: unanswered before the slot, it expires.'**
  String get notifPromptProvider;

  /// No description provided for @signUpTermsAlreadyAccepted.
  ///
  /// In en, this message translates to:
  /// **'You accepted the terms of use and the privacy policy when you opened the app.'**
  String get signUpTermsAlreadyAccepted;

  /// No description provided for @serviceRemovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Listing removed'**
  String get serviceRemovedTitle;

  /// No description provided for @timelineServiceRemoved.
  ///
  /// In en, this message translates to:
  /// **'Cancelled, listing removed'**
  String get timelineServiceRemoved;

  /// No description provided for @statusLineServiceRemoved.
  ///
  /// In en, this message translates to:
  /// **'The provider removed this listing: the request is cancelled. You can book another provider.'**
  String get statusLineServiceRemoved;

  /// No description provided for @statusLineServiceRemovedProvider.
  ///
  /// In en, this message translates to:
  /// **'You deleted this listing: the request is cancelled and the client has been told.'**
  String get statusLineServiceRemovedProvider;

  /// No description provided for @reportRequiresLogin.
  ///
  /// In en, this message translates to:
  /// **'Create an account to report this listing'**
  String get reportRequiresLogin;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

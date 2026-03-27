import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_kk.dart';
import 'app_localizations_ru.dart';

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
    Locale('kk'),
    Locale('ru'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Family Hub'**
  String get appTitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @na.
  ///
  /// In en, this message translates to:
  /// **'N/A'**
  String get na;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @user.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get user;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @pinLock.
  ///
  /// In en, this message translates to:
  /// **'PIN Lock'**
  String get pinLock;

  /// No description provided for @manageRoles.
  ///
  /// In en, this message translates to:
  /// **'Manage Roles'**
  String get manageRoles;

  /// No description provided for @assignFamilyMemberRoles.
  ///
  /// In en, this message translates to:
  /// **'Assign family member roles'**
  String get assignFamilyMemberRoles;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @selectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Select Language'**
  String get selectLanguage;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @russian.
  ///
  /// In en, this message translates to:
  /// **'Русский'**
  String get russian;

  /// No description provided for @kazakh.
  ///
  /// In en, this message translates to:
  /// **'Қазақша'**
  String get kazakh;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @signInToContinue.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue'**
  String get signInToContinue;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'No account?'**
  String get noAccount;

  /// No description provided for @createOne.
  ///
  /// In en, this message translates to:
  /// **'Create one'**
  String get createOne;

  /// No description provided for @offlineFirst.
  ///
  /// In en, this message translates to:
  /// **'Offline-first. Privacy-by-design.'**
  String get offlineFirst;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Invalid email address.'**
  String get invalidEmail;

  /// No description provided for @accountDisabled.
  ///
  /// In en, this message translates to:
  /// **'Account disabled.'**
  String get accountDisabled;

  /// No description provided for @userNotFound.
  ///
  /// In en, this message translates to:
  /// **'User not found. Please sign up.'**
  String get userNotFound;

  /// No description provided for @wrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password.'**
  String get wrongPassword;

  /// No description provided for @invalidCredential.
  ///
  /// In en, this message translates to:
  /// **'Invalid credentials. Check email and password.'**
  String get invalidCredential;

  /// No description provided for @tooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again later.'**
  String get tooManyRequests;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'No internet or network problem.'**
  String get networkError;

  /// No description provided for @loginError.
  ///
  /// In en, this message translates to:
  /// **'Login error.'**
  String get loginError;

  /// No description provided for @enterEmailAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter email and password.'**
  String get enterEmailAndPassword;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error.'**
  String get unknownError;

  /// No description provided for @enterEmailFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter email first.'**
  String get enterEmailFirst;

  /// No description provided for @resetPasswordSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset email sent to {email}'**
  String resetPasswordSent(String email);

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @signupFailed.
  ///
  /// In en, this message translates to:
  /// **'Signup failed'**
  String get signupFailed;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @plan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get plan;

  /// No description provided for @budget.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budget;

  /// No description provided for @health.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get health;

  /// No description provided for @familyHub.
  ///
  /// In en, this message translates to:
  /// **'Family Hub'**
  String get familyHub;

  /// No description provided for @myKids.
  ///
  /// In en, this message translates to:
  /// **'My Kids'**
  String get myKids;

  /// No description provided for @todayEvents.
  ///
  /// In en, this message translates to:
  /// **'Today Events'**
  String get todayEvents;

  /// No description provided for @ageValue.
  ///
  /// In en, this message translates to:
  /// **'Age: {age}'**
  String ageValue(int age);

  /// No description provided for @genderValue.
  ///
  /// In en, this message translates to:
  /// **'Gender: {gender}'**
  String genderValue(String gender);

  /// No description provided for @medsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} meds'**
  String medsCount(int count);

  /// No description provided for @illnessesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} illnesses'**
  String illnessesCount(int count);

  /// No description provided for @familyDashboard.
  ///
  /// In en, this message translates to:
  /// **'Family Dashboard'**
  String get familyDashboard;

  /// No description provided for @scheduleBudgetHealthMore.
  ///
  /// In en, this message translates to:
  /// **'Schedule, budget, health & more'**
  String get scheduleBudgetHealthMore;

  /// No description provided for @myPlans.
  ///
  /// In en, this message translates to:
  /// **'My Plans'**
  String get myPlans;

  /// No description provided for @familyCalendar.
  ///
  /// In en, this message translates to:
  /// **'Family Calendar'**
  String get familyCalendar;

  /// No description provided for @allFamilyEvents.
  ///
  /// In en, this message translates to:
  /// **'All family events'**
  String get allFamilyEvents;

  /// No description provided for @whatsHappeningToday.
  ///
  /// In en, this message translates to:
  /// **'What\'s happening today'**
  String get whatsHappeningToday;

  /// No description provided for @weeklyRoutine.
  ///
  /// In en, this message translates to:
  /// **'Weekly Routine'**
  String get weeklyRoutine;

  /// No description provided for @schoolSportSleep.
  ///
  /// In en, this message translates to:
  /// **'School, sport, sleep'**
  String get schoolSportSleep;

  /// No description provided for @tasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasks;

  /// No description provided for @familyTodoList.
  ///
  /// In en, this message translates to:
  /// **'Family to-do list'**
  String get familyTodoList;

  /// No description provided for @tripPlanning.
  ///
  /// In en, this message translates to:
  /// **'Trip Planning'**
  String get tripPlanning;

  /// No description provided for @familyTripsVacations.
  ///
  /// In en, this message translates to:
  /// **'Family trips & vacations'**
  String get familyTripsVacations;

  /// No description provided for @shoppingList.
  ///
  /// In en, this message translates to:
  /// **'Shopping List'**
  String get shoppingList;

  /// No description provided for @groceriesAndEssentials.
  ///
  /// In en, this message translates to:
  /// **'Groceries and essentials'**
  String get groceriesAndEssentials;

  /// No description provided for @roleValue.
  ///
  /// In en, this message translates to:
  /// **'Role: {role}'**
  String roleValue(String role);

  /// No description provided for @selectMode.
  ///
  /// In en, this message translates to:
  /// **'Select Mode'**
  String get selectMode;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @pinVerified.
  ///
  /// In en, this message translates to:
  /// **'PIN verified'**
  String get pinVerified;

  /// No description provided for @wrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get wrongPin;

  /// No description provided for @enterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN'**
  String get enterPin;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @medications.
  ///
  /// In en, this message translates to:
  /// **'Medications'**
  String get medications;

  /// No description provided for @illnesses.
  ///
  /// In en, this message translates to:
  /// **'Illnesses'**
  String get illnesses;

  /// No description provided for @nameValue.
  ///
  /// In en, this message translates to:
  /// **'Name: {name}'**
  String nameValue(String name);

  /// No description provided for @noEventsToday.
  ///
  /// In en, this message translates to:
  /// **'No events today'**
  String get noEventsToday;

  /// No description provided for @addTask.
  ///
  /// In en, this message translates to:
  /// **'Add Task'**
  String get addTask;

  /// No description provided for @taskTitle.
  ///
  /// In en, this message translates to:
  /// **'Task title'**
  String get taskTitle;

  /// No description provided for @noTasksYet.
  ///
  /// In en, this message translates to:
  /// **'No tasks yet'**
  String get noTasksYet;

  /// No description provided for @addProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get addProduct;

  /// No description provided for @shoppingListEmpty.
  ///
  /// In en, this message translates to:
  /// **'Shopping list is empty'**
  String get shoppingListEmpty;

  /// No description provided for @addActivityDay.
  ///
  /// In en, this message translates to:
  /// **'Add activity — {day}'**
  String addActivityDay(String day);

  /// No description provided for @activity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activity;

  /// No description provided for @timeOptional.
  ///
  /// In en, this message translates to:
  /// **'Time (optional)'**
  String get timeOptional;

  /// No description provided for @monday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get monday;

  /// No description provided for @tuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get tuesday;

  /// No description provided for @wednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get wednesday;

  /// No description provided for @thursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get thursday;

  /// No description provided for @friday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get friday;

  /// No description provided for @saturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get saturday;

  /// No description provided for @sunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get sunday;

  /// No description provided for @logisticsTasksForTrip.
  ///
  /// In en, this message translates to:
  /// **'Logistics / Tasks for Trip'**
  String get logisticsTasksForTrip;

  /// No description provided for @logisticsTasks.
  ///
  /// In en, this message translates to:
  /// **'Logistics / Tasks'**
  String get logisticsTasks;

  /// No description provided for @bookHotel.
  ///
  /// In en, this message translates to:
  /// **'Book Hotel'**
  String get bookHotel;

  /// No description provided for @buyFlightTickets.
  ///
  /// In en, this message translates to:
  /// **'Buy Flight Tickets'**
  String get buyFlightTickets;

  /// No description provided for @planMeals.
  ///
  /// In en, this message translates to:
  /// **'Plan Meals'**
  String get planMeals;

  /// No description provided for @packLuggage.
  ///
  /// In en, this message translates to:
  /// **'Pack Luggage'**
  String get packLuggage;

  /// No description provided for @chooseYourRole.
  ///
  /// In en, this message translates to:
  /// **'Choose Your Role'**
  String get chooseYourRole;

  /// No description provided for @firstMemberMessage.
  ///
  /// In en, this message translates to:
  /// **'You are the first member — you will be the Family Administrator.'**
  String get firstMemberMessage;

  /// No description provided for @selectYourRole.
  ///
  /// In en, this message translates to:
  /// **'Select your role in the family:'**
  String get selectYourRole;

  /// No description provided for @fullAccessAllFeatures.
  ///
  /// In en, this message translates to:
  /// **'Full access to all features'**
  String get fullAccessAllFeatures;

  /// No description provided for @caregiverDescription.
  ///
  /// In en, this message translates to:
  /// **'View schedules, health & shopping lists; edit schedules & shopping'**
  String get caregiverDescription;

  /// No description provided for @childRoleDescription.
  ///
  /// In en, this message translates to:
  /// **'Read-only access to schedules, health & shopping'**
  String get childRoleDescription;

  /// No description provided for @adminDescription.
  ///
  /// In en, this message translates to:
  /// **'Full access + manage family member roles'**
  String get adminDescription;

  /// No description provided for @noFamilyMembers.
  ///
  /// In en, this message translates to:
  /// **'No family members found.'**
  String get noFamilyMembers;

  /// No description provided for @cannotChangeOwnRole.
  ///
  /// In en, this message translates to:
  /// **'You cannot change your own role.'**
  String get cannotChangeOwnRole;

  /// No description provided for @changeRoleFor.
  ///
  /// In en, this message translates to:
  /// **'Change role for {name}'**
  String changeRoleFor(String name);

  /// No description provided for @changeRole.
  ///
  /// In en, this message translates to:
  /// **'Change role'**
  String get changeRole;

  /// No description provided for @memberRoleChanged.
  ///
  /// In en, this message translates to:
  /// **'{name} is now {role}'**
  String memberRoleChanged(String name, String role);

  /// No description provided for @familyAdministrator.
  ///
  /// In en, this message translates to:
  /// **'Family Administrator'**
  String get familyAdministrator;

  /// No description provided for @parent.
  ///
  /// In en, this message translates to:
  /// **'Parent'**
  String get parent;

  /// No description provided for @caregiver.
  ///
  /// In en, this message translates to:
  /// **'Caregiver'**
  String get caregiver;

  /// No description provided for @child.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get child;

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good Morning!'**
  String get goodMorning;

  /// No description provided for @goodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good Afternoon!'**
  String get goodAfternoon;

  /// No description provided for @goodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good Evening!'**
  String get goodEvening;

  /// No description provided for @quickAccess.
  ///
  /// In en, this message translates to:
  /// **'Quick Access'**
  String get quickAccess;

  /// No description provided for @upcomingEvents.
  ///
  /// In en, this message translates to:
  /// **'Upcoming Events'**
  String get upcomingEvents;

  /// No description provided for @noUpcomingEvents.
  ///
  /// In en, this message translates to:
  /// **'No upcoming events'**
  String get noUpcomingEvents;

  /// No description provided for @monthlyBudget.
  ///
  /// In en, this message translates to:
  /// **'Monthly Budget'**
  String get monthlyBudget;

  /// No description provided for @healthOverview.
  ///
  /// In en, this message translates to:
  /// **'Health Overview'**
  String get healthOverview;

  /// No description provided for @noChildrenRegistered.
  ///
  /// In en, this message translates to:
  /// **'No children registered yet'**
  String get noChildrenRegistered;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @shopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get shopping;

  /// No description provided for @ofBudget.
  ///
  /// In en, this message translates to:
  /// **'of {amount} budget'**
  String ofBudget(String amount);

  /// No description provided for @overByAmount.
  ///
  /// In en, this message translates to:
  /// **'Over by {amount}'**
  String overByAmount(String amount);

  /// No description provided for @amountLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String amountLeft(String amount);

  /// No description provided for @spent.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get spent;

  /// No description provided for @remaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remaining;

  /// No description provided for @usage.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get usage;

  /// No description provided for @medsShort.
  ///
  /// In en, this message translates to:
  /// **'{count} meds'**
  String medsShort(int count);

  /// No description provided for @vaccShort.
  ///
  /// In en, this message translates to:
  /// **'{count} vacc.'**
  String vaccShort(int count);

  /// No description provided for @allergyShort.
  ///
  /// In en, this message translates to:
  /// **'{count} allergy'**
  String allergyShort(int count);

  /// No description provided for @notesShort.
  ///
  /// In en, this message translates to:
  /// **'{count} notes'**
  String notesShort(int count);

  /// No description provided for @ageGender.
  ///
  /// In en, this message translates to:
  /// **'Age {age} · {gender}'**
  String ageGender(int age, String gender);

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get somethingWentWrong;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @mon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get mon;

  /// No description provided for @tue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get tue;

  /// No description provided for @wed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get wed;

  /// No description provided for @thu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get thu;

  /// No description provided for @fri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get fri;

  /// No description provided for @sat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get sat;

  /// No description provided for @sun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sun;

  /// No description provided for @january.
  ///
  /// In en, this message translates to:
  /// **'January'**
  String get january;

  /// No description provided for @february.
  ///
  /// In en, this message translates to:
  /// **'February'**
  String get february;

  /// No description provided for @march.
  ///
  /// In en, this message translates to:
  /// **'March'**
  String get march;

  /// No description provided for @april.
  ///
  /// In en, this message translates to:
  /// **'April'**
  String get april;

  /// No description provided for @may.
  ///
  /// In en, this message translates to:
  /// **'May'**
  String get may;

  /// No description provided for @june.
  ///
  /// In en, this message translates to:
  /// **'June'**
  String get june;

  /// No description provided for @july.
  ///
  /// In en, this message translates to:
  /// **'July'**
  String get july;

  /// No description provided for @august.
  ///
  /// In en, this message translates to:
  /// **'August'**
  String get august;

  /// No description provided for @september.
  ///
  /// In en, this message translates to:
  /// **'September'**
  String get september;

  /// No description provided for @october.
  ///
  /// In en, this message translates to:
  /// **'October'**
  String get october;

  /// No description provided for @november.
  ///
  /// In en, this message translates to:
  /// **'November'**
  String get november;

  /// No description provided for @december.
  ///
  /// In en, this message translates to:
  /// **'December'**
  String get december;

  /// No description provided for @deleteExpense.
  ///
  /// In en, this message translates to:
  /// **'Delete Expense'**
  String get deleteExpense;

  /// No description provided for @deleteExpenseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String deleteExpenseConfirm(String name);

  /// No description provided for @setMonthlyBudgetLimit.
  ///
  /// In en, this message translates to:
  /// **'Set Monthly Budget Limit'**
  String get setMonthlyBudgetLimit;

  /// No description provided for @limitLabel.
  ///
  /// In en, this message translates to:
  /// **'Limit (₸)'**
  String get limitLabel;

  /// No description provided for @searchByTitle.
  ///
  /// In en, this message translates to:
  /// **'Search by title…'**
  String get searchByTitle;

  /// No description provided for @budgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budgetTitle;

  /// No description provided for @searchExpenses.
  ///
  /// In en, this message translates to:
  /// **'Search expenses'**
  String get searchExpenses;

  /// No description provided for @changesPendingSync.
  ///
  /// In en, this message translates to:
  /// **'{count} change(s) pending sync'**
  String changesPendingSync(int count);

  /// No description provided for @monthBudget.
  ///
  /// In en, this message translates to:
  /// **'{month} Budget'**
  String monthBudget(String month);

  /// No description provided for @monthlyLimit.
  ///
  /// In en, this message translates to:
  /// **'Monthly limit'**
  String get monthlyLimit;

  /// No description provided for @spentThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Spent this month'**
  String get spentThisMonth;

  /// No description provided for @overBudgetBy.
  ///
  /// In en, this message translates to:
  /// **'Over budget by'**
  String get overBudgetBy;

  /// No description provided for @percentUsed.
  ///
  /// In en, this message translates to:
  /// **'{percent}% used'**
  String percentUsed(String percent);

  /// No description provided for @exceededBudgetLimit.
  ///
  /// In en, this message translates to:
  /// **'You have exceeded your monthly budget limit!'**
  String get exceededBudgetLimit;

  /// No description provided for @approachingBudgetLimit.
  ///
  /// In en, this message translates to:
  /// **'Approaching your monthly budget limit.'**
  String get approachingBudgetLimit;

  /// No description provided for @tapToChangeLimit.
  ///
  /// In en, this message translates to:
  /// **'Tap to change limit'**
  String get tapToChangeLimit;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAll;

  /// No description provided for @year.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get year;

  /// No description provided for @allYears.
  ///
  /// In en, this message translates to:
  /// **'All years'**
  String get allYears;

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month;

  /// No description provided for @allMonths.
  ///
  /// In en, this message translates to:
  /// **'All months'**
  String get allMonths;

  /// No description provided for @searchLabel.
  ///
  /// In en, this message translates to:
  /// **'Search: \"{query}\"'**
  String searchLabel(String query);

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @expenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get expenses;

  /// No description provided for @noExpensesMatch.
  ///
  /// In en, this message translates to:
  /// **'No expenses match the current filters.'**
  String get noExpensesMatch;

  /// No description provided for @totalItems.
  ///
  /// In en, this message translates to:
  /// **'Total ({count} items)'**
  String totalItems(int count);

  /// No description provided for @budgetPlans.
  ///
  /// In en, this message translates to:
  /// **'Budget Plans'**
  String get budgetPlans;

  /// No description provided for @noBudgetPlansYet.
  ///
  /// In en, this message translates to:
  /// **'No budget plans yet.'**
  String get noBudgetPlansYet;

  /// No description provided for @monthlyTotal.
  ///
  /// In en, this message translates to:
  /// **'Monthly total: {amount}'**
  String monthlyTotal(String amount);

  /// No description provided for @summaryAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Summary & Analytics'**
  String get summaryAnalytics;

  /// No description provided for @totalExpensesAllTime.
  ///
  /// In en, this message translates to:
  /// **'Total expenses (all time)'**
  String get totalExpensesAllTime;

  /// No description provided for @totalAllocatedBudget.
  ///
  /// In en, this message translates to:
  /// **'Total allocated budget'**
  String get totalAllocatedBudget;

  /// No description provided for @monthSpending.
  ///
  /// In en, this message translates to:
  /// **'{month} spending'**
  String monthSpending(String month);

  /// No description provided for @noExpensesThisMonth.
  ///
  /// In en, this message translates to:
  /// **'No expenses this month.'**
  String get noExpensesThisMonth;

  /// No description provided for @monthTotal.
  ///
  /// In en, this message translates to:
  /// **'Month total'**
  String get monthTotal;

  /// No description provided for @allTimeByCategory.
  ///
  /// In en, this message translates to:
  /// **'All-time by category'**
  String get allTimeByCategory;

  /// No description provided for @noExpensesYet.
  ///
  /// In en, this message translates to:
  /// **'No expenses yet.'**
  String get noExpensesYet;

  /// No description provided for @highestCategory.
  ///
  /// In en, this message translates to:
  /// **'Highest: {category} – {amount}'**
  String highestCategory(String category, String amount);

  /// No description provided for @savingsGoals.
  ///
  /// In en, this message translates to:
  /// **'Savings Goals'**
  String get savingsGoals;

  /// No description provided for @noGoalsYet.
  ///
  /// In en, this message translates to:
  /// **'No goals yet.'**
  String get noGoalsYet;

  /// No description provided for @failedToLoadBudget.
  ///
  /// In en, this message translates to:
  /// **'Failed to load budget data'**
  String get failedToLoadBudget;

  /// No description provided for @refreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed: {error}'**
  String refreshFailed(String error);

  /// No description provided for @readOnlyAccess.
  ///
  /// In en, this message translates to:
  /// **'Read-only access'**
  String get readOnlyAccess;

  /// No description provided for @fullAccess.
  ///
  /// In en, this message translates to:
  /// **'Full access'**
  String get fullAccess;

  /// No description provided for @viewAndAddExpenses.
  ///
  /// In en, this message translates to:
  /// **'View & add expenses'**
  String get viewAndAddExpenses;

  /// No description provided for @childHealth.
  ///
  /// In en, this message translates to:
  /// **'Child Health'**
  String get childHealth;

  /// No description provided for @failedToLoadHealth.
  ///
  /// In en, this message translates to:
  /// **'Failed to load health data'**
  String get failedToLoadHealth;

  /// No description provided for @deleteRecord.
  ///
  /// In en, this message translates to:
  /// **'Delete Record'**
  String get deleteRecord;

  /// No description provided for @deleteRecordConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{name}\"?'**
  String deleteRecordConfirm(String name);

  /// No description provided for @allergies.
  ///
  /// In en, this message translates to:
  /// **'Allergies'**
  String get allergies;

  /// No description provided for @vaccinations.
  ///
  /// In en, this message translates to:
  /// **'Vaccinations'**
  String get vaccinations;

  /// No description provided for @doctorNotes.
  ///
  /// In en, this message translates to:
  /// **'Doctor Notes'**
  String get doctorNotes;

  /// No description provided for @addLabel.
  ///
  /// In en, this message translates to:
  /// **'Add {label}'**
  String addLabel(String label);

  /// No description provided for @noRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'No {label} recorded yet.'**
  String noRecordedYet(String label);

  /// No description provided for @noRecordedLower.
  ///
  /// In en, this message translates to:
  /// **'No {label} recorded.'**
  String noRecordedLower(String label);

  /// No description provided for @healthRecordsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} health record(s)'**
  String healthRecordsCount(int count);

  /// No description provided for @healthRecords.
  ///
  /// In en, this message translates to:
  /// **'Health Records'**
  String get healthRecords;

  /// No description provided for @vaccinationCount.
  ///
  /// In en, this message translates to:
  /// **'{count} vaccination(s)'**
  String vaccinationCount(int count);

  /// No description provided for @medicationCount.
  ///
  /// In en, this message translates to:
  /// **'{count} medication(s)'**
  String medicationCount(int count);

  /// No description provided for @doctorNoteCount.
  ///
  /// In en, this message translates to:
  /// **'{count} doctor note(s)'**
  String doctorNoteCount(int count);

  /// No description provided for @familyHealthOverview.
  ///
  /// In en, this message translates to:
  /// **'Family Health Overview'**
  String get familyHealthOverview;

  /// No description provided for @childrenRecordsCount.
  ///
  /// In en, this message translates to:
  /// **'{childCount} child(ren)  |  {recordCount} health record(s)'**
  String childrenRecordsCount(int childCount, int recordCount);

  /// No description provided for @addChildFromHome.
  ///
  /// In en, this message translates to:
  /// **'Add a child from the Home screen to get started.'**
  String get addChildFromHome;

  /// No description provided for @familyCalendarTitle.
  ///
  /// In en, this message translates to:
  /// **'Family Calendar'**
  String get familyCalendarTitle;

  /// No description provided for @switchToWeekly.
  ///
  /// In en, this message translates to:
  /// **'Switch to weekly view'**
  String get switchToWeekly;

  /// No description provided for @switchToDaily.
  ///
  /// In en, this message translates to:
  /// **'Switch to daily view'**
  String get switchToDaily;

  /// No description provided for @unsyncChanges.
  ///
  /// In en, this message translates to:
  /// **'{count} unsynchronised change(s)'**
  String unsyncChanges(int count);

  /// No description provided for @deleteEvent.
  ///
  /// In en, this message translates to:
  /// **'Delete Event'**
  String get deleteEvent;

  /// No description provided for @deleteEventConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{title}\" from the schedule?'**
  String deleteEventConfirm(String title);

  /// No description provided for @couldNotSaveEvent.
  ///
  /// In en, this message translates to:
  /// **'Could not save event locally.'**
  String get couldNotSaveEvent;

  /// No description provided for @couldNotDeleteEvent.
  ///
  /// In en, this message translates to:
  /// **'Could not delete event locally.'**
  String get couldNotDeleteEvent;

  /// No description provided for @event.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get event;

  /// No description provided for @previousWeek.
  ///
  /// In en, this message translates to:
  /// **'Previous week'**
  String get previousWeek;

  /// No description provided for @previousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get previousDay;

  /// No description provided for @nextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get nextWeek;

  /// No description provided for @nextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get nextDay;

  /// No description provided for @todayDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Today — {date}'**
  String todayDateLabel(String date);

  /// No description provided for @noEventsForPeriod.
  ///
  /// In en, this message translates to:
  /// **'No events for {period}'**
  String noEventsForPeriod(String period);

  /// No description provided for @tapAddFamilyEvent.
  ///
  /// In en, this message translates to:
  /// **'Tap the + button to add a family event.'**
  String get tapAddFamilyEvent;

  /// No description provided for @pleaseEnterTitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter a title for this budget entry.'**
  String get pleaseEnterTitle;

  /// No description provided for @titleMin2.
  ///
  /// In en, this message translates to:
  /// **'Title must be at least 2 characters.'**
  String get titleMin2;

  /// No description provided for @titleMaxLength.
  ///
  /// In en, this message translates to:
  /// **'Title cannot exceed {max} characters.'**
  String titleMaxLength(int max);

  /// No description provided for @pleaseEnterAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter an amount.'**
  String get pleaseEnterAmount;

  /// No description provided for @enterValidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number (e.g. 15000).'**
  String get enterValidNumber;

  /// No description provided for @amountGreaterZero.
  ///
  /// In en, this message translates to:
  /// **'Amount must be greater than zero.'**
  String get amountGreaterZero;

  /// No description provided for @amountMaxLimit.
  ///
  /// In en, this message translates to:
  /// **'Amount cannot exceed {max} ₸.'**
  String amountMaxLimit(String max);

  /// No description provided for @pleaseSelectCategory.
  ///
  /// In en, this message translates to:
  /// **'Please select a category.'**
  String get pleaseSelectCategory;

  /// No description provided for @dateNotBefore2020.
  ///
  /// In en, this message translates to:
  /// **'Date cannot be before 2020.'**
  String get dateNotBefore2020;

  /// No description provided for @dateTooFarFuture.
  ///
  /// In en, this message translates to:
  /// **'Date is too far in the future.'**
  String get dateTooFarFuture;

  /// No description provided for @discardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard Changes?'**
  String get discardChanges;

  /// No description provided for @unsavedChangesConfirm.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes. Are you sure you want to go back?'**
  String get unsavedChangesConfirm;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep Editing'**
  String get keepEditing;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @editBudgetEntry.
  ///
  /// In en, this message translates to:
  /// **'Edit Budget Entry'**
  String get editBudgetEntry;

  /// No description provided for @addBudgetEntry.
  ///
  /// In en, this message translates to:
  /// **'Add Budget Entry'**
  String get addBudgetEntry;

  /// No description provided for @titleRequired.
  ///
  /// In en, this message translates to:
  /// **'Title *'**
  String get titleRequired;

  /// No description provided for @titleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Groceries & Dining'**
  String get titleHint;

  /// No description provided for @amountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount (₸) *'**
  String get amountLabel;

  /// No description provided for @amountHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 15000'**
  String get amountHint;

  /// No description provided for @categoryRequired.
  ///
  /// In en, this message translates to:
  /// **'Category *'**
  String get categoryRequired;

  /// No description provided for @dateRequired.
  ///
  /// In en, this message translates to:
  /// **'Date *'**
  String get dateRequired;

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesOptional;

  /// No description provided for @notesHint.
  ///
  /// In en, this message translates to:
  /// **'Any additional details…'**
  String get notesHint;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @addEntry.
  ///
  /// In en, this message translates to:
  /// **'Add Entry'**
  String get addEntry;

  /// No description provided for @noPermission.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to perform this action.'**
  String get noPermission;

  /// No description provided for @noChildSelected.
  ///
  /// In en, this message translates to:
  /// **'No child selected. Please go back and try again.'**
  String get noChildSelected;

  /// No description provided for @pickVaccineDateRequired.
  ///
  /// In en, this message translates to:
  /// **'Please pick the date the vaccine was given.'**
  String get pickVaccineDateRequired;

  /// No description provided for @pickVisitDateRequired.
  ///
  /// In en, this message translates to:
  /// **'Please pick the visit date.'**
  String get pickVisitDateRequired;

  /// No description provided for @editHealthRecord.
  ///
  /// In en, this message translates to:
  /// **'Edit Health Record'**
  String get editHealthRecord;

  /// No description provided for @newHealthRecord.
  ///
  /// In en, this message translates to:
  /// **'New Health Record'**
  String get newHealthRecord;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @allergy.
  ///
  /// In en, this message translates to:
  /// **'Allergy'**
  String get allergy;

  /// No description provided for @medication.
  ///
  /// In en, this message translates to:
  /// **'Medication'**
  String get medication;

  /// No description provided for @illness.
  ///
  /// In en, this message translates to:
  /// **'Illness'**
  String get illness;

  /// No description provided for @vaccination.
  ///
  /// In en, this message translates to:
  /// **'Vaccination'**
  String get vaccination;

  /// No description provided for @doctorNote.
  ///
  /// In en, this message translates to:
  /// **'Doctor Note'**
  String get doctorNote;

  /// No description provided for @allergyHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Peanut allergy'**
  String get allergyHint;

  /// No description provided for @medicationHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Ibuprofen 100 mg'**
  String get medicationHint;

  /// No description provided for @illnessHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Common cold'**
  String get illnessHint;

  /// No description provided for @vaccinationHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. MMR vaccine'**
  String get vaccinationHint;

  /// No description provided for @doctorNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Annual check-up'**
  String get doctorNoteHint;

  /// No description provided for @allergyDetails.
  ///
  /// In en, this message translates to:
  /// **'Symptoms, severity, things to avoid…'**
  String get allergyDetails;

  /// No description provided for @medicationDetails.
  ///
  /// In en, this message translates to:
  /// **'Dosage, frequency, prescriber…'**
  String get medicationDetails;

  /// No description provided for @illnessDetails.
  ///
  /// In en, this message translates to:
  /// **'Symptoms, duration, treatment…'**
  String get illnessDetails;

  /// No description provided for @vaccinationDetails.
  ///
  /// In en, this message translates to:
  /// **'Clinic name, lot number…'**
  String get vaccinationDetails;

  /// No description provided for @doctorNoteDetails.
  ///
  /// In en, this message translates to:
  /// **'Notes, follow-up instructions…'**
  String get doctorNoteDetails;

  /// No description provided for @vaccineName.
  ///
  /// In en, this message translates to:
  /// **'Vaccine Name *'**
  String get vaccineName;

  /// No description provided for @medicationName.
  ///
  /// In en, this message translates to:
  /// **'Medication Name *'**
  String get medicationName;

  /// No description provided for @visitTitle.
  ///
  /// In en, this message translates to:
  /// **'Visit Title *'**
  String get visitTitle;

  /// No description provided for @titleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title *'**
  String get titleLabel;

  /// No description provided for @pleaseEnterVaccineName.
  ///
  /// In en, this message translates to:
  /// **'Please enter the vaccine name'**
  String get pleaseEnterVaccineName;

  /// No description provided for @pleaseEnterMedicationName.
  ///
  /// In en, this message translates to:
  /// **'Please enter the medication name'**
  String get pleaseEnterMedicationName;

  /// No description provided for @pleaseEnterVisitTitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter the visit title'**
  String get pleaseEnterVisitTitle;

  /// No description provided for @pleaseEnterATitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter a title'**
  String get pleaseEnterATitle;

  /// No description provided for @dateRequiredVaccinations.
  ///
  /// In en, this message translates to:
  /// **'Date is required for vaccinations'**
  String get dateRequiredVaccinations;

  /// No description provided for @dateRequiredDoctorNotes.
  ///
  /// In en, this message translates to:
  /// **'Date is required for doctor notes'**
  String get dateRequiredDoctorNotes;

  /// No description provided for @visitNotes.
  ///
  /// In en, this message translates to:
  /// **'Visit Notes *'**
  String get visitNotes;

  /// No description provided for @detailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get detailsLabel;

  /// No description provided for @pleaseAddVisitNotes.
  ///
  /// In en, this message translates to:
  /// **'Please add notes for this doctor visit'**
  String get pleaseAddVisitNotes;

  /// No description provided for @updateRecord.
  ///
  /// In en, this message translates to:
  /// **'Update Record'**
  String get updateRecord;

  /// No description provided for @saveRecord.
  ///
  /// In en, this message translates to:
  /// **'Save Record'**
  String get saveRecord;

  /// No description provided for @tapToPickDate.
  ///
  /// In en, this message translates to:
  /// **'Tap to pick a date'**
  String get tapToPickDate;

  /// No description provided for @dosage.
  ///
  /// In en, this message translates to:
  /// **'Dosage'**
  String get dosage;

  /// No description provided for @dosageHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 400 IU, 5 ml, 100 mg'**
  String get dosageHint;

  /// No description provided for @frequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get frequency;

  /// No description provided for @howOften.
  ///
  /// In en, this message translates to:
  /// **'How often?'**
  String get howOften;

  /// No description provided for @customFrequency.
  ///
  /// In en, this message translates to:
  /// **'Custom Frequency'**
  String get customFrequency;

  /// No description provided for @additionalNotes.
  ///
  /// In en, this message translates to:
  /// **'Additional Notes'**
  String get additionalNotes;

  /// No description provided for @prescriberHint.
  ///
  /// In en, this message translates to:
  /// **'Prescriber, side effects, instructions…'**
  String get prescriberHint;

  /// No description provided for @onceDaily.
  ///
  /// In en, this message translates to:
  /// **'Once daily'**
  String get onceDaily;

  /// No description provided for @twiceDaily.
  ///
  /// In en, this message translates to:
  /// **'Twice daily'**
  String get twiceDaily;

  /// No description provided for @threeTimesDaily.
  ///
  /// In en, this message translates to:
  /// **'Three times daily'**
  String get threeTimesDaily;

  /// No description provided for @everyMorning.
  ///
  /// In en, this message translates to:
  /// **'Every morning'**
  String get everyMorning;

  /// No description provided for @everyEvening.
  ///
  /// In en, this message translates to:
  /// **'Every evening'**
  String get everyEvening;

  /// No description provided for @asNeeded.
  ///
  /// In en, this message translates to:
  /// **'As needed'**
  String get asNeeded;

  /// No description provided for @weekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @pleaseSelectTime.
  ///
  /// In en, this message translates to:
  /// **'Please select a time'**
  String get pleaseSelectTime;

  /// No description provided for @addParticipant.
  ///
  /// In en, this message translates to:
  /// **'Add at least one participant'**
  String get addParticipant;

  /// No description provided for @editEvent.
  ///
  /// In en, this message translates to:
  /// **'Edit Event'**
  String get editEvent;

  /// No description provided for @newEvent.
  ///
  /// In en, this message translates to:
  /// **'New Event'**
  String get newEvent;

  /// No description provided for @pleaseEnterEventTitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter an event title'**
  String get pleaseEnterEventTitle;

  /// No description provided for @titleMin2Event.
  ///
  /// In en, this message translates to:
  /// **'Title must be at least 2 characters'**
  String get titleMin2Event;

  /// No description provided for @titleMax100.
  ///
  /// In en, this message translates to:
  /// **'Title must be 100 characters or fewer'**
  String get titleMax100;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @descriptionMax500.
  ///
  /// In en, this message translates to:
  /// **'Description must be 500 characters or fewer'**
  String get descriptionMax500;

  /// No description provided for @dateTime.
  ///
  /// In en, this message translates to:
  /// **'Date & Time *'**
  String get dateTime;

  /// No description provided for @setTime.
  ///
  /// In en, this message translates to:
  /// **'Set time'**
  String get setTime;

  /// No description provided for @participants.
  ///
  /// In en, this message translates to:
  /// **'Participants *'**
  String get participants;

  /// No description provided for @addAParticipant.
  ///
  /// In en, this message translates to:
  /// **'Add a participant'**
  String get addAParticipant;

  /// No description provided for @updateEvent.
  ///
  /// In en, this message translates to:
  /// **'Update Event'**
  String get updateEvent;

  /// No description provided for @addEvent.
  ///
  /// In en, this message translates to:
  /// **'Add Event'**
  String get addEvent;

  /// No description provided for @participantAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" is already added'**
  String participantAlreadyAdded(String name);

  /// No description provided for @startupFailed.
  ///
  /// In en, this message translates to:
  /// **'Startup failed: {error}'**
  String startupFailed(String error);

  /// No description provided for @userSetupFailed.
  ///
  /// In en, this message translates to:
  /// **'User setup failed: {error}'**
  String userSetupFailed(String error);

  /// No description provided for @detailsOptional.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get detailsOptional;

  /// No description provided for @totalMoney.
  ///
  /// In en, this message translates to:
  /// **'Total Money: {amount} KZT'**
  String totalMoney(String amount);

  /// No description provided for @spentOnCategory.
  ///
  /// In en, this message translates to:
  /// **'Spent on {category}: {amount} KZT'**
  String spentOnCategory(String category, String amount);

  /// No description provided for @remainingAmount.
  ///
  /// In en, this message translates to:
  /// **'Remaining: {amount} KZT'**
  String remainingAmount(String amount);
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
      <String>['en', 'kk', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'kk':
      return AppLocalizationsKk();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

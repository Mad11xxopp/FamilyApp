// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Family Hub';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get add => 'Add';

  @override
  String get retry => 'Retry';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get search => 'Search';

  @override
  String get edit => 'Edit';

  @override
  String get details => 'Details';

  @override
  String get notes => 'Notes';

  @override
  String get date => 'Date';

  @override
  String get title => 'Title';

  @override
  String get loading => 'Loading…';

  @override
  String get na => 'N/A';

  @override
  String get seeAll => 'See all';

  @override
  String get continueButton => 'Continue';

  @override
  String get user => 'User';

  @override
  String get settings => 'Settings';

  @override
  String get profile => 'Profile';

  @override
  String get appearance => 'Appearance';

  @override
  String get language => 'Language';

  @override
  String get pinLock => 'PIN Lock';

  @override
  String get manageRoles => 'Manage Roles';

  @override
  String get assignFamilyMemberRoles => 'Assign family member roles';

  @override
  String get logout => 'Logout';

  @override
  String get selectLanguage => 'Select Language';

  @override
  String get english => 'English';

  @override
  String get russian => 'Русский';

  @override
  String get kazakh => 'Қазақша';

  @override
  String get signIn => 'Sign In';

  @override
  String get signInToContinue => 'Sign in to continue';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get noAccount => 'No account?';

  @override
  String get createOne => 'Create one';

  @override
  String get offlineFirst => 'Offline-first. Privacy-by-design.';

  @override
  String get invalidEmail => 'Invalid email address.';

  @override
  String get accountDisabled => 'Account disabled.';

  @override
  String get userNotFound => 'User not found. Please sign up.';

  @override
  String get wrongPassword => 'Wrong password.';

  @override
  String get invalidCredential =>
      'Invalid credentials. Check email and password.';

  @override
  String get tooManyRequests => 'Too many attempts. Try again later.';

  @override
  String get networkError => 'No internet or network problem.';

  @override
  String get loginError => 'Login error.';

  @override
  String get enterEmailAndPassword => 'Enter email and password.';

  @override
  String get unknownError => 'Unknown error.';

  @override
  String get enterEmailFirst => 'Enter email first.';

  @override
  String resetPasswordSent(String email) {
    return 'Password reset email sent to $email';
  }

  @override
  String get signUp => 'Sign Up';

  @override
  String get signupFailed => 'Signup failed';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get plan => 'Plan';

  @override
  String get budget => 'Budget';

  @override
  String get health => 'Health';

  @override
  String get familyHub => 'Family Hub';

  @override
  String get myKids => 'My Kids';

  @override
  String get todayEvents => 'Today Events';

  @override
  String ageValue(int age) {
    return 'Age: $age';
  }

  @override
  String genderValue(String gender) {
    return 'Gender: $gender';
  }

  @override
  String medsCount(int count) {
    return '$count meds';
  }

  @override
  String illnessesCount(int count) {
    return '$count illnesses';
  }

  @override
  String get familyDashboard => 'Family Dashboard';

  @override
  String get scheduleBudgetHealthMore => 'Schedule, budget, health & more';

  @override
  String get myPlans => 'My Plans';

  @override
  String get familyCalendar => 'Family Calendar';

  @override
  String get allFamilyEvents => 'All family events';

  @override
  String get whatsHappeningToday => 'What\'s happening today';

  @override
  String get weeklyRoutine => 'Weekly Routine';

  @override
  String get schoolSportSleep => 'School, sport, sleep';

  @override
  String get tasks => 'Tasks';

  @override
  String get familyTodoList => 'Family to-do list';

  @override
  String get tripPlanning => 'Trip Planning';

  @override
  String get familyTripsVacations => 'Family trips & vacations';

  @override
  String get shoppingList => 'Shopping List';

  @override
  String get groceriesAndEssentials => 'Groceries and essentials';

  @override
  String roleValue(String role) {
    return 'Role: $role';
  }

  @override
  String get selectMode => 'Select Mode';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get pinVerified => 'PIN verified';

  @override
  String get wrongPin => 'Wrong PIN';

  @override
  String get enterPin => 'Enter PIN';

  @override
  String get verify => 'Verify';

  @override
  String get medications => 'Medications';

  @override
  String get illnesses => 'Illnesses';

  @override
  String nameValue(String name) {
    return 'Name: $name';
  }

  @override
  String get noEventsToday => 'No events today';

  @override
  String get addTask => 'Add Task';

  @override
  String get taskTitle => 'Task title';

  @override
  String get noTasksYet => 'No tasks yet';

  @override
  String get addProduct => 'Add product';

  @override
  String get shoppingListEmpty => 'Shopping list is empty';

  @override
  String addActivityDay(String day) {
    return 'Add activity — $day';
  }

  @override
  String get activity => 'Activity';

  @override
  String get timeOptional => 'Time (optional)';

  @override
  String get monday => 'Monday';

  @override
  String get tuesday => 'Tuesday';

  @override
  String get wednesday => 'Wednesday';

  @override
  String get thursday => 'Thursday';

  @override
  String get friday => 'Friday';

  @override
  String get saturday => 'Saturday';

  @override
  String get sunday => 'Sunday';

  @override
  String get logisticsTasksForTrip => 'Logistics / Tasks for Trip';

  @override
  String get logisticsTasks => 'Logistics / Tasks';

  @override
  String get bookHotel => 'Book Hotel';

  @override
  String get buyFlightTickets => 'Buy Flight Tickets';

  @override
  String get planMeals => 'Plan Meals';

  @override
  String get packLuggage => 'Pack Luggage';

  @override
  String get chooseYourRole => 'Choose Your Role';

  @override
  String get firstMemberMessage =>
      'You are the first member — you will be the Family Administrator.';

  @override
  String get selectYourRole => 'Select your role in the family:';

  @override
  String get fullAccessAllFeatures => 'Full access to all features';

  @override
  String get caregiverDescription =>
      'View schedules, health & shopping lists; edit schedules & shopping';

  @override
  String get childRoleDescription =>
      'Read-only access to schedules, health & shopping';

  @override
  String get adminDescription => 'Full access + manage family member roles';

  @override
  String get noFamilyMembers => 'No family members found.';

  @override
  String get cannotChangeOwnRole => 'You cannot change your own role.';

  @override
  String changeRoleFor(String name) {
    return 'Change role for $name';
  }

  @override
  String get changeRole => 'Change role';

  @override
  String memberRoleChanged(String name, String role) {
    return '$name is now $role';
  }

  @override
  String get familyAdministrator => 'Family Administrator';

  @override
  String get parent => 'Parent';

  @override
  String get caregiver => 'Caregiver';

  @override
  String get child => 'Child';

  @override
  String get goodMorning => 'Good Morning!';

  @override
  String get goodAfternoon => 'Good Afternoon!';

  @override
  String get goodEvening => 'Good Evening!';

  @override
  String get quickAccess => 'Quick Access';

  @override
  String get upcomingEvents => 'Upcoming Events';

  @override
  String get noUpcomingEvents => 'No upcoming events';

  @override
  String get monthlyBudget => 'Monthly Budget';

  @override
  String get healthOverview => 'Health Overview';

  @override
  String get noChildrenRegistered => 'No children registered yet';

  @override
  String get calendar => 'Calendar';

  @override
  String get shopping => 'Shopping';

  @override
  String ofBudget(String amount) {
    return 'of $amount budget';
  }

  @override
  String overByAmount(String amount) {
    return 'Over by $amount';
  }

  @override
  String amountLeft(String amount) {
    return '$amount left';
  }

  @override
  String get spent => 'Spent';

  @override
  String get remaining => 'Remaining';

  @override
  String get usage => 'Usage';

  @override
  String medsShort(int count) {
    return '$count meds';
  }

  @override
  String vaccShort(int count) {
    return '$count vacc.';
  }

  @override
  String allergyShort(int count) {
    return '$count allergy';
  }

  @override
  String notesShort(int count) {
    return '$count notes';
  }

  @override
  String ageGender(int age, String gender) {
    return 'Age $age · $gender';
  }

  @override
  String get somethingWentWrong => 'Something went wrong';

  @override
  String get today => 'Today';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get mon => 'Mon';

  @override
  String get tue => 'Tue';

  @override
  String get wed => 'Wed';

  @override
  String get thu => 'Thu';

  @override
  String get fri => 'Fri';

  @override
  String get sat => 'Sat';

  @override
  String get sun => 'Sun';

  @override
  String get january => 'January';

  @override
  String get february => 'February';

  @override
  String get march => 'March';

  @override
  String get april => 'April';

  @override
  String get may => 'May';

  @override
  String get june => 'June';

  @override
  String get july => 'July';

  @override
  String get august => 'August';

  @override
  String get september => 'September';

  @override
  String get october => 'October';

  @override
  String get november => 'November';

  @override
  String get december => 'December';

  @override
  String get deleteExpense => 'Delete Expense';

  @override
  String deleteExpenseConfirm(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get setMonthlyBudgetLimit => 'Set Monthly Budget Limit';

  @override
  String get limitLabel => 'Limit (₸)';

  @override
  String get searchByTitle => 'Search by title…';

  @override
  String get budgetTitle => 'Budget';

  @override
  String get searchExpenses => 'Search expenses';

  @override
  String changesPendingSync(int count) {
    return '$count change(s) pending sync';
  }

  @override
  String monthBudget(String month) {
    return '$month Budget';
  }

  @override
  String get monthlyLimit => 'Monthly limit';

  @override
  String get spentThisMonth => 'Spent this month';

  @override
  String get overBudgetBy => 'Over budget by';

  @override
  String percentUsed(String percent) {
    return '$percent% used';
  }

  @override
  String get exceededBudgetLimit =>
      'You have exceeded your monthly budget limit!';

  @override
  String get approachingBudgetLimit => 'Approaching your monthly budget limit.';

  @override
  String get tapToChangeLimit => 'Tap to change limit';

  @override
  String get filter => 'Filter';

  @override
  String get clearAll => 'Clear all';

  @override
  String get year => 'Year';

  @override
  String get allYears => 'All years';

  @override
  String get month => 'Month';

  @override
  String get allMonths => 'All months';

  @override
  String searchLabel(String query) {
    return 'Search: \"$query\"';
  }

  @override
  String get categories => 'Categories';

  @override
  String get all => 'All';

  @override
  String get expenses => 'Expenses';

  @override
  String get noExpensesMatch => 'No expenses match the current filters.';

  @override
  String totalItems(int count) {
    return 'Total ($count items)';
  }

  @override
  String get budgetPlans => 'Budget Plans';

  @override
  String get noBudgetPlansYet => 'No budget plans yet.';

  @override
  String monthlyTotal(String amount) {
    return 'Monthly total: $amount';
  }

  @override
  String get summaryAnalytics => 'Summary & Analytics';

  @override
  String get totalExpensesAllTime => 'Total expenses (all time)';

  @override
  String get totalAllocatedBudget => 'Total allocated budget';

  @override
  String monthSpending(String month) {
    return '$month spending';
  }

  @override
  String get noExpensesThisMonth => 'No expenses this month.';

  @override
  String get monthTotal => 'Month total';

  @override
  String get allTimeByCategory => 'All-time by category';

  @override
  String get noExpensesYet => 'No expenses yet.';

  @override
  String highestCategory(String category, String amount) {
    return 'Highest: $category – $amount';
  }

  @override
  String get savingsGoals => 'Savings Goals';

  @override
  String get noGoalsYet => 'No goals yet.';

  @override
  String get failedToLoadBudget => 'Failed to load budget data';

  @override
  String refreshFailed(String error) {
    return 'Refresh failed: $error';
  }

  @override
  String get readOnlyAccess => 'Read-only access';

  @override
  String get fullAccess => 'Full access';

  @override
  String get viewAndAddExpenses => 'View & add expenses';

  @override
  String get childHealth => 'Child Health';

  @override
  String get failedToLoadHealth => 'Failed to load health data';

  @override
  String get deleteRecord => 'Delete Record';

  @override
  String deleteRecordConfirm(String name) {
    return 'Remove \"$name\"?';
  }

  @override
  String get allergies => 'Allergies';

  @override
  String get vaccinations => 'Vaccinations';

  @override
  String get doctorNotes => 'Doctor Notes';

  @override
  String addLabel(String label) {
    return 'Add $label';
  }

  @override
  String noRecordedYet(String label) {
    return 'No $label recorded yet.';
  }

  @override
  String noRecordedLower(String label) {
    return 'No $label recorded.';
  }

  @override
  String healthRecordsCount(int count) {
    return '$count health record(s)';
  }

  @override
  String get healthRecords => 'Health Records';

  @override
  String vaccinationCount(int count) {
    return '$count vaccination(s)';
  }

  @override
  String medicationCount(int count) {
    return '$count medication(s)';
  }

  @override
  String doctorNoteCount(int count) {
    return '$count doctor note(s)';
  }

  @override
  String get familyHealthOverview => 'Family Health Overview';

  @override
  String childrenRecordsCount(int childCount, int recordCount) {
    return '$childCount child(ren)  |  $recordCount health record(s)';
  }

  @override
  String get addChildFromHome =>
      'Add a child from the Home screen to get started.';

  @override
  String get familyCalendarTitle => 'Family Calendar';

  @override
  String get switchToWeekly => 'Switch to weekly view';

  @override
  String get switchToDaily => 'Switch to daily view';

  @override
  String unsyncChanges(int count) {
    return '$count unsynchronised change(s)';
  }

  @override
  String get deleteEvent => 'Delete Event';

  @override
  String deleteEventConfirm(String title) {
    return 'Remove \"$title\" from the schedule?';
  }

  @override
  String get couldNotSaveEvent => 'Could not save event locally.';

  @override
  String get couldNotDeleteEvent => 'Could not delete event locally.';

  @override
  String get event => 'Event';

  @override
  String get previousWeek => 'Previous week';

  @override
  String get previousDay => 'Previous day';

  @override
  String get nextWeek => 'Next week';

  @override
  String get nextDay => 'Next day';

  @override
  String todayDateLabel(String date) {
    return 'Today — $date';
  }

  @override
  String noEventsForPeriod(String period) {
    return 'No events for $period';
  }

  @override
  String get tapAddFamilyEvent => 'Tap the + button to add a family event.';

  @override
  String get pleaseEnterTitle => 'Please enter a title for this budget entry.';

  @override
  String get titleMin2 => 'Title must be at least 2 characters.';

  @override
  String titleMaxLength(int max) {
    return 'Title cannot exceed $max characters.';
  }

  @override
  String get pleaseEnterAmount => 'Please enter an amount.';

  @override
  String get enterValidNumber => 'Enter a valid number (e.g. 15000).';

  @override
  String get amountGreaterZero => 'Amount must be greater than zero.';

  @override
  String amountMaxLimit(String max) {
    return 'Amount cannot exceed $max ₸.';
  }

  @override
  String get pleaseSelectCategory => 'Please select a category.';

  @override
  String get dateNotBefore2020 => 'Date cannot be before 2020.';

  @override
  String get dateTooFarFuture => 'Date is too far in the future.';

  @override
  String get discardChanges => 'Discard Changes?';

  @override
  String get unsavedChangesConfirm =>
      'You have unsaved changes. Are you sure you want to go back?';

  @override
  String get keepEditing => 'Keep Editing';

  @override
  String get discard => 'Discard';

  @override
  String get editBudgetEntry => 'Edit Budget Entry';

  @override
  String get addBudgetEntry => 'Add Budget Entry';

  @override
  String get titleRequired => 'Title *';

  @override
  String get titleHint => 'e.g. Groceries & Dining';

  @override
  String get amountLabel => 'Amount (₸) *';

  @override
  String get amountHint => 'e.g. 15000';

  @override
  String get categoryRequired => 'Category *';

  @override
  String get dateRequired => 'Date *';

  @override
  String get notesOptional => 'Notes (optional)';

  @override
  String get notesHint => 'Any additional details…';

  @override
  String get saveChanges => 'Save Changes';

  @override
  String get addEntry => 'Add Entry';

  @override
  String get noPermission =>
      'You do not have permission to perform this action.';

  @override
  String get noChildSelected =>
      'No child selected. Please go back and try again.';

  @override
  String get pickVaccineDateRequired =>
      'Please pick the date the vaccine was given.';

  @override
  String get pickVisitDateRequired => 'Please pick the visit date.';

  @override
  String get editHealthRecord => 'Edit Health Record';

  @override
  String get newHealthRecord => 'New Health Record';

  @override
  String get category => 'Category';

  @override
  String get allergy => 'Allergy';

  @override
  String get medication => 'Medication';

  @override
  String get illness => 'Illness';

  @override
  String get vaccination => 'Vaccination';

  @override
  String get doctorNote => 'Doctor Note';

  @override
  String get allergyHint => 'e.g. Peanut allergy';

  @override
  String get medicationHint => 'e.g. Ibuprofen 100 mg';

  @override
  String get illnessHint => 'e.g. Common cold';

  @override
  String get vaccinationHint => 'e.g. MMR vaccine';

  @override
  String get doctorNoteHint => 'e.g. Annual check-up';

  @override
  String get allergyDetails => 'Symptoms, severity, things to avoid…';

  @override
  String get medicationDetails => 'Dosage, frequency, prescriber…';

  @override
  String get illnessDetails => 'Symptoms, duration, treatment…';

  @override
  String get vaccinationDetails => 'Clinic name, lot number…';

  @override
  String get doctorNoteDetails => 'Notes, follow-up instructions…';

  @override
  String get vaccineName => 'Vaccine Name *';

  @override
  String get medicationName => 'Medication Name *';

  @override
  String get visitTitle => 'Visit Title *';

  @override
  String get titleLabel => 'Title *';

  @override
  String get pleaseEnterVaccineName => 'Please enter the vaccine name';

  @override
  String get pleaseEnterMedicationName => 'Please enter the medication name';

  @override
  String get pleaseEnterVisitTitle => 'Please enter the visit title';

  @override
  String get pleaseEnterATitle => 'Please enter a title';

  @override
  String get dateRequiredVaccinations => 'Date is required for vaccinations';

  @override
  String get dateRequiredDoctorNotes => 'Date is required for doctor notes';

  @override
  String get visitNotes => 'Visit Notes *';

  @override
  String get detailsLabel => 'Details';

  @override
  String get pleaseAddVisitNotes => 'Please add notes for this doctor visit';

  @override
  String get updateRecord => 'Update Record';

  @override
  String get saveRecord => 'Save Record';

  @override
  String get tapToPickDate => 'Tap to pick a date';

  @override
  String get dosage => 'Dosage';

  @override
  String get dosageHint => 'e.g. 400 IU, 5 ml, 100 mg';

  @override
  String get frequency => 'Frequency';

  @override
  String get howOften => 'How often?';

  @override
  String get customFrequency => 'Custom Frequency';

  @override
  String get additionalNotes => 'Additional Notes';

  @override
  String get prescriberHint => 'Prescriber, side effects, instructions…';

  @override
  String get onceDaily => 'Once daily';

  @override
  String get twiceDaily => 'Twice daily';

  @override
  String get threeTimesDaily => 'Three times daily';

  @override
  String get everyMorning => 'Every morning';

  @override
  String get everyEvening => 'Every evening';

  @override
  String get asNeeded => 'As needed';

  @override
  String get weekly => 'Weekly';

  @override
  String get other => 'Other';

  @override
  String get pleaseSelectTime => 'Please select a time';

  @override
  String get addParticipant => 'Add at least one participant';

  @override
  String get editEvent => 'Edit Event';

  @override
  String get newEvent => 'New Event';

  @override
  String get pleaseEnterEventTitle => 'Please enter an event title';

  @override
  String get titleMin2Event => 'Title must be at least 2 characters';

  @override
  String get titleMax100 => 'Title must be 100 characters or fewer';

  @override
  String get description => 'Description';

  @override
  String get descriptionMax500 => 'Description must be 500 characters or fewer';

  @override
  String get dateTime => 'Date & Time *';

  @override
  String get setTime => 'Set time';

  @override
  String get participants => 'Participants *';

  @override
  String get addAParticipant => 'Add a participant';

  @override
  String get updateEvent => 'Update Event';

  @override
  String get addEvent => 'Add Event';

  @override
  String participantAlreadyAdded(String name) {
    return '\"$name\" is already added';
  }

  @override
  String startupFailed(String error) {
    return 'Startup failed: $error';
  }

  @override
  String userSetupFailed(String error) {
    return 'User setup failed: $error';
  }

  @override
  String get detailsOptional => 'Details (optional)';

  @override
  String totalMoney(String amount) {
    return 'Total Money: $amount KZT';
  }

  @override
  String spentOnCategory(String category, String amount) {
    return 'Spent on $category: $amount KZT';
  }

  @override
  String remainingAmount(String amount) {
    return 'Remaining: $amount KZT';
  }
}

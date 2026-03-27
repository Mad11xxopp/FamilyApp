// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Семейный центр';

  @override
  String get cancel => 'Отмена';

  @override
  String get delete => 'Удалить';

  @override
  String get save => 'Сохранить';

  @override
  String get add => 'Добавить';

  @override
  String get retry => 'Повторить';

  @override
  String get email => 'Эл. почта';

  @override
  String get password => 'Пароль';

  @override
  String get search => 'Поиск';

  @override
  String get edit => 'Изменить';

  @override
  String get details => 'Детали';

  @override
  String get notes => 'Заметки';

  @override
  String get date => 'Дата';

  @override
  String get title => 'Название';

  @override
  String get loading => 'Загрузка…';

  @override
  String get na => 'Н/Д';

  @override
  String get seeAll => 'Смотреть все';

  @override
  String get continueButton => 'Продолжить';

  @override
  String get user => 'Пользователь';

  @override
  String get settings => 'Настройки';

  @override
  String get profile => 'Профиль';

  @override
  String get appearance => 'Оформление';

  @override
  String get language => 'Язык';

  @override
  String get pinLock => 'PIN-код';

  @override
  String get manageRoles => 'Управление ролями';

  @override
  String get assignFamilyMemberRoles => 'Назначить роли членам семьи';

  @override
  String get logout => 'Выйти';

  @override
  String get selectLanguage => 'Выбрать язык';

  @override
  String get english => 'English';

  @override
  String get russian => 'Русский';

  @override
  String get kazakh => 'Қазақша';

  @override
  String get signIn => 'Войти';

  @override
  String get signInToContinue => 'Войдите, чтобы продолжить';

  @override
  String get showPassword => 'Показать пароль';

  @override
  String get hidePassword => 'Скрыть пароль';

  @override
  String get forgotPassword => 'Забыли пароль?';

  @override
  String get noAccount => 'Нет аккаунта?';

  @override
  String get createOne => 'Создать';

  @override
  String get offlineFirst => 'Офлайн. Конфиденциальность.';

  @override
  String get invalidEmail => 'Email введён неправильно.';

  @override
  String get accountDisabled => 'Аккаунт отключён.';

  @override
  String get userNotFound => 'Пользователь не найден. Зарегистрируйтесь.';

  @override
  String get wrongPassword => 'Неверный пароль.';

  @override
  String get invalidCredential => 'Неверные данные. Проверьте email и пароль.';

  @override
  String get tooManyRequests => 'Слишком много попыток. Попробуйте позже.';

  @override
  String get networkError => 'Нет интернета или проблема сети.';

  @override
  String get loginError => 'Ошибка входа.';

  @override
  String get enterEmailAndPassword => 'Введите email и пароль.';

  @override
  String get unknownError => 'Неизвестная ошибка.';

  @override
  String get enterEmailFirst => 'Сначала введите email.';

  @override
  String resetPasswordSent(String email) {
    return 'Письмо для сброса отправлено на $email';
  }

  @override
  String get signUp => 'Регистрация';

  @override
  String get signupFailed => 'Ошибка регистрации';

  @override
  String get dashboard => 'Главная';

  @override
  String get plan => 'Планы';

  @override
  String get budget => 'Бюджет';

  @override
  String get health => 'Здоровье';

  @override
  String get familyHub => 'Семейный центр';

  @override
  String get myKids => 'Мои дети';

  @override
  String get todayEvents => 'События сегодня';

  @override
  String ageValue(int age) {
    return 'Возраст: $age';
  }

  @override
  String genderValue(String gender) {
    return 'Пол: $gender';
  }

  @override
  String medsCount(int count) {
    return '$count лек.';
  }

  @override
  String illnessesCount(int count) {
    return '$count болезн.';
  }

  @override
  String get familyDashboard => 'Семейная панель';

  @override
  String get scheduleBudgetHealthMore => 'Расписание, бюджет, здоровье и др.';

  @override
  String get myPlans => 'Мои планы';

  @override
  String get familyCalendar => 'Семейный календарь';

  @override
  String get allFamilyEvents => 'Все семейные события';

  @override
  String get whatsHappeningToday => 'Что происходит сегодня';

  @override
  String get weeklyRoutine => 'Недельный распорядок';

  @override
  String get schoolSportSleep => 'Школа, спорт, сон';

  @override
  String get tasks => 'Задачи';

  @override
  String get familyTodoList => 'Семейный список дел';

  @override
  String get tripPlanning => 'Планирование поездок';

  @override
  String get familyTripsVacations => 'Семейные поездки и отпуск';

  @override
  String get shoppingList => 'Список покупок';

  @override
  String get groceriesAndEssentials => 'Продукты и необходимое';

  @override
  String roleValue(String role) {
    return 'Роль: $role';
  }

  @override
  String get selectMode => 'Выбрать тему';

  @override
  String get darkMode => 'Тёмная тема';

  @override
  String get pinVerified => 'PIN подтверждён';

  @override
  String get wrongPin => 'Неверный PIN';

  @override
  String get enterPin => 'Введите PIN';

  @override
  String get verify => 'Проверить';

  @override
  String get medications => 'Лекарства';

  @override
  String get illnesses => 'Болезни';

  @override
  String nameValue(String name) {
    return 'Имя: $name';
  }

  @override
  String get noEventsToday => 'Нет событий сегодня';

  @override
  String get addTask => 'Добавить задачу';

  @override
  String get taskTitle => 'Название задачи';

  @override
  String get noTasksYet => 'Задач пока нет';

  @override
  String get addProduct => 'Добавить продукт';

  @override
  String get shoppingListEmpty => 'Список покупок пуст';

  @override
  String addActivityDay(String day) {
    return 'Добавить занятие — $day';
  }

  @override
  String get activity => 'Занятие';

  @override
  String get timeOptional => 'Время (необязательно)';

  @override
  String get monday => 'Понедельник';

  @override
  String get tuesday => 'Вторник';

  @override
  String get wednesday => 'Среда';

  @override
  String get thursday => 'Четверг';

  @override
  String get friday => 'Пятница';

  @override
  String get saturday => 'Суббота';

  @override
  String get sunday => 'Воскресенье';

  @override
  String get logisticsTasksForTrip => 'Задачи для поездки';

  @override
  String get logisticsTasks => 'Задачи';

  @override
  String get bookHotel => 'Забронировать отель';

  @override
  String get buyFlightTickets => 'Купить авиабилеты';

  @override
  String get planMeals => 'Спланировать питание';

  @override
  String get packLuggage => 'Собрать чемодан';

  @override
  String get chooseYourRole => 'Выберите вашу роль';

  @override
  String get firstMemberMessage =>
      'Вы первый участник — станете Администратором семьи.';

  @override
  String get selectYourRole => 'Выберите вашу роль в семье:';

  @override
  String get fullAccessAllFeatures => 'Полный доступ ко всем функциям';

  @override
  String get caregiverDescription =>
      'Просмотр расписания, здоровья и списков; редактирование расписания и покупок';

  @override
  String get childRoleDescription =>
      'Только чтение расписания, здоровья и покупок';

  @override
  String get adminDescription => 'Полный доступ + управление ролями';

  @override
  String get noFamilyMembers => 'Члены семьи не найдены.';

  @override
  String get cannotChangeOwnRole => 'Вы не можете изменить свою роль.';

  @override
  String changeRoleFor(String name) {
    return 'Изменить роль для $name';
  }

  @override
  String get changeRole => 'Изменить роль';

  @override
  String memberRoleChanged(String name, String role) {
    return '$name теперь $role';
  }

  @override
  String get familyAdministrator => 'Администратор семьи';

  @override
  String get parent => 'Родитель';

  @override
  String get caregiver => 'Опекун';

  @override
  String get child => 'Ребёнок';

  @override
  String get goodMorning => 'Доброе утро!';

  @override
  String get goodAfternoon => 'Добрый день!';

  @override
  String get goodEvening => 'Добрый вечер!';

  @override
  String get quickAccess => 'Быстрый доступ';

  @override
  String get upcomingEvents => 'Ближайшие события';

  @override
  String get noUpcomingEvents => 'Нет предстоящих событий';

  @override
  String get monthlyBudget => 'Месячный бюджет';

  @override
  String get healthOverview => 'Обзор здоровья';

  @override
  String get noChildrenRegistered => 'Дети ещё не добавлены';

  @override
  String get calendar => 'Календарь';

  @override
  String get shopping => 'Покупки';

  @override
  String ofBudget(String amount) {
    return 'из $amount бюджета';
  }

  @override
  String overByAmount(String amount) {
    return 'Превышение на $amount';
  }

  @override
  String amountLeft(String amount) {
    return 'Остаток $amount';
  }

  @override
  String get spent => 'Потрачено';

  @override
  String get remaining => 'Остаток';

  @override
  String get usage => 'Использовано';

  @override
  String medsShort(int count) {
    return '$count лек.';
  }

  @override
  String vaccShort(int count) {
    return '$count вакц.';
  }

  @override
  String allergyShort(int count) {
    return '$count аллерг.';
  }

  @override
  String notesShort(int count) {
    return '$count зам.';
  }

  @override
  String ageGender(int age, String gender) {
    return 'Возраст $age · $gender';
  }

  @override
  String get somethingWentWrong => 'Что-то пошло не так';

  @override
  String get today => 'Сегодня';

  @override
  String get tomorrow => 'Завтра';

  @override
  String get mon => 'Пн';

  @override
  String get tue => 'Вт';

  @override
  String get wed => 'Ср';

  @override
  String get thu => 'Чт';

  @override
  String get fri => 'Пт';

  @override
  String get sat => 'Сб';

  @override
  String get sun => 'Вс';

  @override
  String get january => 'Январь';

  @override
  String get february => 'Февраль';

  @override
  String get march => 'Март';

  @override
  String get april => 'Апрель';

  @override
  String get may => 'Май';

  @override
  String get june => 'Июнь';

  @override
  String get july => 'Июль';

  @override
  String get august => 'Август';

  @override
  String get september => 'Сентябрь';

  @override
  String get october => 'Октябрь';

  @override
  String get november => 'Ноябрь';

  @override
  String get december => 'Декабрь';

  @override
  String get deleteExpense => 'Удалить расход';

  @override
  String deleteExpenseConfirm(String name) {
    return 'Удалить \"$name\"?';
  }

  @override
  String get setMonthlyBudgetLimit => 'Установить месячный лимит';

  @override
  String get limitLabel => 'Лимит (₸)';

  @override
  String get searchByTitle => 'Поиск по названию…';

  @override
  String get budgetTitle => 'Бюджет';

  @override
  String get searchExpenses => 'Поиск расходов';

  @override
  String changesPendingSync(int count) {
    return '$count изменение(я) ожидает(ют) синхронизации';
  }

  @override
  String monthBudget(String month) {
    return 'Бюджет за $month';
  }

  @override
  String get monthlyLimit => 'Месячный лимит';

  @override
  String get spentThisMonth => 'Потрачено за месяц';

  @override
  String get overBudgetBy => 'Превышение на';

  @override
  String percentUsed(String percent) {
    return '$percent% использовано';
  }

  @override
  String get exceededBudgetLimit => 'Вы превысили месячный лимит бюджета!';

  @override
  String get approachingBudgetLimit => 'Приближаетесь к месячному лимиту.';

  @override
  String get tapToChangeLimit => 'Нажмите для изменения лимита';

  @override
  String get filter => 'Фильтр';

  @override
  String get clearAll => 'Очистить все';

  @override
  String get year => 'Год';

  @override
  String get allYears => 'Все годы';

  @override
  String get month => 'Месяц';

  @override
  String get allMonths => 'Все месяцы';

  @override
  String searchLabel(String query) {
    return 'Поиск: \"$query\"';
  }

  @override
  String get categories => 'Категории';

  @override
  String get all => 'Все';

  @override
  String get expenses => 'Расходы';

  @override
  String get noExpensesMatch => 'Нет расходов по текущим фильтрам.';

  @override
  String totalItems(int count) {
    return 'Итого ($count позиций)';
  }

  @override
  String get budgetPlans => 'Бюджетные планы';

  @override
  String get noBudgetPlansYet => 'Планов пока нет.';

  @override
  String monthlyTotal(String amount) {
    return 'Месячный итог: $amount';
  }

  @override
  String get summaryAnalytics => 'Аналитика';

  @override
  String get totalExpensesAllTime => 'Всего расходов (за всё время)';

  @override
  String get totalAllocatedBudget => 'Общий выделенный бюджет';

  @override
  String monthSpending(String month) {
    return 'Расходы за $month';
  }

  @override
  String get noExpensesThisMonth => 'Нет расходов за этот месяц.';

  @override
  String get monthTotal => 'Итого за месяц';

  @override
  String get allTimeByCategory => 'Все время по категориям';

  @override
  String get noExpensesYet => 'Расходов пока нет.';

  @override
  String highestCategory(String category, String amount) {
    return 'Максимум: $category – $amount';
  }

  @override
  String get savingsGoals => 'Цели накоплений';

  @override
  String get noGoalsYet => 'Целей пока нет.';

  @override
  String get failedToLoadBudget => 'Не удалось загрузить данные бюджета';

  @override
  String refreshFailed(String error) {
    return 'Ошибка обновления: $error';
  }

  @override
  String get readOnlyAccess => 'Только чтение';

  @override
  String get fullAccess => 'Полный доступ';

  @override
  String get viewAndAddExpenses => 'Просмотр и добавление расходов';

  @override
  String get childHealth => 'Здоровье ребёнка';

  @override
  String get failedToLoadHealth => 'Не удалось загрузить данные здоровья';

  @override
  String get deleteRecord => 'Удалить запись';

  @override
  String deleteRecordConfirm(String name) {
    return 'Удалить \"$name\"?';
  }

  @override
  String get allergies => 'Аллергии';

  @override
  String get vaccinations => 'Прививки';

  @override
  String get doctorNotes => 'Записи врача';

  @override
  String addLabel(String label) {
    return 'Добавить $label';
  }

  @override
  String noRecordedYet(String label) {
    return '$label пока не добавлены.';
  }

  @override
  String noRecordedLower(String label) {
    return '$label не записаны.';
  }

  @override
  String healthRecordsCount(int count) {
    return '$count запись(ей) о здоровье';
  }

  @override
  String get healthRecords => 'Медицинские записи';

  @override
  String vaccinationCount(int count) {
    return '$count прививка(ок)';
  }

  @override
  String medicationCount(int count) {
    return '$count лекарство(а)';
  }

  @override
  String doctorNoteCount(int count) {
    return '$count записей врача';
  }

  @override
  String get familyHealthOverview => 'Обзор здоровья семьи';

  @override
  String childrenRecordsCount(int childCount, int recordCount) {
    return '$childCount ребёнок(ка)  |  $recordCount записей';
  }

  @override
  String get addChildFromHome => 'Добавьте ребёнка на главном экране.';

  @override
  String get familyCalendarTitle => 'Семейный календарь';

  @override
  String get switchToWeekly => 'Переключить на недельный вид';

  @override
  String get switchToDaily => 'Переключить на дневной вид';

  @override
  String unsyncChanges(int count) {
    return '$count несинхронизированное(ых) изменение(ий)';
  }

  @override
  String get deleteEvent => 'Удалить событие';

  @override
  String deleteEventConfirm(String title) {
    return 'Удалить \"$title\" из расписания?';
  }

  @override
  String get couldNotSaveEvent => 'Не удалось сохранить событие.';

  @override
  String get couldNotDeleteEvent => 'Не удалось удалить событие.';

  @override
  String get event => 'Событие';

  @override
  String get previousWeek => 'Предыдущая неделя';

  @override
  String get previousDay => 'Предыдущий день';

  @override
  String get nextWeek => 'Следующая неделя';

  @override
  String get nextDay => 'Следующий день';

  @override
  String todayDateLabel(String date) {
    return 'Сегодня — $date';
  }

  @override
  String noEventsForPeriod(String period) {
    return 'Нет событий за $period';
  }

  @override
  String get tapAddFamilyEvent => 'Нажмите + чтобы добавить событие.';

  @override
  String get pleaseEnterTitle => 'Пожалуйста, введите название.';

  @override
  String get titleMin2 => 'Название должно быть не менее 2 символов.';

  @override
  String titleMaxLength(int max) {
    return 'Название не может превышать $max символов.';
  }

  @override
  String get pleaseEnterAmount => 'Пожалуйста, введите сумму.';

  @override
  String get enterValidNumber => 'Введите корректное число (напр. 15000).';

  @override
  String get amountGreaterZero => 'Сумма должна быть больше нуля.';

  @override
  String amountMaxLimit(String max) {
    return 'Сумма не может превышать $max ₸.';
  }

  @override
  String get pleaseSelectCategory => 'Пожалуйста, выберите категорию.';

  @override
  String get dateNotBefore2020 => 'Дата не может быть ранее 2020.';

  @override
  String get dateTooFarFuture => 'Дата слишком далеко в будущем.';

  @override
  String get discardChanges => 'Отменить изменения?';

  @override
  String get unsavedChangesConfirm =>
      'У вас есть несохранённые изменения. Хотите вернуться?';

  @override
  String get keepEditing => 'Продолжить редактирование';

  @override
  String get discard => 'Отменить';

  @override
  String get editBudgetEntry => 'Редактировать запись';

  @override
  String get addBudgetEntry => 'Добавить запись';

  @override
  String get titleRequired => 'Название *';

  @override
  String get titleHint => 'напр. Продукты и питание';

  @override
  String get amountLabel => 'Сумма (₸) *';

  @override
  String get amountHint => 'напр. 15000';

  @override
  String get categoryRequired => 'Категория *';

  @override
  String get dateRequired => 'Дата *';

  @override
  String get notesOptional => 'Примечания (необязательно)';

  @override
  String get notesHint => 'Дополнительные детали…';

  @override
  String get saveChanges => 'Сохранить изменения';

  @override
  String get addEntry => 'Добавить запись';

  @override
  String get noPermission => 'У вас нет прав для этого действия.';

  @override
  String get noChildSelected =>
      'Ребёнок не выбран. Вернитесь и попробуйте снова.';

  @override
  String get pickVaccineDateRequired => 'Укажите дату вакцинации.';

  @override
  String get pickVisitDateRequired => 'Укажите дату визита.';

  @override
  String get editHealthRecord => 'Редактировать запись о здоровье';

  @override
  String get newHealthRecord => 'Новая запись о здоровье';

  @override
  String get category => 'Категория';

  @override
  String get allergy => 'Аллергия';

  @override
  String get medication => 'Лекарство';

  @override
  String get illness => 'Болезнь';

  @override
  String get vaccination => 'Вакцинация';

  @override
  String get doctorNote => 'Запись врача';

  @override
  String get allergyHint => 'напр. Аллергия на орехи';

  @override
  String get medicationHint => 'напр. Ибупрофен 100 мг';

  @override
  String get illnessHint => 'напр. Простуда';

  @override
  String get vaccinationHint => 'напр. Вакцина КПК';

  @override
  String get doctorNoteHint => 'напр. Ежегодный осмотр';

  @override
  String get allergyDetails => 'Симптомы, тяжесть, что избегать…';

  @override
  String get medicationDetails => 'Дозировка, частота, назначивший врач…';

  @override
  String get illnessDetails => 'Симптомы, длительность, лечение…';

  @override
  String get vaccinationDetails => 'Название клиники, номер серии…';

  @override
  String get doctorNoteDetails => 'Заметки, инструкции…';

  @override
  String get vaccineName => 'Название вакцины *';

  @override
  String get medicationName => 'Название лекарства *';

  @override
  String get visitTitle => 'Название визита *';

  @override
  String get titleLabel => 'Название *';

  @override
  String get pleaseEnterVaccineName => 'Введите название вакцины';

  @override
  String get pleaseEnterMedicationName => 'Введите название лекарства';

  @override
  String get pleaseEnterVisitTitle => 'Введите название визита';

  @override
  String get pleaseEnterATitle => 'Введите название';

  @override
  String get dateRequiredVaccinations => 'Дата обязательна для прививок';

  @override
  String get dateRequiredDoctorNotes => 'Дата обязательна для записей врача';

  @override
  String get visitNotes => 'Заметки визита *';

  @override
  String get detailsLabel => 'Детали';

  @override
  String get pleaseAddVisitNotes => 'Добавьте заметки к визиту';

  @override
  String get updateRecord => 'Обновить запись';

  @override
  String get saveRecord => 'Сохранить запись';

  @override
  String get tapToPickDate => 'Нажмите для выбора даты';

  @override
  String get dosage => 'Дозировка';

  @override
  String get dosageHint => 'напр. 400 МЕ, 5 мл, 100 мг';

  @override
  String get frequency => 'Частота';

  @override
  String get howOften => 'Как часто?';

  @override
  String get customFrequency => 'Своя частота';

  @override
  String get additionalNotes => 'Дополнительные заметки';

  @override
  String get prescriberHint => 'Назначивший врач, побочные эффекты…';

  @override
  String get onceDaily => 'Раз в день';

  @override
  String get twiceDaily => 'Два раза в день';

  @override
  String get threeTimesDaily => 'Три раза в день';

  @override
  String get everyMorning => 'Каждое утро';

  @override
  String get everyEvening => 'Каждый вечер';

  @override
  String get asNeeded => 'По необходимости';

  @override
  String get weekly => 'Еженедельно';

  @override
  String get other => 'Другое';

  @override
  String get pleaseSelectTime => 'Выберите время';

  @override
  String get addParticipant => 'Добавьте хотя бы одного участника';

  @override
  String get editEvent => 'Редактировать событие';

  @override
  String get newEvent => 'Новое событие';

  @override
  String get pleaseEnterEventTitle => 'Введите название события';

  @override
  String get titleMin2Event => 'Не менее 2 символов';

  @override
  String get titleMax100 => 'Не более 100 символов';

  @override
  String get description => 'Описание';

  @override
  String get descriptionMax500 => 'Не более 500 символов';

  @override
  String get dateTime => 'Дата и время *';

  @override
  String get setTime => 'Установить время';

  @override
  String get participants => 'Участники *';

  @override
  String get addAParticipant => 'Добавить участника';

  @override
  String get updateEvent => 'Обновить событие';

  @override
  String get addEvent => 'Добавить событие';

  @override
  String participantAlreadyAdded(String name) {
    return '\"$name\" уже добавлен(а)';
  }

  @override
  String startupFailed(String error) {
    return 'Ошибка запуска: $error';
  }

  @override
  String userSetupFailed(String error) {
    return 'Ошибка настройки: $error';
  }

  @override
  String get detailsOptional => 'Детали (необязательно)';

  @override
  String totalMoney(String amount) {
    return 'Всего денег: $amount KZT';
  }

  @override
  String spentOnCategory(String category, String amount) {
    return 'Потрачено на $category: $amount KZT';
  }

  @override
  String remainingAmount(String amount) {
    return 'Остаток: $amount KZT';
  }
}

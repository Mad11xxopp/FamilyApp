import '../core/constants.dart';
import '../database/db_helper.dart';
import '../database/audit_log_dao.dart';
import '../database/allowance_dao.dart';
import '../database/chore_dao.dart';
import '../database/document_dao.dart';
import '../database/emergency_contact_dao.dart';
import '../database/family_preference_profile_dao.dart';
import '../database/health_record_dao.dart';
import '../database/notification_event_dao.dart';
import '../database/notification_reminder_dao.dart';
import '../database/pickup_route_dao.dart';
import '../database/schedule_event_dao.dart';
import '../database/sync_queue_dao.dart';
import '../repositories/allowance_repository.dart';
import '../repositories/child_repository.dart';
import '../repositories/chore_repository.dart';
import '../repositories/event_repository.dart';
import '../repositories/expense_repository.dart';
import '../repositories/task_repository.dart';
import '../repositories/shopping_repository.dart';
import '../repositories/routine_repository.dart';
import '../repositories/budget_entry_repository.dart';
import '../repositories/goal_repository.dart';
import 'api_client.dart';
import 'activity_service.dart';
import 'auth_service.dart';
import 'audit_log_service.dart';
import 'allowance_service.dart';
import 'backend_account_service.dart';
import 'budget_service.dart';
import 'chore_service.dart';
import 'document_service.dart';
import 'doctor_service.dart';
import 'emergency_contact_service.dart';
import 'family_service.dart';
import 'family_finance_service.dart';
import 'food_price_catalog_service.dart';
import 'health_service.dart';
import 'logistics_service.dart';
import 'notification_service.dart';
import 'notification_manager.dart';
import 'pickup_route_service.dart';
import 'push_notification_service.dart';
import 'recommendation_service.dart';
import 'role_service.dart';
import 'schedule_service.dart';
import 'sync_service.dart';

/// Simple service locator — initialised once at app start and passed down
/// the widget tree via [ServiceScope].
class ServiceLocator {
  late final DBHelper db;
  late final AuthService auth;
  late final RoleService roles;
  late final SyncService sync;
  late final AuditLogService auditLogService;
  late final ApiClient apiClient;
  late final BackendAccountService backendAccountService;

  // Services
  late final ScheduleService scheduleService;
  late final ActivityService activityService;
  late final BudgetService budgetService;
  late final FamilyFinanceService familyFinanceService;
  late final FoodPriceCatalogService foodPriceCatalogService;
  late final HealthService healthService;
  late final FamilyService familyService;
  late final ChoreService choreService;
  late final AllowanceService allowanceService;
  late final PickupRouteService pickupRouteService;
  late final LogisticsService logisticsService;
  late final EmergencyContactService emergencyContactService;
  late final DocumentService documentService;
  late final DoctorService doctorService;
  late final NotificationService notificationService;
  late final NotificationManager notificationManager;
  late final PushNotificationService pushNotificationService;
  late final RecommendationService recommendationService;

  // DAOs
  late final AuditLogDao auditLogDao;
  late final DocumentDao documentDao;
  late final EmergencyContactDao emergencyContactDao;
  late final NotificationEventDao notificationEventDao;
  late final NotificationReminderDao notificationReminderDao;
  late final FamilyPreferenceProfileDao familyPreferenceProfileDao;
  late final SyncQueueDao syncQueueDao;
  late final ScheduleEventDao scheduleEventDao;
  late final HealthRecordDao healthRecordDao;
  late final PickupRouteDao pickupRouteDao;
  late final ChoreDao choreDao;
  late final AllowanceDao allowanceDao;
  late final AllowanceTransactionDao allowanceTransactionDao;

  // Repositories
  late final ChildRepository childRepo;
  late final EventRepository eventRepo;
  late final ExpenseRepository expenseRepo;
  late final TaskRepository taskRepo;
  late final ShoppingRepository shoppingRepo;
  late final RoutineRepository routineRepo;
  late final GoalRepository goalRepo;
  late final BudgetEntryRepository budgetEntryRepo;
  late final ChoreRepository choreRepo;
  late final AllowanceRepository allowanceRepo;

  Future<void> init() async {
    db = DBHelper.instance;
    // Warm up the database so the first query is fast.
    await db.database;

    auth = AuthService();
    roles = RoleService(db);
    apiClient = ApiClient(
      baseUrl: const String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: defaultApiBaseUrl,
      ),
    );
    backendAccountService = BackendAccountService(api: apiClient, auth: auth);

    // DAOs
    auditLogDao = AuditLogDao(db);
    documentDao = DocumentDao(db);
    emergencyContactDao = EmergencyContactDao(db);
    notificationEventDao = NotificationEventDao(db);
    notificationReminderDao = NotificationReminderDao(db);
    familyPreferenceProfileDao = FamilyPreferenceProfileDao(db);
    syncQueueDao = SyncQueueDao(db);
    scheduleEventDao = ScheduleEventDao(db);
    healthRecordDao = HealthRecordDao(db);
    pickupRouteDao = PickupRouteDao(db);
    final sqlite = await db.database;
    choreDao = ChoreDao(sqlite);
    allowanceDao = AllowanceDao(sqlite);
    allowanceTransactionDao = AllowanceTransactionDao(sqlite);

    // Repositories
    childRepo = ChildRepository(db);
    eventRepo = EventRepository(db);
    expenseRepo = ExpenseRepository(db);
    taskRepo = TaskRepository(db, syncQueue: syncQueueDao);
    shoppingRepo = ShoppingRepository(db);
    routineRepo = RoutineRepository(db);
    goalRepo = GoalRepository(db);
    budgetEntryRepo = BudgetEntryRepository(db);
    choreRepo = ChoreRepository(choreDao, syncQueue: syncQueueDao);
    allowanceRepo = AllowanceRepository(allowanceDao, allowanceTransactionDao);

    // Services
    activityService = ActivityService(api: apiClient, auth: auth);
    budgetService = BudgetService(
      expenseRepo,
      goalRepo,
      budgetEntryRepo,
      roles: roles,
    );
    auditLogService = AuditLogService(dao: auditLogDao, roles: roles);
    familyService = FamilyService(db, childRepo);
    allowanceService = AllowanceService(
      repository: allowanceRepo,
      auditLog: auditLogService,
    );
    familyFinanceService = FamilyFinanceService(
      db: db,
      roles: roles,
      allowanceService: allowanceService,
    );
    foodPriceCatalogService = FoodPriceCatalogService();
    pickupRouteService = PickupRouteService(
      dao: pickupRouteDao,
      roles: roles,
      audit: auditLogService,
    );
    logisticsService = LogisticsService(
      api: apiClient,
      auth: auth,
      db: db,
      roles: roles,
    );
    emergencyContactService = EmergencyContactService(
      dao: emergencyContactDao,
      roles: roles,
      audit: auditLogService,
    );
    documentService = DocumentService(
      dao: documentDao,
      roles: roles,
      audit: auditLogService,
      queue: syncQueueDao,
    );
    doctorService = DoctorService(api: apiClient);
    notificationService = NotificationService(
      dao: notificationReminderDao,
      roles: roles,
      audit: auditLogService,
      queue: syncQueueDao,
    );
    notificationManager = NotificationManager(
      service: notificationService,
      eventDao: notificationEventDao,
      roles: roles,
    );
    pushNotificationService = PushNotificationService(
      auth: auth,
      api: apiClient,
      manager: notificationManager,
    );
    recommendationService = RecommendationService(
      dao: familyPreferenceProfileDao,
    );
    notificationManager.remoteSync = pushNotificationService;
    healthService = HealthService(
      childRepo,
      db,
      healthRecordDao,
      auditLog: auditLogService,
      notifications: notificationManager,
      roles: roles,
      doctorService: doctorService,
    );
    scheduleService = ScheduleService(
      db,
      notifications: notificationManager,
      roles: roles,
      queue: syncQueueDao,
    );
    choreService = ChoreService(
      repository: choreRepo,
      notifications: notificationManager,
    );

    // Sync service (Firestore-backed, depends on DAOs + repos)
    sync = SyncService(
      queueDao: syncQueueDao,
      scheduleDao: scheduleEventDao,
      healthDao: healthRecordDao,
      budgetEntryRepo: budgetEntryRepo,
      taskRepo: taskRepo,
      choreRepo: choreRepo,
      documentDao: documentDao,
      notificationDao: notificationReminderDao,
    );

    // Wire up cross-service dependencies.
    sync.attachHealthService(healthService);
    taskRepo.onChangeQueued = () async {
      await sync.sync();
    };
    choreRepo.onChangeQueued = () async {
      await sync.sync();
    };
  }
}

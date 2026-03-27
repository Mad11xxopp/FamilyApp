import '../database/db_helper.dart';
import '../database/health_record_dao.dart';
import '../database/schedule_event_dao.dart';
import '../database/sync_queue_dao.dart';
import '../repositories/child_repository.dart';
import '../repositories/event_repository.dart';
import '../repositories/expense_repository.dart';
import '../repositories/task_repository.dart';
import '../repositories/shopping_repository.dart';
import '../repositories/routine_repository.dart';
import '../repositories/budget_entry_repository.dart';
import '../repositories/goal_repository.dart';
import 'auth_service.dart';
import 'budget_service.dart';
import 'family_service.dart';
import 'health_service.dart';
import 'role_service.dart';
import 'schedule_service.dart';
import 'sync_service.dart';

/// Simple service locator — initialised once at app start and passed down
/// the widget tree via InheritedWidget (see [ServiceScope]).
class ServiceLocator {
  late final DBHelper db;
  late final AuthService auth;
  late final RoleService roles;
  late final SyncService sync;

  // Services
  late final ScheduleService scheduleService;
  late final BudgetService budgetService;
  late final HealthService healthService;
  late final FamilyService familyService;

  // DAOs
  late final SyncQueueDao syncQueueDao;
  late final ScheduleEventDao scheduleEventDao;
  late final HealthRecordDao healthRecordDao;

  // Repositories
  late final ChildRepository childRepo;
  late final EventRepository eventRepo;
  late final ExpenseRepository expenseRepo;
  late final TaskRepository taskRepo;
  late final ShoppingRepository shoppingRepo;
  late final RoutineRepository routineRepo;
  late final GoalRepository goalRepo;
  late final BudgetEntryRepository budgetEntryRepo;

  Future<void> init() async {
    db = DBHelper.instance;
    // Warm up the database so the first query is fast.
    await db.database;

    auth = AuthService();
    roles = RoleService(db);

    // DAOs
    syncQueueDao = SyncQueueDao(db);
    scheduleEventDao = ScheduleEventDao(db);
    healthRecordDao = HealthRecordDao(db);

    // Repositories
    childRepo = ChildRepository(db);
    eventRepo = EventRepository(db);
    expenseRepo = ExpenseRepository(db);
    taskRepo = TaskRepository(db);
    shoppingRepo = ShoppingRepository(db);
    routineRepo = RoutineRepository(db);
    goalRepo = GoalRepository(db);
    budgetEntryRepo = BudgetEntryRepository(db);

    // Services
    scheduleService = ScheduleService(db);
    budgetService = BudgetService(expenseRepo, goalRepo, budgetEntryRepo);
    healthService = HealthService(childRepo, db, healthRecordDao);
    familyService = FamilyService(db, childRepo);

    // Sync service (Firestore-backed, depends on DAOs + repos)
    sync = SyncService(
      queueDao: syncQueueDao,
      scheduleDao: scheduleEventDao,
      healthDao: healthRecordDao,
      budgetEntryRepo: budgetEntryRepo,
    );

    // Wire up cross-service dependencies.
    sync.attachHealthService(healthService);
  }
}

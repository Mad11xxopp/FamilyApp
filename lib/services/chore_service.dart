import '../database/chore_dao.dart';
import '../database/db_helper.dart';
import '../repositories/chore_repository.dart';
import '../models/chore.dart';
import '../models/notification_reminder.dart';
import 'notification_manager.dart';

/// Service for managing household chores/tasks
class ChoreService {
  ChoreRepository? _repository;
  final NotificationManager? _notifications;
  bool _initialized;

  ChoreService({
    ChoreRepository? repository,
    NotificationManager? notifications,
  }) : _repository = repository,
       _notifications = notifications,
       _initialized = repository != null;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;

    final db = await DBHelper.instance.database;
    final dao = ChoreDao(db);
    _repository = ChoreRepository(dao);
    _initialized = true;
  }

  ChoreRepository get repository => _repository!;

  /// Get all chores
  Future<List<Chore>> getAllChores() async {
    await _ensureInitialized();
    return repository.getAllChores();
  }

  /// Get chores for a child (their assigned chores)
  Future<List<Chore>> getChoresForChild(int childId) async {
    await _ensureInitialized();
    return repository.getChoresForUser(childId);
  }

  /// Get incomplete chores for a child
  Future<List<Chore>> getIncompleteChoresForChild(int childId) async {
    await _ensureInitialized();
    return repository.getIncompleteChoresForUser(childId);
  }

  /// Get all incomplete chores
  Future<List<Chore>> getIncompleteChores() async {
    await _ensureInitialized();
    return repository.getIncompleteChores();
  }

  /// Get a chore by ID
  Future<Chore?> getChoreById(int id) async {
    await _ensureInitialized();
    return repository.getChoreById(id);
  }

  /// Create a new chore
  Future<int> createChore({
    required int parentId,
    required String title,
    int? assignedToId,
    String? description,
    String frequency = 'once',
    String? dueDate,
    double rewardAmount = 0,
  }) async {
    await _ensureInitialized();
    final id = await repository.createChore(
      parentId,
      title,
      assignedToId: assignedToId,
      description: description,
      frequency: frequency,
      dueDate: dueDate,
      rewardAmount: rewardAmount,
    );
    final chore = await repository.getChoreById(id);
    if (chore != null) {
      await _notifications?.scheduleChoreReminder(chore);
    }
    return id;
  }

  /// Update a chore
  Future<void> updateChore(Chore chore) async {
    await _ensureInitialized();
    final updated = chore.copyWith(updatedAt: DateTime.now().toIso8601String());
    await repository.updateChore(updated);
    await _notifications?.scheduleChoreReminder(updated);
  }

  /// Delete a chore
  Future<void> deleteChore(int id) async {
    await _ensureInitialized();
    return repository.deleteChore(id);
  }

  /// Mark chore as completed. Rewarded chores are paid only after parent
  /// approval from the finance flow.
  Future<void> completeChore(int id) async {
    await _ensureInitialized();
    final chore = await repository.getChoreById(id);
    if (chore == null || chore.isCompleted) return;

    await repository.completeChore(id);
    await _notifications?.showImmediate(
      title: 'Chore completed: ${chore.title}',
      message:
          chore.assignedToId == null ? null : 'Child #${chore.assignedToId}',
      category: ReminderType.chore,
      sourceModule: 'chores',
      sourceId: chore.id,
    );

    if (chore.assignedToId == null || chore.rewardAmount <= 0) return;

    await _notifications?.showImmediate(
      title: 'Chore reward needs approval',
      message:
          '${chore.rewardAmount.toStringAsFixed(0)} waiting for parent approval.',
      category: ReminderType.allowance,
      sourceModule: 'chores',
      sourceId: chore.id,
    );
  }

  /// Child submits a proof photo; parent must review before rewards are paid.
  Future<void> submitProof({
    required int choreId,
    required String proofPhotoPath,
  }) async {
    await _ensureInitialized();
    final chore = await repository.getChoreById(choreId);
    if (chore == null) return;

    await repository.submitProof(choreId, proofPhotoPath);
    await _notifications?.showImmediate(
      title: 'Proof submitted: ${chore.title}',
      message:
          chore.rewardAmount > 0
              ? '${chore.rewardAmount.toStringAsFixed(0)} reward waiting for parent approval.'
              : 'Parent review is waiting.',
      category: ReminderType.chore,
      sourceModule: 'chores',
      sourceId: chore.id,
      familyId: null,
      respectPreferences: false,
    );
  }

  Future<void> reviewProof({
    required int choreId,
    required bool approved,
    required int reviewedBy,
  }) async {
    await _ensureInitialized();
    final chore = await repository.getChoreById(choreId);
    if (chore == null) return;

    await repository.reviewProof(
      id: choreId,
      approved: approved,
      reviewedBy: reviewedBy,
    );
    await _notifications?.showImmediate(
      title: approved ? 'Task approved' : 'Task needs another try',
      message: chore.title,
      category: approved ? ReminderType.allowance : ReminderType.chore,
      sourceModule: 'chores',
      sourceId: chore.id,
      respectPreferences: false,
    );
  }

  /// Mark chore as incomplete
  Future<void> uncompleteChore(int id) async {
    await _ensureInitialized();
    return repository.uncompleteChore(id);
  }

  /// Get chores with reward amounts (for allowance integration)
  Future<List<Chore>> getRewardChores() async {
    await _ensureInitialized();
    return repository.getRewardChores();
  }

  /// Get chores updated since a timestamp (for sync)
  Future<List<Chore>> getUpdatedSince(DateTime since) async {
    await _ensureInitialized();
    return repository.getUpdatedSince(since);
  }
}

import '../models/task.dart';
import '../repositories/task_repository.dart';

/// Service layer for task operations.
/// Delegates to [TaskRepository] for persistence.
class TaskService {
  final TaskRepository _repo;

  TaskService(this._repo);

  Future<List<Task>> getAll() => _repo.getAll();

  Future<void> addTask(String title) => _repo.add(Task(title: title));

  Future<void> toggleTask(Task task) => _repo.toggleDone(task);

  Future<void> deleteTask(int id) => _repo.delete(id);
}

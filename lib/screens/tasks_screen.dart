import 'package:flutter/material.dart';
import '../models/task.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  List<Task> _tasks = [];
  bool _loading = true;
  final _controller = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final loc = ServiceScope.of(context);
    final tasks = await loc.taskRepo.getAll();
    if (mounted) setState(() { _tasks = tasks; _loading = false; });
  }

  void _showAddDialog() {
    _controller.clear();
    final l = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(l.addTask),
        content: TextField(
          controller: _controller,
          decoration: InputDecoration(labelText: l.taskTitle),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
          ElevatedButton(
            onPressed: () async {
              if (_controller.text.isEmpty) return;
              final loc = ServiceScope.of(context);
              await loc.taskRepo.add(Task(title: _controller.text));
              if (mounted) Navigator.pop(context);
              _load();
            },
            child: Text(l.add),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.tasks), backgroundColor: Colors.teal),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDialog,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _tasks.isEmpty
              ? Center(child: Text(l.noTasksYet))
              : ListView.builder(
                  itemCount: _tasks.length,
                  itemBuilder: (context, index) {
                    final task = _tasks[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: CheckboxListTile(
                        value: task.isDone,
                        onChanged: (_) async {
                          final loc = ServiceScope.of(context);
                          await loc.taskRepo.toggleDone(task);
                          _load();
                        },
                        title: Text(
                          task.title,
                          style: TextStyle(
                            decoration: task.isDone ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        secondary: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            final loc = ServiceScope.of(context);
                            await loc.taskRepo.delete(task.id!);
                            _load();
                          },
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

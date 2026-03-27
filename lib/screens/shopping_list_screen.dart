import 'package:flutter/material.dart';
import '../models/shopping_item.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';

class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final TextEditingController controller = TextEditingController();
  List<ShoppingItem> items = [];
  bool _loading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final loc = ServiceScope.of(context);
    final loaded = await loc.shoppingRepo.getAll();
    if (mounted) setState(() { items = loaded; _loading = false; });
  }

  Future<void> addItem() async {
    if (controller.text.trim().isEmpty) return;
    final loc = ServiceScope.of(context);
    await loc.shoppingRepo.add(ShoppingItem(name: controller.text.trim()));
    controller.clear();
    _load();
  }

  Future<void> toggleItem(ShoppingItem item) async {
    final loc = ServiceScope.of(context);
    await loc.shoppingRepo.toggleDone(item);
    _load();
  }

  Future<void> removeItem(ShoppingItem item) async {
    final loc = ServiceScope.of(context);
    await loc.shoppingRepo.delete(item.id!);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.shoppingList),
        backgroundColor: Colors.teal,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    decoration: InputDecoration(
                      hintText: l.addProduct,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  onPressed: addItem,
                  icon: const Icon(Icons.add_circle, size: 32),
                  color: Colors.teal,
                )
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: items.isEmpty
                  ? Center(
                child: Text(
                  l.shoppingListEmpty,
                  style: TextStyle(fontSize: 16),
                ),
              )
                  : ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      leading: Checkbox(
                        value: item.isDone,
                        onChanged: (_) => toggleItem(item),
                      ),
                      title: Text(
                        item.name,
                        style: TextStyle(
                          decoration: item.isDone
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => removeItem(item),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

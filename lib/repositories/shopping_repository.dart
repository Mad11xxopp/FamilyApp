import '../database/db_helper.dart';
import '../models/shopping_item.dart';

class ShoppingRepository {
  final DBHelper _db;
  ShoppingRepository(this._db);

  Future<int> add(ShoppingItem item) =>
      _db.insert('shopping_items', item.toMap());

  Future<List<ShoppingItem>> getAll() async {
    final rows = await _db.queryAll(
      'shopping_items',
      orderBy: 'is_done ASC, created_at DESC',
    );
    return rows.map(ShoppingItem.fromMap).toList();
  }

  Future<void> toggleDone(ShoppingItem item) {
    final updated = item.copyWith(isDone: !item.isDone);
    return _db.update('shopping_items', updated.toMap(), id: item.id!);
  }

  Future<void> updateQuantity(ShoppingItem item, double quantity) {
    final updated = item.copyWith(quantity: quantity.clamp(0.25, 999));
    return _db.update('shopping_items', updated.toMap(), id: item.id!);
  }

  Future<void> markOrdered(List<ShoppingItem> items) async {
    final ids = items.map((item) => item.id).whereType<int>().toList();
    if (ids.isEmpty) return;
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final id in ids) {
        await txn.update(
          'shopping_items',
          {'is_done': 1, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
  }

  Future<void> delete(int id) => _db.delete('shopping_items', id: id);

  Future<List<ShoppingItem>> updatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince('shopping_items', since);
    return rows.map(ShoppingItem.fromMap).toList();
  }
}

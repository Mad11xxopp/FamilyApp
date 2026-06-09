import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../models/family_member.dart';
import '../models/food_price_entry.dart';
import '../models/notification_reminder.dart';
import '../models/shopping_item.dart';
import '../models/task.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'tasks_screen.dart';

class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final TextEditingController controller = TextEditingController();
  List<ShoppingItem> items = [];
  List<FoodPriceEntry> _catalog = [];
  bool _loaded = false;
  bool _loading = true;
  bool _catalogLoading = false;
  bool _ordering = false;
  String? _catalogError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loc = ServiceScope.of(context);
    setState(() {
      _loading = true;
      _catalogError = null;
    });

    final loaded = await loc.shoppingRepo.getAll();
    var catalog = _catalog;
    if (catalog.isEmpty) {
      setState(() => _catalogLoading = true);
      try {
        catalog = await loc.foodPriceCatalogService.loadProducts();
      } catch (error) {
        _catalogError = 'Food price catalog could not be loaded: $error';
      } finally {
        if (mounted) setState(() => _catalogLoading = false);
      }
    }

    if (mounted) {
      setState(() {
        items = loaded;
        _catalog = catalog;
        _loading = false;
      });
    }
  }

  Future<void> addItem() async {
    if (controller.text.trim().isEmpty) return;
    final name = controller.text.trim();
    final loc = ServiceScope.of(context);
    final id = await loc.shoppingRepo.add(
      ShoppingItem(name: name, addedBy: loc.roles.currentMember?.uid),
    );
    await _notifyItemAdded(id: id, name: name);
    controller.clear();
    await _load();
  }

  Future<void> _openCatalog() async {
    if (_catalog.isEmpty) {
      await _load();
    }
    if (!mounted || _catalog.isEmpty) return;
    final selected = await showModalBottomSheet<FoodPriceEntry>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FoodCatalogPicker(products: _catalog),
    );
    if (selected == null || !mounted) return;
    await _addCatalogProduct(selected);
  }

  Future<void> _addCatalogProduct(FoodPriceEntry product) async {
    final loc = ServiceScope.of(context);
    final id = await loc.shoppingRepo.add(
      ShoppingItem(
        name: product.commodity,
        addedBy: loc.roles.currentMember?.uid,
        commodity: product.commodity,
        category: product.category,
        unit: product.unit,
        unitPrice: product.price,
        quantity: 1,
        market: product.market,
        priceDate: product.date,
      ),
    );
    await _notifyItemAdded(id: id, name: product.commodity);
    await _load();
  }

  Future<void> _notifyItemAdded({required int id, required String name}) async {
    final loc = ServiceScope.of(context);
    await loc.notificationManager.showImmediate(
      title: 'Shopping item added',
      message: name,
      category: ReminderType.shopping,
      sourceModule: 'shopping',
      sourceId: id,
    );
    await loc.pushNotificationService.sendFamilyNotification(
      title: 'Shopping item added',
      body: name,
      category: ReminderType.shopping,
      sourceModule: 'shopping',
      sourceId: id,
    );
  }

  Future<void> toggleItem(ShoppingItem item) async {
    final loc = ServiceScope.of(context);
    await loc.shoppingRepo.toggleDone(item);
    await _load();
  }

  Future<void> _changeQuantity(ShoppingItem item, double delta) async {
    final loc = ServiceScope.of(context);
    await loc.shoppingRepo.updateQuantity(item, item.quantity + delta);
    await _load();
  }

  Future<void> removeItem(ShoppingItem item) async {
    final loc = ServiceScope.of(context);
    await loc.shoppingRepo.delete(item.id!);
    await _load();
  }

  Future<void> _orderFood() async {
    final orderItems = _orderableItems;
    if (orderItems.isEmpty) return;
    final loc = ServiceScope.of(context);
    final responsible = await _pickResponsibleAdult();
    if (responsible == null || !mounted) return;
    setState(() => _ordering = true);
    try {
      final requester = loc.roles.currentMember;
      final taskId = await loc.taskRepo.add(
        Task(
          title: _orderTitle(orderItems),
          description: _orderDescription(
            requesterName: requester?.name ?? 'Family member',
            responsibleName: responsible.name,
            items: orderItems,
            total: _orderTotal,
          ),
          assignedTo: responsible.uid,
          status: taskStatusWaiting,
          taskType: taskTypeFoodOrder,
          amount: _orderTotal,
          createdBy: requester?.uid,
          dueDate: DateTime.now(),
          priority: 2,
        ),
      );
      await loc.shoppingRepo.markOrdered(orderItems);
      await _notifyFoodOrderTask(
        taskId: taskId,
        requesterName: requester?.name ?? 'Someone',
        responsibleName: responsible.name,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Food order task created for ${responsible.name}: ${_money(_orderTotal)}',
          ),
          action: SnackBarAction(
            label: 'Tasks',
            onPressed:
                () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const TasksScreen())),
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _ordering = false);
    }
  }

  Future<void> _notifyFoodOrderTask({
    required int taskId,
    required String requesterName,
    required String responsibleName,
  }) async {
    final loc = ServiceScope.of(context);
    try {
      await loc.notificationManager.showImmediate(
        title: 'Food order request',
        message: '$requesterName assigned $responsibleName',
        category: ReminderType.shopping,
        sourceModule: 'task',
        sourceId: taskId,
      );
      await loc.pushNotificationService.sendFamilyNotification(
        title: 'Food order request',
        body:
            '$requesterName created ${_money(_orderTotal)} order for $responsibleName',
        category: ReminderType.shopping,
        sourceModule: 'task',
        sourceId: taskId,
      );
    } catch (error) {
      debugPrint('Food order notification failed: $error');
    }
  }

  Future<FamilyMember?> _pickResponsibleAdult() async {
    final loc = ServiceScope.of(context);
    final current = loc.roles.currentMember;
    final members =
        current?.familyId == null
            ? await loc.roles.getAllMembers()
            : await loc.familyService.getFamilyMembers(current!.familyId!);
    final adults =
        members
            .where(
              (member) =>
                  member.role == FamilyRole.familyAdmin ||
                  member.role == FamilyRole.parent ||
                  member.role == FamilyRole.caregiver,
            )
            .toList();
    if (adults.isEmpty) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No parent/caregiver to assign order.')),
      );
      return null;
    }
    if (adults.length == 1) return adults.first;
    if (!mounted) return null;
    return showModalBottomSheet<FamilyMember>(
      context: context,
      showDragHandle: true,
      builder:
          (_) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(
                  'Assign food order',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                for (final adult in adults)
                  ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: Text(adult.name),
                    subtitle: Text(roleLabels[adult.role] ?? adult.role.name),
                    onTap: () => Navigator.pop(context, adult),
                  ),
              ],
            ),
          ),
    );
  }

  List<ShoppingItem> get _orderableItems =>
      items.where((item) => !item.isDone && item.hasPrice).toList();

  double get _orderTotal =>
      _orderableItems.fold(0, (sum, item) => sum + item.lineTotal);

  String _orderTitle(List<ShoppingItem> orderItems) {
    final names = orderItems.map((item) => item.name).take(3).join(', ');
    final extra = orderItems.length > 3 ? ' +${orderItems.length - 3}' : '';
    return 'Food order: $names$extra';
  }

  String _orderDescription({
    required String requesterName,
    required String responsibleName,
    required List<ShoppingItem> items,
    required double total,
  }) {
    final products = items.map(_orderLine).join(', ');
    return '$requesterName created order: $products.\n'
        'Total: ${_money(total)}.\n'
        'Assigned: $responsibleName.\n'
        'Status: ${taskStatusLabel(taskStatusWaiting)}.';
  }

  String _orderLine(ShoppingItem item) {
    return '${item.name} ${_qty(item.quantity)} ${item.unit ?? ''}'.trim();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.shoppingList),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: const [GlobalAppBarActions(color: Colors.white)],
      ),
      body:
          _loading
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
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => addItem(),
                            decoration: InputDecoration(
                              hintText: l.addProduct,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Add manual item',
                          onPressed: addItem,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _catalogLoading ? null : _openCatalog,
                            icon:
                                _catalogLoading
                                    ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : const Icon(Icons.dataset_outlined),
                            label: Text(
                              _catalog.isEmpty
                                  ? 'Load food prices'
                                  : 'Choose product (${_catalog.length})',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed:
                            () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const TasksScreen(),
                              ),
                            ),
                        icon: const Icon(Icons.assignment_outlined),
                        label: const Text('Open order requests'),
                      ),
                    ),
                    if (_catalogError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _catalogError!,
                        style: TextStyle(color: scheme.error),
                      ),
                    ],
                    if (_orderableItems.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _OrderSummary(
                        count: _orderableItems.length,
                        total: _orderTotal,
                        canOrder: true,
                        ordering: _ordering,
                        onOrder: _orderFood,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Expanded(
                      child:
                          items.isEmpty
                              ? Center(
                                child: Text(
                                  l.shoppingListEmpty,
                                  style: const TextStyle(fontSize: 16),
                                ),
                              )
                              : ListView.builder(
                                itemCount: items.length,
                                itemBuilder: (context, index) {
                                  final item = items[index];
                                  return _ShoppingItemCard(
                                    item: item,
                                    onToggle: () => toggleItem(item),
                                    onDelete: () => removeItem(item),
                                    onDecrease:
                                        item.isDone
                                            ? null
                                            : () => _changeQuantity(item, -1),
                                    onIncrease:
                                        item.isDone
                                            ? null
                                            : () => _changeQuantity(item, 1),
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

class _FoodCatalogPicker extends StatefulWidget {
  final List<FoodPriceEntry> products;

  const _FoodCatalogPicker({required this.products});

  @override
  State<_FoodCatalogPicker> createState() => _FoodCatalogPickerState();
}

class _FoodCatalogPickerState extends State<_FoodCatalogPicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final query = _search.text.trim().toLowerCase();
    final filtered =
        widget.products
            .where(
              (item) =>
                  query.isEmpty ||
                  item.commodity.toLowerCase().contains(query) ||
                  item.category.toLowerCase().contains(query) ||
                  item.market.toLowerCase().contains(query),
            )
            .take(80)
            .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 16),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Food prices catalog (${filtered.length}/${widget.products.length})',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search product, category, market',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final product = filtered[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(product.commodity),
                    subtitle: Text(
                      '${product.category} • ${product.market} • ${_date(product.date)}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          product.priceLabel,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Add to shopping list',
                          onPressed: () => Navigator.pop(context, product),
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    onTap: () => Navigator.pop(context, product),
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

class _OrderSummary extends StatelessWidget {
  final int count;
  final double total;
  final bool canOrder;
  final bool ordering;
  final VoidCallback onOrder;

  const _OrderSummary({
    required this.count,
    required this.total,
    required this.canOrder,
    required this.ordering,
    required this.onOrder,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.shopping_cart_checkout_outlined),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$count priced items • ${_money(total)}',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          FilledButton.icon(
            onPressed: !canOrder || ordering ? null : onOrder,
            icon:
                ordering
                    ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.account_balance_wallet_outlined),
            label: const Text('Order'),
          ),
        ],
      ),
    );
  }
}

class _ShoppingItemCard extends StatelessWidget {
  final ShoppingItem item;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  const _ShoppingItemCard({
    required this.item,
    required this.onToggle,
    required this.onDelete,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(value: item.isDone, onChanged: (_) => onToggle()),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        decoration:
                            item.isDone
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                      ),
                    ),
                    if (item.hasPrice) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${_qty(item.quantity)} ${item.unit ?? ''} x '
                        '${_money(item.unitPrice!)} = ${_money(item.lineTotal)}',
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (item.category?.isNotEmpty == true) item.category!,
                          if (item.market?.isNotEmpty == true) item.market!,
                          if (item.priceDate != null) _date(item.priceDate!),
                        ].join(' • '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (item.hasPrice && !item.isDone)
              _QuantityStepper(
                quantity: item.quantity,
                onDecrease: onDecrease,
                onIncrease: onIncrease,
              ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              color: Colors.red,
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  final double quantity;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  const _QuantityStepper({
    required this.quantity,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Decrease',
            visualDensity: VisualDensity.compact,
            onPressed: onDecrease,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 34,
            child: Text(
              _qty(quantity),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          IconButton(
            tooltip: 'Increase',
            visualDensity: VisualDensity.compact,
            onPressed: onIncrease,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}

String _money(double value) {
  final rounded = value.roundToDouble();
  final text =
      (value - rounded).abs() < 0.01
          ? rounded.toStringAsFixed(0)
          : value.toStringAsFixed(2);
  return '$text ₸';
}

String _qty(double value) {
  final rounded = value.roundToDouble();
  if ((value - rounded).abs() < 0.01) return rounded.toStringAsFixed(0);
  return value.toStringAsFixed(2);
}

String _date(DateTime value) => DateFormat('yyyy-MM-dd').format(value);

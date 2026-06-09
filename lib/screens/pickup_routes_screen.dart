import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/child.dart';
import '../models/pickup_route.dart';
import '../widgets/service_scope.dart';

class PickupRoutesScreen extends StatefulWidget {
  const PickupRoutesScreen({super.key});

  @override
  State<PickupRoutesScreen> createState() => _PickupRoutesScreenState();
}

class _PickupRoutesScreenState extends State<PickupRoutesScreen> {
  bool _loading = true;
  String? _error;
  List<PickupRoute> _routes = [];
  List<Child> _children = [];

  bool get _canManage =>
      ServiceScope.of(context).roles.can(Permission.managePickupRoutes);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    try {
      final locator = ServiceScope.of(context);
      final familyId = locator.roles.currentMember?.familyId;
      final routes = await locator.pickupRouteService.getRoutes();
      final children = await locator.childRepo.getVisibleForFamily(familyId);

      if (!mounted) return;
      setState(() {
        _routes = routes;
        _children = children;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _openRouteDialog({PickupRoute? route}) async {
    final result = await showDialog<PickupRoute>(
      context: context,
      builder: (_) => _PickupRouteDialog(route: route, children: _children),
    );
    if (result == null) return;
    if (!mounted) return;

    final service = ServiceScope.of(context).pickupRouteService;
    if (route == null) {
      await service.addRoute(result);
    } else {
      await service.updateRoute(result.copyWith(id: route.id));
    }
    await _load();
  }

  Future<void> _toggleRoute(PickupRoute route, bool active) async {
    await ServiceScope.of(context).pickupRouteService.setActive(route, active);
    await _load();
  }

  Future<void> _deleteRoute(PickupRoute route) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text('Удалить маршрут?'),
            content: Text(route.title),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Удалить'),
              ),
            ],
          ),
    );
    if (confirm != true) return;
    if (!mounted) return;
    await ServiceScope.of(context).pickupRouteService.deleteRoute(route);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Маршруты и подвоз'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      floatingActionButton:
          _canManage
              ? FloatingActionButton(
                onPressed: () => _openRouteDialog(),
                child: const Icon(Icons.add),
              )
              : null,
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _LogisticsBanner(),
                    const SizedBox(height: 12),
                    if (_routes.isEmpty)
                      const _EmptyState()
                    else
                      ..._routes.map(_routeCard),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
    );
  }

  Widget _routeCard(PickupRoute route) {
    final child = _childFor(route.childId);
    final muted = !route.isActive;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              muted
                  ? Colors.grey.withValues(alpha: 0.18)
                  : Colors.blue.withValues(alpha: 0.14),
          child: Icon(
            muted ? Icons.pause : Icons.directions_car,
            color: muted ? Colors.grey : Colors.blue,
          ),
        ),
        title: Text(
          route.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: muted ? Colors.grey : null,
          ),
        ),
        subtitle: Text(
          [
            if (child != null) child.name,
            route.pickupLocation,
            '→',
            route.dropoffLocation,
            if (route.departureTime?.isNotEmpty == true) route.departureTime!,
            if (route.driverName?.isNotEmpty == true)
              'водитель: ${route.driverName}',
          ].join(' '),
        ),
        trailing:
            _canManage
                ? PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        _openRouteDialog(route: route);
                      case 'toggle':
                        _toggleRoute(route, !route.isActive);
                      case 'delete':
                        _deleteRoute(route);
                    }
                  },
                  itemBuilder:
                      (_) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Редактировать'),
                        ),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(route.isActive ? 'Пауза' : 'Включить'),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Удалить'),
                        ),
                      ],
                )
                : null,
      ),
    );
  }

  Child? _childFor(int? id) {
    if (id == null) return null;
    for (final child in _children) {
      if (child.id == id) return child;
    }
    return null;
  }
}

class _PickupRouteDialog extends StatefulWidget {
  final PickupRoute? route;
  final List<Child> children;

  const _PickupRouteDialog({this.route, required this.children});

  @override
  State<_PickupRouteDialog> createState() => _PickupRouteDialogState();
}

class _PickupRouteDialogState extends State<_PickupRouteDialog> {
  late final TextEditingController _title;
  late final TextEditingController _pickup;
  late final TextEditingController _dropoff;
  late final TextEditingController _driver;
  late final TextEditingController _vehicle;
  late final TextEditingController _departure;
  late final TextEditingController _returnTime;
  late final TextEditingController _weekdays;
  late final TextEditingController _notes;
  int? _childId;

  @override
  void initState() {
    super.initState();
    final route = widget.route;
    _title = TextEditingController(text: route?.title ?? '');
    _pickup = TextEditingController(text: route?.pickupLocation ?? '');
    _dropoff = TextEditingController(text: route?.dropoffLocation ?? '');
    _driver = TextEditingController(text: route?.driverName ?? '');
    _vehicle = TextEditingController(text: route?.vehicle ?? '');
    _departure = TextEditingController(text: route?.departureTime ?? '');
    _returnTime = TextEditingController(text: route?.returnTime ?? '');
    _weekdays = TextEditingController(text: route?.weekdays ?? '');
    _notes = TextEditingController(text: route?.notes ?? '');
    _childId = route?.childId;
  }

  @override
  void dispose() {
    _title.dispose();
    _pickup.dispose();
    _dropoff.dispose();
    _driver.dispose();
    _vehicle.dispose();
    _departure.dispose();
    _returnTime.dispose();
    _weekdays.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty ||
        _pickup.text.trim().isEmpty ||
        _dropoff.text.trim().isEmpty) {
      return;
    }

    Navigator.pop(
      context,
      PickupRoute(
        id: widget.route?.id,
        title: _title.text.trim(),
        childId: _childId,
        pickupLocation: _pickup.text.trim(),
        dropoffLocation: _dropoff.text.trim(),
        driverName: _emptyToNull(_driver.text),
        vehicle: _emptyToNull(_vehicle.text),
        departureTime: _emptyToNull(_departure.text),
        returnTime: _emptyToNull(_returnTime.text),
        weekdays: _emptyToNull(_weekdays.text),
        notes: _emptyToNull(_notes.text),
        familyId: widget.route?.familyId,
        isActive: widget.route?.isActive ?? true,
        createdAt: widget.route?.createdAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.route == null ? 'Новый маршрут' : 'Маршрут'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Название'),
            ),
            DropdownButtonFormField<int?>(
              initialValue: _childId,
              decoration: const InputDecoration(labelText: 'Ребенок'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Все / семейный маршрут'),
                ),
                ...widget.children.map(
                  (child) => DropdownMenuItem<int?>(
                    value: child.id,
                    child: Text(child.name),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _childId = value),
            ),
            TextField(
              controller: _pickup,
              decoration: const InputDecoration(labelText: 'Откуда забрать'),
            ),
            TextField(
              controller: _dropoff,
              decoration: const InputDecoration(labelText: 'Куда отвезти'),
            ),
            TextField(
              controller: _departure,
              decoration: const InputDecoration(labelText: 'Время туда'),
            ),
            TextField(
              controller: _returnTime,
              decoration: const InputDecoration(labelText: 'Время обратно'),
            ),
            TextField(
              controller: _weekdays,
              decoration: const InputDecoration(
                labelText: 'Дни',
                hintText: 'Пн, Ср, Пт',
              ),
            ),
            TextField(
              controller: _driver,
              decoration: const InputDecoration(labelText: 'Кто везет'),
            ),
            TextField(
              controller: _vehicle,
              decoration: const InputDecoration(labelText: 'Машина / такси'),
            ),
            TextField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Заметки'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(onPressed: _save, child: const Text('Сохранить')),
      ],
    );
  }

  String? _emptyToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

class _LogisticsBanner extends StatelessWidget {
  const _LogisticsBanner();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.blue.shade700,
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.route, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Подвоз детей: школа, кружки, врач, спорт. Работает оффлайн.',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('Маршрутов пока нет.')),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 44),
            const SizedBox(height: 12),
            const Text('Не удалось загрузить маршруты'),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Повторить'),
            ),
          ],
        ),
      ),
    );
  }
}

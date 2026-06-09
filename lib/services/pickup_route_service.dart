import '../database/pickup_route_dao.dart';
import '../models/pickup_route.dart';
import 'audit_log_service.dart';
import 'role_service.dart';

class PickupRouteService {
  final PickupRouteDao _dao;
  final RoleService _roles;
  final AuditLogService? _audit;

  PickupRouteService({
    required PickupRouteDao dao,
    required RoleService roles,
    AuditLogService? audit,
  }) : _dao = dao,
       _roles = roles,
       _audit = audit;

  Future<List<PickupRoute>> getRoutes() {
    return _dao.fetchAll(familyId: _roles.currentMember?.familyId);
  }

  Future<int> addRoute(PickupRoute route) async {
    final familyId = route.familyId ?? _roles.currentMember?.familyId;
    final id = await _dao.insert(route.copyWith(familyId: familyId));
    await _audit?.record(
      action: 'create',
      targetType: 'pickup_route',
      targetId: id,
      summary: 'Создан маршрут "${route.title}"',
      familyId: familyId,
    );
    return id;
  }

  Future<void> updateRoute(PickupRoute route) async {
    await _dao.update(route.copyWith(updatedAt: DateTime.now()));
    await _audit?.record(
      action: 'update',
      targetType: 'pickup_route',
      targetId: route.id,
      summary: 'Обновлен маршрут "${route.title}"',
      familyId: route.familyId,
    );
  }

  Future<void> setActive(PickupRoute route, bool active) async {
    final updated = route.copyWith(isActive: active, updatedAt: DateTime.now());
    await _dao.update(updated);
    await _audit?.record(
      action: active ? 'activate' : 'pause',
      targetType: 'pickup_route',
      targetId: route.id,
      summary:
          active
              ? 'Маршрут "${route.title}" включен'
              : 'Маршрут "${route.title}" поставлен на паузу',
      familyId: route.familyId,
    );
  }

  Future<void> deleteRoute(PickupRoute route) async {
    if (route.id == null) return;
    await _dao.delete(route.id!);
    await _audit?.record(
      action: 'delete',
      targetType: 'pickup_route',
      targetId: route.id,
      summary: 'Удален маршрут "${route.title}"',
      familyId: route.familyId,
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:intl/intl.dart';

import '../core/constants.dart';
import '../models/child.dart';
import '../models/family_member.dart';
import '../models/logistics_route_plan.dart';
import '../services/current_location_service.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';

class LogisticsPage extends StatefulWidget {
  const LogisticsPage({super.key});

  @override
  State<LogisticsPage> createState() => _LogisticsPageState();
}

class _LogisticsPageState extends State<LogisticsPage> {
  final _formKey = GlobalKey<FormState>();
  final _locationService = CurrentLocationService();

  bool _loaded = false;
  bool _loading = true;
  bool _calculating = false;
  bool _submitted = false;
  String? _error;
  List<FamilyMember> _drivers = [];
  final Map<String, _ParentAvailabilityDraft> _parentAvailability = {};
  List<Child> _children = [];
  DateTime _departureTime = DateTime.now().add(const Duration(minutes: 10));
  String _travelMode = 'driving';
  final List<_StopDraft> _stops = [];
  LogisticsRoutePlan? _plan;
  LogisticsRoutePlan? _cachedPlan;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  @override
  void dispose() {
    for (final draft in _parentAvailability.values) {
      draft.dispose();
    }
    for (final stop in _stops) {
      stop.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final locator = ServiceScope.of(context);
      final familyId = locator.roles.currentMember?.familyId;
      final members =
          familyId == null
              ? await locator.roles.getAllMembers()
              : await locator.familyService.getFamilyMembers(familyId);
      final drivers =
          members
              .where(
                (member) =>
                    member.role == FamilyRole.familyAdmin ||
                    member.role == FamilyRole.parent ||
                    member.role == FamilyRole.caregiver,
              )
              .toList();
      final children = await locator.childRepo.getVisibleForFamily(familyId);
      final cached = await locator.logisticsService.loadLatestPlan();

      if (!mounted) return;
      setState(() {
        _drivers =
            drivers.isEmpty && locator.roles.currentMember != null
                ? [locator.roles.currentMember!]
                : drivers;
        _syncParentAvailability(_drivers);
        _children = children;
        _cachedPlan = cached;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _addStop({
    String? label,
    String? lat,
    String? lng,
    DateTime? deadline,
    DateTime? activityStartTime,
  }) {
    setState(() {
      _stops.add(
        _StopDraft(
          childId: _children.isEmpty ? null : _children.first.id,
          childName: _children.isEmpty ? 'Family' : _children.first.name,
          label: label ?? '',
          lat: lat ?? '',
          lng: lng ?? '',
          deadline: deadline ?? DateTime.now().add(const Duration(hours: 1)),
          activityStartTime: activityStartTime,
        ),
      );
    });
  }

  void _removeStop(int index) {
    final removed = _stops.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  void _syncParentAvailability(List<FamilyMember> drivers) {
    final ids = drivers.map((driver) => driver.uid).toSet();
    final removed =
        _parentAvailability.entries
            .where((entry) => !ids.contains(entry.key))
            .map((entry) => entry.value)
            .toList();
    _parentAvailability.removeWhere((uid, _) => !ids.contains(uid));
    for (final draft in removed) {
      draft.dispose();
    }
    for (final driver in drivers) {
      _parentAvailability.putIfAbsent(
        driver.uid,
        () => _ParentAvailabilityDraft(
          availableFrom: _departureTime,
          enabled: true,
          label: '${driver.name} current location',
        ),
      );
    }
  }

  Future<void> _calculate() async {
    setState(() => _submitted = true);
    if (!_formKey.currentState!.validate()) return;
    if (_stops.isEmpty) {
      setState(() => _error = 'Add at least one pickup or drop-off stop.');
      return;
    }
    final selectedDrivers =
        _drivers
            .where((driver) => _parentAvailability[driver.uid]?.enabled == true)
            .toList();
    if (selectedDrivers.isEmpty) {
      setState(() => _error = 'Select at least one available parent.');
      return;
    }

    setState(() {
      _calculating = true;
      _error = null;
    });
    try {
      final parents =
          selectedDrivers.map((driver) {
            final availability = _parentAvailability[driver.uid]!;
            return LogisticsRouteParent(
              id: driver.uid,
              name: driver.name,
              role: roleLabels[driver.role] ?? driver.role.name,
              location: RouteCoordinate(
                lat: double.parse(availability.lat.text.trim()),
                lng: double.parse(availability.lng.text.trim()),
                label:
                    availability.label.text.trim().isEmpty
                        ? '${driver.name} current location'
                        : availability.label.text.trim(),
              ),
              availableFrom: availability.availableFrom,
              availableUntil: availability.availableUntil,
            );
          }).toList();
      final stops =
          _stops.asMap().entries.map((entry) {
            final draft = entry.value;
            return LogisticsRouteStop(
              id: 'local-stop-${entry.key + 1}',
              childId: draft.childId,
              childName: draft.childName,
              label: draft.label.text.trim(),
              location: RouteCoordinate(
                lat: double.parse(draft.lat.text.trim()),
                lng: double.parse(draft.lng.text.trim()),
                label: draft.label.text.trim(),
              ),
              deadline: draft.deadline,
              activityStartTime: draft.activityStartTime,
              serviceMinutes: draft.serviceMinutes,
            );
          }).toList();

      final plan = await ServiceScope.of(context).logisticsService.planRoute(
        availableParents: parents,
        stops: stops,
        departureTime: _departureTime,
        travelMode: _travelMode,
      );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _cachedPlan = plan;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  Future<void> _pickDepartureTime() async {
    final value = await _pickDateTime(_departureTime);
    if (value == null || !mounted) return;
    setState(() => _departureTime = value);
  }

  Future<void> _pickParentAvailability(
    FamilyMember driver, {
    required bool until,
  }) async {
    final draft = _parentAvailability[driver.uid];
    if (draft == null) return;
    final current =
        until
            ? draft.availableUntil ?? draft.availableFrom
            : draft.availableFrom;
    final value = await _pickDateTime(current);
    if (value == null || !mounted) return;
    setState(() {
      if (until) {
        draft.availableUntil = value;
      } else {
        draft.availableFrom = value;
      }
    });
  }

  Future<void> _pickStopTime(_StopDraft stop, bool activityTime) async {
    final current =
        activityTime ? stop.activityStartTime ?? stop.deadline : stop.deadline;
    final value = await _pickDateTime(current);
    if (value == null || !mounted) return;
    setState(() {
      if (activityTime) {
        stop.activityStartTime = value;
      } else {
        stop.deadline = value;
      }
    });
  }

  Future<DateTime?> _pickDateTime(DateTime current) async {
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickParentPoint(FamilyMember driver) async {
    final draft = _parentAvailability[driver.uid];
    if (draft == null) return;
    final point = await _openMapPointPicker(
      title: '${driver.name} location',
      labelPrefix: driver.name,
      initial: _coordinateFromFields(
        label: draft.label.text,
        lat: draft.lat.text,
        lng: draft.lng.text,
      ),
    );
    if (point == null || !mounted) return;
    setState(() {
      draft.label.text = point.label;
      draft.lat.text = point.latText;
      draft.lng.text = point.lngText;
      draft.accuracyMeters = null;
      draft.locationUpdatedAt = DateTime.now();
    });
  }

  Future<void> _useCurrentLocation(FamilyMember driver) async {
    final draft = _parentAvailability[driver.uid];
    if (draft == null) return;

    setState(() {
      draft.locating = true;
      _error = null;
    });
    try {
      final location = await _locationService.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        draft.label.text = '${driver.name} live GPS';
        draft.lat.text = location.lat.toStringAsFixed(6);
        draft.lng.text = location.lng.toStringAsFixed(6);
        draft.accuracyMeters = location.accuracyMeters;
        draft.locationUpdatedAt = location.timestamp ?? DateTime.now();
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _error =
                'Could not get current GPS location. Check location permission and device GPS.',
      );
    } finally {
      if (mounted) {
        setState(() {
          draft.locating = false;
        });
      }
    }
  }

  Future<void> _pickStopPoint(_StopDraft stop) async {
    final point = await _openMapPointPicker(
      title: 'Pickup / drop-off point',
      labelPrefix: stop.childName.isEmpty ? 'Stop' : stop.childName,
      initial: _coordinateFromFields(
        label: stop.label.text,
        lat: stop.lat.text,
        lng: stop.lng.text,
      ),
    );
    if (point == null || !mounted) return;
    setState(() {
      stop.label.text = point.label;
      stop.lat.text = point.latText;
      stop.lng.text = point.lngText;
    });
  }

  Future<_PickedMapPoint?> _openMapPointPicker({
    required String title,
    required String labelPrefix,
    RouteCoordinate? initial,
  }) {
    return showModalBottomSheet<_PickedMapPoint>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (_) => _MapPointPickerSheet(
            title: title,
            labelPrefix: labelPrefix,
            initial: initial,
          ),
    );
  }

  RouteCoordinate? _coordinateFromFields({
    required String label,
    required String lat,
    required String lng,
  }) {
    final parsedLat = double.tryParse(lat.trim());
    final parsedLng = double.tryParse(lng.trim());
    if (parsedLat == null || parsedLng == null) return null;
    return RouteCoordinate(
      lat: parsedLat,
      lng: parsedLng,
      label: label.trim().isEmpty ? 'Selected point' : label.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canManage = ServiceScope.of(
      context,
    ).roles.can(Permission.managePickupRoutes);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Logistics'),
        actions: const [GlobalAppBarActions()],
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                onRefresh: _load,
                child: Form(
                  key: _formKey,
                  autovalidateMode:
                      _submitted
                          ? AutovalidateMode.onUserInteraction
                          : AutovalidateMode.disabled,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      _PlannerHero(
                        plan: _plan,
                        draftStops: _stops,
                        startCoordinate: _previewStartCoordinate,
                        driverName:
                            _plan?.selectedParent.name ?? _enabledDriverNames,
                        travelMode: _plan?.travelMode ?? _travelMode,
                        canManage: canManage,
                        calculating: _calculating,
                        onTravelModeChanged:
                            (mode) => setState(() {
                              _travelMode = mode;
                              _plan = null;
                            }),
                        onCalculate: _calculate,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        _Notice(message: _error!, isError: true),
                      ],
                      const SizedBox(height: 14),
                      _Section(
                        title: 'Parent availability',
                        child: Column(
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Each parent marks when they are free. Planner compares everyone and picks the fastest parent who can make all deadlines.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (final driver in _drivers)
                              _ParentAvailabilityTile(
                                driver: driver,
                                draft: _parentAvailability[driver.uid]!,
                                canManage: canManage,
                                canUseGps:
                                    ServiceScope.of(
                                      context,
                                    ).roles.currentMember?.uid ==
                                    driver.uid,
                                onEnabledChanged:
                                    (enabled) => setState(
                                      () =>
                                          _parentAvailability[driver.uid]!
                                              .enabled = enabled,
                                    ),
                                onPickFrom:
                                    () => _pickParentAvailability(
                                      driver,
                                      until: false,
                                    ),
                                onPickUntil:
                                    () => _pickParentAvailability(
                                      driver,
                                      until: true,
                                    ),
                                onClearUntil:
                                    () => setState(
                                      () =>
                                          _parentAvailability[driver.uid]!
                                              .availableUntil = null,
                                    ),
                                onPickPoint: () => _pickParentPoint(driver),
                                onUseGps: () => _useCurrentLocation(driver),
                              ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _pickDepartureTime,
                              icon: const Icon(Icons.schedule),
                              label: Text(
                                'Leave at ${DateFormat('MMM d, HH:mm').format(_departureTime)}',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _Section(
                        title: 'Pickup / drop-off stops',
                        trailing: IconButton(
                          tooltip: 'Add stop',
                          onPressed: canManage ? () => _addStop() : null,
                          icon: const Icon(Icons.add_location_alt_outlined),
                        ),
                        child: Column(
                          children: [
                            if (_stops.isEmpty)
                              _EmptyStops(
                                canManage: canManage,
                                onAdd: () => _addStop(),
                              )
                            else
                              for (var i = 0; i < _stops.length; i++)
                                _StopEditor(
                                  index: i,
                                  stop: _stops[i],
                                  children: _children,
                                  canManage: canManage,
                                  onPickMap: () => _pickStopPoint(_stops[i]),
                                  onPickDeadline:
                                      () => _pickStopTime(_stops[i], false),
                                  onPickActivity:
                                      () => _pickStopTime(_stops[i], true),
                                  onRemove:
                                      _stops.length == 1
                                          ? null
                                          : () => _removeStop(i),
                                ),
                          ],
                        ),
                      ),
                      if (_plan != null) ...[
                        const SizedBox(height: 18),
                        _RouteResult(plan: _plan!),
                      ],
                      if (_cachedPlan != null) ...[
                        const SizedBox(height: 18),
                        _OfflineCard(plan: _cachedPlan!),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        'Travel times are estimates. Keep parent judgment first for safety-critical pickups.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
    );
  }

  String get _enabledDriverNames {
    final enabled =
        _drivers
            .where((driver) => _parentAvailability[driver.uid]?.enabled == true)
            .map((driver) => driver.name)
            .toList();
    if (enabled.isEmpty) return 'Parents';
    if (enabled.length == 1) return enabled.first;
    return '${enabled.length} parents';
  }

  RouteCoordinate? get _previewStartCoordinate {
    for (final driver in _drivers) {
      final draft = _parentAvailability[driver.uid];
      if (draft == null || !draft.enabled) continue;
      return _coordinateFromFields(
        label: draft.label.text,
        lat: draft.lat.text,
        lng: draft.lng.text,
      );
    }
    return null;
  }
}

class _StopDraft {
  int? childId;
  String childName;
  final TextEditingController label;
  final TextEditingController lat;
  final TextEditingController lng;
  DateTime deadline;
  DateTime? activityStartTime;
  int serviceMinutes = 5;

  _StopDraft({
    required this.childId,
    required this.childName,
    required String label,
    required String lat,
    required String lng,
    required this.deadline,
    this.activityStartTime,
  }) : label = TextEditingController(text: label),
       lat = TextEditingController(text: lat),
       lng = TextEditingController(text: lng);

  void dispose() {
    label.dispose();
    lat.dispose();
    lng.dispose();
  }
}

class _ParentAvailabilityDraft {
  bool enabled;
  DateTime availableFrom;
  DateTime? availableUntil;
  final TextEditingController label;
  final TextEditingController lat;
  final TextEditingController lng;
  double? accuracyMeters;
  DateTime? locationUpdatedAt;
  bool locating = false;

  _ParentAvailabilityDraft({
    required this.availableFrom,
    this.enabled = true,
    String label = '',
    String lat = '',
    String lng = '',
  }) : label = TextEditingController(text: label),
       lat = TextEditingController(text: lat),
       lng = TextEditingController(text: lng);

  void dispose() {
    label.dispose();
    lat.dispose();
    lng.dispose();
  }
}

class _ParentAvailabilityTile extends StatelessWidget {
  final FamilyMember driver;
  final _ParentAvailabilityDraft draft;
  final bool canManage;
  final bool canUseGps;
  final ValueChanged<bool> onEnabledChanged;
  final VoidCallback onPickFrom;
  final VoidCallback onPickUntil;
  final VoidCallback onClearUntil;
  final VoidCallback onPickPoint;
  final VoidCallback onUseGps;

  const _ParentAvailabilityTile({
    required this.driver,
    required this.draft,
    required this.canManage,
    required this.canUseGps,
    required this.onEnabledChanged,
    required this.onPickFrom,
    required this.onPickUntil,
    required this.onClearUntil,
    required this.onPickPoint,
    required this.onUseGps,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final conflict =
        draft.availableUntil != null &&
        draft.availableUntil!.isBefore(draft.availableFrom);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            draft.enabled
                ? scheme.primaryContainer.withValues(alpha: 0.28)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: conflict ? scheme.error : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                child: Text(
                  driver.name.isEmpty ? '?' : driver.name[0].toUpperCase(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      driver.name,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(roleLabels[driver.role] ?? driver.role.name),
                  ],
                ),
              ),
              Switch(
                value: draft.enabled,
                onChanged: canManage ? onEnabledChanged : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: canManage && draft.enabled ? onPickFrom : null,
                icon: const Icon(Icons.schedule),
                label: Text(
                  'Free from ${DateFormat('HH:mm').format(draft.availableFrom)}',
                ),
              ),
              OutlinedButton.icon(
                onPressed: canManage && draft.enabled ? onPickUntil : null,
                icon: const Icon(Icons.event_busy_outlined),
                label: Text(
                  draft.availableUntil == null
                      ? 'Until optional'
                      : 'Until ${DateFormat('HH:mm').format(draft.availableUntil!)}',
                ),
              ),
              if (draft.availableUntil != null)
                IconButton(
                  tooltip: 'Clear until time',
                  onPressed: canManage && draft.enabled ? onClearUntil : null,
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed:
                    canUseGps && draft.enabled && !draft.locating
                        ? onUseGps
                        : null,
                icon:
                    draft.locating
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.my_location),
                label: Text(
                  draft.locating
                      ? 'Getting GPS...'
                      : canUseGps
                      ? 'Use my GPS'
                      : 'GPS from their phone',
                ),
              ),
              OutlinedButton.icon(
                onPressed: canManage && draft.enabled ? onPickPoint : null,
                icon: const Icon(Icons.map_outlined),
                label: const Text('Pick on map'),
              ),
              if (draft.locationUpdatedAt != null)
                _SmallStatusPill(
                  icon: Icons.gps_fixed,
                  label:
                      draft.accuracyMeters == null
                          ? 'Location set'
                          : 'GPS ±${draft.accuracyMeters!.round()} m',
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: draft.label,
            enabled: canManage && draft.enabled,
            decoration: const InputDecoration(
              labelText: 'Current location label',
              prefixIcon: Icon(Icons.place_outlined),
            ),
            validator:
                (value) =>
                    draft.enabled && (value == null || value.trim().isEmpty)
                        ? 'Required'
                        : null,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: draft.lat,
                  enabled: canManage && draft.enabled,
                  decoration: const InputDecoration(labelText: 'Lat'),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (!draft.enabled) return null;
                    if (value == null || value.trim().isEmpty) return 'Req.';
                    return double.tryParse(value.trim()) == null
                        ? 'Invalid'
                        : null;
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: draft.lng,
                  enabled: canManage && draft.enabled,
                  decoration: const InputDecoration(labelText: 'Lng'),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (!draft.enabled) return null;
                    if (value == null || value.trim().isEmpty) return 'Req.';
                    return double.tryParse(value.trim()) == null
                        ? 'Invalid'
                        : null;
                  },
                ),
              ),
            ],
          ),
          if (conflict) ...[
            const SizedBox(height: 6),
            Text(
              'Availability conflict: until time is before free-from time.',
              style: TextStyle(
                color: scheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlannerHero extends StatelessWidget {
  static const _fallbackCenter = gmaps.LatLng(51.1694, 71.4491);

  final LogisticsRoutePlan? plan;
  final List<_StopDraft> draftStops;
  final RouteCoordinate? startCoordinate;
  final String driverName;
  final String travelMode;
  final bool canManage;
  final bool calculating;
  final ValueChanged<String> onTravelModeChanged;
  final VoidCallback onCalculate;

  const _PlannerHero({
    required this.plan,
    required this.draftStops,
    required this.startCoordinate,
    required this.driverName,
    required this.travelMode,
    required this.canManage,
    required this.calculating,
    required this.onTravelModeChanged,
    required this.onCalculate,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final routeKm =
        plan == null ? null : (plan!.totalDistanceMeters / 1000).clamp(0, 999);
    final selectedMinutes = plan?.totalDurationMinutes;
    final carMinutes = travelMode == 'driving' ? selectedMinutes : null;
    final bikeMinutes = travelMode == 'bicycling' ? selectedMinutes : null;
    final walkMinutes = travelMode == 'walking' ? selectedMinutes : null;
    final accent = plan?.canMakeIt == false ? scheme.error : Colors.orange;
    final mapPoints = _routePoints();
    final linePoints = _linePoints(mapPoints);

    return Container(
      height: 456,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            bottom: 184,
            child: gmaps.GoogleMap(
              key: ValueKey(
                _mapKey(linePoints.isEmpty ? mapPoints : linePoints),
              ),
              initialCameraPosition: gmaps.CameraPosition(
                target: _centerFor(linePoints.isEmpty ? mapPoints : linePoints),
                zoom: _zoomFor(linePoints.isEmpty ? mapPoints : linePoints),
              ),
              markers: _markersFor(mapPoints),
              polylines: _polylinesFor(linePoints),
              compassEnabled: false,
              mapToolbarEnabled: false,
              myLocationButtonEnabled: false,
              rotateGesturesEnabled: false,
              scrollGesturesEnabled: false,
              tiltGesturesEnabled: false,
              zoomControlsEnabled: false,
              zoomGesturesEnabled: false,
            ),
          ),
          Positioned(
            top: 14,
            left: 14,
            child: _MapPill(
              icon: Icons.wb_sunny_outlined,
              label: DateFormat('EEE, dd/MM').format(DateTime.now()),
            ),
          ),
          if (plan != null)
            Positioned(
              top: 52,
              left: 14,
              child: _MapPill(
                icon:
                    plan!.directionsSource.toLowerCase() == 'google'
                        ? Icons.alt_route
                        : Icons.linear_scale,
                label:
                    plan!.directionsSource.toLowerCase() == 'google'
                        ? 'Road route'
                        : 'Straight preview',
              ),
            ),
          Positioned(
            top: 14,
            right: 14,
            child: _RoundMapButton(icon: Icons.my_location),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    routeKm == null
                        ? 'Select route details'
                        : '${routeKm.toStringAsFixed(1)} km from you',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _ModeCard(
                          icon: Icons.directions_walk,
                          title: 'Walk',
                          subtitle: 'Walking route',
                          minutes: walkMinutes,
                          selected: travelMode == 'walking',
                          onTap:
                              canManage
                                  ? () => onTravelModeChanged('walking')
                                  : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ModeCard(
                          icon: Icons.directions_car_filled,
                          title: 'Family car',
                          subtitle: driverName,
                          minutes: carMinutes,
                          selected: travelMode == 'driving',
                          onTap:
                              canManage
                                  ? () => onTravelModeChanged('driving')
                                  : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ModeCard(
                          icon: Icons.pedal_bike,
                          title: 'Bike',
                          subtitle: 'Bicycle route',
                          minutes: bikeMinutes,
                          selected: travelMode == 'bicycling',
                          onTap:
                              canManage
                                  ? () => onTravelModeChanged('bicycling')
                                  : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: canManage && !calculating ? onCalculate : null,
                      icon:
                          calculating
                              ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : const Icon(Icons.route_outlined),
                      label: Text(
                        plan == null ? 'Build route' : 'Update directions',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<RouteCoordinate> _routePoints() {
    if (plan != null) {
      return [
        plan!.selectedParent.location,
        ...plan!.routeOrder.map((stop) => stop.location),
      ];
    }

    final points = <RouteCoordinate>[];
    if (startCoordinate != null) points.add(startCoordinate!);
    for (final draft in draftStops) {
      final lat = double.tryParse(draft.lat.text.trim());
      final lng = double.tryParse(draft.lng.text.trim());
      if (lat != null && lng != null) {
        final label = draft.label.text.trim();
        points.add(
          RouteCoordinate(
            lat: lat,
            lng: lng,
            label: label.isEmpty ? draft.childName : label,
          ),
        );
      }
    }
    return points;
  }

  List<RouteCoordinate> _linePoints(List<RouteCoordinate> fallbackPoints) {
    if (plan?.routePolyline.isNotEmpty == true) {
      return plan!.routePolyline;
    }
    return fallbackPoints;
  }

  String _mapKey(List<RouteCoordinate> points) {
    if (points.isEmpty) return 'empty';
    return points
        .map(
          (point) =>
              '${point.lat.toStringAsFixed(4)},${point.lng.toStringAsFixed(4)}',
        )
        .join('|');
  }

  gmaps.LatLng _centerFor(List<RouteCoordinate> points) {
    if (points.isEmpty) return _fallbackCenter;
    final lat =
        points.map((point) => point.lat).reduce((a, b) => a + b) /
        points.length;
    final lng =
        points.map((point) => point.lng).reduce((a, b) => a + b) /
        points.length;
    return gmaps.LatLng(lat, lng);
  }

  double _zoomFor(List<RouteCoordinate> points) {
    if (points.isEmpty) return 11.2;
    if (points.length == 1) return 14.2;

    final latitudes = points.map((point) => point.lat);
    final longitudes = points.map((point) => point.lng);
    final latSpread = latitudes.reduce(math.max) - latitudes.reduce(math.min);
    final lngSpread = longitudes.reduce(math.max) - longitudes.reduce(math.min);
    final spread = math.max(latSpread.abs(), lngSpread.abs());
    if (spread < 0.015) return 14;
    if (spread < 0.04) return 12.8;
    if (spread < 0.09) return 11.6;
    return 10.2;
  }

  Set<gmaps.Marker> _markersFor(List<RouteCoordinate> points) {
    final markers = <gmaps.Marker>{};
    if (points.isEmpty) return markers;

    markers.add(
      gmaps.Marker(
        markerId: const gmaps.MarkerId('route-start'),
        position: _latLng(points.first),
        infoWindow: gmaps.InfoWindow(
          title: plan?.selectedParent.name ?? driverName,
          snippet: points.first.label,
        ),
        icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
          gmaps.BitmapDescriptor.hueOrange,
        ),
      ),
    );

    for (var i = 1; i < points.length; i++) {
      markers.add(
        gmaps.Marker(
          markerId: gmaps.MarkerId('route-stop-$i'),
          position: _latLng(points[i]),
          infoWindow: gmaps.InfoWindow(
            title: 'Stop $i',
            snippet: points[i].label,
          ),
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
            plan?.canMakeIt == false
                ? gmaps.BitmapDescriptor.hueRed
                : gmaps.BitmapDescriptor.hueAzure,
          ),
        ),
      );
    }
    return markers;
  }

  Set<gmaps.Polyline> _polylinesFor(List<RouteCoordinate> points) {
    if (points.length < 2) return {};
    return {
      gmaps.Polyline(
        polylineId: const gmaps.PolylineId('pickup-route'),
        points: points.map(_latLng).toList(),
        color: plan?.canMakeIt == false ? Colors.redAccent : Colors.orange,
        width: 5,
        geodesic: false,
      ),
    };
  }

  gmaps.LatLng _latLng(RouteCoordinate coordinate) =>
      gmaps.LatLng(coordinate.lat, coordinate.lng);
}

class _MapPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MapPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: Colors.orange),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _RoundMapButton extends StatelessWidget {
  final IconData icon;

  const _RoundMapButton({required this.icon});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Icon(icon, size: 20, color: Colors.black87),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final int? minutes;
  final bool selected;
  final VoidCallback? onTap;

  const _ModeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.minutes,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? Colors.orange : const Color(0xFFFFF5E7);
    final fg = selected ? Colors.white : Colors.black87;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        height: 108,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          boxShadow:
              selected
                  ? [
                    BoxShadow(
                      color: Colors.orange.withValues(alpha: 0.24),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ]
                  : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: fg, size: 20),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg.withValues(alpha: 0.72), fontSize: 10),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color:
                    selected
                        ? Colors.white.withValues(alpha: 0.22)
                        : Colors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule, size: 12, color: fg),
                  const SizedBox(width: 4),
                  Text(
                    minutes == null ? '--' : '${minutes}m',
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyStops extends StatelessWidget {
  final bool canManage;
  final VoidCallback onAdd;

  const _EmptyStops({required this.canManage, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(
            Icons.add_location_alt_outlined,
            color: scheme.primary,
            size: 34,
          ),
          const SizedBox(height: 8),
          Text(
            'No stops selected',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: canManage ? onAdd : null,
            icon: const Icon(Icons.add),
            label: const Text('Add first stop'),
          ),
        ],
      ),
    );
  }
}

class _PickedMapPoint {
  final RouteCoordinate coordinate;
  final String label;

  const _PickedMapPoint({required this.coordinate, required this.label});

  String get latText => coordinate.lat.toStringAsFixed(6);
  String get lngText => coordinate.lng.toStringAsFixed(6);
}

class _MapPointPickerSheet extends StatefulWidget {
  final String title;
  final String labelPrefix;
  final RouteCoordinate? initial;

  const _MapPointPickerSheet({
    required this.title,
    required this.labelPrefix,
    this.initial,
  });

  @override
  State<_MapPointPickerSheet> createState() => _MapPointPickerSheetState();
}

class _MapPointPickerSheetState extends State<_MapPointPickerSheet> {
  static const _fallbackTarget = gmaps.LatLng(51.1694, 71.4491);

  late final TextEditingController _label;
  RouteCoordinate? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
    _label = TextEditingController(
      text: widget.initial?.label ?? '${widget.labelPrefix} point',
    );
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, bottom + 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 320,
              width: double.infinity,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: gmaps.GoogleMap(
                      key: ValueKey(_selectedKey),
                      initialCameraPosition: gmaps.CameraPosition(
                        target: _initialTarget,
                        zoom: _selected == null ? 12.4 : 15,
                      ),
                      markers: _pickerMarkers(),
                      onTap: _select,
                      compassEnabled: false,
                      mapToolbarEnabled: false,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: _MapPill(
                      icon: Icons.touch_app_outlined,
                      label: 'Tap map to choose',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _label,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Location label',
              prefixIcon: Icon(Icons.edit_location_alt_outlined),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _CoordinatePreview(
                  label: 'Lat',
                  value: _selected?.lat.toStringAsFixed(6) ?? '--',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CoordinatePreview(
                  label: 'Lng',
                  value: _selected?.lng.toStringAsFixed(6) ?? '--',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _selected == null ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text('Use this point'),
            ),
          ),
        ],
      ),
    );
  }

  String get _selectedKey {
    final selected = _selected;
    if (selected == null) return 'empty';
    return '${selected.lat.toStringAsFixed(5)},${selected.lng.toStringAsFixed(5)}';
  }

  gmaps.LatLng get _initialTarget {
    final selected = _selected;
    if (selected == null) return _fallbackTarget;
    return gmaps.LatLng(selected.lat, selected.lng);
  }

  Set<gmaps.Marker> _pickerMarkers() {
    final selected = _selected;
    if (selected == null) return {};
    return {
      gmaps.Marker(
        markerId: const gmaps.MarkerId('selected-point'),
        position: gmaps.LatLng(selected.lat, selected.lng),
        infoWindow: gmaps.InfoWindow(
          title:
              _label.text.trim().isEmpty
                  ? '${widget.labelPrefix} point'
                  : _label.text.trim(),
          snippet:
              '${selected.lat.toStringAsFixed(6)}, ${selected.lng.toStringAsFixed(6)}',
        ),
        icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
          gmaps.BitmapDescriptor.hueOrange,
        ),
      ),
    };
  }

  void _select(gmaps.LatLng point) {
    setState(() {
      _selected = RouteCoordinate(
        lat: point.latitude,
        lng: point.longitude,
        label: _label.text.trim(),
      );
      if (_label.text.trim().isEmpty ||
          _label.text.trim() == '${widget.labelPrefix} point') {
        _label.text =
            '${widget.labelPrefix} ${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}';
      }
    });
  }

  void _save() {
    final selected = _selected;
    if (selected == null) return;
    final label =
        _label.text.trim().isEmpty
            ? '${widget.labelPrefix} point'
            : _label.text.trim();
    Navigator.pop(
      context,
      _PickedMapPoint(
        coordinate: RouteCoordinate(
          lat: selected.lat,
          lng: selected.lng,
          label: label,
        ),
        label: label,
      ),
    );
  }
}

class _CoordinatePreview extends StatelessWidget {
  final String label;
  final String value;

  const _CoordinatePreview({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _Section({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _StopEditor extends StatelessWidget {
  final int index;
  final _StopDraft stop;
  final List<Child> children;
  final bool canManage;
  final VoidCallback onPickMap;
  final VoidCallback onPickDeadline;
  final VoidCallback onPickActivity;
  final VoidCallback? onRemove;

  const _StopEditor({
    required this.index,
    required this.stop,
    required this.children,
    required this.canManage,
    required this.onPickMap,
    required this.onPickDeadline,
    required this.onPickActivity,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: index == 0 ? 12 : 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  initialValue: stop.childId,
                  decoration: InputDecoration(labelText: 'Child ${index + 1}'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Family / shared'),
                    ),
                    ...children.map(
                      (child) => DropdownMenuItem<int?>(
                        value: child.id,
                        child: Text(child.name),
                      ),
                    ),
                  ],
                  onChanged:
                      canManage
                          ? (value) {
                            stop.childId = value;
                            stop.childName = 'Family';
                            for (final child in children) {
                              if (child.id == value) {
                                stop.childName = child.name;
                                break;
                              }
                            }
                          }
                          : null,
                ),
              ),
              IconButton(
                tooltip: 'Remove stop',
                onPressed: canManage ? onRemove : null,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: canManage ? onPickMap : null,
              icon: const Icon(Icons.map_outlined),
              label: const Text('Choose point on map'),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: stop.label,
            decoration: const InputDecoration(
              labelText: 'Pickup / drop-off location',
              prefixIcon: Icon(Icons.place_outlined),
            ),
            validator:
                (value) =>
                    value == null || value.trim().isEmpty ? 'Required' : null,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: stop.lat,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Lat'),
                  validator:
                      (value) =>
                          double.tryParse(value?.trim() ?? '') == null
                              ? 'Invalid'
                              : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: stop.lng,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Lng'),
                  validator:
                      (value) =>
                          double.tryParse(value?.trim() ?? '') == null
                              ? 'Invalid'
                              : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: canManage ? onPickDeadline : null,
                icon: const Icon(Icons.timer_outlined),
                label: Text(
                  'Deadline ${DateFormat('MMM d, HH:mm').format(stop.deadline)}',
                ),
              ),
              OutlinedButton.icon(
                onPressed: canManage ? onPickActivity : null,
                icon: const Icon(Icons.event_available_outlined),
                label: Text(
                  stop.activityStartTime == null
                      ? 'Activity time'
                      : 'Activity ${DateFormat('MMM d, HH:mm').format(stop.activityStartTime!)}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RouteResult extends StatelessWidget {
  final LogisticsRoutePlan plan;

  const _RouteResult({required this.plan});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visibleWarnings =
        plan.warnings
            .where((warning) => !_isLateArrivalWarning(warning))
            .map(_friendlyRouteWarning)
            .where((warning) => warning.isNotEmpty)
            .toSet()
            .toList();
    return _Section(
      title: 'Optimized route',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RecommendedParentCard(plan: plan),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: const Icon(Icons.person_pin_circle, size: 16),
                label: Text(plan.selectedParent.name),
              ),
              Chip(
                avatar: const Icon(Icons.schedule, size: 16),
                label: Text(_formatDurationMinutes(plan.totalDurationMinutes)),
              ),
              Chip(
                avatar: const Icon(Icons.map_outlined, size: 16),
                label: Text(_matrixSourceLabel(plan.matrixSource)),
              ),
              Chip(
                avatar: const Icon(Icons.alt_route, size: 16),
                label: Text(_directionsSourceLabel(plan.directionsSource)),
              ),
              Chip(
                avatar: Icon(_travelModeIcon(plan.travelMode), size: 16),
                label: Text(_travelModeLabel(plan.travelMode)),
              ),
            ],
          ),
          if (plan.parentEvaluations.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ParentComparison(evaluations: plan.parentEvaluations),
          ],
          if (visibleWarnings.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final warning in visibleWarnings)
              _Notice(
                message: warning,
                isError: !_isMapsFallbackWarning(warning),
              ),
          ],
          const SizedBox(height: 10),
          for (var i = 0; i < plan.routeOrder.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor:
                    plan.routeOrder[i].isLate
                        ? scheme.errorContainer
                        : scheme.primaryContainer,
                child: Text('${i + 1}'),
              ),
              title: Text(_friendlyStopLabel(plan.routeOrder[i].label)),
              subtitle: Text(
                [
                  if (plan.routeOrder[i].childName.isNotEmpty)
                    plan.routeOrder[i].childName,
                  'ETA ${DateFormat('HH:mm').format(plan.routeOrder[i].eta)}',
                  if (plan.routeOrder[i].deadline != null)
                    'deadline ${DateFormat('HH:mm').format(plan.routeOrder[i].deadline!)}',
                ].join(' | '),
              ),
            ),
        ],
      ),
    );
  }
}

class _RecommendedParentCard extends StatelessWidget {
  final LogisticsRoutePlan plan;

  const _RecommendedParentCard({required this.plan});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final evaluation = _selectedEvaluation(plan);
    final canMakeIt = evaluation?.canMakeIt ?? plan.canMakeIt;
    final color = canMakeIt ? Colors.green : scheme.error;
    final title =
        canMakeIt
            ? 'Recommended pickup: ${plan.selectedParent.name}'
            : 'Closest option: ${plan.selectedParent.name}';
    final reason =
        canMakeIt
            ? 'Fastest available adult who can meet the deadline.'
            : 'No selected adult meets every deadline; this option has the smallest delay.';
    final etaText =
        plan.routeOrder.isEmpty
            ? null
            : 'First ETA ${DateFormat('HH:mm').format(plan.routeOrder.first.eta)}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            canMakeIt ? Icons.recommend_outlined : Icons.warning_amber_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(reason),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _SmallStatusPill(
                      icon: Icons.schedule,
                      label: _formatDurationMinutes(plan.totalDurationMinutes),
                      color: color,
                    ),
                    if (etaText != null)
                      _SmallStatusPill(
                        icon: Icons.flag_outlined,
                        label: etaText,
                        color: color,
                      ),
                    _SmallStatusPill(
                      icon: Icons.place_outlined,
                      label: plan.selectedParent.location.label,
                      color: color,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ParentRouteEvaluation? _selectedEvaluation(LogisticsRoutePlan plan) {
    for (final evaluation in plan.parentEvaluations) {
      if (evaluation.parent.id == plan.selectedParent.id) {
        return evaluation;
      }
    }
    return null;
  }
}

class _ParentComparison extends StatelessWidget {
  final List<ParentRouteEvaluation> evaluations;

  const _ParentComparison({required this.evaluations});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Parent comparison',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        for (final evaluation in evaluations)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color:
                  evaluation.canMakeIt
                      ? Colors.green.withValues(alpha: 0.08)
                      : scheme.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color:
                    evaluation.canMakeIt
                        ? Colors.green.withValues(alpha: 0.28)
                        : scheme.error.withValues(alpha: 0.28),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      evaluation.canMakeIt
                          ? Icons.check_circle
                          : Icons.warning_rounded,
                      color: evaluation.canMakeIt ? Colors.green : scheme.error,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        evaluation.parent.name,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    if (evaluation.isFastest)
                      const _SmallStatusPill(
                        icon: Icons.flash_on,
                        label: 'Fastest',
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    evaluation.canMakeIt ? 'Can make it' : 'Timing conflict',
                    _formatDurationMinutes(evaluation.totalDurationMinutes),
                    'free ${DateFormat('HH:mm').format(evaluation.startsAt)}',
                    'ends ${DateFormat('HH:mm').format(evaluation.endsAt)}',
                  ].join(' | '),
                ),
                if (evaluation.warnings.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  for (final warning in evaluation.warnings)
                    Builder(
                      builder: (context) {
                        final friendly = _friendlyRouteWarning(warning);
                        if (friendly.isEmpty) return const SizedBox.shrink();
                        return Text(
                          friendly,
                          style: TextStyle(
                            color: scheme.error,
                            fontWeight: FontWeight.w700,
                          ),
                        );
                      },
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

String _matrixSourceLabel(String source) {
  switch (source.toLowerCase()) {
    case 'google':
      return 'Google travel times';
    case 'mock':
    case 'offline_mock':
      return 'Estimated travel times';
    default:
      return source;
  }
}

String _directionsSourceLabel(String source) {
  switch (source.toLowerCase()) {
    case 'google':
      return 'Google route shape';
    case 'mock':
    case 'offline_mock':
      return 'Straight route preview';
    default:
      return source;
  }
}

IconData _travelModeIcon(String mode) {
  switch (mode) {
    case 'walking':
      return Icons.directions_walk;
    case 'bicycling':
      return Icons.pedal_bike;
    default:
      return Icons.directions_car_filled;
  }
}

String _travelModeLabel(String mode) {
  switch (mode) {
    case 'walking':
      return 'Walking';
    case 'bicycling':
      return 'Bike';
    default:
      return 'Car';
  }
}

bool _isMapsFallbackWarning(String warning) {
  final normalized = warning.toLowerCase();
  return normalized.contains('google maps travel times unavailable') ||
      normalized.contains('road/path preview unavailable') ||
      normalized.contains('backend route service is unavailable') ||
      normalized.contains('route service is unavailable');
}

bool _isLateArrivalWarning(String warning) {
  return RegExp(r'^.+: arrival is \d+ min late\.$').hasMatch(warning) ||
      RegExp(
        r'^.+ cannot make .+: ETA \d{2}:\d{2} is \d+ min late\.$',
      ).hasMatch(warning);
}

String _friendlyRouteWarning(String warning) {
  if (warning.contains('Backend route service is unavailable')) {
    return 'Route service is unavailable; showing an offline estimate.';
  }
  if (warning.contains('Maps API unavailable')) {
    return 'Google Maps travel times unavailable; using an estimated route.';
  }
  if (warning.contains('Directions API unavailable')) {
    return 'Road/path preview unavailable; showing a straight route preview.';
  }

  final lateMatch = RegExp(
    r'^(.+): arrival is (\d+) min late\.$',
  ).firstMatch(warning);
  if (lateMatch != null) {
    final rawLabel = lateMatch.group(1)!.trim();
    final minutes = int.tryParse(lateMatch.group(2)!);
    final label = _friendlyStopLabel(rawLabel);
    final lateBy =
        minutes == null
            ? '${lateMatch.group(2)!} min'
            : _formatDurationMinutes(minutes);
    return '$label: arrival is $lateBy late.';
  }

  final cannotMakeMatch = RegExp(
    r'^(.+) cannot make (.+): ETA (\d{2}:\d{2}) is (\d+) min late\.$',
  ).firstMatch(warning);
  if (cannotMakeMatch != null) {
    final parent = cannotMakeMatch.group(1)!.trim();
    final stop = _friendlyStopLabel(cannotMakeMatch.group(2)!.trim());
    final eta = cannotMakeMatch.group(3)!;
    final minutes = int.tryParse(cannotMakeMatch.group(4)!);
    final lateBy =
        minutes == null
            ? '${cannotMakeMatch.group(4)!} min'
            : _formatDurationMinutes(minutes);
    return '$parent cannot make $stop: ETA $eta is $lateBy late.';
  }

  return warning;
}

String _friendlyStopLabel(String label) {
  final trimmed = label.trim();
  if (trimmed.isEmpty) return 'Stop';
  final coordinatePattern = RegExp(r'-?\d+(\.\d+)?,\s*-?\d+(\.\d+)?');
  if (RegExp(r'^Family\s+-?\d+(\.\d+)?,\s*-?\d+(\.\d+)?$').hasMatch(trimmed)) {
    return 'Family stop';
  }
  if (coordinatePattern.hasMatch(trimmed) && trimmed.length < 40) {
    return 'Stop';
  }
  return trimmed;
}

String _formatDurationMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours < 24) {
    return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
  }
  final days = hours ~/ 24;
  final dayHours = hours % 24;
  if (dayHours == 0 && rest == 0) return '${days}d';
  if (rest == 0) return '${days}d ${dayHours}h';
  return '${days}d ${dayHours}h ${rest}m';
}

class _SmallStatusPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _SmallStatusPill({
    required this.icon,
    required this.label,
    this.color = Colors.green,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineCard extends StatelessWidget {
  final LogisticsRoutePlan plan;

  const _OfflineCard({required this.plan});

  @override
  Widget build(BuildContext context) {
    final card = plan.offlineEmergencyCard;
    return _Section(
      title: 'Offline emergency route card',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            card.summary,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Generated ${DateFormat('MMM d, HH:mm').format(card.generatedAt)}',
          ),
          const SizedBox(height: 8),
          for (final stop in card.stops)
            Text(
              '${stop['order']}. ${_friendlyStopLabel(stop['label']?.toString() ?? '')} - ETA ${_formatIso(stop['eta'])}',
            ),
        ],
      ),
    );
  }

  String _formatIso(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return 'n/a';
    return DateFormat('HH:mm').format(date);
  }
}

class _Notice extends StatelessWidget {
  final String message;
  final bool isError;

  const _Notice({required this.message, this.isError = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isError ? scheme.error : Colors.orange;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Text(message, style: TextStyle(color: color)),
    );
  }
}

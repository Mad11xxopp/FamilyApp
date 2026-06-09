import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../core/constants.dart';
import '../models/child.dart';
import '../models/chore.dart';
import '../models/family_preference_profile.dart';
import '../models/notification_reminder.dart';
import '../services/service_locator.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'create_edit_chore_screen.dart';

class TodayProgressScreen extends StatefulWidget {
  const TodayProgressScreen({super.key});

  @override
  State<TodayProgressScreen> createState() => _TodayProgressScreenState();
}

class _TodayProgressScreenState extends State<TodayProgressScreen> {
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  List<Child> _children = [];
  List<Chore> _chores = [];
  Child? _currentChild;
  _ProgressTab _tab = _ProgressTab.pending;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final locator = ServiceScope.of(context);
      final member = locator.roles.currentMember;
      final familyId = member?.familyId;
      final children = await locator.childRepo.getVisibleForFamily(familyId);
      final childIds =
          children.map((child) => child.id).whereType<int>().toSet();

      final progressSource = await _dailyProgressSource(locator);
      if (progressSource != null) {
        await _ensureDailyProgress(
          locator,
          parentId: progressSource.id,
          uid: progressSource.uid,
          children: children,
        );
      }

      final Child? currentChild =
          member?.role == FamilyRole.child
              ? _findLinkedChild(children, member!.uid)
              : null;

      final List<Chore> chores;
      if (member?.role == FamilyRole.child) {
        chores =
            currentChild?.id == null
                ? <Chore>[]
                : await locator.choreService.getChoresForChild(
                  currentChild!.id!,
                );
      } else {
        final all = await locator.choreService.getAllChores();
        chores =
            all.where((chore) {
              if (chore.assignedToId == null) {
                return member == null || chore.parentId == member.id;
              }
              return childIds.contains(chore.assignedToId);
            }).toList();
      }

      chores.sort(_compareChores);
      final todayChores = chores.where(_isForToday).toList();

      if (!mounted) return;
      setState(() {
        _children = children;
        _currentChild = currentChild;
        _chores = todayChores;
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

  Future<({int id, String uid})?> _dailyProgressSource(
    ServiceLocator locator,
  ) async {
    final member = locator.roles.currentMember;
    if ((member?.role == FamilyRole.parent ||
            member?.role == FamilyRole.familyAdmin) &&
        member?.id != null) {
      return (id: member!.id!, uid: member.uid);
    }

    final familyId = member?.familyId;
    final members = await locator.roles.getAllMembers();
    final parents =
        members.where((candidate) {
          final isParent =
              candidate.role == FamilyRole.parent ||
              candidate.role == FamilyRole.familyAdmin;
          final sameFamily = familyId == null || candidate.familyId == familyId;
          return isParent && sameFamily && candidate.id != null;
        }).toList();

    for (final parent in parents) {
      final profile = await locator.recommendationService.loadProfile(
        parent.uid,
      );
      if (profile != null && profile.isComplete) {
        return (id: parent.id!, uid: parent.uid);
      }
    }
    return null;
  }

  Future<void> _ensureDailyProgress(
    ServiceLocator locator, {
    required int parentId,
    required String uid,
    required List<Child> children,
  }) async {
    final profile = await locator.recommendationService.loadProfile(uid);
    if (profile == null || !profile.isComplete) return;

    final allSuggestions = locator.recommendationService
        .starterSuggestionsForProfile(profile);
    final todaySuggestions = _buildTodaySuggestions(
      profile,
      allSuggestions,
      children.length,
    );
    if (todaySuggestions.isEmpty) return;

    final now = DateTime.now();
    final existing = await locator.choreService.getAllChores();
    final todayExisting =
        existing
            .where((chore) => chore.parentId == parentId && _isForToday(chore))
            .toList();
    final existingKeys =
        todayExisting
            .map((chore) => _taskKey(chore.title, chore.assignedToId, now))
            .toSet();
    final assignmentCounts = <int, int>{
      for (final child in children)
        if (child.id != null)
          child.id!:
              todayExisting
                  .where((chore) => chore.assignedToId == child.id)
                  .length,
    };

    for (final suggestion in todaySuggestions) {
      final child = _pickChildForSuggestion(
        suggestion,
        children,
        assignmentCounts,
      );
      final assignedToId = child?.id;
      final key = _taskKey(suggestion.title, assignedToId, now);
      if (existingKeys.contains(key)) continue;

      final dueDate = DateTime(
        now.year,
        now.month,
        now.day,
        suggestion.dueHour,
        suggestion.dueMinute,
      );
      await locator.choreService.createChore(
        parentId: parentId,
        assignedToId: assignedToId,
        title: suggestion.title,
        description:
            '${suggestion.description}\nSource: ${suggestion.theme}, ${suggestion.fitScore}% family fit.',
        frequency: suggestion.frequency,
        dueDate: dueDate.toIso8601String(),
        rewardAmount: suggestion.points.toDouble(),
      );

      existingKeys.add(key);
      if (assignedToId != null) {
        assignmentCounts[assignedToId] =
            (assignmentCounts[assignedToId] ?? 0) + 1;
      }
    }
  }

  List<FamilyStarterSuggestion> _buildTodaySuggestions(
    FamilyPreferenceProfile profile,
    List<FamilyStarterSuggestion> allSuggestions,
    int childCount,
  ) {
    if (allSuggestions.isEmpty) return const [];
    final todaySeed = _daySeed(DateTime.now());
    final targetCount =
        (childCount == 0 ? 5 : (childCount * 3).clamp(4, 10)).toInt();
    final acceptedIds = profile.starterSuggestionIds.toSet();
    final accepted =
        allSuggestions.where((item) => acceptedIds.contains(item.id)).toList();
    final primary =
        accepted.isEmpty ? allSuggestions.take(5).toList() : accepted;
    final rotatedPrimary = _rotate(primary, todaySeed);
    final selected =
        rotatedPrimary.take(min(targetCount, primary.length)).toList();
    final selectedIds = selected.map((item) => item.id).toSet();
    final similar =
        allSuggestions
            .where(
              (item) =>
                  !selectedIds.contains(item.id) &&
                  !acceptedIds.contains(item.id) &&
                  item.fitScore >= 28,
            )
            .toList();
    final room = max(0, targetCount - selected.length);
    return [...selected, ..._rotate(similar, todaySeed + 2).take(min(room, 3))];
  }

  List<T> _rotate<T>(List<T> items, int seed) {
    if (items.isEmpty) return items;
    final offset = seed % items.length;
    return [...items.skip(offset), ...items.take(offset)];
  }

  Child? _pickChildForSuggestion(
    FamilyStarterSuggestion suggestion,
    List<Child> children,
    Map<int, int> assignmentCounts,
  ) {
    final eligible =
        children
            .where(
              (child) =>
                  child.id != null &&
                  child.age >= suggestion.minAge &&
                  child.age <= suggestion.maxAge,
            )
            .toList();
    if (eligible.isEmpty) return null;
    eligible.sort((a, b) {
      final byLoad = (assignmentCounts[a.id] ?? 0).compareTo(
        assignmentCounts[b.id] ?? 0,
      );
      if (byLoad != 0) return byLoad;
      final aDistance = (a.age - suggestion.minAge).abs();
      final bDistance = (b.age - suggestion.minAge).abs();
      return aDistance.compareTo(bDistance);
    });
    return eligible.first;
  }

  Child? _findLinkedChild(List<Child> children, String uid) {
    for (final child in children) {
      if (child.linkedUserId == uid) return child;
    }
    return null;
  }

  int _compareChores(Chore a, Chore b) {
    final left = DateTime.tryParse(a.dueDate ?? '') ?? DateTime(9999);
    final right = DateTime.tryParse(b.dueDate ?? '') ?? DateTime(9999);
    final byDue = left.compareTo(right);
    if (byDue != 0) return byDue;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  bool _isForToday(Chore chore) {
    final now = DateTime.now();
    final due = DateTime.tryParse(chore.dueDate ?? '');
    final completed = DateTime.tryParse(chore.completedAt ?? '');
    return (due != null && _sameDay(due, now)) ||
        (completed != null && _sameDay(completed, now));
  }

  List<Chore> get _pending =>
      _chores.where((chore) => !chore.isCompleted).toList();

  List<Chore> get _approvals =>
      _chores.where((chore) => chore.proofPending).toList();

  List<Chore> get _completed =>
      _chores
          .where((chore) => chore.isCompleted && !chore.proofPending)
          .toList();

  List<Chore> get _visible {
    return switch (_tab) {
      _ProgressTab.pending => _pending,
      _ProgressTab.approvals => _approvals,
      _ProgressTab.completed => _completed,
    };
  }

  bool get _canCreate =>
      ServiceScope.of(context).roles.can(Permission.createChores);

  bool get _canManage => _canCreate;

  FamilyRole? get _role => ServiceScope.of(context).roles.currentRole;

  Future<void> _openCreate() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder:
            (_) => CreateEditChoreScreen(
              children: _children,
              initialDueDate: DateTime.now(),
            ),
      ),
    );
    if (result == true) {
      setState(() => _tab = _ProgressTab.pending);
      await _load();
    }
  }

  Future<void> _openEdit(Chore chore) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder:
            (_) => CreateEditChoreScreen(chore: chore, children: _children),
      ),
    );
    if (result == true) await _load();
  }

  Future<void> _delete(Chore chore) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete task?'),
            content: Text(chore.title),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    await ServiceScope.of(context).choreService.deleteChore(chore.id);
    await _load();
  }

  Future<void> _complete(Chore chore) async {
    if (chore.isCompleted) return;
    if (_role == FamilyRole.child) {
      await _submitProof(chore);
      return;
    }
    await ServiceScope.of(context).choreService.completeChore(chore.id);
    await _load();
  }

  Future<void> _submitProof(Chore chore) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Take proof photo'),
                  onTap: () => Navigator.pop(context, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from gallery'),
                  onTap: () => Navigator.pop(context, ImageSource.gallery),
                ),
              ],
            ),
          ),
    );
    if (source == null) return;

    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 72,
      maxWidth: 1600,
    );
    if (picked == null) return;

    final proofPath = await _storeProofPhoto(picked, chore.id);
    if (!mounted) return;
    final locator = ServiceScope.of(context);
    await locator.choreService.submitProof(
      choreId: chore.id,
      proofPhotoPath: proofPath,
    );
    await locator.pushNotificationService.sendFamilyNotification(
      title: 'Proof submitted',
      body: '${_currentChild?.name ?? 'Child'} finished "${chore.title}".',
      category: ReminderType.chore,
      sourceModule: 'chores',
      sourceId: chore.id,
    );
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Proof sent to parent for approval.')),
    );
  }

  Future<String> _storeProofPhoto(XFile picked, int choreId) async {
    final dir = await getApplicationDocumentsDirectory();
    final proofDir = Directory(
      '${dir.path}${Platform.pathSeparator}chore_proofs',
    );
    if (!await proofDir.exists()) {
      await proofDir.create(recursive: true);
    }
    final extension =
        picked.path.contains('.') ? picked.path.split('.').last : 'jpg';
    final safeExtension =
        extension.length > 5 ? 'jpg' : extension.replaceAll('/', '');
    final target =
        '${proofDir.path}${Platform.pathSeparator}chore_${choreId}_${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
    return File(picked.path).copy(target).then((file) => file.path);
  }

  Future<void> _approveProof(Chore chore) async {
    final locator = ServiceScope.of(context);
    final reviewerId = locator.roles.currentMember?.id;
    if (reviewerId == null) return;
    try {
      await locator.choreService.reviewProof(
        choreId: chore.id,
        approved: true,
        reviewedBy: reviewerId,
      );
      Object? rewardError;
      if (chore.rewardAmount > 0) {
        try {
          await locator.familyFinanceService.approveChoreReward(chore.id);
        } catch (error) {
          rewardError = error;
        }
      }
      await locator.pushNotificationService.sendFamilyNotification(
        title: 'Task approved',
        body:
            chore.rewardAmount > 0 && rewardError == null
                ? '${chore.title}: reward added to child wallet.'
                : '${chore.title}: proof approved.',
        category: ReminderType.allowance,
        sourceModule: 'chores',
        sourceId: chore.id,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            rewardError != null
                ? 'Proof approved, but reward was not paid: $rewardError'
                : chore.rewardAmount > 0
                ? 'Approved. Reward moved to child wallet.'
                : 'Proof approved.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not approve: $error')));
    }
  }

  Future<void> _rejectProof(Chore chore) async {
    final locator = ServiceScope.of(context);
    final reviewerId = locator.roles.currentMember?.id;
    if (reviewerId == null) return;
    try {
      await locator.choreService.reviewProof(
        choreId: chore.id,
        approved: false,
        reviewedBy: reviewerId,
      );
      await locator.pushNotificationService.sendFamilyNotification(
        title: 'Task needs another try',
        body: '"${chore.title}" was sent back for a new proof photo.',
        category: ReminderType.chore,
        sourceModule: 'chores',
        sourceId: chore.id,
      );
      setState(() => _tab = _ProgressTab.pending);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rejected. Child can submit a new proof.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not reject: $error')));
    }
  }

  void _showProof(Chore chore) {
    final path = chore.proofPhotoPath;
    if (path == null || path.isEmpty) return;
    showDialog<void>(
      context: context,
      builder:
          (_) => Dialog(
            insetPadding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          chore.title,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Image.file(
                    File(path),
                    fit: BoxFit.contain,
                    errorBuilder:
                        (_, __, ___) => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('Proof photo is not available locally.'),
                        ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Text(
                    _proofStatusLabel(chore),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
    );
  }

  Future<void> _reopen(Chore chore) async {
    if (!chore.isCompleted) return;
    await ServiceScope.of(context).choreService.uncompleteChore(chore.id);
    await _load();
  }

  Future<void> _completeAll(List<Chore> chores) async {
    if (_role == FamilyRole.child) return;
    final open = chores.where((chore) => !chore.isCompleted).toList();
    for (final chore in open) {
      await ServiceScope.of(context).choreService.completeChore(chore.id);
    }
    await _load();
  }

  bool _canComplete(Chore chore) {
    if (chore.isCompleted) return false;
    if (_role == FamilyRole.child) {
      return _currentChild?.id != null &&
          chore.assignedToId == _currentChild!.id;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Today\'s Progress'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
          const GlobalAppBarActions(),
        ],
      ),
      floatingActionButton:
          _canCreate
              ? FloatingActionButton(
                tooltip: 'Add task',
                onPressed: _openCreate,
                child: const Icon(Icons.add),
              )
              : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }

    final childrenById = {
      for (final child in _children)
        if (child.id != null) child.id!: child,
    };
    final visible = _visible;
    final groups = _groupByOwner(visible, childrenById);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          _ProgressHeader(
            pending: _pending.length,
            approvals: _approvals.length,
            completed: _completed.length,
          ),
          const SizedBox(height: 12),
          _FamilyPulseCard(
            chores: _chores,
            childrenById: childrenById,
            childMode: _role == FamilyRole.child,
          ),
          const SizedBox(height: 12),
          _ProgressTabs(
            selected: _tab,
            pending: _pending.length,
            approvals: _approvals.length,
            completed: _completed.length,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
          const SizedBox(height: 14),
          if (visible.isEmpty)
            _EmptyProgressState(tab: _tab)
          else
            for (final entry in groups.entries) ...[
              _ProgressGroupHeader(
                title: entry.key,
                count: entry.value.length,
                color: _groupColor(entry.key),
                showCompleteAll:
                    _tab == _ProgressTab.pending && _role != FamilyRole.child,
                onCompleteAll: () => _completeAll(entry.value),
              ),
              const SizedBox(height: 8),
              for (final chore in entry.value)
                _ProgressTaskTile(
                  chore: chore,
                  child: childrenById[chore.assignedToId],
                  canManage: _canManage,
                  canComplete: _canComplete(chore),
                  canReview: _canManage && chore.proofPending,
                  onComplete: () => _complete(chore),
                  onApprove: () => _approveProof(chore),
                  onReject: () => _rejectProof(chore),
                  onViewProof: () => _showProof(chore),
                  onReopen: () => _reopen(chore),
                  onEdit: () => _openEdit(chore),
                  onDelete: () => _delete(chore),
                ),
              const SizedBox(height: 16),
            ],
        ],
      ),
    );
  }

  Map<String, List<Chore>> _groupByOwner(
    List<Chore> chores,
    Map<int, Child> childrenById,
  ) {
    final grouped = <String, List<Chore>>{};
    for (final chore in chores) {
      final child = childrenById[chore.assignedToId];
      final key = child?.name ?? 'Family Chores';
      grouped.putIfAbsent(key, () => []).add(chore);
    }
    return grouped;
  }
}

class _FamilyPulseCard extends StatelessWidget {
  final List<Chore> chores;
  final Map<int, Child> childrenById;
  final bool childMode;

  const _FamilyPulseCard({
    required this.chores,
    required this.childrenById,
    required this.childMode,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = chores.length;
    final completed =
        chores
            .where((chore) => chore.isCompleted && !chore.proofPending)
            .length;
    final pending = chores.where((chore) => !chore.isCompleted).length;
    final waiting = chores.where((chore) => chore.proofPending).length;
    final progress = total == 0 ? 0.0 : completed / total;
    final next = _nextTask();
    final nextOwner =
        next == null ? null : childrenById[next.assignedToId]?.name ?? 'Family';
    final waitingReward = chores
        .where((chore) => chore.proofPending)
        .fold<double>(0, (sum, chore) => sum + chore.rewardAmount);
    final openReward = chores
        .where((chore) => !chore.isCompleted)
        .fold<double>(0, (sum, chore) => sum + chore.rewardAmount);
    final insight = _insight(
      total: total,
      pending: pending,
      waiting: waiting,
      next: next,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 62,
                      height: 62,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 7,
                        strokeCap: StrokeCap.round,
                        backgroundColor: scheme.surface,
                        color: _pulseColor(progress, scheme),
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_outlined,
                          color: scheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            childMode ? 'My Pulse' : 'Family Pulse',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      insight,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: progress,
              backgroundColor: scheme.surface,
              color: _pulseColor(progress, scheme),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PulsePill(
                icon: Icons.pending_actions_outlined,
                label: '$pending left',
                color: Colors.blue,
              ),
              _PulsePill(
                icon: Icons.fact_check_outlined,
                label: '$waiting proofs',
                color: Colors.orange,
              ),
              _PulsePill(
                icon: Icons.task_alt,
                label: '$completed done',
                color: Colors.green,
              ),
              if (waitingReward > 0)
                _PulsePill(
                  icon: Icons.savings_outlined,
                  label: '${_points(waitingReward)} waiting',
                  color: Colors.purple,
                )
              else if (openReward > 0)
                _PulsePill(
                  icon: Icons.savings_outlined,
                  label: '${_points(openReward)} possible',
                  color: Colors.purple,
                ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(_taskIcon(next), color: _taskColor(next)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          childMode ? 'Next proof' : 'Next best move',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          next.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _dueLabel(next),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (nextOwner != null)
                        Text(
                          nextOwner,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Chore? _nextTask() {
    final pending =
        chores.where((chore) => !chore.isCompleted).toList()..sort((a, b) {
          final left = DateTime.tryParse(a.dueDate ?? '') ?? DateTime(9999);
          final right = DateTime.tryParse(b.dueDate ?? '') ?? DateTime(9999);
          final byDue = left.compareTo(right);
          if (byDue != 0) return byDue;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
    if (pending.isEmpty) return null;
    return pending.first;
  }

  String _insight({
    required int total,
    required int pending,
    required int waiting,
    required Chore? next,
  }) {
    if (total == 0) {
      return childMode
          ? 'No tasks assigned today. When your parent adds one, it will appear here.'
          : 'No tasks yet. Starter cards and family priorities can fill today automatically.';
    }
    if (waiting > 0 && !childMode) {
      return '$waiting proof ${waiting == 1 ? 'is' : 'are'} waiting. Review it to unlock rewards and close the loop.';
    }
    if (waiting > 0 && childMode) {
      return 'Your proof is in review. Parent approval will unlock the reward.';
    }
    if (pending == 0) {
      return childMode
          ? 'Everything assigned to you is done for today.'
          : 'Everything planned for today is done. The day is clear.';
    }
    if (next == null) return 'Check the tabs below to review the day.';
    final due = DateTime.tryParse(next.dueDate ?? '');
    if (due != null && due.isBefore(DateTime.now())) {
      return 'Start with "${next.title}" because its due time has passed.';
    }
    return childMode
        ? 'Finish "${next.title}" and attach a proof photo.'
        : 'Start with "${next.title}" to keep the family plan moving.';
  }
}

class _PulsePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _PulsePill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.95),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

Color _pulseColor(double progress, ColorScheme scheme) {
  if (progress >= 0.75) return Colors.green;
  if (progress >= 0.35) return scheme.primary;
  return Colors.orange;
}

enum _ProgressTab { pending, approvals, completed }

class _ProgressHeader extends StatelessWidget {
  final int pending;
  final int approvals;
  final int completed;

  const _ProgressHeader({
    required this.pending,
    required this.approvals,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.48),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            child: const Icon(Icons.rocket_launch_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _todayLabel(),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$pending pending today, $approvals waiting approval, $completed completed',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressTabs extends StatelessWidget {
  final _ProgressTab selected;
  final int pending;
  final int approvals;
  final int completed;
  final ValueChanged<_ProgressTab> onChanged;

  const _ProgressTabs({
    required this.selected,
    required this.pending,
    required this.approvals,
    required this.completed,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<_ProgressTab>(
      selected: {selected},
      onSelectionChanged: (value) => onChanged(value.first),
      segments: [
        ButtonSegment(
          value: _ProgressTab.pending,
          icon: const Icon(Icons.pending_actions_outlined),
          label: Text('Pending ($pending)'),
        ),
        ButtonSegment(
          value: _ProgressTab.approvals,
          icon: const Icon(Icons.fact_check_outlined),
          label: Text('Approvals ($approvals)'),
        ),
        ButtonSegment(
          value: _ProgressTab.completed,
          icon: const Icon(Icons.task_alt),
          label: Text('Completed ($completed)'),
        ),
      ],
    );
  }
}

class _ProgressGroupHeader extends StatelessWidget {
  final String title;
  final int count;
  final Color color;
  final bool showCompleteAll;
  final VoidCallback onCompleteAll;

  const _ProgressGroupHeader({
    required this.title,
    required this.count,
    required this.color,
    required this.showCompleteAll,
    required this.onCompleteAll,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$title - ($count)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color.withValues(alpha: 0.94),
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
          if (showCompleteAll)
            OutlinedButton(
              onPressed: onCompleteAll,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: color.withValues(alpha: 0.95),
                side: BorderSide(color: color.withValues(alpha: 0.45)),
              ),
              child: const Text('Complete all'),
            ),
        ],
      ),
    );
  }
}

class _ProgressTaskTile extends StatelessWidget {
  final Chore chore;
  final Child? child;
  final bool canManage;
  final bool canComplete;
  final bool canReview;
  final VoidCallback onComplete;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onViewProof;
  final VoidCallback onReopen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ProgressTaskTile({
    required this.chore,
    required this.child,
    required this.canManage,
    required this.canComplete,
    required this.canReview,
    required this.onComplete,
    required this.onApprove,
    required this.onReject,
    required this.onViewProof,
    required this.onReopen,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final color = _taskColor(chore);
    final completed = chore.isCompleted;
    final waitingReview = chore.proofPending;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            _TaskArt(chore: chore, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chore.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      decoration: completed ? TextDecoration.lineThrough : null,
                      color: completed ? Colors.grey.shade600 : null,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 8,
                    runSpacing: 5,
                    children: [
                      _MiniMeta(
                        icon: Icons.schedule,
                        label: _dueLabel(chore),
                        color: Colors.blue,
                      ),
                      _MiniMeta(
                        icon: Icons.repeat,
                        label: _frequencyLabel(chore.frequency),
                        color: Colors.teal,
                      ),
                      if (child != null)
                        _MiniMeta(
                          icon: Icons.child_care,
                          label: child!.name,
                          color: Colors.indigo,
                        ),
                    ],
                  ),
                  if (chore.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 5),
                    Text(
                      chore.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _MiniMeta(
                        icon: _proofStatusIcon(chore),
                        label: _proofStatusLabel(chore),
                        color: _proofStatusColor(chore),
                      ),
                      if (chore.hasProof)
                        ActionChip(
                          avatar: const Icon(Icons.photo_outlined, size: 16),
                          label: const Text('Proof'),
                          onPressed: onViewProof,
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  if (canReview) ...[
                    const SizedBox(height: 8),
                    _ReviewActions(
                      onReject: onReject,
                      onApprove: onApprove,
                      rewardAmount: chore.rewardAmount,
                    ),
                  ],
                ],
              ),
            ),
            if (canManage)
              PopupMenuButton<String>(
                tooltip: 'Task actions',
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'reopen') onReopen();
                  if (value == 'delete') onDelete();
                },
                itemBuilder:
                    (context) => [
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      if (completed)
                        const PopupMenuItem(
                          value: 'reopen',
                          child: Text('Move to pending'),
                        ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete'),
                      ),
                    ],
              ),
            IconButton(
              tooltip:
                  waitingReview
                      ? 'Waiting approval'
                      : completed
                      ? 'Completed'
                      : 'Submit proof',
              onPressed: canComplete ? onComplete : null,
              icon: Icon(
                waitingReview
                    ? Icons.hourglass_top
                    : completed
                    ? Icons.check_circle
                    : Icons.photo_camera_outlined,
                size: 34,
                color:
                    waitingReview
                        ? Colors.orange
                        : completed
                        ? Colors.green
                        : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewActions extends StatelessWidget {
  final VoidCallback onReject;
  final VoidCallback onApprove;
  final double rewardAmount;

  const _ReviewActions({
    required this.onReject,
    required this.onApprove,
    required this.rewardAmount,
  });

  @override
  Widget build(BuildContext context) {
    final approveLabel = rewardAmount > 0 ? 'Approve' : 'Approve';
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 220;
        final reject = OutlinedButton.icon(
          onPressed: onReject,
          icon: const Icon(Icons.close, size: 18),
          label: const Text(
            'Reject',
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
          ),
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
        );
        final approve = FilledButton.icon(
          onPressed: onApprove,
          icon: const Icon(Icons.check, size: 18),
          label: Text(
            approveLabel,
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
          ),
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
        );

        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [reject, const SizedBox(height: 6), approve],
          );
        }

        return Row(
          children: [
            Expanded(child: reject),
            const SizedBox(width: 8),
            Expanded(child: approve),
          ],
        );
      },
    );
  }
}

class _TaskArt extends StatelessWidget {
  final Chore chore;
  final Color color;

  const _TaskArt({required this.chore, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 70,
      height: 70,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Icon(_taskIcon(chore), color: color, size: 32),
          ),
          if (chore.rewardAmount > 0)
            Positioned(
              top: -5,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.red.shade300,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _points(chore.rewardAmount),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniMeta extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MiniMeta({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _EmptyProgressState extends StatelessWidget {
  final _ProgressTab tab;

  const _EmptyProgressState({required this.tab});

  @override
  Widget build(BuildContext context) {
    final title = switch (tab) {
      _ProgressTab.pending => 'No pending tasks',
      _ProgressTab.approvals => 'No rewards waiting approval',
      _ProgressTab.completed => 'Nothing completed yet',
    };
    final subtitle = switch (tab) {
      _ProgressTab.pending =>
        'Starter cards accepted during onboarding will appear here.',
      _ProgressTab.approvals =>
        'Rewarded tasks move here after they are completed.',
      _ProgressTab.completed =>
        'Completed family tasks will be listed here for the day.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 42),
        child: Column(
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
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
            const Text(
              'Could not load today\'s progress',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

String _todayLabel() => DateFormat('EEEE, MMM d').format(DateTime.now());

int _daySeed(DateTime date) =>
    DateTime(date.year, date.month, date.day).difference(DateTime(2024)).inDays;

String _taskKey(String title, int? assignedToId, DateTime day) {
  final date = DateTime(day.year, day.month, day.day);
  return '${date.toIso8601String()}|${assignedToId ?? 'family'}|${title.trim().toLowerCase()}';
}

bool _sameDay(DateTime left, DateTime right) =>
    left.year == right.year &&
    left.month == right.month &&
    left.day == right.day;

String _dueLabel(Chore chore) {
  final date = DateTime.tryParse(chore.dueDate ?? '');
  if (date == null) return 'No due time';
  return DateFormat('hh:mm a').format(date);
}

String _frequencyLabel(String frequency) {
  return switch (frequency) {
    'daily' => 'Daily',
    'weekly' => 'Weekly',
    'monthly' => 'Monthly',
    _ => 'Once',
  };
}

String _proofStatusLabel(Chore chore) {
  if (chore.proofPending) return 'Proof waiting approval';
  if (chore.proofApproved) return 'Proof approved';
  if (chore.proofRejected) return 'Needs new proof';
  if (chore.hasProof) return 'Proof attached';
  return 'Photo proof required';
}

IconData _proofStatusIcon(Chore chore) {
  if (chore.proofPending) return Icons.hourglass_top;
  if (chore.proofApproved) return Icons.verified_outlined;
  if (chore.proofRejected) return Icons.replay_outlined;
  if (chore.hasProof) return Icons.photo_outlined;
  return Icons.photo_camera_outlined;
}

Color _proofStatusColor(Chore chore) {
  if (chore.proofPending) return Colors.orange;
  if (chore.proofApproved) return Colors.green;
  if (chore.proofRejected) return Colors.red;
  if (chore.hasProof) return Colors.blueGrey;
  return Colors.grey;
}

String _points(double amount) {
  final whole = amount == amount.roundToDouble();
  return amount.toStringAsFixed(whole ? 0 : 1);
}

Color _groupColor(String title) {
  if (title == 'Family Chores') return Colors.blue;
  return Colors.orange;
}

Color _taskColor(Chore chore) {
  final colors = [
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.teal,
    Colors.red,
  ];
  return colors[chore.title.hashCode.abs() % colors.length];
}

IconData _taskIcon(Chore chore) {
  final text = '${chore.title} ${chore.description ?? ''}'.toLowerCase();
  if (text.contains('bag') || text.contains('backpack')) {
    return Icons.work_outline;
  }
  if (text.contains('homework') || text.contains('school')) {
    return Icons.menu_book_outlined;
  }
  if (text.contains('medicine') || text.contains('medication')) {
    return Icons.medication_outlined;
  }
  if (text.contains('water')) return Icons.water_drop_outlined;
  if (text.contains('document') || text.contains('upload')) {
    return Icons.description_outlined;
  }
  if (text.contains('receipt') || text.contains('budget')) {
    return Icons.receipt_long_outlined;
  }
  if (text.contains('screen') || text.contains('device')) {
    return Icons.phone_android_outlined;
  }
  if (text.contains('laundry')) return Icons.local_laundry_service_outlined;
  if (text.contains('tidy') || text.contains('away')) {
    return Icons.inventory_2_outlined;
  }
  if (text.contains('calendar') || text.contains('tomorrow')) {
    return Icons.calendar_month_outlined;
  }
  return Icons.task_alt;
}

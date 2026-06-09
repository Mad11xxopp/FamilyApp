import 'package:flutter/material.dart';

import '../models/family_preference_profile.dart';
import '../services/recommendation_service.dart';
import '../widgets/service_scope.dart';

class ParentOnboardingScreen extends StatefulWidget {
  final String uid;
  final bool showSkip;

  const ParentOnboardingScreen({
    super.key,
    required this.uid,
    this.showSkip = true,
  });

  @override
  State<ParentOnboardingScreen> createState() => _ParentOnboardingScreenState();
}

class _ParentOnboardingScreenState extends State<ParentOnboardingScreen> {
  static const int _lastStep = 4;

  int _step = 0;
  final Set<String> _values = {};
  final Set<String> _focusAreas = {};
  final Set<String> _acceptedSuggestionIds = {};
  final Set<String> _declinedSuggestionIds = {};
  String? _pressurePoint;
  String? _lastDeckAction;
  bool _saving = false;

  RecommendationService get _service =>
      ServiceScope.of(context).recommendationService;

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _values.length == 3;
      case 1:
        return _focusAreas.length == 2;
      case 2:
        return _pressurePoint != null;
      default:
        return true;
    }
  }

  FamilyPreferenceProfile get _draftProfile => _service.buildProfile(
    uid: widget.uid,
    values: _values.toList(),
    focusAreas: _focusAreas.toList(),
    pressurePoint: _pressurePoint ?? '',
    starterSuggestionIds: _acceptedSuggestionIds.toList(),
  );

  List<FamilyStarterSuggestion> get _starterSuggestions =>
      _service.starterSuggestionsForProfile(_draftProfile);

  int get _deckIndex => _starterSuggestions.indexWhere(
    (item) =>
        !_acceptedSuggestionIds.contains(item.id) &&
        !_declinedSuggestionIds.contains(item.id),
  );

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    final profile = _draftProfile;
    await _service.saveProfile(profile);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _skip() async {
    if (_saving) return;
    final defaultProfile = _service.buildProfile(
      uid: widget.uid,
      values: const ['calm', 'consistency', 'responsibility'],
      focusAreas: const ['planning', 'chores'],
      pressurePoint: 'juggling',
    );
    await _service.saveProfile(defaultProfile);
    if (!mounted) return;
    Navigator.pop(context, false);
  }

  void _continue() {
    if (!_canContinue) return;
    if (_step == _lastStep) {
      _finish();
      return;
    }
    setState(() => _step++);
  }

  void _acceptSuggestion(FamilyStarterSuggestion suggestion) {
    setState(() {
      _acceptedSuggestionIds.add(suggestion.id);
      _declinedSuggestionIds.remove(suggestion.id);
      _lastDeckAction = 'Added to Today\'s Progress';
    });
  }

  void _declineSuggestion(FamilyStarterSuggestion suggestion) {
    setState(() {
      _declinedSuggestionIds.add(suggestion.id);
      _acceptedSuggestionIds.remove(suggestion.id);
      _lastDeckAction = 'Skipped';
    });
  }

  void _back() {
    if (_step == 0) {
      Navigator.pop(context, false);
      return;
    }
    setState(() => _step--);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: _saving ? null : _back,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Family priorities'),
        actions: [
          if (widget.showSkip)
            TextButton(
              onPressed: _saving ? null : _skip,
              child: const Text('Skip'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_step + 1) / (_lastStep + 1),
              minHeight: 3,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: ListView(
                  key: ValueKey(_step),
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                  children: [
                    _buildStepHeader(context),
                    const SizedBox(height: 18),
                    _buildStepBody(context),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: SizedBox(
                height: 52,
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _canContinue && !_saving ? _continue : null,
                  icon:
                      _saving
                          ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : Icon(
                            _step == _lastStep
                                ? Icons.check
                                : Icons.arrow_forward,
                          ),
                  label: Text(
                    _step == _lastStep ? 'Save recommendations' : 'Continue',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepHeader(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stepText = '${_step + 1} of ${_lastStep + 1}';
    final title = switch (_step) {
      0 => 'What matters most to your family?',
      1 => 'What would make daily life easier?',
      2 => 'What feels heavy right now?',
      3 => 'Here is a gentle starting point',
      _ => 'Your first recommendations',
    };
    final helper = switch (_step) {
      0 => 'Pick three values. These shape the platform priorities.',
      1 => 'Pick two areas where you want practical help first.',
      2 => 'Pick the one pressure point that should get extra weight.',
      3 => 'Swipe right to add a starter task, swipe left to skip it.',
      _ => 'The score is calculated from your choices and current family data.',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          stepText,
          style: textTheme.labelLarge?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(helper, style: textTheme.bodyMedium),
      ],
    );
  }

  Widget _buildStepBody(BuildContext context) {
    switch (_step) {
      case 0:
        return _OptionList(
          options: RecommendationService.valueOptions,
          selected: _values,
          maxSelections: 3,
          onChanged: (id) => _toggle(_values, id, 3),
        );
      case 1:
        return _OptionList(
          options: RecommendationService.focusOptions,
          selected: _focusAreas,
          maxSelections: 2,
          onChanged: (id) => _toggle(_focusAreas, id, 2),
        );
      case 2:
        return _SingleOptionList(
          options: RecommendationService.pressureOptions,
          selected: _pressurePoint,
          onChanged: (id) => setState(() => _pressurePoint = id),
        );
      case 3:
        return _StarterDeck(
          suggestions: _starterSuggestions,
          deckIndex: _deckIndex,
          acceptedIds: _acceptedSuggestionIds,
          declinedIds: _declinedSuggestionIds,
          lastAction: _lastDeckAction,
          onAccept: _acceptSuggestion,
          onDecline: _declineSuggestion,
        );
      default:
        return _Preview(profile: _draftProfile);
    }
  }

  void _toggle(Set<String> bucket, String id, int max) {
    setState(() {
      if (bucket.contains(id)) {
        bucket.remove(id);
      } else if (bucket.length < max) {
        bucket.add(id);
      }
    });
  }
}

class _OptionList extends StatelessWidget {
  final List<FamilyPreferenceOption> options;
  final Set<String> selected;
  final int maxSelections;
  final ValueChanged<String> onChanged;

  const _OptionList({
    required this.options,
    required this.selected,
    required this.maxSelections,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children:
          options.map((option) {
            final isSelected = selected.contains(option.id);
            final disabled = !isSelected && selected.length >= maxSelections;
            return _PreferenceTile(
              option: option,
              selected: isSelected,
              disabled: disabled,
              onTap: disabled ? null : () => onChanged(option.id),
            );
          }).toList(),
    );
  }
}

class _SingleOptionList extends StatelessWidget {
  final List<FamilyPreferenceOption> options;
  final String? selected;
  final ValueChanged<String> onChanged;

  const _SingleOptionList({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children:
          options.map((option) {
            return _PreferenceTile(
              option: option,
              selected: selected == option.id,
              onTap: () => onChanged(option.id),
            );
          }).toList(),
    );
  }
}

class _StarterDeck extends StatelessWidget {
  final List<FamilyStarterSuggestion> suggestions;
  final int deckIndex;
  final Set<String> acceptedIds;
  final Set<String> declinedIds;
  final String? lastAction;
  final ValueChanged<FamilyStarterSuggestion> onAccept;
  final ValueChanged<FamilyStarterSuggestion> onDecline;

  const _StarterDeck({
    required this.suggestions,
    required this.deckIndex,
    required this.acceptedIds,
    required this.declinedIds,
    required this.lastAction,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    final remaining =
        suggestions
            .where(
              (item) =>
                  !acceptedIds.contains(item.id) &&
                  !declinedIds.contains(item.id),
            )
            .toList();
    final current = deckIndex < 0 ? null : suggestions[deckIndex];
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        _FrequencySummary(suggestions: remaining),
        const SizedBox(height: 16),
        SizedBox(
          height: 430,
          child:
              current == null
                  ? _DeckCompleteState(acceptedCount: acceptedIds.length)
                  : LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final cardWidth = width.clamp(280.0, 430.0).toDouble();
                      return Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          Positioned(
                            top: 22,
                            child: Container(
                              width: cardWidth - 34,
                              height: 390,
                              decoration: BoxDecoration(
                                color: _starterColor(
                                  current.visualKey,
                                ).withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 11,
                            child: Container(
                              width: cardWidth - 18,
                              height: 402,
                              decoration: BoxDecoration(
                                color: _starterColor(
                                  current.visualKey,
                                ).withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            child: GestureDetector(
                              onHorizontalDragEnd: (details) {
                                final velocity = details.primaryVelocity ?? 0.0;
                                if (velocity > 120) {
                                  onAccept(current);
                                } else if (velocity < -120) {
                                  onDecline(current);
                                }
                              },
                              child: SizedBox(
                                width: cardWidth,
                                height: 420,
                                child: _StarterTaskCard(suggestion: current),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
        ),
        const SizedBox(height: 14),
        if (current != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _RoundDeckButton(
                tooltip: 'Skip',
                icon: Icons.remove,
                color: Colors.red.shade100,
                foreground: Colors.red.shade800,
                onPressed: () => onDecline(current),
              ),
              const SizedBox(width: 32),
              _RoundDeckButton(
                tooltip: 'Add',
                icon: Icons.add,
                color: Colors.amber.shade200,
                foreground: Colors.black87,
                onPressed: () => onAccept(current),
              ),
            ],
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.check_circle_outline, size: 18, color: scheme.primary),
            const SizedBox(width: 6),
            Text('${acceptedIds.length} added'),
            const Spacer(),
            Icon(
              Icons.do_not_disturb_on_outlined,
              size: 18,
              color: scheme.outline,
            ),
            const SizedBox(width: 6),
            Text('${declinedIds.length} skipped'),
          ],
        ),
        if (lastAction != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color:
                  lastAction!.startsWith('Added')
                      ? Colors.green.shade100
                      : Colors.red.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              lastAction!,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color:
                    lastAction!.startsWith('Added')
                        ? Colors.green.shade900
                        : Colors.red.shade900,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _FrequencySummary extends StatelessWidget {
  final List<FamilyStarterSuggestion> suggestions;

  const _FrequencySummary({required this.suggestions});

  @override
  Widget build(BuildContext context) {
    int count(String frequency) =>
        suggestions.where((item) => item.frequency == frequency).length;
    return Row(
      children: [
        Expanded(child: _FrequencyPill(label: 'Daily', count: count('daily'))),
        const SizedBox(width: 8),
        Expanded(
          child: _FrequencyPill(label: 'Weekly', count: count('weekly')),
        ),
        const SizedBox(width: 8),
        Expanded(child: _FrequencyPill(label: 'Once', count: count('once'))),
      ],
    );
  }
}

class _FrequencyPill extends StatelessWidget {
  final String label;
  final int count;

  const _FrequencyPill({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        '$label ($count)',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );
  }
}

class _StarterTaskCard extends StatelessWidget {
  final FamilyStarterSuggestion suggestion;

  const _StarterTaskCard({required this.suggestion});

  @override
  Widget build(BuildContext context) {
    final color = _starterColor(suggestion.visualKey);
    final icon = _starterIcon(suggestion.visualKey);
    final textTheme = Theme.of(context).textTheme;
    final borderColor = color.withValues(alpha: 1);

    return Material(
      color: color.withValues(alpha: 0.32),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: borderColor, width: 6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 148,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.70),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Icon(
                      icon,
                      size: 78,
                      color: color.withValues(alpha: 0.92),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(18),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Due by', style: TextStyle(fontSize: 11)),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _timeLabel(suggestion),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.schedule, size: 18),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: _TinyBadge(label: suggestion.theme),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: _PointsBadge(points: suggestion.points),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              suggestion.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              suggestion.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(height: 1.22),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.38),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Family fit ${suggestion.fitScore}%',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const Icon(Icons.help_outline, size: 18),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _SettingChip(
                        icon: Icons.notifications_active_outlined,
                        label: 'Reminder',
                        enabled: true,
                      ),
                      _SettingChip(
                        icon: Icons.repeat,
                        label: _frequencyLabel(suggestion.frequency),
                        enabled: true,
                      ),
                      _SettingChip(
                        icon: Icons.lock_outline,
                        label: 'Private',
                        enabled: true,
                      ),
                    ],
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

class _TinyBadge extends StatelessWidget {
  final String label;

  const _TinyBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );
  }
}

class _PointsBadge extends StatelessWidget {
  final int points;

  const _PointsBadge({required this.points});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$points', style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(width: 4),
          Icon(Icons.paid, color: Colors.amber.shade700, size: 20),
        ],
      ),
    );
  }
}

class _SettingChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;

  const _SettingChip({
    required this.icon,
    required this.label,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: enabled ? 0.78 : 0.38),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: enabled ? Colors.black87 : Colors.black38,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: enabled ? Colors.black87 : Colors.black38,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundDeckButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final Color foreground;
  final VoidCallback onPressed;

  const _RoundDeckButton({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.foreground,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          elevation: 2,
          child: IconButton(
            tooltip: tooltip,
            iconSize: 34,
            color: foreground,
            onPressed: onPressed,
            icon: Icon(icon),
          ),
        ),
        const SizedBox(height: 5),
        Text(tooltip, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _DeckCompleteState extends StatelessWidget {
  final int acceptedCount;

  const _DeckCompleteState({required this.acceptedCount});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.task_alt, size: 58, color: scheme.primary),
          const SizedBox(height: 14),
          Text(
            acceptedCount == 0
                ? 'No starter tasks added'
                : '$acceptedCount starter tasks added',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            acceptedCount == 0
                ? 'You can still create tasks later from Today\'s Progress.'
                : 'They will appear in Today\'s Progress after saving.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _PreferenceTile extends StatelessWidget {
  final FamilyPreferenceOption option;
  final bool selected;
  final bool disabled;
  final VoidCallback? onTap;

  const _PreferenceTile({
    required this.option,
    required this.selected,
    this.disabled = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color =
        selected
            ? scheme.primaryContainer
            : disabled
            ? scheme.surfaceContainerHighest.withValues(alpha: 0.45)
            : scheme.surface;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: color,
        elevation: selected ? 2 : 0,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.check_circle : Icons.circle_outlined,
                  color: selected ? scheme.primary : scheme.outline,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.label,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color:
                              disabled
                                  ? scheme.onSurfaceVariant
                                  : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        option.helper,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  final FamilyPreferenceProfile profile;

  const _Preview({required this.profile});

  @override
  Widget build(BuildContext context) {
    final service = ServiceScope.of(context).recommendationService;
    final scores = service.sortedModuleScores(profile);
    final recommendations = service.buildRecommendations(profile: profile);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Calculated module fit',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        for (final score in scores)
          _ScoreBar(module: score.key, score: score.value),
        const SizedBox(height: 20),
        Text(
          'Recommended next steps',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        for (final recommendation in recommendations.take(3))
          _RecommendationPreviewCard(recommendation: recommendation),
      ],
    );
  }
}

class _ScoreBar extends StatelessWidget {
  final String module;
  final int score;

  const _ScoreBar({required this.module, required this.score});

  @override
  Widget build(BuildContext context) {
    final label = RecommendationService.moduleLabels[module] ?? module;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text('$score%'),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 8,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecommendationPreviewCard extends StatelessWidget {
  final FamilyRecommendation recommendation;

  const _RecommendationPreviewCard({required this.recommendation});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: scheme.primaryContainer,
              child: Text(
                '${recommendation.score}',
                style: TextStyle(
                  color: scheme.onPrimaryContainer,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recommendation.title,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    recommendation.reason,
                    style: TextStyle(color: scheme.onSurfaceVariant),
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

IconData _starterIcon(String key) {
  return switch (key) {
    'backpack' => Icons.work_outline,
    'mirror' => Icons.brush_outlined,
    'basket' => Icons.shopping_basket_outlined,
    'study' => Icons.menu_book_outlined,
    'checklist' => Icons.fact_check_outlined,
    'shelf' => Icons.inventory_2_outlined,
    'medicine' => Icons.medication_outlined,
    'water' => Icons.water_drop_outlined,
    'calendar' => Icons.calendar_month_outlined,
    'receipt' => Icons.receipt_long_outlined,
    'document' => Icons.description_outlined,
    'phone' => Icons.phone_android_outlined,
    'heart' => Icons.favorite_border,
    'laundry' => Icons.local_laundry_service_outlined,
    'medicalCard' => Icons.medical_information_outlined,
    _ => Icons.task_alt,
  };
}

Color _starterColor(String key) {
  return switch (key) {
    'backpack' => const Color(0xFF7ACB6D),
    'mirror' => const Color(0xFF72B7E8),
    'basket' => const Color(0xFFA6D98F),
    'study' => const Color(0xFFF8C66A),
    'checklist' => const Color(0xFF83C5BE),
    'shelf' => const Color(0xFFFFB86B),
    'medicine' => const Color(0xFFFF8A80),
    'water' => const Color(0xFF64B5F6),
    'calendar' => const Color(0xFFB39DDB),
    'receipt' => const Color(0xFF90CAF9),
    'document' => const Color(0xFFA5D6A7),
    'phone' => const Color(0xFFFFCC80),
    'heart' => const Color(0xFFF48FB1),
    'laundry' => const Color(0xFF80CBC4),
    'medicalCard' => const Color(0xFFEF9A9A),
    _ => const Color(0xFF9AD5CA),
  };
}

String _timeLabel(FamilyStarterSuggestion suggestion) {
  final hour = suggestion.dueHour;
  final minute = suggestion.dueMinute.toString().padLeft(2, '0');
  final period = hour >= 12 ? 'PM' : 'AM';
  final displayHour = hour % 12 == 0 ? 12 : hour % 12;
  return '$displayHour:$minute $period';
}

String _frequencyLabel(String frequency) {
  return switch (frequency) {
    'daily' => 'Daily',
    'weekly' => 'Weekly',
    'monthly' => 'Monthly',
    _ => 'Once',
  };
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/l10n.dart';
import '../../common/navigation.dart';
import '../../common/theme.dart';
import '../../common/weight_format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

/// One-time first-launch setup shown after [FirstLaunchIntroScreen] when the
/// user's gear closet is empty: lets them pick which starter categories to
/// keep (or start empty), pick metric vs. imperial weight units, or jump
/// straight into importing a LighterPack / Excel file.
class StartSetupScreen extends ConsumerStatefulWidget {
  const StartSetupScreen({
    super.key,
    required this.onComplete,
  });

  /// Called once categories, units, and `hasSeenIntro` are saved.
  /// `launchImport` is true when the user chose "Импортировать из файла".
  final void Function({required bool launchImport}) onComplete;

  @override
  ConsumerState<StartSetupScreen> createState() => _StartSetupScreenState();
}

class _StartSetupScreenState extends ConsumerState<StartSetupScreen> {
  static const _starterSpecs = <(StarterCategory, IconData, Color)>[
    (StarterCategory.packs, Icons.backpack, Color(0xFFC86848)),
    (StarterCategory.sleep, Icons.bed, Color(0xFF8B6A8C)),
    (StarterCategory.kitchen, Icons.outdoor_grill, Color(0xFFBF8B3D)),
    (StarterCategory.clothing, Icons.checkroom, Color(0xFF7C8F6E)),
    (StarterCategory.food, Icons.restaurant, Color(0xFFC86848)),
    (StarterCategory.water, Icons.water_drop, Color(0xFF6E97A0)),
  ];

  final Set<StarterCategory> _selected = Set<StarterCategory>.of(StarterCategory.values);
  WeightUnit? _unit;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _unit ??= weightUnitOf(context);
  }

  void _toggle(StarterCategory starter) {
    setState(() {
      if (!_selected.remove(starter)) {
        _selected.add(starter);
      }
    });
  }

  void _toggleAll() {
    setState(() {
      if (_selected.length == StarterCategory.values.length) {
        _selected.clear();
      } else {
        _selected.addAll(StarterCategory.values);
      }
    });
  }

  void _setUnit(WeightUnit unit) {
    setState(() => _unit = unit);
    appWeightUnit.value = unit;
  }

  Future<void> _finish({required bool launchImport}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    final l = context.l10n;
    final chosenUnit = _unit ?? weightUnitOf(context);
    final chosenCategories = launchImport ? const <StarterCategory>{} : Set<StarterCategory>.of(_selected);

    appWeightUnit.value = chosenUnit;
    await db.updateWeightUnit(chosenUnit);
    await db.applyStarterCategories(chosenCategories, language: l.localeName);
    await db.markIntroSeen();

    if (!mounted) return;
    // Land on Инвентарь so the user sees the categories they just set up
    // (or the empty closet ready for import / adding their first item).
    ref.read(currentTabProvider.notifier).state = 1;
    widget.onComplete(launchImport: launchImport);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final unit = _unit ?? weightUnitOf(context);
    final count = _selected.length;
    final allSelected = count == StarterCategory.values.length;
    final muted = AppColors.textSecondary.withValues(alpha: 0.72);
    final dividerColor = AppColors.textSecondary.withValues(alpha: 0.09);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l.startSetupTitle,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l.startSetupSubtitle,
                          style: TextStyle(fontSize: 13.5, height: 1.35, color: muted),
                        ),
                        const SizedBox(height: 16),

                        // Section header: Recommended categories + Clear all / Select all
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l.startSetupRecommended,
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: muted),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: _saving ? null : _toggleAll,
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.accent,
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  allSelected ? l.startSetupClearAll : l.startSetupSelectAll,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Starter categories card
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: AppColors.cardShadow,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Column(
                              children: [
                                for (var i = 0; i < _starterSpecs.length; i++) ...[
                                  if (i > 0) Divider(height: 1, thickness: 1, color: dividerColor),
                                  _StarterCategoryRow(
                                    label: _starterSpecs[i].$1.label(l),
                                    icon: _starterSpecs[i].$2,
                                    baseColor: _starterSpecs[i].$3,
                                    checked: _selected.contains(_starterSpecs[i].$1),
                                    onTap: _saving ? null : () => _toggle(_starterSpecs[i].$1),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Weight units card
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: AppColors.cardShadow,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                Text(
                                  l.weightUnits,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                _UnitsPillToggle(
                                  unit: unit,
                                  metricLabel: l.startSetupUnitsMetric,
                                  imperialLabel: l.startSetupUnitsImperial,
                                  onChanged: _saving ? null : _setUnit,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Pinned bottom thumb-zone actions
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 50,
                        child: FilledButton(
                          onPressed: _saving ? null : () => _finish(launchImport: false),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text(
                            count > 0 ? l.startSetupCreateCategories(count) : l.startSetupStartEmpty,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: _saving ? null : () => _finish(launchImport: true),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.accent,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        child: Text(
                          l.startSetupImport,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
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
    ),
    );
  }
}

class _StarterCategoryRow extends StatelessWidget {
  const _StarterCategoryRow({
    required this.label,
    required this.icon,
    required this.baseColor,
    required this.checked,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color baseColor;
  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.isDark ? Color.lerp(baseColor, AppColors.textPrimary, 0.2)! : baseColor;
    final badgeBg = tint.withValues(alpha: AppColors.isDark ? 0.26 : 0.22);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 140),
            opacity: checked ? 1.0 : 0.52,
            child: Row(
              children: [
                _CheckCircle(checked: checked),
                const SizedBox(width: 12),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 17, color: tint),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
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

class _CheckCircle extends StatelessWidget {
  const _CheckCircle({required this.checked});
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final borderColor = checked ? AppColors.accent : AppColors.textSecondary.withValues(alpha: 0.48);
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: checked ? 1.8 : 1.5),
      ),
      child: checked
          ? Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
            )
          : null,
    );
  }
}

class _UnitsPillToggle extends StatelessWidget {
  const _UnitsPillToggle({
    required this.unit,
    required this.metricLabel,
    required this.imperialLabel,
    required this.onChanged,
  });

  final WeightUnit unit;
  final String metricLabel;
  final String imperialLabel;
  final ValueChanged<WeightUnit>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.trackBackground,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _UnitOption(
            label: metricLabel,
            selected: unit == WeightUnit.metric,
            onTap: onChanged == null ? null : () => onChanged!(WeightUnit.metric),
          ),
          _UnitOption(
            label: imperialLabel,
            selected: unit == WeightUnit.imperial,
            onTap: onChanged == null ? null : () => onChanged!(WeightUnit.imperial),
          ),
        ],
      ),
    );
  }
}

class _UnitOption extends StatelessWidget {
  const _UnitOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textSecondary.withValues(alpha: 0.78),
            ),
          ),
        ),
      ),
    );
  }
}

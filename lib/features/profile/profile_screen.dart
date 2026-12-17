import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../account/account_provider.dart';
import '../../common/dialog_buttons.dart';
import '../../common/l10n.dart';
import '../../common/theme.dart';
import '../../common/weight_format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../sync/sync_controller.dart';
import '../data_transfer/export_file.dart';
import '../data_transfer/gear_csv.dart';
import '../data_transfer/gear_xlsx.dart';
import '../account/delete_account_dialog.dart';
import '../account/name_dialog.dart';
import '../account/sign_in_screen.dart';
import '../data_transfer/import_screen.dart';
import '../intro/first_launch_intro_screen.dart';
import 'condition_items_screen.dart';
import 'trip_share_sheet.dart';

/// A summary of the whole closet up top, then plain grouped lists: data
/// (import/export), settings, and about. Settings rows show their current
/// value and open an anchored menu, like every other picker in the app.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    final l = context.l10n;
    final hasItems = (ref.watch(allItemsProvider).value ?? const []).isNotEmpty;
    final tripSummaries = ref.watch(tripSummariesProvider).value ?? const <int, TripSummary>{};
    final hasShareableTrip = tripSummaries.values.any((s) => s.itemCount > 0);
    final languageNames = {
      AppLanguage.system: l.languageSystem,
      // Language names stay in their own language, so they're findable
      // whichever one the app is currently in.
      AppLanguage.ru: 'Русский',
      AppLanguage.en: 'English',
    };

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Text(l.profile, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          // Not `const` — these must rebuild to pick up a theme change (see
          // BackpackApp in main.dart).
          _AccountSection(),
          _SummaryCard(),
          _SectionLabel(l.sectionData),
          _Group(children: [
            _Row(
              label: l.importFromFile,
              trailingIcon: Icons.chevron_right,
              onTap: () => startImport(context),
            ),
            // Two exports for two jobs: Excel to read and work with the
            // list (opens right in any Excel, whatever its regional
            // settings), CSV to move it into LighterPack.
            _ExportRow(
              label: l.exportExcel,
              enabled: hasItems,
              makeFile: () async {
                final bytes = await buildGearXlsxAsync(
                  items: ref.read(allItemsProvider).value ?? const [],
                  categories: ref.read(categoriesProvider).value ?? const [],
                  unit: weightUnitOf(context),
                  localeName: l.localeName,
                );
                return ExportFile(bytes, extension: 'xlsx', mimeType: xlsxMimeType);
              },
            ),
            _ExportRow(
              label: l.exportLighterPack,
              enabled: hasItems,
              makeFile: () => ExportFile(
                csvFileBytes(buildGearCsv(
                  items: ref.read(allItemsProvider).value ?? const [],
                  categories: ref.read(categoriesProvider).value ?? const [],
                  unit: weightUnitOf(context),
                  l: l,
                )),
                extension: 'csv',
                mimeType: csvMimeType,
              ),
            ),
            _Row(
              label: l.shareTripList,
              enabled: hasShareableTrip,
              trailingIcon: Icons.chevron_right,
              onTap: () => showTripShareSheet(context),
            ),
          ]),
          _SectionLabel(l.sectionSettings),
          _Group(children: [
            _SettingRow<AppThemeMode>(
              label: l.appearance,
              current: appThemeMode.value,
              options: {
                AppThemeMode.system: l.themeSystem,
                AppThemeMode.light: l.themeLight,
                AppThemeMode.dark: l.themeDark,
              },
              onChanged: (v) {
                appThemeMode.value = v;
                db.updateThemeMode(v);
              },
            ),
            _SettingRow<AppLanguage>(
              label: l.language,
              current: appLanguage.value,
              options: languageNames,
              onChanged: (v) {
                appLanguage.value = v;
                db.updateLanguage(v);
              },
            ),
            // Until picked, the language's default shows as the value.
            _SettingRow<WeightUnit>(
              label: l.weightUnits,
              current: weightUnitOf(context),
              options: {WeightUnit.metric: l.unitsMetric, WeightUnit.imperial: l.unitsImperial},
              onChanged: (v) {
                appWeightUnit.value = v;
                db.updateWeightUnit(v);
              },
            ),
            // Turned off by "Больше не спрашивать" when deleting an item —
            // this is the way back.
            _SettingRow<bool>(
              label: l.askBeforeDeletingItems,
              current: ref.watch(appSettingsProvider).value?.confirmItemDelete ?? true,
              options: {true: l.yes, false: l.no},
              onChanged: db.updateConfirmItemDelete,
            ),
          ]),
          _SectionLabel(l.sectionAbout),
          _Group(children: [
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) =>
                  _Row(label: l.version(snapshot.data?.version ?? '')),
            ),
            _Row(
              label: l.watchIntro,
              trailingIcon: Icons.chevron_right,
              onTap: () => Navigator.of(context).push(
                PageRouteBuilder<void>(
                  transitionDuration: const Duration(milliseconds: 280),
                  reverseTransitionDuration: const Duration(milliseconds: 240),
                  pageBuilder: (routeContext, _, _) => FirstLaunchIntroScreen(
                    onComplete: () => Navigator.of(routeContext).pop(),
                  ),
                  transitionsBuilder: (_, animation, _, child) =>
                      FadeTransition(opacity: animation, child: child),
                ),
              ),
            ),
            _Row(
              label: l.clearAllData,
              color: AppColors.overWeight,
              onTap: () async {
                if (await _confirmClearAll(context)) {
                  await db.clearAllData(language: l.localeName);
                }
              },
            ),
          ]),
        ],
      ),
    );
  }

  Future<bool> _confirmClearAll(BuildContext context) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.clearAllTitle),
        content: Text(
          l.clearAllBody,
          style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
        ),
        actions: [
          DialogButtons(
            onCancel: () => Navigator.pop(context, false),
            confirmLabel: l.clearAllConfirm,
            onConfirm: () => Navigator.pop(context, true),
            dangerous: true,
          ),
        ],
      ),
    );
    return ok ?? false;
  }
}

/// The whole closet at a glance — total weight, how much there is, and
/// anything worn out, each worn-out line jumping straight to Инвентарь
/// filtered to it.
class _SummaryCard extends ConsumerWidget {
  const _SummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final items = ref.watch(allItemsProvider).value ?? const <Item>[];
    final categoryCount = ref.watch(closetRootCategoryTotalsProvider).length;
    final tripCount =
        (ref.watch(tripsProvider).value ?? const <Trip>[]).where((t) => !t.isDraft).length;
    int countOf(ItemCondition c) => items.where((i) => i.condition == c).length;
    final repair = countOf(ItemCondition.wornOut);
    final replace = countOf(ItemCondition.needsReplacement);

    void openFiltered(ItemCondition condition) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ConditionItemsScreen(condition: condition)),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.allYourGear,
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 2),
          Text(
            formatWeight(context, ref.watch(closetTotalWeightProvider)),
            style: weightDisplayStyle(isOverweight: false).copyWith(fontSize: 30),
          ),
          const SizedBox(height: 2),
          Text(
            [l.itemCount(items.length), l.categoryCount(categoryCount), l.tripCount(tripCount)]
                .join(' · '),
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary.withValues(alpha: 0.8)),
          ),
          if (repair > 0 || replace > 0) const SizedBox(height: 8),
          if (repair > 0)
            _AttentionLine(
              text: l.attentionRepair(repair),
              condition: ItemCondition.wornOut,
              onTap: () => openFiltered(ItemCondition.wornOut),
            ),
          if (replace > 0)
            _AttentionLine(
              text: l.attentionReplace(replace),
              condition: ItemCondition.needsReplacement,
              onTap: () => openFiltered(ItemCondition.needsReplacement),
            ),
        ],
      ),
    );
  }
}

class _AttentionLine extends StatelessWidget {
  const _AttentionLine({required this.text, required this.condition, required this.onTap});

  final String text;
  final ItemCondition condition;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = colorForCondition(condition);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(fontSize: 14, color: color))),
            Icon(Icons.chevron_right, size: 20, color: color),
          ],
        ),
      ),
    );
  }
}

/// At the top of Profile — first who you are, then what you have. Signed
/// out: an invitation to sign in. Signed in: a card with a round initial,
/// the name (or the email, with "add a name"), then sign out and delete.
/// Nothing while the app is still looking in the safe at launch — a blink.
class _AccountSection extends ConsumerWidget {
  const _AccountSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(accountsEnabledProvider)) return const SizedBox.shrink();
    final l = context.l10n;
    final account = ref.watch(accountProvider);
    final rows = switch (account) {
      AccountChecking() => null,
      SignedOut() => [
          _AccountCard(
            initial: null,
            title: l.signInOrCreate,
            titleColor: AppColors.accent,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SignInScreen()),
            ),
          ),
        ],
      SignedIn(:final user) => [
          _AccountCard(
            initial: (user.name ?? user.email).characters.first.toUpperCase(),
            title: user.name ?? user.email,
            subtitle: user.name != null ? user.email : l.addName,
            subtitleColor: user.name != null ? null : AppColors.accent,
            footer: const _SyncLine(),
            onTap: () => editAccountName(context, user.name),
          ),
          _Row(
            label: l.signOut,
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              await ref.read(accountProvider.notifier).logout();
              messenger.showSnackBar(SnackBar(content: Text(l.signedOut)));
            },
          ),
          _Row(
            label: l.deleteAccount,
            color: AppColors.overWeight,
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              if (await confirmDeleteAccount(context)) {
                messenger.showSnackBar(SnackBar(content: Text(l.accountDeleted)));
              }
            },
          ),
        ],
    };
    if (rows == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _Group(children: rows),
    );
  }
}

/// The person, at a glance: a circle with their initial (a person icon when
/// signed out), a title and an optional second line.
class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.initial,
    required this.title,
    required this.onTap,
    this.titleColor,
    this.subtitle,
    this.subtitleColor,
    this.footer,
  });

  final String? initial;
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? footer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondary.withValues(alpha: 0.6);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: initial == null
                  ? Icon(Icons.person_outline, color: AppColors.accent)
                  : Text(
                      initial!,
                      style: TextStyle(color: AppColors.accent, fontSize: 18, fontWeight: FontWeight.w600),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: titleColor ?? AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: subtitleColor ?? AppColors.textSecondary),
                    ),
                  ],
                  if (footer != null) ...[const SizedBox(height: 4), footer!],
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: muted),
          ],
        ),
      ),
    );
  }
}

/// How the last sync went, small and quiet: it's reassurance, not news.
class _SyncLine extends ConsumerWidget {
  const _SyncLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final (icon, text) = switch (ref.watch(syncProvider)) {
      SyncOff() => (null, null),
      Syncing() => (Icons.sync, l.syncing),
      SyncDone(:final at) => (
          Icons.cloud_done_outlined,
          l.syncedAt(MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(at),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
          )),
        ),
      SyncOffline() => (Icons.cloud_off_outlined, l.syncOffline),
      SyncFailed() => (Icons.cloud_off_outlined, l.syncFailed),
    };
    if (text == null) return const SizedBox.shrink();
    final color = AppColors.textSecondary;
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: color)),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 22, bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

/// A card of rows separated by hairlines.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppColors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: AppColors.textPrimary.withValues(alpha: 0.08),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One list row: a label, optionally a value on the right, and a chevron
/// when it leads somewhere.
class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    this.value,
    this.onTap,
    this.color,
    this.enabled = true,
    this.trailingIcon,
  });

  final String label;
  final String? value;
  final VoidCallback? onTap;
  final Color? color;

  /// False greys the row out — e.g. export with nothing to export.
  final bool enabled;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondary.withValues(alpha: 0.6);
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  color: enabled ? (color ?? AppColors.textPrimary) : muted,
                ),
              ),
            ),
            if (value != null)
              Text(value!, style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
            if (trailingIcon != null) ...[
              const SizedBox(width: 2),
              Icon(trailingIcon, size: 20, color: muted),
            ],
          ],
        ),
      ),
    );
  }
}

/// An export row: tap opens a small anchored menu — save the file to the
/// phone (the system "Save as" screen), or send it to another app. The
/// share sheet alone can't save to the phone, which is what most people
/// are actually after.
class _ExportRow extends StatelessWidget {
  const _ExportRow({required this.label, required this.enabled, required this.makeFile});

  final String label;
  final bool enabled;

  /// Builds the file only once an action is picked, from current data.
  final FutureOr<ExportFile> Function() makeFile;

  Future<void> _open(BuildContext context) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final overlay = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final topLeft = box.localToGlobal(Offset(box.size.width / 2, box.size.height), ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: 'save',
          child: _MenuLine(icon: Icons.download_outlined, text: l.saveToPhone),
        ),
        PopupMenuItem(
          value: 'share',
          child: _MenuLine(icon: Icons.ios_share, text: l.sendTo),
        ),
      ],
    );
    if (action == 'save') {
      final file = await makeFile();
      if (await file.save()) messenger.showSnackBar(SnackBar(content: Text(l.fileSaved)));
    } else if (action == 'share') {
      final file = await makeFile();
      await file.share();
    }
  }

  @override
  Widget build(BuildContext context) {
    // A Builder so the menu anchors to this row, not the whole screen.
    return Builder(
      builder: (rowContext) => _Row(
        label: label,
        enabled: enabled,
        trailingIcon: Icons.chevron_right,
        onTap: () => _open(rowContext),
      ),
    );
  }
}

class _MenuLine extends StatelessWidget {
  const _MenuLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: 12),
        Flexible(child: Text(text, style: TextStyle(color: AppColors.textPrimary))),
      ],
    );
  }
}

/// A settings row showing its current value; tap opens an anchored menu of
/// the options, the current one checked.
class _SettingRow<T> extends StatelessWidget {
  const _SettingRow({
    required this.label,
    required this.current,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T current;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    // Anchored under the row's right edge, where the value sits.
    final topLeft = box.localToGlobal(Offset(box.size.width / 2, box.size.height), ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
    final selected = await showMenu<T>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlay.size,
      ),
      items: [
        for (final MapEntry(key: value, value: name) in options.entries)
          PopupMenuItem(
            value: value,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      color: value == current ? AppColors.accent : AppColors.textPrimary,
                      fontWeight: value == current ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ),
                if (value == current) Icon(Icons.check, size: 18, color: AppColors.accent),
              ],
            ),
          ),
      ],
    );
    if (selected != null && selected != current) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    // A Builder so the menu anchors to this row, not the whole screen.
    return Builder(
      builder: (rowContext) => _Row(
        label: label,
        value: options[current],
        trailingIcon: Icons.expand_more,
        onTap: () => _open(rowContext),
      ),
    );
  }
}

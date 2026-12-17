import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../common/input_decoration.dart';
import '../../common/l10n.dart';
import '../../common/theme.dart';
import '../../common/weight_format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../data_transfer/trip_share.dart';

/// Callback signature for sending plain text via the OS share sheet;
/// overridden in widget tests so tests never invoke the platform channel.
typedef ShareTextCallback = Future<void> Function(String text, {String? subject});

final shareTextProvider = Provider<ShareTextCallback>(
  (_) => (text, {subject}) => SharePlus.instance.share(ShareParams(text: text, subject: subject)),
);

/// Opens a preview sheet for sharing a trip's gear list as plain text (copy
/// to clipboard or send via messenger). Defaults to the active trip when it
/// has items, otherwise the first non-empty trip.
Future<void> showTripShareSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _TripShareSheet(),
  );
}

class _TripShareSheet extends ConsumerStatefulWidget {
  const _TripShareSheet();

  @override
  ConsumerState<_TripShareSheet> createState() => _TripShareSheetState();
}

class _TripShareSheetState extends ConsumerState<_TripShareSheet> {
  int? _selectedTripId;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final trips = ref.watch(tripsProvider).value ?? const <Trip>[];
    final summaries = ref.watch(tripSummariesProvider).value ?? const <int, TripSummary>{};
    final activeTrip = ref.watch(activeTripProvider).value;
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];

    final nonEmptyTrips = [
      for (final t in trips)
        if ((summaries[t.id]?.itemCount ?? 0) > 0) t,
    ];

    Trip? selectedTrip;
    if (_selectedTripId != null) {
      selectedTrip = nonEmptyTrips.where((t) => t.id == _selectedTripId).firstOrNull;
    }
    selectedTrip ??= activeTrip != null && nonEmptyTrips.any((t) => t.id == activeTrip.id)
        ? activeTrip
        : nonEmptyTrips.firstOrNull;

    final items = selectedTrip == null
        ? const <Item>[]
        : (ref.watch(tripItemsProvider(selectedTrip.id)).value ?? const <Item>[]);
    final text = selectedTrip == null
        ? ''
        : formatTripListText(
            trip: selectedTrip,
            items: items,
            categories: categories,
            unit: weightUnitOf(context),
            l: l,
          );
    final subject = selectedTrip == null ? null : tripName(l, selectedTrip);

    final muted = AppColors.textSecondary.withValues(alpha: 0.6);
    final softTile = AppColors.textPrimary.withValues(alpha: AppColors.isDark ? 0.06 : 0.055);
    final canShare = text.isNotEmpty && items.isNotEmpty;

    Future<void> copyText() async {
      await Clipboard.setData(ClipboardData(text: text));
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(l.copied)));
    }

    Future<void> sendText() async {
      final share = ref.read(shareTextProvider);
      await share(text, subject: subject);
    }

    final copyButton = FilledButton.tonal(
      onPressed: canShare ? copyText : null,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent.withValues(alpha: AppColors.isDark ? 0.16 : 0.12),
        foregroundColor: AppColors.accent,
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 14, fontWeight: FontWeight.w600),
      ),
      child: Text(l.copy),
    );

    final sendButton = FilledButton(
      onPressed: canShare ? sendText : null,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 14, fontWeight: FontWeight.w600),
      ),
      child: Text(l.sendTo),
    );

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textPrimary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.shareTripTitle,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      tooltip: l.cancel,
                      style: IconButton.styleFrom(
                        backgroundColor: softTile,
                        foregroundColor: muted,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
              if (nonEmptyTrips.length > 1 && selectedTrip != null) ...[
                const SizedBox(height: 12),
                AppSelectField<int>(
                  value: selectedTrip.id,
                  menuColor: AppColors.menuSurfaceOnElevated,
                  pinSelectedFirst: true,
                  options: [
                    for (final t in nonEmptyTrips) SelectOption(t.id, tripName(l, t)),
                  ],
                  onChanged: (id) => setState(() => _selectedTripId = id),
                ),
              ],
              const SizedBox(height: 12),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: softTile,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      text,
                      style: const TextStyle(fontSize: 13, height: 1.45),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  final stacked = constraints.maxWidth < 310 || scale >= 1.5;
                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [copyButton, const SizedBox(height: 8), sendButton],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: copyButton),
                      const SizedBox(width: 10),
                      Expanded(child: sendButton),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'common/l10n.dart';
import 'common/narrow_screen.dart';
import 'common/navigation.dart';
import 'common/product_link.dart';
import 'common/share_receiver.dart';
import 'common/theme.dart';
import 'common/weight_format.dart';
import 'data/database.dart';
import 'data/providers.dart';
import 'features/add_item/add_item_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/data_transfer/import_screen.dart';
import 'features/gear_list/gear_list_screen.dart';
import 'features/intro/everyday_splash_screen.dart';
import 'features/intro/first_launch_intro_screen.dart';
import 'features/intro/start_setup_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/trips/trips_screen.dart';
import 'sync/sync_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFontLicenses();
  // One connection, opened here and handed to Riverpod, rather than letting
  // databaseProvider open its own — the app's theme preference has to be
  // read before the first frame, so something has to open the database
  // before runApp regardless.
  final phoneLanguage = PlatformDispatcher.instance.locale.languageCode;
  final db = AppDatabase(seedLanguage: phoneLanguage);
  final settings = await db.select(db.appSettings).getSingle();
  appThemeMode.value = settings.themeMode;
  appLanguage.value = settings.language;
  appWeightUnit.value = settings.weightUnit;

  runApp(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: BackpackApp(
        showLaunchFlow: true,
        initialHasSeenIntro: settings.hasSeenIntro,
      ),
    ),
  );
}

/// The bundled fonts' OFL licenses, so they show up with the others in the
/// system licenses page.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, file) in [('Inter', 'OFL-Inter.txt'), ('Lora', 'OFL-Lora.txt')]) {
      yield LicenseEntryWithLineBreaks([family], await rootBundle.loadString('assets/fonts/$file'));
    }
  });
}

/// A plain `const HomeShell()` below (or a `StatelessWidget` here) would let
/// Flutter treat the whole app subtree as unchanged when the system's
/// light/dark setting flips — [AppColors] reads the platform brightness
/// directly rather than through an `InheritedWidget`, so nothing "depends"
/// on it in the way Flutter's rebuild tracking looks for. Observing
/// [WidgetsBindingObserver] and forcing a `setState` on change is what
/// actually gets every descendant to rebuild and re-read the new colors.
class BackpackApp extends StatefulWidget {
  const BackpackApp({
    super.key,
    this.showLaunchFlow = false,
    this.initialHasSeenIntro = true,
  });

  /// True in [main] so real launches show the first-launch intro or everyday
  /// splash; false by default so widget tests mounting `const BackpackApp()`
  /// land straight on [HomeShell].
  final bool showLaunchFlow;
  final bool initialHasSeenIntro;

  @override
  State<BackpackApp> createState() => _BackpackAppState();
}

class _BackpackAppState extends State<BackpackApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The system-brightness case is covered by the observer below; this
    // covers the user's own choice from Профиль changing instead (the same
    // for language and weight units).
    appThemeMode.addListener(_onSettingChanged);
    appLanguage.addListener(_onSettingChanged);
    appWeightUnit.addListener(_onSettingChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appThemeMode.removeListener(_onSettingChanged);
    appLanguage.removeListener(_onSettingChanged);
    appWeightUnit.removeListener(_onSettingChanged);
    super.dispose();
  }

  void _onSettingChanged() => setState(() {});

  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Backpack',
      theme: buildAppTheme(),
      // Null follows the phone; a phone in neither language gets English,
      // the first supported locale. The delegates also translate the
      // framework's own UI (date picker, text-selection menu).
      locale: localeFor(appLanguage.value),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: fitTextToNarrowScreens,
      // Not `const` — a `const HomeShell()` would be the exact same object
      // reference on every rebuild, and Flutter skips rebuilding a child
      // entirely when it's handed the identical widget instance again, which
      // would defeat the observer above.
      home: widget.showLaunchFlow
          ? _LaunchGate(initialHasSeenIntro: widget.initialHasSeenIntro)
          : HomeShell(),
    );
  }
}

/// Coordinates startup once per launch:
/// - First launch (`!initialHasSeenIntro`): plays the 8.6 s V8.2 intro; if the
///   closet has zero items, follows with the one-time [StartSetupScreen] before
///   entering [HomeShell]. Existing installs with items skip straight to
///   [HomeShell] and save `hasSeenIntro = true`.
/// - Returning launch: overlays the ~0.9 s everyday patch splash on [HomeShell].
enum _LaunchStage { intro, setup, home }

class _LaunchGate extends ConsumerStatefulWidget {
  const _LaunchGate({required this.initialHasSeenIntro});

  final bool initialHasSeenIntro;

  @override
  ConsumerState<_LaunchGate> createState() => _LaunchGateState();
}

class _LaunchGateState extends ConsumerState<_LaunchGate> {
  late _LaunchStage _stage =
      widget.initialHasSeenIntro ? _LaunchStage.home : _LaunchStage.intro;
  bool _advancingIntro = false;
  bool _launchImportOnHome = false;

  Future<void> _finishIntro() async {
    if (_stage != _LaunchStage.intro || _advancingIntro) return;
    _advancingIntro = true;
    final db = ref.read(databaseProvider);
    final hasItems = (await (db.select(db.items)..limit(1)).get()).isNotEmpty;
    if (!mounted) return;
    if (hasItems) {
      unawaited(db.markIntroSeen());
      setState(() => _stage = _LaunchStage.home);
    } else {
      setState(() => _stage = _LaunchStage.setup);
    }
  }

  void _finishSetup({required bool launchImport}) {
    if (_stage != _LaunchStage.setup) return;
    setState(() {
      _launchImportOnHome = launchImport;
      _stage = _LaunchStage.home;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.initialHasSeenIntro) {
      // Not `const` so theme/language rebuilds propagate straight to HomeShell.
      return EverydaySplashScreen(child: HomeShell());
    }
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 360),
      child: switch (_stage) {
        _LaunchStage.intro => FirstLaunchIntroScreen(
            key: const ValueKey('first-launch-intro'),
            onComplete: _finishIntro,
          ),
        _LaunchStage.setup => StartSetupScreen(
            key: const ValueKey('start-setup'),
            onComplete: _finishSetup,
          ),
        _LaunchStage.home => HomeShell(
            key: const ValueKey('home-shell'),
            startImportOnMount: _launchImportOnHome,
          ),
      },
    );
  }
}

const _wideNavigationWidth = 600.0;
const _wideNavigationRowWidth = 480.0;

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, this.startImportOnMount = false});

  /// True right after tapping "Импортировать из файла" on [StartSetupScreen].
  final bool startImportOnMount;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  StreamSubscription<SharePayload>? _shareSub;

  @override
  void initState() {
    super.initState();
    final receiver = ref.read(shareReceiverProvider);
    _shareSub = receiver.stream.listen(_handleShare);
    unawaited(receiver.start());
    if (widget.startImportOnMount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(startImport(context));
      });
    }
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    super.dispose();
  }

  Future<void> _handleShare(SharePayload payload) async {
    if (!mounted) return;
    final draft = extractSharedProduct(payload.text, subject: payload.subject);
    if (draft == null) return;
    final newId = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => AddItemScreen(
          initialSharedLink: draft.link.toString(),
          initialSharedName: draft.title,
          initialSharedWeightGrams: draft.weightGrams,
          autoFetchFromLink: true,
        ),
      ),
    );
    if (!mounted || newId == null) return;
    ref.read(revealItemProvider.notifier).state = newId;
    ref.read(currentTabProvider.notifier).state = 1;
  }

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(currentTabProvider);
    final l = context.l10n;
    final wideNavigation = MediaQuery.sizeOf(context).width >= _wideNavigationWidth;
    // Keeps sync running for as long as the app is: it starts and stops
    // with signing in and out by itself.
    ref.watch(syncProvider);

    return Scaffold(
      // Not `const` here either, for the same reason as `home:` above — a
      // canonicalized const screen widget would never rebuild on a
      // brightness change even though its own ancestor just did.
      body: switch (tab) {
        0 => DashboardScreen(),
        1 => GearListScreen(),
        2 => TripsScreen(),
        _ => ProfileScreen(),
      },
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.card,
          boxShadow: [
            BoxShadow(
              color: AppColors.textPrimary.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        // Tab labels grow with the system font only up to ×1.3, as Material's
        // own navigation bar does: at ×2 five labels can't fit a phone's width.
        child: SafeArea(
          child: Align(
            heightFactor: 1,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: SizedBox(
                width: wideNavigation ? _wideNavigationRowWidth : double.infinity,
                height: wideNavigation ? 72 : 64,
                child: Row(
                  children: [
                    Expanded(
                      child: _NavItem(
                        icon: Icons.dashboard_outlined,
                        label: l.navHome,
                        selected: tab == 0,
                        onTap: () => ref.read(currentTabProvider.notifier).state = 0,
                      ),
                    ),
                    Expanded(
                      child: _NavItem(
                        icon: Icons.list_alt,
                        label: l.navInventory,
                        selected: tab == 1,
                        onTap: () => ref.read(currentTabProvider.notifier).state = 1,
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: _AddButton(
                          // A new item lands in the closet, not in the trip, so
                          // after saving show it in Инвентарь.
                          onTap: () async {
                            final newId = await Navigator.of(context).push<int>(
                              MaterialPageRoute(builder: (_) => const AddItemScreen()),
                            );
                            if (newId == null) return;
                            ref.read(revealItemProvider.notifier).state = newId;
                            ref.read(currentTabProvider.notifier).state = 1;
                          },
                        ),
                      ),
                    ),
                    Expanded(
                      child: _NavItem(
                        icon: Icons.map_outlined,
                        label: l.navTrips,
                        selected: tab == 2,
                        onTap: () => ref.read(currentTabProvider.notifier).state = 2,
                      ),
                    ),
                    Expanded(
                      child: _NavItem(
                        icon: Icons.person_outline,
                        label: l.navProfile,
                        selected: tab == 3,
                        onTap: () => ref.read(currentTabProvider.notifier).state = 3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : AppColors.textSecondary;
    final width = MediaQuery.sizeOf(context).width;
    final labelSize = switch (width) {
      >= _wideNavigationWidth => 14.0,
      < narrowScreenWidth => 10.0,
      _ => 11.0,
    };
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: width >= _wideNavigationWidth ? 28 : 24),
          const SizedBox(height: 2),
          // One line always; a label too long for its slot shrinks a little
          // rather than wrapping or being cut ("Инвентарь" on a narrow phone).
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: labelSize,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
        child: const Icon(Icons.add, color: Colors.white, size: 26),
      ),
    );
  }
}

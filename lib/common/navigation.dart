import 'package:flutter_riverpod/legacy.dart';

/// Which bottom-nav tab is showing. Lives outside HomeShell's local state so
/// any screen can request a tab switch (e.g. Dashboard's "go create a trip"
/// prompt) without prop-drilling a callback.
final currentTabProvider = StateProvider<int>((ref) => 1);

/// An item Инвентарь should show the next time it builds — open its
/// category, scroll to it and light it up for a moment. Set right after an
/// item is added; Инвентарь clears it once the item is on screen, so it
/// happens only once.
final revealItemProvider = StateProvider<int?>((ref) => null);

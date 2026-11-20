import 'package:flutter/widgets.dart';

/// [padding] for a screen's scrolling content, plus room for the phone's
/// own buttons at the bottom. Since Android 15 the app draws under them,
/// so without this the last thing in the list (often the main button)
/// can't be scrolled out from under the "back / home" bar. On a tab with
/// the app's own bottom bar this adds nothing: that bar takes the room.
EdgeInsets clearOfSystemBar(BuildContext context, EdgeInsets padding) =>
    padding.copyWith(bottom: padding.bottom + MediaQuery.paddingOf(context).bottom);

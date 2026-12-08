import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:url_launcher/url_launcher.dart';

import 'l10n.dart';

/// Opens an external HTTP(S) product link in the matching store app or browser,
/// falling back to the platform default handler before reporting an error.
Future<void> openExternalProductLink(BuildContext context, Uri link) async {
  for (final mode in const [LaunchMode.externalApplication, LaunchMode.platformDefault]) {
    try {
      if (await launchUrl(link, mode: mode)) return;
    } on PlatformException {
      // Try the next launch mode before reporting failure.
    }
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(context.l10n.productLinkOpenFailed)),
  );
}

import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the app's bundled fonts (and Material icons from the Flutter SDK)
/// into the test engine. Without this every glyph is a square block, so a
/// test can't tell whether a label really fits.
Future<void> loadRealFonts() async {
  const families = {
    'Inter': ['Inter-Regular', 'Inter-Medium', 'Inter-SemiBold', 'Inter-Bold'],
    'Lora': ['Lora-Medium'],
  };
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
    }
    await loader.load();
  }

  final sdk = Platform.environment['FLUTTER_ROOT'];
  final icons = File('$sdk/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  if (sdk != null && icons.existsSync()) {
    final bytes = icons.readAsBytesSync();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

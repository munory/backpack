import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef SharePayload = ({String text, String? subject});

/// Receives plain text shared into Backpack from Android's system Share Sheet
/// (e.g. Ozon, Wildberries, or a mobile browser).
class ShareReceiver {
  ShareReceiver({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.munory.backpack/share');

  final MethodChannel _channel;
  final _controller = StreamController<SharePayload>.broadcast();
  bool _started = false;

  Stream<SharePayload> get stream => _controller.stream;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler(_onCall);
    try {
      final raw = await _channel.invokeMethod<Object?>('consumeInitialShare');
      final payload = _parsePayload(raw);
      if (payload != null && !_controller.isClosed) {
        _controller.add(payload);
      }
    } on MissingPluginException {
      // Non-Android platforms and widget tests without a registered channel.
    }
  }

  Future<void> _onCall(MethodCall call) async {
    if (call.method != 'sharedText') return;
    final payload = _parsePayload(call.arguments);
    if (payload != null && !_controller.isClosed) {
      _controller.add(payload);
    }
  }

  SharePayload? _parsePayload(Object? raw) {
    if (raw is! Map) return null;
    final text = raw['text'];
    if (text is! String || text.trim().isEmpty) return null;
    final subject = raw['subject'];
    return (text: text, subject: subject is String && subject.trim().isNotEmpty ? subject : null);
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    _controller.close();
  }
}

final shareReceiverProvider = Provider<ShareReceiver>((ref) {
  final receiver = ShareReceiver();
  ref.onDispose(receiver.dispose);
  return receiver;
});

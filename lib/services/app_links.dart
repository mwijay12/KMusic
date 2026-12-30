import 'dart:io';

import 'package:flutter/services.dart';

/// Opens the supplied creator contact details without adding a third-party
/// dependency to the player. Android handles the intent natively; other
/// platforms fall back to copying the value so it remains usable.
class AppLinks {
  AppLinks._();

  static const MethodChannel _channel = MethodChannel('audenic/app_links');

  static Future<void> open(String target) async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<void>('open', {'target': target});
        return;
      } on PlatformException {
        // Fall through to clipboard if no browser/dialer is installed.
      } on MissingPluginException {
        // Widget tests and non-Android runtimes use the clipboard fallback.
      }
    }
    await Clipboard.setData(ClipboardData(text: target));
  }
}

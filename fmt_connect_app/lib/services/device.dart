import 'package:flutter/services.dart';

/// Dart side of native/MainActivity.kt: phone contacts and opening files.
class Device {
  static const _channel = MethodChannel('fmt_connect/device');

  static Future<bool> canReadContacts() async =>
      await _channel.invokeMethod<String>('contactsStatus') == 'granted';

  /// 'granted' | 'denied' | 'blocked' (only the settings page can change it).
  static Future<String> requestContacts() async =>
      await _channel.invokeMethod<String>('requestContacts') ?? 'denied';

  /// Flat triples: name, number as typed, E.164 number ('' when unknown).
  static Future<List<String>> loadContacts() async =>
      await _channel.invokeListMethod<String>('loadContacts') ?? const [];

  /// False when the phone has no app for this kind of file.
  static Future<bool> openFile(String path, String mime) async =>
      await _channel.invokeMethod<bool>(
          'openFile', {'path': path, 'mime': mime}) ??
      false;

  static Future<void> openAppSettings() =>
      _channel.invokeMethod<void>('openAppSettings');
}

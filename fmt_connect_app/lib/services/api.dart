import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'settings.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

/// Talks to the deployed FMT Connect web app's API routes
/// (`/api/whatsapp/send`, `/api/whatsapp/react`).
///
/// Those routes authenticate with the Supabase SSR cookie
/// (`sb-<ref>-auth-token`, "base64-" + base64url(session JSON), chunked
/// at 3180 chars — the @supabase/ssr format). A native app has no
/// browser cookie jar, so we build that cookie from the live session
/// and send it explicitly. No server change needed.
class Api {
  static const _chunk = 3180;

  static SupabaseClient get _sb => Supabase.instance.client;

  static Future<Session> _freshSession({bool force = false}) async {
    var session = _sb.auth.currentSession;
    if (session == null) throw ApiException('Session khatam ho gaya — dobara login karein');
    // Refresh here (not on the server) so the server never rotates the
    // refresh token out from under the app.
    final exp = _expiresAt(session);
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (force || exp - now < 120) {
      final res = await _sb.auth.refreshSession();
      session = res.session ?? _sb.auth.currentSession;
      if (session == null) throw ApiException('Session refresh nahi hua');
    }
    return session;
  }

  static int _expiresAt(Session s) {
    if (s.expiresAt != null) return s.expiresAt!;
    try {
      final parts = s.accessToken.split('.');
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      return (jsonDecode(payload)['exp'] as num).toInt();
    } catch (_) {
      return 0;
    }
  }

  static String _cookieHeader(Session s) {
    final sessionJson = <String, dynamic>{
      'access_token': s.accessToken,
      'token_type': s.tokenType,
      'expires_in': s.expiresIn ?? 3600,
      'expires_at': _expiresAt(s),
      'refresh_token': s.refreshToken,
      'user': s.user.toJson(),
    };
    final encoded = 'base64-${base64Url.encode(utf8.encode(jsonEncode(sessionJson))).replaceAll('=', '')}';
    final name = 'sb-${AppConfig.projectRef}-auth-token';
    if (encoded.length <= _chunk) return '$name=$encoded';
    final parts = <String>[];
    for (var i = 0, n = 0; i < encoded.length; i += _chunk, n++) {
      final end = (i + _chunk < encoded.length) ? i + _chunk : encoded.length;
      parts.add('$name.$n=${encoded.substring(i, end)}');
    }
    return parts.join('; ');
  }

  static Future<Map<String, dynamic>> _post(
      String path, Map<String, dynamic> body) async {
    final base = AppSettings.instance.apiBase;
    if (base.isEmpty) {
      throw ApiException('Settings mein FMT Connect web URL daalein');
    }
    final session = await _freshSession();
    final res = await http
        .post(
          Uri.parse('$base$path'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Cookie': _cookieHeader(session),
            'Authorization': 'Bearer ${session.accessToken}',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 45));

    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {}

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final err = data['error']?.toString();
      if (res.statusCode == 401) {
        throw ApiException(err ?? 'Server ne login accept nahi kiya (401)');
      }
      throw ApiException(err ?? 'Server error ${res.statusCode}');
    }
    return data;
  }

  static Future<void> sendText(String conversationId, String text,
      {String? replyToId}) async {
    await _post('/api/whatsapp/send', {
        'conversation_id': conversationId,
        'message_type': 'text',
        'content_text': text,
        if (replyToId != null) 'reply_to_message_id': replyToId,
      });
  }

  static Future<void> sendMedia({
    required String conversationId,
    required String kind, // image | video | audio | document
    required String mediaUrl,
    String? caption,
    String? filename,
    String? replyToId,
  }) async {
    await _post('/api/whatsapp/send', {
        'conversation_id': conversationId,
        'message_type': kind,
        'media_url': mediaUrl,
        if (caption != null && caption.isNotEmpty) 'content_text': caption,
        if (filename != null) 'filename': filename,
        if (replyToId != null) 'reply_to_message_id': replyToId,
      });
  }

  static Future<void> sendTemplate({
    String? conversationId,
    String? contactId,
    required String templateName,
    String? language,
    required List<String> bodyParams,
    String? headerText,
    required String renderedBody,
  }) async {
    await _post('/api/whatsapp/send', {
        if (conversationId != null) 'conversation_id': conversationId,
        if (contactId != null) 'contact_id': contactId,
        'message_type': 'template',
        'template_name': templateName,
        if (language != null) 'template_language': language,
        'template_message_params': {
          'body': bodyParams,
          if (headerText != null) 'headerText': headerText,
        },
        'template_params': bodyParams,
        'content_text': renderedBody,
      });
  }

  /// Media URLs are absolute Storage URLs, or `/api/whatsapp/media/<id>` on
  /// the web app when the file could not be copied to Storage.
  static String resolveUrl(String url) {
    if (url.startsWith('http')) return url;
    final base = AppSettings.instance.apiBase;
    return base.isEmpty ? url : '$base$url';
  }

  static bool isOwnServer(Uri uri) {
    final base = Uri.tryParse(AppSettings.instance.apiBase);
    return base != null &&
        base.host.isNotEmpty &&
        uri.scheme == base.scheme &&
        uri.host == base.host &&
        uri.port == base.port;
  }

  /// The web app only hands out media to a signed-in member, so those
  /// requests need the login cookie. Every other host gets no headers — the
  /// session must never leave our own server.
  static Future<Map<String, String>> mediaHeaders(Uri uri,
      {bool refresh = false}) async {
    if (!isOwnServer(uri)) return const {};
    final session = await _freshSession(force: refresh);
    return {
      'Cookie': _cookieHeader(session),
      'Authorization': 'Bearer ${session.accessToken}',
    };
  }

  static Future<void> react(String messageId, String emoji) async {
    await _post('/api/whatsapp/react', {'message_id': messageId, 'emoji': emoji});
  }
}

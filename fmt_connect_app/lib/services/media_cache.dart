import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'api.dart';

enum MediaFailure {
  /// No connection, or it dropped midway.
  offline,

  /// The server no longer accepts this login.
  signedOut,

  /// The server answered, but it doesn't have the file.
  unavailable,
}

class MediaException implements Exception {
  final MediaFailure reason;
  const MediaException(this.reason);
}

/// Downloads chat media — with the login when it comes from our own server —
/// and keeps it in the app's cache folder, so a photo loads once and then
/// opens instantly, also offline.
class MediaCache {
  static const _maxBytes = 250 * 1024 * 1024;
  static const _parallel = 4;

  static http.Client client = http.Client();

  static final _inFlight = <String, Future<File>>{};
  static final _queue = Queue<Completer<void>>();
  static int _running = 0;
  static Directory? _dir;

  @visibleForTesting
  static set directory(Directory dir) => _dir = dir;

  static Future<File> file(String url) {
    final running = _inFlight[url];
    if (running != null) return running;
    final f = _load(url).whenComplete(() {
      _inFlight.remove(url);
    });
    return _inFlight[url] = f;
  }

  /// Customer photos and files should not outlive the login.
  static Future<void> clear() async {
    try {
      final dir = await _root();
      await for (final f in dir.list()) {
        await f.delete();
      }
    } catch (_) {}
  }

  static Future<void> forget(String url) async {
    try {
      await File('${(await _root()).path}/${keyFor(url)}').delete();
    } catch (_) {}
  }

  static Future<Directory> _root() async {
    final known = _dir;
    if (known != null) return known;
    final dir = Directory('${(await getTemporaryDirectory()).path}/media');
    await dir.create(recursive: true);
    return _dir = dir;
  }

  /// The end of the URL holds the media id or timestamped file name.
  @visibleForTesting
  static String keyFor(String url) {
    final safe = url.replaceAll(RegExp(r'[^A-Za-z0-9.]+'), '_');
    return safe.length <= 150 ? safe : safe.substring(safe.length - 150);
  }

  static Future<File> _load(String url) async {
    final dir = await _root();
    final target = File('${dir.path}/${keyFor(url)}');
    if (await target.exists() && await target.length() > 0) {
      try {
        await target.setLastModified(DateTime.now());
      } catch (_) {}
      return target;
    }
    await _acquire();
    try {
      final bytes = await _download(url);
      await dir.create(recursive: true);
      final part = File('${target.path}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(target.path);
    } finally {
      _release();
    }
    unawaited(_trim(dir));
    return target;
  }

  static Future<Uint8List> _download(String url) async {
    final uri = Uri.tryParse(Api.resolveUrl(url));
    if (uri == null || !uri.hasScheme) {
      throw const MediaException(MediaFailure.unavailable);
    }
    var refresh = false;
    for (var attempt = 0;; attempt++) {
      final Map<String, String> headers;
      try {
        headers = await Api.mediaHeaders(uri, refresh: refresh);
      } catch (_) {
        throw const MediaException(MediaFailure.signedOut);
      }

      final http.Response res;
      try {
        res = await client
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 60));
      } catch (_) {
        if (attempt == 0) continue;
        throw const MediaException(MediaFailure.offline);
      }

      if (res.statusCode == 401 && Api.isOwnServer(uri)) {
        if (attempt == 0) {
          refresh = true;
          continue;
        }
        throw const MediaException(MediaFailure.signedOut);
      }
      // Our server reports trouble as JSON; that must not be saved as a photo.
      final isError = Api.isOwnServer(uri) &&
          (res.headers['content-type'] ?? '').startsWith('application/json');
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty && !isError) {
        return res.bodyBytes;
      }
      throw const MediaException(MediaFailure.unavailable);
    }
  }

  static Future<void> _acquire() async {
    if (_running < _parallel) {
      _running++;
      return;
    }
    final turn = Completer<void>();
    _queue.add(turn);
    await turn.future; // the finished download hands over its slot
  }

  static void _release() {
    if (_queue.isEmpty) {
      _running--;
    } else {
      _queue.removeFirst().complete();
    }
  }

  static Future<void> _trim(Directory dir) async {
    try {
      final files = <(File, FileStat)>[];
      var total = 0;
      await for (final e in dir.list()) {
        if (e is! File) continue;
        final stat = await e.stat();
        files.add((e, stat));
        total += stat.size;
      }
      if (total <= _maxBytes) return;
      files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      for (final (file, stat) in files) {
        if (total <= _maxBytes * 0.8) break;
        await file.delete();
        total -= stat.size;
      }
    } catch (_) {}
  }
}

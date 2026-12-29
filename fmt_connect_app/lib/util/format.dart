import 'package:intl/intl.dart';

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Chat-list timestamp: time today, "Yesterday", weekday this week,
/// otherwise a short date.
String listTime(DateTime? t) {
  if (t == null) return '';
  final now = DateTime.now();
  if (sameDay(t, now)) return DateFormat('h:mm a').format(t).toLowerCase();
  final y = now.subtract(const Duration(days: 1));
  if (sameDay(t, y)) return 'Yesterday';
  if (now.difference(t).inDays < 7) return DateFormat('EEE').format(t);
  if (t.year == now.year) return DateFormat('d MMM').format(t);
  return DateFormat('d/M/yy').format(t);
}

String bubbleTime(DateTime t) => DateFormat('h:mm a').format(t).toLowerCase();

String dayLabel(DateTime t) {
  final now = DateTime.now();
  if (sameDay(t, now)) return 'Today';
  if (sameDay(t, now.subtract(const Duration(days: 1)))) return 'Yesterday';
  if (now.difference(t).inDays < 7) return DateFormat('EEEE').format(t);
  if (t.year == now.year) return DateFormat('d MMMM').format(t);
  return DateFormat('d MMMM y').format(t);
}

/// Remaining time in WhatsApp's 24h customer-service window.
String windowLabel(DateTime? lastCustomer) {
  if (lastCustomer == null) return 'Customer ne abhi message nahi kiya';
  final left = lastCustomer.add(const Duration(hours: 24)).difference(DateTime.now());
  if (left.isNegative) return '24 ghante ki window band';
  final h = left.inHours;
  final m = left.inMinutes % 60;
  if (h > 0) return 'Reply ke liye ${h}h ${m}m baaki';
  return 'Reply ke liye ${m}m baaki';
}

bool windowOpen(DateTime? lastCustomer) =>
    lastCustomer != null &&
    DateTime.now().difference(lastCustomer) < const Duration(hours: 24);

String initials(String name) {
  final parts = name
      .replaceAll(RegExp(r'[^A-Za-z0-9ऀ-ॿ ]'), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '#';
  if (RegExp(r'^[0-9]').hasMatch(parts.first)) return '#';
  final a = parts.first.characters1;
  final b = parts.length > 1 ? parts.last.characters1 : '';
  return (a + b).toUpperCase();
}

extension _FirstChar on String {
  String get characters1 => isEmpty ? '' : String.fromCharCode(runes.first);
}

String mimeFor(String fileName) {
  final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  const map = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'mp4': 'video/mp4',
    '3gp': 'video/3gpp',
    'mov': 'video/quicktime',
    'mp3': 'audio/mpeg',
    'm4a': 'audio/mp4',
    'aac': 'audio/aac',
    'ogg': 'audio/ogg',
    'opus': 'audio/ogg',
    'amr': 'audio/amr',
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx':
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'ppt': 'application/vnd.ms-powerpoint',
    'pptx':
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'txt': 'text/plain',
    'csv': 'text/csv',
  };
  return map[ext] ?? 'application/octet-stream';
}

/// Which WhatsApp media kind a file goes out as.
String kindFor(String mime) {
  if (mime.startsWith('image/') && mime != 'image/gif') return 'image';
  if (mime.startsWith('video/')) return 'video';
  if (mime.startsWith('audio/')) return 'audio';
  return 'document';
}

String fileNameFromUrl(String url) {
  final path = Uri.tryParse(url)?.pathSegments;
  if (path == null || path.isEmpty) return 'Document';
  var n = Uri.decodeComponent(path.last);
  n = n.replaceFirst(RegExp(r'^\d{10,}-'), '');
  return n;
}

/// Short preview for the chat list's last-message line.
String previewText(String? t) {
  if (t == null || t.trim().isEmpty) return '';
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

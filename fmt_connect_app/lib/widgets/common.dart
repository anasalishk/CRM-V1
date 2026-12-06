import 'package:flutter/material.dart';

import '../theme.dart';
import '../util/format.dart';

/// "Fmt. Connect" wordmark — Bagel Fat One "Fmt." + Mr Dafoe "Connect"
/// with an orange pen-stroke underline, same as the web logo.
class FmtLogo extends StatelessWidget {
  final double size;
  final bool onDark;
  const FmtLogo({super.key, this.size = 26, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final dark = onDark || Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : Fmt.ink;
    final script = dark ? const Color(0xFF9DBBFA) : Fmt.blue;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'F', style: TextStyle(color: Fmt.orangeF)),
            TextSpan(text: 'mt.', style: TextStyle(color: ink)),
          ]),
          style: TextStyle(
              fontFamily: 'BagelFatOne', fontSize: size, height: 1.0),
        ),
        SizedBox(width: size * 0.22),
        Transform.rotate(
          angle: -0.07,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: size * 0.1,
                right: -size * 0.05,
                bottom: -size * 0.08,
                child: Container(
                  height: size * 0.17,
                  decoration: BoxDecoration(
                    color: Fmt.orange.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(size),
                  ),
                ),
              ),
              Text(
                'Connect',
                style: TextStyle(
                  fontFamily: 'MrDafoe',
                  fontSize: size * 1.22,
                  height: 1.0,
                  color: script,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

const _avatarPalette = [
  Color(0xFF1A56DB),
  Color(0xFFF97316),
  Color(0xFF10B981),
  Color(0xFF8B5CF6),
  Color(0xFFE5484D),
  Color(0xFF0EA5E9),
  Color(0xFFD97706),
  Color(0xFFDB2777),
];

class ContactAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;
  final String seed;
  const ContactAvatar(
      {super.key,
      required this.name,
      required this.seed,
      this.url,
      this.size = 50});

  @override
  Widget build(BuildContext context) {
    final color = _avatarPalette[seed.hashCode.abs() % _avatarPalette.length];
    final letters = initials(name);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.85), color],
        ),
      ),
      child: letters == '#'
          ? Icon(Icons.person_rounded, color: Colors.white, size: size * 0.55)
          : Text(
              letters,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: size * 0.36,
                letterSpacing: 0.5,
              ),
            ),
    );
    if (url == null || url!.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

/// Status pill used for open / pending / closed.
class StatusPill extends StatelessWidget {
  final String status;
  final bool dense;
  const StatusPill({super.key, required this.status, this.dense = false});

  static Color colorFor(String s) {
    switch (s) {
      case 'pending':
        return Fmt.saffron;
      case 'closed':
        return const Color(0xFF8A94A8);
      default:
        return Fmt.mint;
    }
  }

  static String labelFor(String s) {
    switch (s) {
      case 'pending':
        return 'Pending';
      case 'closed':
        return 'Closed';
      default:
        return 'Open';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorFor(status);
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: dense ? 7 : 10, vertical: dense ? 2 : 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(labelFor(status),
            style: TextStyle(
                fontSize: dense ? 10.5 : 12,
                fontWeight: FontWeight.w600,
                color: c)),
      ]),
    );
  }
}

Color hexColor(String hex, {Color fallback = Fmt.blue}) {
  var h = hex.replaceAll('#', '');
  if (h.length == 6) h = 'FF$h';
  final v = int.tryParse(h, radix: 16);
  return v == null ? fallback : Color(v);
}

class TagChip extends StatelessWidget {
  final String name;
  final String color;
  const TagChip({super.key, required this.name, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = hexColor(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(name,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w600, color: c)),
    );
  }
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            color: error ? const Color(0xFFFF8A8D) : const Color(0xFF6EE7B7),
            size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(msg)),
      ]),
    ));
}

/// Soft dotted wallpaper behind the chat thread.
class ChatWallpaper extends StatelessWidget {
  final Widget child;
  const ChatWallpaper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = ChatColors.of(context);
    return CustomPaint(
      painter: _DotsPainter(c.wallpaper, c.wallpaperDot),
      child: child,
    );
  }
}

class _DotsPainter extends CustomPainter {
  final Color bg;
  final Color dot;
  _DotsPainter(this.bg, this.dot);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    final p = Paint()..color = dot;
    const gap = 22.0;
    var row = 0;
    for (double y = 6; y < size.height; y += gap, row++) {
      final off = row.isEven ? 0.0 : gap / 2;
      for (double x = 6 + off; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.3, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotsPainter old) =>
      old.bg != bg || old.dot != dot;
}

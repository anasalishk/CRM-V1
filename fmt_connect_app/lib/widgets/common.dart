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

/// Soft tile + strong initials. Opaque, so an avatar looks the same on the ink
/// header and on the white list.
const _avatarTones = [
  (Color(0xFFDCE7FD), Color(0xFF1A48B8)),
  (Color(0xFFFFE6D3), Color(0xFFAD460A)),
  (Color(0xFFD3F4E7), Color(0xFF0B6B4F)),
  (Color(0xFFE9E1FD), Color(0xFF5B36B8)),
  (Color(0xFFFBDDDE), Color(0xFFAE2A30)),
  (Color(0xFFD6EFFB), Color(0xFF0B5E86)),
  (Color(0xFFFBEBCB), Color(0xFF855504)),
  (Color(0xFFFBDCEB), Color(0xFFA01C5C)),
];

/// Numbers nobody has named yet.
const _namelessTone = (Color(0xFFE3E8F1), Color(0xFF5B6577));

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
    final letters = initials(name);
    final nameless = letters == '#';
    final n = seed.codeUnits.fold<int>(0, (sum, c) => (sum * 31 + c) & 0xFFFF);
    final (bg, fg) =
        nameless ? _namelessTone : _avatarTones[n % _avatarTones.length];
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
      child: nameless
          ? Icon(Icons.person_rounded, color: fg, size: size * 0.52)
          : Text(
              letters,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                fontSize: size * 0.35,
                height: 1.1,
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

/// Ink band on top, content on a sheet that rises over it. Every tab uses it.
class SheetPage extends StatelessWidget {
  final Widget header;
  final Widget body;
  final Color? sheetColor;
  const SheetPage(
      {super.key, required this.header, required this.body, this.sheetColor});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    return AnnotatedRegion(
      value: overlayStyle(Theme.of(context).brightness),
      child: Scaffold(
        backgroundColor: cc.header,
        body: Column(children: [
          SafeArea(bottom: false, child: header),
          Expanded(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
              child: Material(color: sheetColor ?? cc.sheet, child: body),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Search box for the ink header.
class HeaderSearch extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  const HeaderSearch(
      {super.key,
      required this.controller,
      required this.hint,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: 1.4),
        );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      cursorColor: Fmt.orangeF,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 14.5, color: cc.headerMuted),
        prefixIcon: Icon(Icons.search_rounded, color: cc.headerMuted),
        suffixIcon: ValueListenableBuilder(
          valueListenable: controller,
          builder: (_, v, __) => v.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Search hatayein',
                  icon: Icon(Icons.close_rounded, color: cc.headerMuted),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
        fillColor: cc.headerField,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: border(Colors.transparent),
        enabledBorder: border(Colors.transparent),
        focusedBorder: border(cc.headerMuted.withValues(alpha: 0.6)),
      ),
    );
  }
}

/// One row of choices at the top of a list. The chosen one is filled.
class FilterRow extends StatelessWidget {
  final List<(String, String)> options;
  final String selected;
  final ValueChanged<String> onSelect;
  const FilterRow(
      {super.key,
      required this.options,
      required this.selected,
      required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 56,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final (key, label) = options[i];
          final on = key == selected;
          return Semantics(
            button: true,
            selected: on,
            child: Material(
              color: on
                  ? (dark ? cs.primary.withValues(alpha: 0.2) : Fmt.ink)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelect(key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Center(
                    child: Text(label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                          color: on
                              ? (dark ? cs.primary : Colors.white)
                              : cc.meta,
                        )),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Icon, one line, what to do next.
class EmptyNote extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  const EmptyNote(
      {super.key,
      required this.icon,
      required this.title,
      required this.detail});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 90, 40, 0),
      child: Column(children: [
        Icon(icon, size: 44, color: cs.primary),
        const SizedBox(height: 16),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(detail,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: cc.meta)),
      ]),
    );
  }
}

/// Status pill used for open / pending / closed.
class StatusPill extends StatelessWidget {
  final String status;
  final bool dense;

  /// For the ink header.
  final bool onInk;
  const StatusPill(
      {super.key,
      required this.status,
      this.dense = false,
      this.onInk = false});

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
    final cc = ChatColors.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: dense ? 7 : 10, vertical: dense ? 2 : 4),
      decoration: BoxDecoration(
        color: onInk ? cc.headerField : cc.subtle,
        borderRadius: BorderRadius.circular(8),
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
                color: onInk ? Colors.white : cc.meta)),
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
    final cc = ChatColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cc.subtle,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 7,
          height: 7,
          decoration:
              BoxDecoration(color: hexColor(color), shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: cc.inText)),
        ),
      ]),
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

/// Line-drawn chat doodles, the same tile the web inbox uses.
class ChatWallpaper extends StatelessWidget {
  final Widget child;
  const ChatWallpaper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cc.wallpaper,
        image: DecorationImage(
          image: AssetImage(cc.doodle),
          repeat: ImageRepeat.repeat,
          scale: 3,
        ),
      ),
      child: child,
    );
  }
}

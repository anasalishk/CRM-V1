import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import '../util/format.dart';
import 'media.dart';

class MessageBubble extends StatelessWidget {
  final Message message;
  final Message? replyTo;
  final List<Reaction> reactions;

  /// First bubble of a run from the same side — gets the tail.
  final bool tail;
  final VoidCallback onLongPress;
  final VoidCallback onSwipeReply;
  final VoidCallback? onRetry;
  final VoidCallback? onTapFailed;

  const MessageBubble({
    super.key,
    required this.message,
    required this.replyTo,
    required this.reactions,
    required this.tail,
    required this.onLongPress,
    required this.onSwipeReply,
    this.onRetry,
    this.onTapFailed,
  });

  @override
  Widget build(BuildContext context) {
    final m = message;
    final out = m.outgoing;
    final cc = ChatColors.of(context);
    final maxW = MediaQuery.sizeOf(context).width * 0.8;
    final bg = out ? cc.outBubble : cc.inBubble;
    final fg = out ? cc.outText : cc.inText;

    final radius = BorderRadius.only(
      topLeft: Radius.circular(!out && tail ? 4 : 18),
      topRight: Radius.circular(out && tail ? 4 : 18),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    );

    final note = m.note;
    final words = m.displayText;
    final isMedia = const ['image', 'video'].contains(m.contentType);
    final children = <Widget>[];

    // Where a message came from, when it isn't plain typing.
    final labels = <Widget>[];
    if (m.aiGenerated) {
      labels.add(_label(context, 'AI reply', Icons.auto_awesome_rounded, out));
    }
    if (m.contentType == 'template') {
      labels.add(_label(
          context, 'Template', Icons.dashboard_customize_rounded, out));
    }
    if (m.source == 'business_app' && out) {
      labels.add(
          _label(context, 'Phone se bheja', Icons.phone_android_rounded, out));
    }
    if (m.contentType == 'interactive' && !out) {
      labels.add(_label(
          context, 'Button dabaya', Icons.smart_button_rounded, out));
    }
    if (labels.isNotEmpty) {
      children.add(Padding(
        padding: EdgeInsets.fromLTRB(isMedia ? 6 : 0, isMedia ? 3 : 0, 0, 5),
        child: Wrap(spacing: 10, runSpacing: 4, children: labels),
      ));
    }

    if (m.replyToId != null) {
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: _ReplyQuote(message: replyTo, outgoing: out),
      ));
    }

    // Echoes of messages sent from the phone arrive without their file.
    final missing = m.source == 'business_app'
        ? 'WhatsApp phone app mein hai. CRM ke paas iski file nahi aayi'
        : 'Iski file CRM tak nahi pahunchi. WhatsApp phone app mein dekhein';
    final meta = _Meta(message: m);

    String text = words;
    var stamped = false;
    switch (m.contentType) {
      case 'image':
        final hasPhoto = m.localBytes != null || (m.mediaUrl ?? '').isNotEmpty;
        stamped = hasPhoto && text.isEmpty;
        children.add(ImageBubble(
          url: m.mediaUrl,
          bytes: switch (m.localBytes) {
            null => null,
            // Same object every build, so the preview isn't decoded again.
            final Uint8List b => b,
            final b => Uint8List.fromList(b),
          },
          heroTag: 'img-${m.id}',
          outgoing: out,
          sentAt: m.createdAt,
          missing: missing,
          stamp: stamped ? _Meta(message: m, onPhoto: true) : null,
          stampBelow: stamped ? meta : null,
        ));
        break;
      case 'video':
        children.add(VideoBubble(
            url: m.mediaUrl, mime: m.mediaType, outgoing: out, missing: missing));
        break;
      case 'audio':
        children.add(AudioBubble(
            url: m.mediaUrl,
            outgoing: out,
            sentAt: m.createdAt,
            missing: missing));
        text = '';
        break;
      case 'document':
        children.add(DocumentBubble(
            url: m.mediaUrl,
            name: words,
            mime: m.mediaType,
            outgoing: out,
            missing: missing));
        // The file name doubles as the caption — don't print it twice.
        if (text == DocumentBubble.titleFor(m.mediaUrl, words, m.mediaType)) {
          text = '';
        }
        break;
      case 'location':
        if (note == null) {
          children.add(LocationBubble(text: words, outgoing: out));
          text = '';
        } else {
          children.add(NoteCard(
              icon: note.icon,
              title: note.title,
              detail: note.detail,
              outgoing: out));
        }
        break;
      default:
        if (note != null) {
          children.add(NoteCard(
              icon: note.icon,
              title: note.title,
              detail: note.detail,
              outgoing: out));
        } else if (text.isEmpty) {
          // Older template rows were stored without their body.
          final t = m.templateName?.replaceAll('_', ' ').trim() ?? '';
          text = t.isNotEmpty ? t : 'Khaali message';
        }
    }

    final metaWidth = out ? 74.0 : 56.0;
    if (text.isNotEmpty) {
      children.add(Padding(
        padding: EdgeInsets.fromLTRB(
            isMedia ? 7 : 0, children.isEmpty || !isMedia ? 0 : 7,
            isMedia ? 5 : 0, isMedia ? 3 : 0),
        child: Stack(children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: text),
              WidgetSpan(child: SizedBox(width: metaWidth, height: 10)),
            ]),
            style: TextStyle(fontSize: 15, height: 1.4, color: fg),
          ),
          Positioned(right: 0, bottom: 0, child: meta),
        ]),
      ));
    } else if (!stamped) {
      children.add(Padding(
        padding: EdgeInsets.fromLTRB(0, 4, isMedia ? 5 : 1, isMedia ? 2 : 0),
        child: Align(alignment: Alignment.bottomRight, child: meta),
      ));
    }

    // Outbound interactive buttons render like WhatsApp's under-bubble CTAs.
    if (m.contentType == 'interactive' && out && m.interactiveOptions.isNotEmpty) {
      children.add(const SizedBox(height: 4));
      for (final o in m.interactiveOptions) {
        children.add(Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            color: cc.outInset,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(o,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: cc.outText,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5)),
        ));
      }
    }

    Widget bubble = Container(
      constraints: BoxConstraints(
          maxWidth: isMedia ? math.min(maxW, kMediaWidth + 8) : maxW,
          minWidth: 64),
      padding: isMedia
          ? const EdgeInsets.all(4)
          : const EdgeInsets.fromLTRB(12, 8, 10, 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Fmt.ink.withValues(alpha: 0.07),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );

    // Reactions overlay
    if (reactions.isNotEmpty) {
      final emojis = reactions.map((r) => r.emoji).toSet().take(3).join();
      bubble = Stack(clipBehavior: Clip.none, children: [
        Padding(padding: const EdgeInsets.only(bottom: 16), child: bubble),
        Positioned(
          bottom: 0,
          right: out ? 10 : null,
          left: out ? null : 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: cc.inBubble,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cc.wallpaper, width: 2),
            ),
            child: Text(
              reactions.length > 1 ? '$emojis ${reactions.length}' : emojis,
              style: TextStyle(fontSize: 13, color: cc.meta),
            ),
          ),
        ),
      ]);
    }

    return _SwipeToReply(
      onReply: onSwipeReply,
      child: Padding(
        padding: EdgeInsets.only(
          left: out ? 48 : 10,
          right: out ? 10 : 48,
          top: tail ? 6 : 1.5,
          bottom: 1.5,
        ),
        child: Align(
          alignment: out ? Alignment.centerRight : Alignment.centerLeft,
          child: GestureDetector(
            onLongPress: () {
              HapticFeedback.mediumImpact();
              onLongPress();
            },
            onTap: m.status == 'failed'
                ? (m.isTemp ? onRetry : onTapFailed)
                : null,
            child: bubble,
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text, IconData icon, bool out) {
    final cc = ChatColors.of(context);
    final c = out ? cc.outMeta : cc.meta;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: c),
      const SizedBox(width: 4),
      Text(text,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w500, color: c)),
    ]);
  }
}

class _Meta extends StatelessWidget {
  final Message message;
  final bool onPhoto;
  const _Meta({required this.message, this.onPhoto = false});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final out = message.outgoing;
    final color = onPhoto
        ? Colors.white
        : out
            ? cc.outMeta
            : cc.meta;
    Widget? tick;
    if (out) {
      switch (message.status) {
        case 'sending':
          tick = Icon(Icons.schedule_rounded, size: 13, color: color);
          break;
        case 'sent':
          tick = Icon(Icons.done_rounded, size: 15, color: color);
          break;
        case 'delivered':
          tick = Icon(Icons.done_all_rounded, size: 15, color: color);
          break;
        case 'read':
          tick = const Icon(Icons.done_all_rounded,
              size: 15, color: Fmt.readTick);
          break;
        case 'failed':
          tick = const Icon(Icons.error_rounded,
              size: 15, color: Color(0xFFFFB4B6));
          break;
      }
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(bubbleTime(message.createdAt),
          style: TextStyle(fontSize: 11, height: 1.2, color: color)),
      if (tick != null) ...[const SizedBox(width: 3), tick],
    ]);
  }
}

class _ReplyQuote extends StatelessWidget {
  final Message? message;
  final bool outgoing;
  const _ReplyQuote({required this.message, required this.outgoing});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final m = message;
    final who = m == null ? '' : (m.outgoing ? 'Aap' : 'Customer');
    final accent = outgoing ? Colors.white : Fmt.orange;
    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: Container(
        decoration: BoxDecoration(
          color: outgoing ? cc.outInset : cc.subtle,
          border: Border(left: BorderSide(color: accent, width: 3.5)),
        ),
        padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (who.isNotEmpty)
              Text(who,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: outgoing ? cc.outText : cc.accentText)),
            Text(
              m == null ? 'Purana message' : quotePreview(m),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5, color: outgoing ? cc.outMeta : cc.meta),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line describing a message, for quotes and the reply bar.
String quotePreview(Message m) {
  final t = m.displayText;
  switch (m.contentType) {
    case 'image':
      return t.isEmpty ? 'Photo' : 'Photo: $t';
    case 'video':
      return t.isEmpty ? 'Video' : 'Video: $t';
    case 'audio':
      return 'Voice message';
    case 'document':
      return t.isEmpty ? 'Document' : t;
    case 'location':
      return 'Location';
    default:
      return t.isEmpty ? (m.note?.title ?? 'Message') : t;
  }
}

/// Drag a bubble to the right to reply — like WhatsApp.
class _SwipeToReply extends StatefulWidget {
  final Widget child;
  final VoidCallback onReply;
  const _SwipeToReply({required this.child, required this.onReply});

  @override
  State<_SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<_SwipeToReply>
    with SingleTickerProviderStateMixin {
  static const _trigger = 64.0;
  double _dx = 0;
  bool _fired = false;
  late final AnimationController _back = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 180))
    ..addListener(() => setState(() => _dx = _from * (1 - _back.value)));
  double _from = 0;

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_dx / _trigger).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) {
        _back.stop();
        _fired = false;
      },
      onHorizontalDragUpdate: (d) {
        setState(() => _dx = (_dx + d.delta.dx).clamp(0.0, _trigger * 1.25));
        if (!_fired && _dx >= _trigger) {
          _fired = true;
          HapticFeedback.lightImpact();
        }
      },
      onHorizontalDragEnd: (_) {
        if (_fired) widget.onReply();
        _from = _dx;
        _back.forward(from: 0);
      },
      child: Stack(alignment: Alignment.centerLeft, children: [
        Positioned(
          left: 14,
          child: Opacity(
            opacity: progress,
            child: Transform.scale(
              scale: 0.6 + 0.4 * progress,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.reply_rounded,
                    size: 18, color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ),
        ),
        Transform.translate(offset: Offset(_dx, 0), child: widget.child),
      ]),
    );
  }
}

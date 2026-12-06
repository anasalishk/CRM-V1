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

    final isMedia = const ['image', 'video'].contains(m.contentType);
    final children = <Widget>[];

    // Labels row (AI / template / WhatsApp app)
    final labels = <Widget>[];
    if (m.aiGenerated) labels.add(_label('✦ AI reply', Fmt.lilac));
    if (m.contentType == 'template') {
      labels.add(_label('Template', Fmt.orange, icon: Icons.description_outlined));
    }
    if (m.source == 'business_app') {
      labels.add(_label('WhatsApp app', Fmt.mint, icon: Icons.phone_android_rounded));
    }
    if (m.contentType == 'interactive' && !out) {
      labels.add(_label('Button reply', Fmt.blue, icon: Icons.reply_rounded));
    }
    if (labels.isNotEmpty) {
      children.add(Padding(
        padding: EdgeInsets.fromLTRB(isMedia ? 4 : 0, 0, 0, 5),
        child: Wrap(spacing: 6, runSpacing: 4, children: labels),
      ));
    }

    if (replyTo != null || m.replyToId != null) {
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: _ReplyQuote(message: replyTo, outgoing: out),
      ));
    }

    // Media
    String? caption = m.contentText;
    switch (m.contentType) {
      case 'image':
        children.add(ImageBubble(
          url: m.mediaUrl,
          bytes: m.localBytes == null ? null : Uint8List.fromList(m.localBytes!),
          heroTag: 'img-${m.id}',
        ));
        break;
      case 'video':
        children.add(VideoBubble(url: m.mediaUrl));
        break;
      case 'audio':
        if (m.mediaUrl != null) {
          children.add(AudioBubble(url: m.mediaUrl!, outgoing: out));
        }
        caption = null;
        break;
      case 'document':
        children.add(DocumentBubble(
            url: m.mediaUrl, name: m.contentText, outgoing: out));
        // The filename doubles as the caption — don't print it twice.
        final fn = m.mediaUrl == null ? '' : fileNameFromUrl(m.mediaUrl!);
        if (caption != null && (caption == fn || !caption.contains(' '))) {
          caption = null;
        }
        break;
      case 'location':
        children.add(LocationBubble(text: m.contentText, outgoing: out));
        caption = null;
        break;
    }

    final meta = _Meta(message: m);
    final metaWidth = out ? 70.0 : 52.0;
    final text = caption?.trim() ?? '';

    if (text.isNotEmpty) {
      children.add(Padding(
        padding: EdgeInsets.fromLTRB(isMedia ? 4 : 0, isMedia ? 6 : 0,
            isMedia ? 4 : 0, 0),
        child: Stack(children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: text),
              WidgetSpan(child: SizedBox(width: metaWidth, height: 10)),
            ]),
            style: TextStyle(fontSize: 15, height: 1.35, color: fg),
          ),
          Positioned(right: 0, bottom: -1, child: meta),
        ]),
      ));
    } else {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 4, right: 2),
        child: Align(alignment: Alignment.bottomRight, child: meta),
      ));
    }

    // Outbound interactive buttons render like WhatsApp's under-bubble CTAs.
    if (m.contentType == 'interactive' && out && m.interactiveOptions.isNotEmpty) {
      children.add(const SizedBox(height: 6));
      for (final o in m.interactiveOptions) {
        children.add(Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(o,
              style: const TextStyle(
                  color: Fmt.blue, fontWeight: FontWeight.w600, fontSize: 13.5)),
        ));
      }
    }

    Widget bubble = Container(
      constraints: BoxConstraints(maxWidth: maxW, minWidth: 64),
      padding: isMedia
          ? const EdgeInsets.all(4)
          : const EdgeInsets.fromLTRB(11, 7, 9, 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 2,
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

  Widget _label(String text, Color color, {IconData? icon}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Text(text,
              style: TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: color)),
        ]),
      );
}

class _Meta extends StatelessWidget {
  final Message message;
  const _Meta({required this.message});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final out = message.outgoing;
    final color = out ? cc.outMeta : cc.meta;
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
          tick = const Icon(Icons.error_rounded, size: 14, color: Fmt.coral);
          break;
      }
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(bubbleTime(message.createdAt),
          style: TextStyle(fontSize: 10.5, color: color)),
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
    final who = m == null ? '' : (m.outgoing ? 'You' : 'Customer');
    final accent = m == null || m.outgoing ? Fmt.blue : Fmt.orange;
    return Container(
      decoration: BoxDecoration(
        color: (outgoing ? Colors.white : cc.subtle)
            .withValues(alpha: outgoing ? 0.5 : 1),
        borderRadius: BorderRadius.circular(9),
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
                    fontSize: 12, fontWeight: FontWeight.w600, color: accent)),
          Text(
            m == null ? 'Original message' : quotePreview(m),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: cc.meta),
          ),
        ],
      ),
    );
  }
}

String quotePreview(Message m) {
  final t = (m.contentText ?? '').trim();
  switch (m.contentType) {
    case 'image':
      return t.isEmpty ? '📷 Photo' : '📷 $t';
    case 'video':
      return t.isEmpty ? '🎥 Video' : '🎥 $t';
    case 'audio':
      return '🎤 Voice message';
    case 'document':
      return '📄 ${t.isEmpty ? 'Document' : t}';
    case 'location':
      return '📍 Location';
    default:
      return t.isEmpty ? 'Message' : t;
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

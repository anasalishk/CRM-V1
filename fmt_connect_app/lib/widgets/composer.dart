import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'bubble.dart';

class Composer extends StatefulWidget {
  final bool windowOpen;
  final bool readOnly;
  final Message? replyTo;
  final VoidCallback onClearReply;
  final ValueChanged<String> onSend;
  final VoidCallback onAttach;
  final VoidCallback onCamera;
  final VoidCallback onTemplates;
  final Future<String?> Function() onQuickReply;
  final TextEditingController controller;

  const Composer({
    super.key,
    required this.windowOpen,
    required this.readOnly,
    required this.replyTo,
    required this.onClearReply,
    required this.onSend,
    required this.onAttach,
    required this.onCamera,
    required this.onTemplates,
    required this.onQuickReply,
    required this.controller,
  });

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(covariant Composer old) {
    super.didUpdateWidget(old);
    if (old.replyTo == null && widget.replyTo != null) _focus.requestFocus();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _focus.dispose();
    super.dispose();
  }

  void _onText() => setState(() {});

  void _send() {
    final t = widget.controller.text.trim();
    if (t.isEmpty) {
      widget.onTemplates();
      return;
    }
    widget.onSend(t);
    widget.controller.clear();
  }

  Future<void> _quick() async {
    final text = await widget.onQuickReply();
    if (text == null) return;
    final c = widget.controller;
    c.text = c.text.isEmpty ? text : '${c.text} $text';
    c.selection = TextSelection.collapsed(offset: c.text.length);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;

    if (widget.readOnly) {
      return _banner(
        context,
        icon: Icons.visibility_outlined,
        text: 'Aapka role viewer hai — aap chats padh sakte hain, reply nahi.',
      );
    }

    if (!widget.windowOpen) {
      return Container(
        padding: EdgeInsets.fromLTRB(14, 12, 14, 12 + bottom),
        decoration: BoxDecoration(
          color: cc.composer,
          border: Border(top: BorderSide(color: cc.divider)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Fmt.saffron.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.timer_off_outlined,
                  color: Fmt.saffron, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '24 ghante ki window band hai. Ab sirf approved template bhej sakte hain.',
                style: TextStyle(
                    fontSize: 12.5, color: cs.onSurface.withValues(alpha: 0.7)),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: widget.onTemplates,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            icon: const Icon(Icons.description_outlined, size: 20),
            label: const Text('Template bhejein'),
          ),
        ]),
      );
    }

    final hasText = widget.controller.text.trim().isNotEmpty;

    return Container(
      color: Colors.transparent,
      padding: EdgeInsets.fromLTRB(8, 6, 8, 8 + bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.bottomCenter,
          child: widget.replyTo == null
              ? const SizedBox(width: double.infinity)
              : Container(
                  margin: const EdgeInsets.only(bottom: 6, right: 56),
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  decoration: BoxDecoration(
                    color: cc.composer,
                    borderRadius: BorderRadius.circular(16),
                    border: Border(
                      left: BorderSide(
                        color: widget.replyTo!.outgoing ? Fmt.blue : Fmt.orange,
                        width: 4,
                      ),
                    ),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.replyTo!.outgoing
                                ? 'Replying to yourself'
                                : 'Replying to customer',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: widget.replyTo!.outgoing
                                  ? Fmt.blue
                                  : Fmt.orange,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(quotePreview(widget.replyTo!),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: cc.meta)),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: widget.onClearReply,
                    ),
                  ]),
                ),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              decoration: BoxDecoration(
                color: cc.composer,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                IconButton(
                  tooltip: 'Quick replies',
                  onPressed: _quick,
                  icon: Icon(Icons.bolt_rounded,
                      color: Fmt.orange.withValues(alpha: 0.95)),
                ),
                Expanded(
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    style: const TextStyle(fontSize: 15.5),
                    decoration: InputDecoration(
                      hintText: 'Message likhein',
                      hintStyle: TextStyle(color: cc.meta),
                      filled: false,
                      isCollapsed: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 15),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Attach',
                  onPressed: widget.onAttach,
                  icon: Transform.rotate(
                      angle: -0.6,
                      child: Icon(Icons.attach_file_rounded, color: cc.meta)),
                ),
                if (!hasText)
                  IconButton(
                    tooltip: 'Camera',
                    onPressed: widget.onCamera,
                    icon: Icon(Icons.photo_camera_outlined, color: cc.meta),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _send,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: hasText
                      ? const [Color(0xFF3B74F0), Fmt.blue]
                      : const [Color(0xFFFF9A4D), Fmt.orange],
                ),
                boxShadow: [
                  BoxShadow(
                    color: (hasText ? Fmt.blue : Fmt.orange)
                        .withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(
                  hasText ? Icons.send_rounded : Icons.description_outlined,
                  key: ValueKey(hasText),
                  color: Colors.white,
                  size: hasText ? 22 : 23,
                ),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _banner(BuildContext context,
      {required IconData icon, required String text}) {
    final cc = ChatColors.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 14, 16, 14 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        color: cc.composer,
        border: Border(top: BorderSide(color: cc.divider)),
      ),
      child: Row(children: [
        Icon(icon, color: cc.meta, size: 20),
        const SizedBox(width: 10),
        Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: cc.meta))),
      ]),
    );
  }
}

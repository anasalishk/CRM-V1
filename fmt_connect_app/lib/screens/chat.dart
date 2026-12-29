import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../services/api.dart';
import '../services/phonebook.dart';
import '../services/repo.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/bubble.dart';
import '../widgets/common.dart';
import '../widgets/composer.dart';
import '../widgets/contact_info.dart';
import '../widgets/sheets.dart';

Route<void> chatRoute(Conversation c) => PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, __, ___) => ChatScreen(conversation: c),
      transitionsBuilder: (_, a, __, child) {
        final curved =
            CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero)
              .animate(curved),
          child: child,
        );
      },
    );

class ChatScreen extends StatefulWidget {
  final Conversation conversation;
  const ChatScreen({super.key, required this.conversation});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with PhonebookAware<ChatScreen> {
  static const _pageSize = 40;
  static const _quickEmojis = ['👍', '❤️', '😂', '😮', '🙏', '🎉'];

  Conversation get conv => widget.conversation;

  /// Newest first — the list is reversed so index 0 sits at the bottom.
  final _messages = <Message>[];
  final _byId = <String, Message>{};
  final _reactions = <String, List<Reaction>>{};
  final _scroll = ScrollController();
  final _text = TextEditingController();
  final _channels = <RealtimeChannel>[];

  bool _loading = true;
  bool _loadingOlder = false;
  bool _hasMore = true;
  bool _showJump = false;
  int _newWhileUp = 0;
  DateTime? _lastCustomerAt;
  Message? _replyTo;
  Timer? _tick;

  bool get _canSend => Repo.profile?.canSend ?? true;
  bool get _windowOpen => windowOpen(_lastCustomerAt);

  @override
  void initState() {
    super.initState();
    _load();
    _subscribe();
    _scroll.addListener(_onScroll);
    // Keep the "Xh left" label fresh.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    if (conv.unreadCount > 0) Repo.markRead(conv.id);
  }

  @override
  void dispose() {
    _tick?.cancel();
    for (final c in _channels) {
      Supabase.instance.client.removeChannel(c);
    }
    _scroll.dispose();
    _text.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Data
  // ------------------------------------------------------------------

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        Repo.messages(conv.id, limit: _pageSize),
        Repo.reactions(conv.id),
        Repo.lastCustomerMessageAt(conv.id),
      ]);
      if (!mounted) return;
      final msgs = results[0] as List<Message>;
      final reacts = results[1] as List<Reaction>;
      setState(() {
        _messages
          ..clear()
          ..addAll(msgs);
        _byId
          ..clear()
          ..addEntries(msgs.map((m) => MapEntry(m.id, m)));
        _reactions.clear();
        for (final r in reacts) {
          (_reactions[r.messageId] ??= []).add(r);
        }
        _lastCustomerAt = results[2] as DateTime?;
        _hasMore = msgs.length == _pageSize;
        _loading = false;
      });
      _fetchMissingQuotes(msgs);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      toast(context, 'Messages load nahi hue', error: true);
    }
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder || !_hasMore || _messages.isEmpty) return;
    setState(() => _loadingOlder = true);
    try {
      final older = await Repo.messages(conv.id,
          before: _messages.last.createdAt, limit: _pageSize);
      if (!mounted) return;
      setState(() {
        for (final m in older) {
          if (_byId.containsKey(m.id)) continue;
          _messages.add(m);
          _byId[m.id] = m;
        }
        _hasMore = older.length == _pageSize;
      });
      _fetchMissingQuotes(older);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  /// Replies can point at a message outside the loaded page — fetch those
  /// so the quote shows real text instead of "Original message".
  Future<void> _fetchMissingQuotes(List<Message> msgs) async {
    final missing = msgs
        .map((m) => m.replyToId)
        .whereType<String>()
        .where((id) => !_byId.containsKey(id))
        .toSet();
    for (final id in missing.take(20)) {
      try {
        final m = await Repo.messageById(id);
        if (m != null && mounted) setState(() => _byId[id] = m);
      } catch (_) {}
    }
  }

  void _subscribe() {
    if (!Repo.live) return;
    final sb = Supabase.instance.client;
    final filter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'conversation_id',
      value: conv.id,
    );

    _channels.add(sb
        .channel('chat-${conv.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          filter: filter,
          callback: _onMessageChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'message_reactions',
          filter: filter,
          callback: _onReactionChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'conversations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: conv.id,
          ),
          callback: (p) {
            if (!mounted) return;
            final unread = (p.newRecord['unread_count'] as num?)?.toInt() ?? 0;
            setState(() => conv.merge(p.newRecord));
            if (unread > 0) Repo.markRead(conv.id);
          },
        )
        .subscribe());
  }

  void _onMessageChange(PostgresChangePayload p) {
    if (!mounted) return;
    if (p.eventType == PostgresChangeEvent.delete) {
      final id = p.oldRecord['id'];
      setState(() {
        _messages.removeWhere((m) => m.id == id);
        _byId.remove(id);
      });
      return;
    }
    final m = Message.fromJson(p.newRecord);
    setState(() {
      final existing = _messages.indexWhere((x) => x.id == m.id);
      if (existing >= 0) {
        _messages[existing] = m;
        _byId[m.id] = m;
        return;
      }
      if (p.eventType == PostgresChangeEvent.update) return;

      // Replace the optimistic bubble this row confirms.
      final temp = _messages.indexWhere((x) =>
          x.isTemp &&
          x.outgoing &&
          x.contentType == m.contentType &&
          (x.contentText ?? '') == (m.contentText ?? ''));
      if (m.outgoing && temp >= 0) {
        _byId.remove(_messages[temp].id);
        _messages[temp] = m;
      } else {
        _messages.insert(0, m);
        _messages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (_scroll.hasClients && _scroll.offset > 300) {
          _newWhileUp++;
        }
      }
      _byId[m.id] = m;
      if (!m.outgoing) _lastCustomerAt = m.createdAt;
    });
    if (!m.outgoing) {
      HapticFeedback.selectionClick();
      Repo.markRead(conv.id);
    }
  }

  void _onReactionChange(PostgresChangePayload p) {
    if (!mounted) return;
    setState(() {
      if (p.eventType == PostgresChangeEvent.delete) {
        final id = p.oldRecord['id'];
        for (final list in _reactions.values) {
          list.removeWhere((r) => r.id == id);
        }
        return;
      }
      final r = Reaction.fromJson(p.newRecord);
      final list = _reactions[r.messageId] ??= [];
      list.removeWhere((x) => x.id == r.id || (x.actorType == r.actorType && x.actorType == 'agent'));
      if (r.emoji.isNotEmpty) list.add(r);
    });
  }

  void _onScroll() {
    final show = _scroll.offset > 400;
    if (show != _showJump) setState(() => _showJump = show);
    if (_scroll.offset < 80 && _newWhileUp > 0) setState(() => _newWhileUp = 0);
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 500) {
      _loadOlder();
    }
  }

  void _jumpToBottom() {
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    setState(() => _newWhileUp = 0);
  }

  // ------------------------------------------------------------------
  // Sending
  // ------------------------------------------------------------------

  Message _optimistic({
    required String type,
    String? text,
    String? mediaUrl,
    List<int>? bytes,
    String? templateName,
  }) {
    final m = Message(
      id: 'temp-${DateTime.now().microsecondsSinceEpoch}',
      conversationId: conv.id,
      senderType: 'agent',
      contentType: type,
      contentText: text,
      mediaUrl: mediaUrl,
      templateName: templateName,
      status: 'sending',
      createdAt: DateTime.now(),
      replyToId: _replyTo?.id,
      localBytes: bytes,
    );
    setState(() {
      _messages.insert(0, m);
      _byId[m.id] = m;
      _replyTo = null;
    });
    if (_scroll.hasClients && _scroll.offset > 0) _jumpToBottom();
    return m;
  }

  void _setStatus(Message m, String status) {
    if (!mounted) return;
    setState(() => m.status = status);
  }

  Future<void> _sendText(String text, {Message? retry}) async {
    final replyId = retry?.replyToId ?? _replyTo?.id;
    final m = retry ?? _optimistic(type: 'text', text: text);
    if (retry != null) _setStatus(m, 'sending');
    try {
      await Api.sendText(conv.id, text, replyToId: replyId);
      if (m.status == 'sending') _setStatus(m, 'sent');
    } catch (e) {
      _setStatus(m, 'failed');
      if (mounted) toast(context, 'Message nahi gaya: $e', error: true);
    }
  }

  Future<void> _pickAndSend(String source) async {
    Uint8List? bytes;
    String? name;
    try {
      if (source == 'gallery' || source == 'camera') {
        final x = await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
          imageQuality: 82,
          maxWidth: 2200,
        );
        if (x == null) return;
        bytes = await x.readAsBytes();
        name = x.name;
      } else if (source == 'video') {
        final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
        if (x == null) return;
        bytes = await x.readAsBytes();
        name = x.name;
      } else {
        final f = await openFile();
        if (f == null) return;
        bytes = await f.readAsBytes();
        name = f.name;
      }
    } catch (e) {
      if (mounted) toast(context, 'File select nahi hui', error: true);
      return;
    }
    if (bytes == null || name == null || !mounted) return;

    final mime = mimeFor(name);
    final kind = source == 'document' ? 'document' : kindFor(mime);
    final limit = kind == 'image' ? 5 : 16;
    if (bytes.length > limit * 1024 * 1024) {
      toast(context, '$kind ${limit}MB se bada hai — WhatsApp accept nahi karega',
          error: true);
      return;
    }

    final caption = await showMediaPreview(context,
        kind: kind, fileName: name, imageBytes: kind == 'image' ? bytes : null);
    if (caption == null || !mounted) return;

    final displayText = kind == 'document'
        ? (caption.isNotEmpty ? caption : name)
        : (caption.isEmpty ? null : caption);
    final replyId = _replyTo?.id;
    final m = _optimistic(
        type: kind, text: displayText, bytes: kind == 'image' ? bytes : null);

    String? path;
    try {
      final up = await Repo.uploadMedia(bytes, name, mime);
      path = up.path;
      await Api.sendMedia(
        conversationId: conv.id,
        kind: kind,
        mediaUrl: up.publicUrl,
        caption: displayText,
        filename: kind == 'document' ? name : null,
        replyToId: replyId,
      );
      if (m.status == 'sending') _setStatus(m, 'sent');
    } catch (e) {
      _setStatus(m, 'failed');
      if (path != null) Repo.deleteMedia(path);
      if (mounted) toast(context, 'Media nahi gaya: $e', error: true);
    }
  }

  Future<void> _sendTemplate() async {
    final choice = await showTemplatePicker(context,
        contactName: conv.contact?.name?.trim().isNotEmpty == true
            ? conv.contact!.name!.trim().split(' ').first
            : null);
    if (choice == null || !mounted) return;
    final body = choice.template.render(choice.bodyParams);
    final m = _optimistic(
        type: 'template', text: body, templateName: choice.template.name);
    try {
      await Api.sendTemplate(
        conversationId: conv.id,
        templateName: choice.template.name,
        language: choice.template.language,
        bodyParams: choice.bodyParams,
        headerText: choice.headerText,
        renderedBody: body,
      );
      if (m.status == 'sending') _setStatus(m, 'sent');
    } catch (e) {
      _setStatus(m, 'failed');
      if (mounted) toast(context, 'Template nahi gaya: $e', error: true);
    }
  }

  // ------------------------------------------------------------------
  // Message actions
  // ------------------------------------------------------------------

  void _showMessageActions(Message m) {
    final canReact = !m.isTemp && _canSend;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (canReact)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final e in _quickEmojis)
                    InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: () {
                        Navigator.pop(ctx);
                        _react(m, e);
                      },
                      child: Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ChatColors.of(context).subtle,
                          shape: BoxShape.circle,
                        ),
                        child: Text(e, style: const TextStyle(fontSize: 24)),
                      ),
                    ),
                ],
              ),
            ),
          if (_canSend && _windowOpen && !m.isTemp)
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _replyTo = m);
              },
            ),
          if (m.displayText.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Text copy karein'),
              onTap: () {
                Navigator.pop(ctx);
                Clipboard.setData(ClipboardData(text: m.displayText));
                toast(context, 'Text copy ho gaya');
              },
            ),
          if (m.status == 'failed' && m.isTemp && m.contentType == 'text')
            ListTile(
              leading: const Icon(Icons.refresh_rounded),
              title: const Text('Dobara bhejein'),
              onTap: () {
                Navigator.pop(ctx);
                _sendText(m.contentText ?? '', retry: m);
              },
            ),
          if (m.status == 'failed' && !m.isTemp)
            ListTile(
              leading: const Icon(Icons.info_outline_rounded, color: Fmt.coral),
              title: const Text('Kyun fail hua?'),
              onTap: () {
                Navigator.pop(ctx);
                _showFailure(m);
              },
            ),
          ListTile(
            leading: const Icon(Icons.schedule_rounded),
            title: Text(
                '${dayLabel(m.createdAt)}, ${bubbleTime(m.createdAt)}'),
            subtitle: Text(m.outgoing
                ? 'Status: ${m.status}'
                : 'Customer se aaya'),
          ),
        ]),
      ),
    );
  }

  Future<void> _react(Message m, String emoji) async {
    setState(() {
      final list = _reactions[m.id] ??= [];
      list.removeWhere((r) => r.actorType == 'agent');
      list.add(Reaction(
          id: 'temp-${DateTime.now().millisecondsSinceEpoch}',
          messageId: m.id,
          actorType: 'agent',
          emoji: emoji));
    });
    try {
      await Api.react(m.id, emoji);
    } catch (e) {
      if (mounted) toast(context, 'Reaction nahi gaya: $e', error: true);
    }
  }

  void _showFailure(Message m) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.error_outline_rounded, color: Fmt.coral),
        title: Text(m.errorTitle ?? 'Message deliver nahi hua'),
        content: Text(m.errorDetails ??
            'WhatsApp ne is message ko reject kar diya. 24h window band ho to template bhejein.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _changeStatus(String s) async {
    setState(() => conv.status = s);
    try {
      await Repo.setStatus(conv.id, s);
      if (mounted) toast(context, 'Chat ${StatusPill.labelFor(s)} mark ho gayi');
    } catch (_) {
      if (mounted) toast(context, 'Status update nahi hua', error: true);
    }
  }

  void _openInfo() {
    final c = conv.contact;
    if (c == null) return;
    showContactInfo(context,
        contact: c, status: conv.status, onStatus: _changeStatus);
  }

  // ------------------------------------------------------------------
  // UI
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    final name = conv.contact?.displayName ?? 'Unknown';
    final open = _windowOpen;

    return Scaffold(
      backgroundColor: cc.wallpaper,
      appBar: AppBar(
        titleSpacing: 0,
        toolbarHeight: 66,
        leadingWidth: 48,
        leading: IconButton(
          tooltip: 'Wapas',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: InkWell(
          onTap: _openInfo,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Hero(
                tag: 'avatar-${conv.id}',
                child: ContactAvatar(
                    name: name,
                    url: conv.contact?.avatarUrl,
                    seed: conv.contactId,
                    size: 42),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16.5,
                            height: 1.3,
                            fontWeight: FontWeight.w600)),
                    Row(children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _loading
                              ? cc.headerMuted
                              : open
                                  ? Fmt.mint
                                  : Fmt.saffron,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _loading
                              ? 'Messages aa rahe hain…'
                              : windowLabel(_lastCustomerAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              fontWeight: FontWeight.w400,
                              color: cc.headerMuted),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ]),
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Chat ka status badlein',
            onSelected: _changeStatus,
            position: PopupMenuPosition.under,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            itemBuilder: (_) => [
              for (final s in const ['open', 'pending', 'closed'])
                PopupMenuItem(
                  value: s,
                  child: Row(children: [
                    Icon(Icons.circle, size: 11, color: StatusPill.colorFor(s)),
                    const SizedBox(width: 10),
                    Text(StatusPill.labelFor(s)),
                    if (conv.status == s) ...[
                      const Spacer(),
                      Icon(Icons.check_rounded, size: 18, color: cs.primary),
                    ],
                  ]),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 16, 12),
              child: StatusPill(status: conv.status, onInk: true),
            ),
          ),
        ],
      ),
      body: Column(children: [
        if (conv.aiPaused == false && _messages.any((m) => m.aiGenerated))
          const _AiStrip(),
        Expanded(
          child: ChatWallpaper(
            child: Stack(children: [
              _buildList(),
              Positioned(
                right: 14,
                bottom: 12,
                child: AnimatedScale(
                  scale: _showJump ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: GestureDetector(
                    onTap: _jumpToBottom,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: cc.composer,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: Fmt.ink.withValues(alpha: 0.16),
                                blurRadius: 10,
                                offset: const Offset(0, 2)),
                          ],
                        ),
                        child: Icon(Icons.keyboard_double_arrow_down_rounded,
                            color: cs.primary),
                      ),
                      if (_newWhileUp > 0)
                        Positioned(
                          top: -6,
                          right: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: Fmt.orange,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('$_newWhileUp',
                                style: const TextStyle(
                                    color: Fmt.ink,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
        Composer(
          controller: _text,
          windowOpen: _loading || open,
          readOnly: !_canSend,
          replyTo: _replyTo,
          onClearReply: () => setState(() => _replyTo = null),
          onSend: (t) => _sendText(t),
          onAttach: () async {
            final s = await showAttachSheet(context);
            if (s != null) _pickAndSend(s);
          },
          onCamera: () => _pickAndSend('camera'),
          onTemplates: _sendTemplate,
          onQuickReply: () => showQuickReplies(context),
        ),
      ]),
    );
  }

  Widget _buildList() {
    if (_loading) {
      return const Center(
          child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5)));
    }
    if (_messages.isEmpty) {
      return Center(
        child: Container(
          margin: const EdgeInsets.all(30),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: ChatColors.of(context).dateChip,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Text(
            'Abhi koi message nahi hai.\nTemplate bhej kar baat shuru karein.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final count = _messages.length + 1; // +1 for the top loader/header
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      itemCount: count,
      itemBuilder: (context, i) {
        if (i == _messages.length) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: _hasMore
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : _StartNote(),
            ),
          );
        }
        final m = _messages[i];
        final older = i + 1 < _messages.length ? _messages[i + 1] : null;
        final newDay = older == null || !sameDay(older.createdAt, m.createdAt);
        final tail = older == null ||
            newDay ||
            older.outgoing != m.outgoing ||
            m.createdAt.difference(older.createdAt).inMinutes > 3;
        final bubble = MessageBubble(
          key: ValueKey(m.id),
          message: m,
          replyTo: m.replyToId == null ? null : _byId[m.replyToId!],
          reactions: _reactions[m.id] ?? const [],
          tail: tail,
          onLongPress: () => _showMessageActions(m),
          onSwipeReply: () {
            if (_canSend && _windowOpen && !m.isTemp) {
              setState(() => _replyTo = m);
            }
          },
          onRetry: m.contentType == 'text'
              ? () => _sendText(m.contentText ?? '', retry: m)
              : null,
          onTapFailed: () => _showFailure(m),
        );
        if (!newDay) return bubble;
        return Column(children: [_DateChip(date: m.createdAt), bubble]);
      },
    );
  }
}

class _DateChip extends StatelessWidget {
  final DateTime date;
  const _DateChip({required this.date});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: cc.dateChip,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04), blurRadius: 2),
          ],
        ),
        child: Text(dayLabel(date),
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w500, color: cc.meta)),
      ),
    );
  }
}

class _StartNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: cc.dateChip,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text('Chat yahan se shuru hui',
          style: TextStyle(fontSize: 12, color: cc.meta)),
    );
  }
}

class _AiStrip extends StatelessWidget {
  const _AiStrip();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: ChatColors.of(context).headerField,
      child: const Row(children: [
        Icon(Icons.auto_awesome_rounded, size: 15, color: Colors.white70),
        SizedBox(width: 8),
        Expanded(
          child: Text('Is chat mein AI auto-reply chalu hai',
              style: TextStyle(fontSize: 12.5, color: Colors.white70)),
        ),
      ]),
    );
  }
}

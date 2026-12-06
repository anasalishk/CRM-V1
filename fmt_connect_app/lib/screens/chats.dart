import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../services/repo.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import 'chat.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  static const _page = 30;
  static const _filters = [
    ('all', 'All'),
    ('unread', 'Unread'),
    ('open', 'Open'),
    ('pending', 'Pending'),
    ('closed', 'Closed'),
  ];

  final _items = <Conversation>[];
  final _scroll = ScrollController();
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  RealtimeChannel? _channel;

  String _filter = 'all';
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String? _openId;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) {
        _loadMore();
      }
    });
    _channel = Supabase.instance.client
        .channel('chats-list')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          callback: _onConversationChange,
        )
        .subscribe();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    if (_channel != null) Supabase.instance.client.removeChannel(_channel!);
    _scroll.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final rows = await Repo.conversations(
          from: 0, to: _page - 1, filter: _filter, search: _searchCtrl.text);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(rows);
        _hasMore = rows.length == _page;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Chats load nahi hui. Neeche kheench ke dobara try karein.';
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _loading) return;
    _loadingMore = true;
    try {
      final rows = await Repo.conversations(
          from: _items.length,
          to: _items.length + _page - 1,
          filter: _filter,
          search: _searchCtrl.text);
      if (!mounted) return;
      setState(() {
        final ids = _items.map((c) => c.id).toSet();
        _items.addAll(rows.where((r) => !ids.contains(r.id)));
        _hasMore = rows.length == _page;
      });
    } catch (_) {
    } finally {
      _loadingMore = false;
    }
  }

  bool _matchesFilter(Conversation c) {
    switch (_filter) {
      case 'unread':
        return c.unreadCount > 0 || c.id == _openId;
      case 'open':
      case 'pending':
      case 'closed':
        return c.status == _filter;
      default:
        return true;
    }
  }

  void _sort() {
    _items.sort((a, b) {
      final at = a.lastMessageAt, bt = b.lastMessageAt;
      if (at == null && bt == null) return 0;
      if (at == null) return 1;
      if (bt == null) return -1;
      return bt.compareTo(at);
    });
  }

  Future<void> _onConversationChange(PostgresChangePayload p) async {
    if (!mounted) return;
    if (p.eventType == PostgresChangeEvent.delete) {
      final id = p.oldRecord['id'];
      setState(() => _items.removeWhere((c) => c.id == id));
      return;
    }
    final row = p.newRecord;
    final id = row['id'] as String?;
    if (id == null) return;
    final idx = _items.indexWhere((c) => c.id == id);
    if (idx >= 0) {
      setState(() {
        final c = _items[idx];
        c.merge(row);
        if (c.id == _openId) c.unreadCount = 0;
        if (!_matchesFilter(c)) {
          _items.removeAt(idx);
        } else {
          _sort();
        }
      });
    } else if (_searchCtrl.text.trim().isEmpty) {
      final full = await Repo.conversationById(id);
      if (full == null || !mounted || !_matchesFilter(full)) return;
      if (_items.any((c) => c.id == full.id)) return;
      setState(() {
        _items.add(full);
        _sort();
      });
    }
  }

  void _setFilter(String f) {
    if (f == _filter) return;
    setState(() {
      _filter = f;
      _items.clear();
      _hasMore = true;
    });
    _load();
  }

  void _onSearch(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _items.clear();
      _load();
    });
    setState(() {});
  }

  Future<void> _open(Conversation c) async {
    setState(() {
      _openId = c.id;
      c.unreadCount = 0;
    });
    await Navigator.of(context).push(chatRoute(c));
    if (mounted) setState(() => _openId = null);
  }

  void _showActions(Conversation c) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: ContactAvatar(
                name: c.contact?.displayName ?? '',
                seed: c.contactId,
                size: 40),
            title: Text(c.contact?.displayName ?? 'Unknown',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(c.contact?.prettyPhone ?? ''),
          ),
          const Divider(),
          for (final s in const ['open', 'pending', 'closed'])
            ListTile(
              leading: Icon(Icons.circle, size: 14, color: StatusPill.colorFor(s)),
              title: Text('Mark as ${StatusPill.labelFor(s)}'),
              trailing: c.status == s
                  ? Icon(Icons.check_rounded,
                      color: Theme.of(context).colorScheme.primary)
                  : null,
              onTap: () async {
                Navigator.pop(ctx);
                setState(() => c.status = s);
                try {
                  await Repo.setStatus(c.id, s);
                } catch (_) {
                  if (mounted) toast(context, 'Status update nahi hua', error: true);
                }
              },
            ),
          if (c.unreadCount > 0)
            ListTile(
              leading: const Icon(Icons.mark_chat_read_outlined),
              title: const Text('Mark as read'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => c.unreadCount = 0);
                Repo.markRead(c.id);
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
            child: Row(children: [
              const FmtLogo(size: 24),
              const Spacer(),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Naam, number ya company search karein',
                hintStyle: TextStyle(
                    fontSize: 14, color: cs.onSurface.withValues(alpha: 0.45)),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          _onSearch('');
                        },
                      ),
                fillColor: cc.subtle,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide(color: cs.primary, width: 1.4)),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final (key, label) = _filters[i];
                final sel = key == _filter;
                return GestureDetector(
                  onTap: () => _setFilter(key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sel ? cs.primary.withValues(alpha: 0.13) : cc.subtle,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: sel
                              ? cs.primary.withValues(alpha: 0.35)
                              : Colors.transparent),
                    ),
                    child: Text(label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                          color: sel
                              ? cs.primary
                              : cs.onSurface.withValues(alpha: 0.7),
                        )),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Expanded(child: _body(cs)),
        ]),
      ),
    );
  }

  Widget _body(ColorScheme cs) {
    if (_loading) return const _ListSkeleton();
    if (_error != null && _items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          const SizedBox(height: 120),
          Icon(Icons.wifi_off_rounded,
              size: 46, color: cs.onSurface.withValues(alpha: 0.3)),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(_error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurface.withValues(alpha: 0.6))),
          ),
        ]),
      );
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          const SizedBox(height: 110),
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.forum_outlined, size: 40, color: cs.primary),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
                _searchCtrl.text.isNotEmpty
                    ? 'Koi match nahi mila'
                    : 'Yahan koi chat nahi hai',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text('Naye messages yahan turant dikhenge',
                style: TextStyle(
                    fontSize: 13, color: cs.onSurface.withValues(alpha: 0.55))),
          ),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: cs.primary,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 20),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= _items.length) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                  child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.2))),
            );
          }
          final c = _items[i];
          return _ChatTile(
            key: ValueKey(c.id),
            conversation: c,
            onTap: () => _open(c),
            onLongPress: () => _showActions(c),
          );
        },
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final Conversation conversation;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _ChatTile(
      {super.key,
      required this.conversation,
      required this.onTap,
      required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = conversation;
    final name = c.contact?.displayName ?? 'Unknown';
    final unread = c.unreadCount > 0;
    final preview = previewText(c.lastMessageText);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(children: [
          Hero(
            tag: 'avatar-${c.id}',
            child: ContactAvatar(
                name: name,
                url: c.contact?.avatarUrl,
                seed: c.contactId,
                size: 52),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    listTime(c.lastMessageAt),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                      color: unread
                          ? Fmt.orange
                          : cs.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ]),
                const SizedBox(height: 3),
                Row(children: [
                  if (c.status != 'open') ...[
                    StatusPill(status: c.status, dense: true),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      preview.isEmpty ? 'Media' : preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: unread
                            ? cs.onSurface.withValues(alpha: 0.85)
                            : cs.onSurface.withValues(alpha: 0.55),
                        fontWeight: unread ? FontWeight.w500 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (unread) ...[
                    const SizedBox(width: 8),
                    Container(
                      constraints:
                          const BoxConstraints(minWidth: 22, minHeight: 22),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Fmt.orange,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        c.unreadCount > 99 ? '99+' : '${c.unreadCount}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _ListSkeleton extends StatefulWidget {
  const _ListSkeleton();

  @override
  State<_ListSkeleton> createState() => _ListSkeletonState();
}

class _ListSkeletonState extends State<_ListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = ChatColors.of(context).subtle;
    return AnimatedBuilder(
      animation: _a,
      builder: (_, __) {
        final c = Color.lerp(base, base.withValues(alpha: 0.45), _a.value)!;
        Widget bar(double w, double h) => Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
                color: c, borderRadius: BorderRadius.circular(6)));
        return ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 9,
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(children: [
              Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(120.0 + (i % 3) * 30, 13),
                      const SizedBox(height: 9),
                      bar(200.0 - (i % 4) * 20, 11),
                    ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

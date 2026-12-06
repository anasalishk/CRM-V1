import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api.dart';
import '../services/repo.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/contact_info.dart';
import '../widgets/sheets.dart';
import 'chat.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  static const _page = 40;
  final _items = <Contact>[];
  final _scroll = ScrollController();
  final _search = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  bool _hasMore = true;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 500) {
        _more();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = _items.isEmpty);
    try {
      final rows =
          await Repo.contacts(from: 0, to: _page - 1, search: _search.text);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(rows);
        _hasMore = rows.length == _page;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _more() async {
    if (_loadingMore || !_hasMore || _loading) return;
    _loadingMore = true;
    try {
      final rows = await Repo.contacts(
          from: _items.length,
          to: _items.length + _page - 1,
          search: _search.text);
      if (!mounted) return;
      setState(() {
        _items.addAll(rows);
        _hasMore = rows.length == _page;
      });
    } catch (_) {
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> _open(Contact c) async {
    Conversation? conv;
    try {
      conv = await Repo.conversationForContact(c.id);
    } catch (_) {}
    if (!mounted) return;
    if (conv != null) {
      conv.contact ??= c;
      final found = conv;
      showContactInfo(
        context,
        contact: c,
        primaryLabel: 'Chat kholein',
        primaryIcon: Icons.chat_rounded,
        onPrimary: () => Navigator.of(context).push(chatRoute(found)),
      );
    } else {
      showContactInfo(
        context,
        contact: c,
        primaryLabel: 'Template se chat shuru karein',
        primaryIcon: Icons.description_outlined,
        onPrimary: () => _startWithTemplate(c),
      );
    }
  }

  Future<void> _startWithTemplate(Contact c) async {
    final choice = await showTemplatePicker(context,
        contactName: c.name?.trim().split(' ').first);
    if (choice == null || !mounted) return;
    try {
      await Api.sendTemplate(
        contactId: c.id,
        templateName: choice.template.name,
        language: choice.template.language,
        bodyParams: choice.bodyParams,
        headerText: choice.headerText,
        renderedBody: choice.template.render(choice.bodyParams),
      );
      if (!mounted) return;
      toast(context, 'Template bhej diya');
      final conv = await Repo.conversationForContact(c.id);
      if (conv != null && mounted) {
        conv.contact ??= c;
        Navigator.of(context).push(chatRoute(conv));
      }
    } catch (e) {
      if (mounted) toast(context, 'Template nahi gaya: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 4),
            child: Row(children: [
              Text('Contacts',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () {
                  _items.clear();
                  _load();
                });
              },
              decoration: InputDecoration(
                hintText: 'Naam, number, email…',
                prefixIcon: const Icon(Icons.search_rounded),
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
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _items.isEmpty
                        ? ListView(children: const [
                            SizedBox(height: 120),
                            Center(child: Text('Koi contact nahi mila')),
                          ])
                        : ListView.builder(
                            controller: _scroll,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _items.length,
                            itemBuilder: (_, i) {
                              final c = _items[i];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 2),
                                leading: ContactAvatar(
                                    name: c.displayName,
                                    url: c.avatarUrl,
                                    seed: c.id,
                                    size: 46),
                                title: Text(c.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                subtitle: Row(children: [
                                  Flexible(
                                    child: Text(
                                      [
                                        if (c.name != null &&
                                            c.name!.trim().isNotEmpty &&
                                            c.phone.isNotEmpty)
                                          c.prettyPhone,
                                        if ((c.company ?? '').isNotEmpty)
                                          c.company!,
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 12.5, color: cc.meta),
                                    ),
                                  ),
                                  if (c.tags.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    TagChip(
                                        name: c.tags.first.name,
                                        color: c.tags.first.color),
                                  ],
                                ]),
                                onTap: () => _open(c),
                              );
                            },
                          ),
                  ),
          ),
        ]),
      ),
    );
  }
}

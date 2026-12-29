import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api.dart';
import '../services/phonebook.dart';
import '../services/repo.dart';
import '../theme.dart';
import '../util/phone.dart';
import '../widgets/common.dart';
import '../widgets/contact_info.dart';
import '../widgets/phonebook_invite.dart';
import '../widgets/sheets.dart';
import 'chat.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen>
    with PhonebookAware<ContactsScreen> {
  static const _filters = [
    ('all', 'All'),
    ('saved', 'Phone mein saved'),
    ('unsaved', 'Unsaved'),
  ];

  final _all = <Contact>[];
  final _search = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  bool _failed = false;

  /// False for very large accounts; searching then asks the server.
  bool _complete = true;
  List<Contact>? _serverHits;
  String _filter = 'all';

  /// Section letters (String) and contacts, in display order.
  List<Object> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void onPhonebook() {
    if (mounted) setState(_arrange);
  }

  Future<void> _load() async {
    try {
      final (rows, complete) = await Repo.allContacts();
      if (!mounted) return;
      setState(() {
        _all
          ..clear()
          ..addAll(rows);
        _complete = complete;
        _loading = false;
        _failed = false;
        _arrange();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _all.isEmpty;
      });
    }
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    if (_complete || text.trim().isEmpty) {
      setState(() {
        _serverHits = null;
        _arrange();
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final hits = await Repo.contacts(from: 0, to: 199, search: text);
        if (!mounted || text != _search.text) return;
        setState(() {
          _serverHits = hits;
          _arrange();
        });
      } catch (_) {}
    });
  }

  bool _matches(Contact c, String term, String digits) =>
      [c.savedName, c.crmName, c.company, c.email, c.waUsername]
          .any((v) => (v ?? '').toLowerCase().contains(term)) ||
      (digits.length >= 3 && c.phone.contains(digits)) ||
      c.tags.any((t) => t.name.toLowerCase().contains(term));

  void _arrange() {
    final term = _search.text.trim().toLowerCase();
    final digits = digitsOnly(term);
    final list = <(String, Contact)>[];
    for (final c in _serverHits ?? _all) {
      if (_filter == 'saved' && c.savedName == null) continue;
      if (_filter == 'unsaved' && c.savedName != null) continue;
      if (_serverHits == null &&
          term.isNotEmpty &&
          !_matches(c, term, digits)) {
        continue;
      }
      list.add((c.displayName.toLowerCase(), c));
    }
    // Names first, bare numbers after them.
    list.sort((a, b) {
      final an = hasLetter(a.$1), bn = hasLetter(b.$1);
      if (an != bn) return an ? -1 : 1;
      return a.$1.compareTo(b.$1);
    });
    final rows = <Object>[];
    String? section;
    for (final (key, c) in list) {
      final letter = _letterOf(key);
      if (letter != section) {
        section = letter;
        rows.add(letter);
      }
      rows.add(c);
    }
    _rows = rows;
  }

  static String _letterOf(String name) {
    final first = RegExp(r'\p{L}', unicode: true).firstMatch(name)?.group(0);
    return first == null ? 'Bina naam ke' : first.toUpperCase();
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
        contactName: c.crmName?.split(' ').first);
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
    final cc = ChatColors.of(context);
    final book = Phonebook.instance;
    return SheetPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
        child: Column(children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('Contacts',
                  style: TextStyle(
                      fontSize: 24,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: Colors.white)),
              const Spacer(),
              if (!_loading && !_failed)
                Text(_complete ? '${_all.length}' : '${_all.length}+',
                    style: TextStyle(fontSize: 14, color: cc.headerMuted)),
            ],
          ),
          const SizedBox(height: 12),
          HeaderSearch(
            controller: _search,
            hint: 'Naam, number, email ya tag',
            onChanged: _onSearch,
          ),
        ]),
      ),
      body: Column(children: [
        if (book.active)
          FilterRow(
            options: _filters,
            selected: _filter,
            onSelect: (f) => setState(() {
              _filter = f;
              _arrange();
            }),
          )
        else if (!book.granted)
          const PhonebookInvite(),
        Expanded(child: _body()),
      ]),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final cc = ChatColors.of(context);
    if (_rows.isEmpty) {
      final searching = _search.text.trim().isNotEmpty;
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (_failed)
              const EmptyNote(
                  icon: Icons.wifi_off_rounded,
                  title: 'Contacts load nahi hue',
                  detail:
                      'Internet check karein, phir neeche kheench kar refresh karein.')
            else if (searching)
              const EmptyNote(
                  icon: Icons.search_off_rounded,
                  title: 'Koi contact nahi mila',
                  detail: 'Spelling dekhein, ya number likh kar try karein')
            else
              EmptyNote(
                  icon: Icons.people_outline_rounded,
                  title: _filter == 'saved'
                      ? 'Koi CRM contact phone mein saved nahi hai'
                      : _filter == 'unsaved'
                          ? 'Saare contacts phone mein saved hain'
                          : 'Abhi koi contact nahi hai',
                  detail: 'Jo WhatsApp par message karega, yahan dikhega'),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 20),
        itemCount: _rows.length,
        itemBuilder: (_, i) {
          final row = _rows[i];
          if (row is String) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Text(row,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: cc.accentText)),
            );
          }
          return _ContactTile(
              contact: row as Contact, onTap: () => _open(row));
        },
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final Contact contact;
  final VoidCallback onTap;
  const _ContactTile({required this.contact, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final c = contact;
    final company = (c.company ?? '').trim();
    final second = [
      if (c.hasName && c.phone.isNotEmpty) c.prettyPhone,
      if (company.isNotEmpty) company,
    ].join(', ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          ContactAvatar(
              name: c.displayName, url: c.avatarUrl, seed: c.id, size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15.5, fontWeight: FontWeight.w500)),
                if (second.isNotEmpty)
                  Text(second,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: cc.meta)),
              ],
            ),
          ),
          if (c.tags.isNotEmpty) ...[
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: TagChip(name: c.tags.first.name, color: c.tags.first.color),
            ),
          ],
        ]),
      ),
    );
  }
}

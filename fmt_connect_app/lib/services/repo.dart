import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models.dart';
import '../util/phone.dart';
import 'phonebook.dart';

/// All direct Supabase reads/writes. RLS scopes everything to the
/// signed-in member's account, exactly like the web dashboard.
class Repo {
  static SupabaseClient get sb => Supabase.instance.client;

  /// Off only in tests, where there is no realtime server to talk to.
  static bool live = true;

  static const conversationSelect =
      '*, contact:contacts(*, contact_tags(tags(*)))';

  static Profile? profile;

  static Future<Profile?> loadProfile() async {
    final uid = sb.auth.currentUser?.id;
    if (uid == null) return null;
    final row =
        await sb.from('profiles').select().eq('user_id', uid).maybeSingle();
    if (row == null) return null;
    profile = Profile.fromJson(row);
    return profile;
  }

  // ---------------------------------------------------------------
  // Conversations
  // ---------------------------------------------------------------

  static Future<List<Conversation>> conversations({
    required int from,
    required int to,
    String filter = 'all', // all | unread | open | pending | closed
    String search = '',
  }) async {
    var q = sb.from('conversations').select(conversationSelect);

    switch (filter) {
      case 'unread':
        q = q.gt('unread_count', 0);
        break;
      case 'open':
      case 'pending':
      case 'closed':
        q = q.eq('status', filter);
        break;
    }

    final term = search.trim();
    if (term.isNotEmpty) {
      final ids = await _searchContactIds(term);
      if (ids.isEmpty) return [];
      q = q.inFilter('contact_id', ids);
    }

    final rows = await q
        .order('last_message_at', ascending: false, nullsFirst: false)
        .range(from, to);
    return rows.map<Conversation>((r) => Conversation.fromJson(r)).toList();
  }

  static Future<List<String>> _searchContactIds(String term) async {
    final safe = term.replaceAll(RegExp(r'[,()%*]'), ' ').trim();
    if (safe.isEmpty) return [];
    final digits = safe.replaceAll(RegExp(r'[^0-9]'), '');
    final ors = <String>[
      'name.ilike.*$safe*',
      'company.ilike.*$safe*',
      ..._savedNameFilters(term),
    ];
    if (digits.length >= 3) ors.add('phone.ilike.*$digits*');
    final rows = await sb
        .from('contacts')
        .select('id')
        .or(ors.join(','))
        .limit(80);
    return rows.map<String>((r) => r['id'] as String).toList();
  }

  /// The database doesn't know the names saved on this phone, so a search for
  /// one of them becomes a search for its numbers.
  static Iterable<String> _savedNameFilters(String term) => Phonebook.instance
      .numbersMatching(term)
      .map((n) => 'phone.ilike.*${phoneTail(n)}*');

  static Future<Conversation?> conversationById(String id) async {
    final row = await sb
        .from('conversations')
        .select(conversationSelect)
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Conversation.fromJson(row);
  }

  static Future<Conversation?> conversationForContact(String contactId) async {
    final rows = await sb
        .from('conversations')
        .select(conversationSelect)
        .eq('contact_id', contactId)
        .order('last_message_at', ascending: false, nullsFirst: false)
        .limit(1);
    if (rows.isEmpty) return null;
    return Conversation.fromJson(rows.first);
  }

  static Future<void> markRead(String conversationId) async {
    await sb
        .from('conversations')
        .update({'unread_count': 0}).eq('id', conversationId);
  }

  static Future<void> setStatus(String conversationId, String status) async {
    await sb
        .from('conversations')
        .update({'status': status}).eq('id', conversationId);
  }

  static Future<int> totalUnread() async {
    final rows = await sb
        .from('conversations')
        .select('unread_count')
        .gt('unread_count', 0)
        .limit(1000);
    var total = 0;
    for (final r in rows) {
      total += (r['unread_count'] as num?)?.toInt() ?? 0;
    }
    return total;
  }

  // ---------------------------------------------------------------
  // Messages
  // ---------------------------------------------------------------

  static Future<List<Message>> messages(String conversationId,
      {DateTime? before, int limit = 40}) async {
    var q = sb.from('messages').select().eq('conversation_id', conversationId);
    if (before != null) {
      q = q.lt('created_at', before.toUtc().toIso8601String());
    }
    final rows = await q.order('created_at', ascending: false).limit(limit);
    return rows.map<Message>((r) => Message.fromJson(r)).toList();
  }

  static Future<Message?> messageById(String id) async {
    final row = await sb.from('messages').select().eq('id', id).maybeSingle();
    return row == null ? null : Message.fromJson(row);
  }

  static Future<DateTime?> lastCustomerMessageAt(String conversationId) async {
    final rows = await sb
        .from('messages')
        .select('created_at')
        .eq('conversation_id', conversationId)
        .eq('sender_type', 'customer')
        .order('created_at', ascending: false)
        .limit(1);
    if (rows.isEmpty) return null;
    return DateTime.tryParse(rows.first['created_at'].toString())?.toLocal();
  }

  static Future<List<Reaction>> reactions(String conversationId) async {
    final rows = await sb
        .from('message_reactions')
        .select()
        .eq('conversation_id', conversationId);
    return rows.map<Reaction>((r) => Reaction.fromJson(r)).toList();
  }

  // ---------------------------------------------------------------
  // Contacts, templates, quick replies
  // ---------------------------------------------------------------

  static Future<List<Contact>> contacts(
      {required int from, required int to, String search = ''}) async {
    var q = sb.from('contacts').select('*, contact_tags(tags(*))');
    final term = search.trim().replaceAll(RegExp(r'[,()%*]'), ' ').trim();
    if (term.isNotEmpty) {
      final digits = term.replaceAll(RegExp(r'[^0-9]'), '');
      final ors = <String>[
        'name.ilike.*$term*',
        'company.ilike.*$term*',
        'email.ilike.*$term*',
        ..._savedNameFilters(search),
      ];
      if (digits.length >= 3) ors.add('phone.ilike.*$digits*');
      q = q.or(ors.join(','));
    }
    final rows = await q.order('name', ascending: true).range(from, to);
    return rows.map<Contact>((r) => Contact.fromJson(r)).toList();
  }

  /// Every contact, for the A–Z list. Stops at [cap]; the flag says whether
  /// that was all of them.
  static Future<(List<Contact>, bool complete)> allContacts(
      {int cap = 5000}) async {
    const page = 1000; // PostgREST returns at most this many rows
    final out = <Contact>[];
    while (out.length < cap) {
      final rows = await sb
          .from('contacts')
          .select('*, contact_tags(tags(*))')
          .order('id', ascending: true)
          .range(out.length, out.length + page - 1);
      out.addAll(rows.map<Contact>((r) => Contact.fromJson(r)));
      if (rows.length < page) return (out, true);
    }
    return (out, false);
  }

  static Future<List<MessageTemplate>> approvedTemplates() async {
    final rows = await sb
        .from('message_templates')
        .select()
        .eq('status', 'APPROVED')
        .order('name');
    return rows.map<MessageTemplate>((r) => MessageTemplate.fromJson(r)).toList();
  }

  static Future<List<QuickReply>> quickReplies() async {
    final rows = await sb
        .from('quick_replies')
        .select()
        .eq('kind', 'text')
        .order('title');
    return rows.map<QuickReply>((r) => QuickReply.fromJson(r)).toList();
  }

  // ---------------------------------------------------------------
  // Media upload — same account-scoped path the web composer uses
  // (`account-<account_id>/<ts>-<name>.<ext>`), which the chat-media
  // bucket's RLS policy requires.
  // ---------------------------------------------------------------

  static Future<({String publicUrl, String path})> uploadMedia(
      Uint8List bytes, String fileName, String contentType) async {
    final accountId = profile?.accountId ?? (await loadProfile())?.accountId;
    if (accountId == null) throw Exception('Account nahi mila');
    final hasExt = RegExp(r'\.[^.]+$').hasMatch(fileName);
    final ext = hasExt ? fileName.split('.').last.toLowerCase() : 'bin';
    var base = fileName
        .replaceAll(RegExp(r'\.[^.]+$'), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
    if (base.length > 40) base = base.substring(0, 40);
    if (base.isEmpty) base = 'file';
    final path =
        'account-$accountId/${DateTime.now().millisecondsSinceEpoch}-$base.$ext';
    await sb.storage.from(AppConfig.chatMediaBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
    final url = sb.storage.from(AppConfig.chatMediaBucket).getPublicUrl(path);
    return (publicUrl: url, path: path);
  }

  static Future<void> deleteMedia(String path) async {
    try {
      await sb.storage.from(AppConfig.chatMediaBucket).remove([path]);
    } catch (_) {}
  }
}

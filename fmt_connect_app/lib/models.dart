// Plain data classes mirroring the Supabase tables the web app uses
// (see src/types/index.ts in the CRM-V1 repo).

import 'services/phonebook.dart';
import 'util/placeholder.dart';

DateTime? _date(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

class Tag {
  final String id;
  final String name;
  final String color;
  Tag({required this.id, required this.name, required this.color});

  factory Tag.fromJson(Map<String, dynamic> j) => Tag(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        color: (j['color'] ?? '#1A56DB') as String,
      );
}

class Contact {
  final String id;
  final String phone;
  final String? name;
  final String? email;
  final String? company;
  final String? avatarUrl;
  final String? waUsername;
  final List<Tag> tags;

  Contact({
    required this.id,
    required this.phone,
    this.name,
    this.email,
    this.company,
    this.avatarUrl,
    this.waUsername,
    this.tags = const [],
  });

  /// Name this number is saved under in the phone's own contacts.
  String? get savedName => Phonebook.instance.nameFor(phone);

  /// Name stored in the CRM. Use this one for anything a customer will see,
  /// such as template variables — a saved name can be a private nickname.
  String? get crmName {
    final n = name?.trim();
    return n == null || n.isEmpty ? null : n;
  }

  bool get hasName => savedName != null || crmName != null;

  String get displayName {
    final n = savedName ?? crmName;
    if (n != null) return n;
    if (phone.isNotEmpty) return prettyPhone;
    if (waUsername != null && waUsername!.isNotEmpty) return '@$waUsername';
    return 'Unknown';
  }

  String get prettyPhone {
    final d = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length == 12 && d.startsWith('91')) {
      return '+91 ${d.substring(2, 7)} ${d.substring(7)}';
    }
    if (d.isEmpty) return phone;
    return '+$d';
  }

  factory Contact.fromJson(Map<String, dynamic> j) {
    final rawTags = j['contact_tags'];
    final tags = <Tag>[];
    if (rawTags is List) {
      for (final ct in rawTags) {
        final t = ct is Map ? ct['tags'] : null;
        if (t is Map<String, dynamic>) tags.add(Tag.fromJson(t));
      }
    }
    return Contact(
      id: j['id'] as String,
      phone: (j['phone'] ?? '') as String,
      name: j['name'] as String?,
      email: j['email'] as String?,
      company: j['company'] as String?,
      avatarUrl: j['avatar_url'] as String?,
      waUsername: j['wa_username'] as String?,
      tags: tags,
    );
  }
}

class Conversation {
  final String id;
  final String contactId;
  String status; // open | pending | closed
  String? lastMessageText;
  DateTime? lastMessageAt;
  int unreadCount;
  bool aiPaused;
  Contact? contact;

  Conversation({
    required this.id,
    required this.contactId,
    required this.status,
    this.lastMessageText,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.aiPaused = false,
    this.contact,
  });

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
        id: j['id'] as String,
        contactId: (j['contact_id'] ?? '') as String,
        status: (j['status'] ?? 'open') as String,
        lastMessageText: j['last_message_text'] as String?,
        lastMessageAt: _date(j['last_message_at']),
        unreadCount: (j['unread_count'] as num?)?.toInt() ?? 0,
        aiPaused: j['ai_autoreply_disabled'] == true,
        contact: j['contact'] is Map<String, dynamic>
            ? Contact.fromJson(j['contact'] as Map<String, dynamic>)
            : null,
      );

  /// Apply a realtime UPDATE row (no embedded contact) in place.
  void merge(Map<String, dynamic> j) {
    status = (j['status'] ?? status) as String;
    lastMessageText = (j['last_message_text'] ?? lastMessageText) as String?;
    lastMessageAt = _date(j['last_message_at']) ?? lastMessageAt;
    unreadCount = (j['unread_count'] as num?)?.toInt() ?? unreadCount;
    if (j.containsKey('ai_autoreply_disabled')) {
      aiPaused = j['ai_autoreply_disabled'] == true;
    }
  }
}

class Reaction {
  final String id;
  final String messageId;
  final String actorType; // customer | agent
  final String emoji;
  Reaction(
      {required this.id,
      required this.messageId,
      required this.actorType,
      required this.emoji});

  factory Reaction.fromJson(Map<String, dynamic> j) => Reaction(
        id: j['id'] as String,
        messageId: j['message_id'] as String,
        actorType: (j['actor_type'] ?? 'customer') as String,
        emoji: (j['emoji'] ?? '') as String,
      );
}

class InteractiveButton {
  final String title;
  InteractiveButton(this.title);
}

class Message {
  String id;
  final String conversationId;
  final String senderType; // customer | agent | bot
  final String contentType;
  final String? contentText;
  final String? mediaUrl;
  final String? mediaType;
  final String? templateName;
  String status; // sending | sent | delivered | read | failed
  final DateTime createdAt;
  final String? replyToId;
  final String? interactiveReplyId;
  final List<String> interactiveOptions;
  final bool aiGenerated;
  final String? errorTitle;
  final String? errorDetails;
  final String? source;

  /// Local-only: bytes of an image being uploaded, so the optimistic
  /// bubble can preview it before the public URL exists.
  final List<int>? localBytes;

  Message({
    required this.id,
    required this.conversationId,
    required this.senderType,
    required this.contentType,
    this.contentText,
    this.mediaUrl,
    this.mediaType,
    this.templateName,
    required this.status,
    required this.createdAt,
    this.replyToId,
    this.interactiveReplyId,
    this.interactiveOptions = const [],
    this.aiGenerated = false,
    this.errorTitle,
    this.errorDetails,
    this.source,
    this.localBytes,
  });

  bool get outgoing => senderType != 'customer';
  bool get isTemp => id.startsWith('temp-');

  /// Set when the CRM only got a stand-in such as "[contacts]", not content.
  ContentNote? get note => noteFor(contentText);

  /// Text a person actually wrote; never a stand-in.
  String get displayText => note == null ? (contentText ?? '').trim() : '';

  factory Message.fromJson(Map<String, dynamic> j) {
    final options = <String>[];
    final p = j['interactive_payload'];
    if (p is Map) {
      final buttons = p['buttons'];
      if (buttons is List) {
        for (final b in buttons) {
          if (b is Map && b['title'] != null) options.add(b['title'].toString());
        }
      }
      final sections = p['sections'];
      if (sections is List) {
        for (final s in sections) {
          final rows = s is Map ? s['rows'] : null;
          if (rows is List) {
            for (final r in rows) {
              if (r is Map && r['title'] != null) {
                options.add(r['title'].toString());
              }
            }
          }
        }
      }
      if (p['kind'] == 'list' && p['button_label'] != null) {
        // Lists show as one CTA button in WhatsApp.
        options
          ..clear()
          ..add('☰ ${p['button_label']}');
      }
      if (p['kind'] == 'flow' && p['flow_cta'] != null) {
        options.add(p['flow_cta'].toString());
      }
    }
    return Message(
      id: j['id'] as String,
      conversationId: j['conversation_id'] as String,
      senderType: (j['sender_type'] ?? 'customer') as String,
      contentType: (j['content_type'] ?? 'text') as String,
      contentText: j['content_text'] as String?,
      mediaUrl: j['media_url'] as String?,
      mediaType: j['media_type'] as String?,
      templateName: j['template_name'] as String?,
      status: (j['status'] ?? 'sent') as String,
      createdAt: _date(j['created_at']) ?? DateTime.now(),
      replyToId: j['reply_to_message_id'] as String?,
      interactiveReplyId: j['interactive_reply_id'] as String?,
      interactiveOptions: options,
      aiGenerated: j['ai_generated'] == true,
      errorTitle: j['error_title'] as String?,
      errorDetails: j['error_details'] as String?,
      source: j['source'] as String?,
    );
  }
}

class MessageTemplate {
  final String id;
  final String name;
  final String? language;
  final String category;
  final String bodyText;
  final String? headerType;
  final String? headerContent;
  final String? footerText;
  final String? status;

  MessageTemplate({
    required this.id,
    required this.name,
    this.language,
    required this.category,
    required this.bodyText,
    this.headerType,
    this.headerContent,
    this.footerText,
    this.status,
  });

  /// Number of {{n}} placeholders in the body.
  int get bodyParamCount {
    final matches = RegExp(r'\{\{\s*(\d+)\s*\}\}').allMatches(bodyText);
    var maxN = 0;
    for (final m in matches) {
      final n = int.tryParse(m.group(1)!) ?? 0;
      if (n > maxN) maxN = n;
    }
    return maxN;
  }

  bool get headerHasParam =>
      headerType == 'text' &&
      (headerContent ?? '').contains(RegExp(r'\{\{\s*1\s*\}\}'));

  String render(List<String> values) {
    return bodyText.replaceAllMapped(RegExp(r'\{\{\s*(\d+)\s*\}\}'), (m) {
      final i = (int.tryParse(m.group(1)!) ?? 1) - 1;
      if (i >= 0 && i < values.length && values[i].trim().isNotEmpty) {
        return values[i];
      }
      return m.group(0)!;
    });
  }

  factory MessageTemplate.fromJson(Map<String, dynamic> j) => MessageTemplate(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        language: j['language'] as String?,
        category: (j['category'] ?? 'Utility') as String,
        bodyText: (j['body_text'] ?? '') as String,
        headerType: j['header_type'] as String?,
        headerContent: j['header_content'] as String?,
        footerText: j['footer_text'] as String?,
        status: j['status'] as String?,
      );
}

class QuickReply {
  final String id;
  final String title;
  final String kind;
  final String? contentText;
  QuickReply(
      {required this.id,
      required this.title,
      required this.kind,
      this.contentText});

  factory QuickReply.fromJson(Map<String, dynamic> j) => QuickReply(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        kind: (j['kind'] ?? 'text') as String,
        contentText: j['content_text'] as String?,
      );
}

class Profile {
  final String userId;
  final String fullName;
  final String email;
  final String? accountId;
  final String? role;
  final String? avatarUrl;
  Profile(
      {required this.userId,
      required this.fullName,
      required this.email,
      this.accountId,
      this.role,
      this.avatarUrl});

  bool get canSend => role != 'viewer';

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        userId: j['user_id'] as String,
        fullName: (j['full_name'] ?? '') as String,
        email: (j['email'] ?? '') as String,
        accountId: j['account_id'] as String?,
        role: j['account_role'] as String?,
        avatarUrl: j['avatar_url'] as String?,
      );
}

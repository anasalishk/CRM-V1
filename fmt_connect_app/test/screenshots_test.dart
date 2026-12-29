@Tags(['screenshots'])
library;

// Renders the real screens with made-up people and messages.
//   flutter test --update-goldens test/screenshots_test.dart
// writes PNGs to test/shots/.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:fmt_connect/models.dart';
import 'package:fmt_connect/screens/chat.dart';
import 'package:fmt_connect/screens/home.dart';
import 'package:fmt_connect/screens/login.dart';
import 'package:fmt_connect/services/media_cache.dart';
import 'package:fmt_connect/services/phonebook.dart';
import 'package:fmt_connect/services/repo.dart';
import 'package:fmt_connect/theme.dart';

import 'support.dart';

final _now = DateTime.now();
String _ago(Duration d) => _now.subtract(d).toUtc().toIso8601String();

Map<String, dynamic> _contact(String id, String phone,
        {String? name, String? company, List<(String, String)> tags = const []}) =>
    {
      'id': id,
      'phone': phone,
      'name': name,
      'company': company,
      'contact_tags': [
        for (final t in tags)
          {
            'tags': {'id': t.$1, 'name': t.$1, 'color': t.$2}
          }
      ],
    };

final _contacts = [
  _contact('c1', '919811100001', name: 'imran.k', tags: [('Parent', '#10B981')]),
  _contact('c2', '919811100002', name: 'Sadia', company: 'Demo Academy'),
  _contact('c3', '919811100003'),
  _contact('c4', '971501110004', name: 'Farhan'),
  _contact('c5', '919811100005', name: 'Neha Tutor', tags: [('Tutor', '#1A56DB')]),
  _contact('c6', '919811100006'),
  _contact('c7', '919811100007', name: 'Vikas Sharma'),
  _contact('c8', '919811100008', name: 'Ayesha'),
];

Map<String, dynamic> _conv(int i, String text, Duration ago,
        {int unread = 0, String status = 'open'}) =>
    {
      'id': 'v$i',
      'contact_id': 'c$i',
      'status': status,
      'last_message_text': text,
      'last_message_at': _ago(ago),
      'unread_count': unread,
      'contact': _contacts[i - 1],
    };

final _conversations = [
  _conv(1, 'Kal 5 baje demo class ho sakti hai?', const Duration(minutes: 4),
      unread: 3),
  _conv(2, '[image]', const Duration(minutes: 38), unread: 1),
  _conv(3, 'Fees kitni hai class 10 ke liye', const Duration(hours: 1)),
  _conv(4, '[Unsupported message type: contacts]', const Duration(hours: 2)),
  _conv(5, 'Theek hai sir, main subah call karti hoon', const Duration(hours: 26),
      status: 'pending'),
  _conv(6, '[audio]', const Duration(days: 2)),
  _conv(7, 'Shukriya', const Duration(days: 3), status: 'closed'),
  _conv(8, '[Unsupported message type: unsupported]', const Duration(days: 9)),
];

Map<String, dynamic> _msg(String id, String from, String type, Duration ago,
        {String? text,
        String? url,
        String? mime,
        String? source,
        String? reply,
        String status = 'read',
        Map<String, dynamic>? payload}) =>
    {
      'id': id,
      'conversation_id': 'v1',
      'sender_type': from,
      'content_type': type,
      'content_text': text,
      'media_url': url,
      'media_type': mime,
      'source': source,
      'reply_to_message_id': reply,
      'status': status,
      'created_at': _ago(ago),
      'interactive_payload': payload,
    };

const _customer = 'customer', _agent = 'agent';

final _threads = <String, List<Map<String, dynamic>>>{
  'v1': [
    _msg('m1', _customer, 'text', const Duration(minutes: 52),
        text: 'Assalamualaikum, class 10 maths ke liye tutor chahiye'),
    _msg('m2', _agent, 'text', const Duration(minutes: 50),
        text: 'Walaikum assalam! Bilkul. Bachche ka school aur area bata dijiye.'),
    _msg('m3', _customer, 'image', const Duration(minutes: 31),
        url: 'https://media.test/photo.jpg', mime: 'image/jpeg'),
    _msg('m4', _customer, 'text', const Duration(minutes: 30),
        text: 'Ye chapter samajh nahi aa raha'),
    _msg('m5', _agent, 'text', const Duration(minutes: 22),
        text: 'Quadratic equations hai, demo class mein yahi karwa denge',
        reply: 'm4'),
    _msg('m6', _agent, 'document', const Duration(minutes: 20),
        text: 'fee-structure.pdf',
        url: 'https://media.test/1234567890123-fee-structure.pdf',
        mime: 'application/pdf',
        status: 'delivered'),
    _msg('m7', _customer, 'text', const Duration(minutes: 4),
        text: 'Kal 5 baje demo class ho sakti hai?'),
  ],
  'v2': [
    _msg('n1', _agent, 'image', const Duration(minutes: 70),
        text: '[image]', source: 'business_app', status: 'delivered'),
    _msg('n2', _customer, 'text', const Duration(minutes: 64),
        text: '[Unsupported message type: contacts]'),
    _msg('n3', _customer, 'text', const Duration(minutes: 60),
        text: '[Unsupported message type: unsupported]'),
    _msg('n4', _customer, 'image', const Duration(minutes: 55),
        url: '/api/whatsapp/media/404', mime: 'image/jpeg'),
    _msg('n5', _agent, 'audio', const Duration(minutes: 48),
        url: 'https://media.test/voice.ogg', mime: 'audio/ogg'),
    _msg('n6', _customer, 'location', const Duration(minutes: 41),
        text: 'AMU Main Gate - Aligarh - 27.9135,78.0782'),
    _msg('n7', _agent, 'interactive', const Duration(minutes: 39),
        text: 'Demo kis din rakhein?',
        payload: {
          'kind': 'buttons',
          'buttons': [
            {'title': 'Kal'},
            {'title': 'Is weekend'}
          ]
        }),
    _msg('n8', _customer, 'interactive', const Duration(minutes: 38),
        text: 'Is weekend'),
  ],
};

/// Every remaining kind of bubble, mostly to prove that none of them breaks.
final _rest3 = [
  _msg('o1', _customer, 'video', const Duration(minutes: 90),
      text: 'Pichhli class ki recording',
      url: 'https://media.test/v.mp4',
      mime: 'video/mp4'),
  _msg('o2', _agent, 'video', const Duration(minutes: 88),
      text: '[video]', source: 'business_app'),
  _msg('o3', _agent, 'audio', const Duration(minutes: 86),
      text: '[audio]', source: 'business_app'),
  _msg('o4', _customer, 'document', const Duration(minutes: 84),
      url: '/api/whatsapp/media/77',
      text: 'Marksheet dekh lijiye',
      mime: 'application/pdf'),
  _msg('o5', _agent, 'document', const Duration(minutes: 82),
      text: '[document]', source: 'business_app'),
  _msg('o6', _agent, 'template', const Duration(minutes: 80))
    ..['template_name'] = 'demo_class_reminder',
  _msg('o7', _agent, 'template', const Duration(minutes: 78),
      text: 'Namaste! Aapki demo class kal 5 baje hai.', status: 'failed'),
  _msg('o8', _customer, 'location', const Duration(minutes: 76),
      text: '[location]'),
  _msg('o9', _agent, 'image', const Duration(minutes: 74),
      text: 'Ye dekhiye', url: 'https://media.test/photo2.jpg'),
];

http.Response _json(http.Request r, Object body) => http.Response(
    jsonEncode(body), 200,
    request: r,
    headers: {'content-type': 'application/json; charset=utf-8'});

Future<http.Response> _rest(http.Request r) async {
  final table = r.url.pathSegments.last;
  final q = r.url.queryParameters;
  switch (table) {
    case 'conversations':
      return _json(r, _conversations);
    case 'contacts':
      return _json(r, _contacts);
    case 'messages':
      final id = (q['conversation_id'] ?? '').replaceFirst('eq.', '');
      final all =
          (id == 'v3' ? _rest3 : _threads[id] ?? const []).reversed.toList();
      return _json(r, q.containsKey('sender_type')
          ? all.where((m) => m['sender_type'] == _customer).take(1).toList()
          : all);
    default:
      return _json(r, <Object>[]);
  }
}

Widget _app(Widget home, {bool dark = false}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: home,
    );

/// Files and image decoding run in real time, animations in test time.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 25; i++) {
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _shot(WidgetTester t, String name, Widget screen,
    {bool dark = false, Future<void> Function()? then}) async {
  t.view.physicalSize = const Size(824, 1784);
  t.view.devicePixelRatio = 2;
  t.view.padding = const FakeViewPadding(top: 64, bottom: 32);
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(screen, dark: dark));
  await _settle(t);
  if (then != null) {
    await then();
    await _settle(t);
  }
  await expectLater(
      find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

Conversation _open(int i) => Conversation.fromJson(_conversations[i - 1]);

void main() {
  setUpAll(() async {
    await bootApp(MockClient(_rest));
    await loadFonts();
    Repo.live = false;
    Repo.profile = Profile(
        userId: 'user-1',
        fullName: 'Demo User',
        email: 'demo@example.com',
        accountId: 'a1',
        role: 'owner');
    MediaCache.directory = Directory.systemTemp.createTempSync('shots');
    final photo = File('test/fixtures/photo.jpg').readAsBytesSync();
    MediaCache.client = MockClient((r) async => r.url.path.endsWith('.jpg')
        ? http.Response.bytes(photo, 200)
        : http.Response('{"error":"x"}', 500));
  });

  void savedNames() => Phonebook.instance.seed({
        '919811100001': 'Imran Bhai (Zaid ke papa)',
        '919811100003': 'Rukhsar Aunty',
        '971501110004': 'Farhan Dubai',
      });

  testWidgets('contacts, before access', (t) async {
    await _shot(t, 'contacts_no_access', const HomeShell(), then: () async {
      await t.tap(find.text('Contacts').last);
    });
  });

  testWidgets('login', (t) => _shot(t, 'login', const LoginScreen()));

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('chats $mode', (t) async {
      savedNames();
      await _shot(t, 'chats_$mode', const HomeShell(), dark: dark);
    });
    testWidgets('chat $mode', (t) async {
      savedNames();
      await _shot(t, 'chat_$mode', ChatScreen(conversation: _open(1)),
          dark: dark);
      expect(find.textContaining('['), findsNothing);
    });
    testWidgets('chat cards $mode', (t) async {
      savedNames();
      await _shot(t, 'cards_$mode', ChatScreen(conversation: _open(2)),
          dark: dark);
    });
  }

  for (final i in [2, 3]) {
    testWidgets('no raw placeholder reaches the screen, chat $i', (t) async {
      savedNames();
      t.view.physicalSize = const Size(824, 3000);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(ChatScreen(conversation: _open(i))));
      await _settle(t);
      expect(find.textContaining('['), findsNothing);
      if (i == 2) expect(find.text('Contact card'), findsOneWidget);
      if (i == 3) {
        expect(find.textContaining('demo class reminder'), findsOneWidget);
      }
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('shots/tall_$i.png'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('contacts and settings', (t) async {
    savedNames();
    await _shot(t, 'contacts_light', const HomeShell(), then: () async {
      await t.tap(find.text('Contacts').last);
    });
    await _shot(t, 'settings_light', const HomeShell(), then: () async {
      await t.tap(find.text('Settings').last);
    });
  });

  testWidgets('contact sheet', (t) async {
    savedNames();
    await _shot(t, 'contact_sheet', ChatScreen(conversation: _open(1)),
        then: () async {
      await t.tap(find.text('Imran Bhai (Zaid ke papa)').first);
    });
  });
}

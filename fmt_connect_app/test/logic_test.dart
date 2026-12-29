import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:fmt_connect/config.dart';
import 'package:fmt_connect/models.dart';
import 'package:fmt_connect/services/media_cache.dart';
import 'package:fmt_connect/services/phonebook.dart';
import 'package:fmt_connect/services/settings.dart';
import 'package:fmt_connect/util/phone.dart';
import 'package:fmt_connect/util/placeholder.dart';
import 'package:fmt_connect/widgets/media.dart';

import 'support.dart';

void main() {
  late Directory dir;

  setUpAll(() => bootApp(MockClient((_) async => http.Response('[]', 200))));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('media_test');
    MediaCache.directory = dir;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('phone numbers', () {
    test('every way of writing an Indian mobile gives one key', () {
      for (final n in [
        '+91 98765 43210',
        '0091 98765-43210',
        '098765 43210',
        '98765 43210',
        '919876543210',
      ]) {
        expect(phoneKey(n), '919876543210', reason: n);
      }
    });

    test('other countries keep their own code', () {
      expect(phoneKey('+971 50 123 4567'), '971501234567');
      expect(phoneKey('+65 9123 4567'), '6591234567');
      expect(phoneKey('050 123 4567'), '0501234567');
    });
  });

  group('phonebook', () {
    test('saved name wins over the CRM name, number is the last resort', () {
      Phonebook.instance.seed(Phonebook.indexContacts([
        'Rahul Papa', '098765 43210', '+919876543210', //
        'Dubai Office', '050 123 4567', '+971501234567',
        '9999999999', '9999999999', '',
      ]));
      Contact c(String phone, [String? name]) =>
          Contact(id: phone, phone: phone, name: name);

      expect(c('919876543210', 'rahul k').displayName, 'Rahul Papa');
      expect(c('919876543210', 'rahul k').crmName, 'rahul k');
      expect(c('971501234567').displayName, 'Dubai Office');
      expect(c('918888800000', 'Sana').displayName, 'Sana');
      expect(c('918888800000').displayName, '+91 88888 00000');
      expect(c('919999999999').savedName, isNull);
    });

    test('switching the names off brings the CRM name back', () {
      Phonebook.instance.seed({'919876543210': 'Rahul Papa'});
      final c = Contact(id: '1', phone: '919876543210', name: 'rahul k');
      Phonebook.instance.setEnabled(false);
      expect(c.displayName, 'rahul k');
      Phonebook.instance.setEnabled(true);
      expect(c.displayName, 'Rahul Papa');
    });

    test('search by saved name finds the number', () {
      Phonebook.instance.seed({'919876543210': 'Rahul Papa'});
      expect(Phonebook.instance.numbersMatching('papa'), ['919876543210']);
      expect(Phonebook.instance.numbersMatching('zoya'), isEmpty);
    });
  });

  group('stand-in texts', () {
    test('known types get their own card', () {
      expect(noteFor('[Unsupported message type: contacts]')!.title,
          'Contact card');
      expect(noteFor('[image]')!.title, 'Photo');
      expect(noteFor('[Form submitted]')!.title, 'Customer ne form bhar diya');
    });

    test('types nobody knows never show raw text', () {
      for (final t in [
        '[Unsupported message type: unsupported]',
        '[Unsupported message type: something_new]',
        '[Unsupported message type: undefined]',
        '[unsupported]',
      ]) {
        final n = noteFor(t);
        expect(n, isNotNull, reason: t);
        expect(n!.title.contains('['), isFalse);
      }
    });

    test('real messages stay untouched', () {
      for (final t in ['Hello', '[Urgent] call me', '[kal milte hain]', '', null]) {
        expect(noteFor(t), isNull, reason: '$t');
      }
    });
  });

  group('media', () {
    String own(String id) =>
        '${AppConfig.defaultApiBase}/api/whatsapp/media/$id';

    test('our server gets the login cookie', () async {
      late http.Request seen;
      MediaCache.client = MockClient((r) async {
        seen = r;
        return http.Response.bytes([1, 2, 3], 200,
            headers: {'content-type': 'image/jpeg'});
      });
      final f = await MediaCache.file('/api/whatsapp/media/111');
      expect(await f.readAsBytes(), [1, 2, 3]);
      expect(seen.url.toString(), own('111'));

      final cookie = seen.headers['Cookie']!;
      expect(cookie, startsWith('sb-${AppConfig.projectRef}-auth-token'));
      final value = cookie
          .split('; ')
          .map((p) => p.substring(p.indexOf('=') + 1))
          .join()
          .replaceFirst('base64-', '');
      final session =
          jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(value))));
      expect(session['access_token'], fakeToken);
    });

    test('no other host ever gets it', () async {
      final seen = <http.Request>[];
      MediaCache.client = MockClient((r) async {
        seen.add(r);
        return http.Response.bytes([1], 200);
      });
      final host = Uri.parse(AppConfig.defaultApiBase).host;
      for (final u in [
        '${AppConfig.supabaseUrl}/storage/v1/object/public/chat-media/a/1.jpg',
        'https://example.com/api/whatsapp/media/2',
        'https://$host.example.com/api/whatsapp/media/3',
        'http://$host/api/whatsapp/media/4',
      ]) {
        await MediaCache.file(u);
      }
      expect(seen, hasLength(4));
      for (final r in seen) {
        expect(r.headers.keys.map((k) => k.toLowerCase()),
            isNot(anyOf(contains('cookie'), contains('authorization'))),
            reason: r.url.toString());
      }
    });

    test('second view comes from the cache, parallel views share a download',
        () async {
      var hits = 0;
      MediaCache.client = MockClient((_) async {
        hits++;
        return http.Response.bytes([9], 200);
      });
      await Future.wait(
          [for (var i = 0; i < 5; i++) MediaCache.file('https://x.test/a.jpg')]);
      await MediaCache.file('https://x.test/a.jpg');
      expect(hits, 1);
    });

    test('many photos at once all arrive', () async {
      MediaCache.client = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return http.Response.bytes([9], 200);
      });
      final files = await Future.wait([
        for (var i = 0; i < 20; i++) MediaCache.file('https://x.test/$i.jpg')
      ]);
      expect(files.map((f) => f.path).toSet(), hasLength(20));
    });

    test('a JSON error is not saved as a photo, and a retry can succeed',
        () async {
      var ok = false;
      MediaCache.client = MockClient((_) async => ok
          ? http.Response.bytes([7], 200)
          : http.Response('{"error":"x"}', 500,
              headers: {'content-type': 'application/json'}));
      await expectLater(
          MediaCache.file('/api/whatsapp/media/5'),
          throwsA(isA<MediaException>().having(
              (e) => e.reason, 'reason', MediaFailure.unavailable)));
      expect(dir.listSync(), isEmpty);
      ok = true;
      expect(await (await MediaCache.file('/api/whatsapp/media/5')).length(), 1);
    });

    test('a dropped connection is tried twice, then reported', () async {
      var hits = 0;
      MediaCache.client = MockClient((_) async {
        hits++;
        throw const SocketException('down');
      });
      await expectLater(
          MediaCache.file('https://x.test/z.jpg'),
          throwsA(isA<MediaException>()
              .having((e) => e.reason, 'reason', MediaFailure.offline)));
      expect(hits, 2);
    });

    test('logout empties the cache', () async {
      MediaCache.client =
          MockClient((_) async => http.Response.bytes([1], 200));
      await MediaCache.file('https://x.test/c.jpg');
      await MediaCache.clear();
      expect(dir.listSync(), isEmpty);
    });
  });

  test('file names and locations', () {
    expect(
        DocumentBubble.titleFor('/api/whatsapp/media/1', 'fees.pdf', null),
        'fees.pdf');
    expect(
        DocumentBubble.titleFor(
            'https://x.test/a/1234567890123-invoice.pdf', 'ye dekhein', null),
        'invoice.pdf');
    expect(LocationBubble.split('AMU - Aligarh, UP - 27.9135,78.0782'),
        ('AMU - Aligarh, UP', '27.9135,78.0782'));
    expect(AppSettings.instance.apiBase, AppConfig.defaultApiBase);
  });
}

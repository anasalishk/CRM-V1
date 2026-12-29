import 'package:flutter/widgets.dart';

import '../util/phone.dart';
import 'device.dart';
import 'settings.dart';

/// Names saved in the phone's own contacts, looked up by number.
///
/// Read-only and on-device: nothing from here is written to Supabase or sent
/// to the server, it only changes which name the app shows.
class Phonebook extends ChangeNotifier with WidgetsBindingObserver {
  Phonebook._();
  static final instance = Phonebook._();

  Map<String, String> _names = const {};
  bool _granted = false;
  bool _started = false;
  bool _loading = false;

  bool get granted => _granted;

  /// Permission is there and the user hasn't switched the names off.
  bool get active => _granted && AppSettings.instance.usePhonebook;

  int get size => _names.length;

  /// Call once the user is signed in. Asks for permission the first time.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    try {
      _granted = await Device.canReadContacts();
      if (!_granted && !AppSettings.instance.askedForContacts) {
        AppSettings.instance.askedForContacts = true;
        _granted = await Device.requestContacts() == 'granted';
      }
      if (_granted) await _load();
    } catch (_) {
      // No bridge (tests, desktop): the app works with CRM names.
    }
    notifyListeners();
  }

  /// From a button. Returns 'granted', 'denied' or 'blocked'.
  Future<String> request() async {
    var answer = 'denied';
    try {
      answer = await Device.requestContacts();
      _granted = answer == 'granted';
      if (_granted) {
        AppSettings.instance.usePhonebook = true;
        await _load();
      }
    } catch (_) {}
    notifyListeners();
    return answer;
  }

  void setEnabled(bool on) {
    AppSettings.instance.usePhonebook = on;
    notifyListeners();
  }

  /// Coming back to the app picks up a contact saved a moment ago, or a
  /// permission changed in the phone's settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final now = await Device.canReadContacts();
      if (!now && !_granted) return;
      _granted = now;
      if (now) {
        await _load();
      } else {
        _names = const {};
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      _names = indexContacts(await Device.loadContacts());
    } finally {
      _loading = false;
    }
  }

  /// Triples from [Device.loadContacts] → name by number key.
  static Map<String, String> indexContacts(List<String> flat) {
    final out = <String, String>{};
    for (var i = 0; i + 2 < flat.length; i += 3) {
      final name = flat[i].trim();
      // A "name" that is just the number again adds nothing.
      if (name.isEmpty || !hasLetter(name)) continue;
      for (final n in [flat[i + 2], flat[i + 1]]) {
        final key = phoneKey(n);
        if (key.length >= 8) out.putIfAbsent(key, () => name);
      }
    }
    return out;
  }

  String? nameFor(String phone) {
    if (!active || phone.isEmpty) return null;
    return _names[digitsOnly(phone)] ?? _names[phoneKey(phone)];
  }

  /// Numbers whose saved name contains [term]; for searching chats.
  List<String> numbersMatching(String term, {int limit = 30}) {
    final t = term.trim().toLowerCase();
    if (!active || t.isEmpty) return const [];
    return _names.entries
        .where((e) => e.value.toLowerCase().contains(t))
        .map((e) => e.key)
        .take(limit)
        .toList();
  }

  @visibleForTesting
  void seed(Map<String, String> names) {
    _names = names;
    _granted = true;
    notifyListeners();
  }
}

/// Rebuilds a screen when the saved names change.
mixin PhonebookAware<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    Phonebook.instance.addListener(onPhonebook);
  }

  @override
  void dispose() {
    Phonebook.instance.removeListener(onPhonebook);
    super.dispose();
  }

  void onPhonebook() {
    if (mounted) setState(() {});
  }
}

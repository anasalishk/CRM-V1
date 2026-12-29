import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/phonebook.dart';
import '../services/repo.dart';
import '../theme.dart';
import 'chats.dart';
import 'contacts.dart';
import 'settings.dart';

/// Total unread across all chats — drives the Chats tab badge.
final unreadTotal = ValueNotifier<int>(0);

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  RealtimeChannel? _channel;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _refreshUnread();
    Phonebook.instance.start();
    if (!Repo.live) return;
    _channel = Supabase.instance.client
        .channel('home-unread')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          callback: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 600), _refreshUnread);
          },
        )
        .subscribe();
  }

  Future<void> _refreshUnread() async {
    try {
      unreadTotal.value = await Repo.totalUnread();
    } catch (_) {}
  }

  @override
  void dispose() {
    _debounce?.cancel();
    if (_channel != null) Supabase.instance.client.removeChannel(_channel!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: const [ChatsScreen(), ContactsScreen(), SettingsScreen()],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
                top: BorderSide(color: ChatColors.of(context).divider)),
          ),
          child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(
              icon: ValueListenableBuilder<int>(
                valueListenable: unreadTotal,
                builder: (_, n, __) => Badge(
                  isLabelVisible: n > 0,
                  backgroundColor: Fmt.orange,
                  textColor: Fmt.ink,
                  label: Text(n > 99 ? '99+' : '$n'),
                  child: const Icon(Icons.chat_bubble_outline_rounded),
                ),
              ),
              selectedIcon: ValueListenableBuilder<int>(
                valueListenable: unreadTotal,
                builder: (_, n, __) => Badge(
                  isLabelVisible: n > 0,
                  backgroundColor: Fmt.orange,
                  textColor: Fmt.ink,
                  label: Text(n > 99 ? '99+' : '$n'),
                  child: const Icon(Icons.chat_bubble_rounded),
                ),
              ),
              label: 'Chats',
            ),
            const NavigationDestination(
              icon: Icon(Icons.people_outline_rounded),
              selectedIcon: Icon(Icons.people_rounded),
              label: 'Contacts',
            ),
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Settings',
            ),
          ],
        )),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/phonebook.dart';
import '../services/repo.dart';
import '../services/settings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/phonebook_invite.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editServer(BuildContext context) async {
    final ctrl = TextEditingController(text: AppSettings.instance.apiBase);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Web app URL'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
              hintText: 'https://connect.yoursite.com'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 42)),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (v != null) {
      AppSettings.instance.apiBase = v;
      if (context.mounted) toast(context, 'URL save ho gaya');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Repo.profile;
    final user = Supabase.instance.client.auth.currentUser;
    final cc = ChatColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final name = (p?.fullName.isNotEmpty ?? false)
        ? p!.fullName
        : (user?.email ?? 'User');

    Widget section(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(title,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: cc.meta)),
              ),
              Material(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: Column(children: children),
              ),
            ],
          ),
        );

    final book = Phonebook.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([AppSettings.instance, book]),
      builder: (context, _) => SheetPage(
        sheetColor: cc.page,
        header: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Row(children: [
            ContactAvatar(
                name: name,
                url: p?.avatarUrl,
                seed: user?.id ?? name,
                size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          height: 1.3,
                          fontWeight: FontWeight.w600)),
                  Text(p?.email ?? user?.email ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: cc.headerMuted, fontSize: 13.5)),
                ],
              ),
            ),
            if ((p?.role ?? '').isNotEmpty) ...[
              const SizedBox(width: 10),
              Text(p!.role![0].toUpperCase() + p.role!.substring(1),
                  style: const TextStyle(
                      color: Fmt.orangeF,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
        body: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              section('Phone ke contacts', [
                if (book.granted)
                  SwitchListTile(
                    value: book.active,
                    onChanged: book.setEnabled,
                    title: const Text('Phone mein saved naam dikhayein'),
                    subtitle: Text(
                        '${book.size} numbers mile. Ye naam sirf is phone par rehte hain.',
                        style: TextStyle(fontSize: 13, color: cc.meta)),
                  )
                else
                  ListTile(
                    title: const Text('Contacts ka access dein'),
                    subtitle: Text(
                        'Chats mein wahi naam dikhega jo phone mein saved hai',
                        style: TextStyle(fontSize: 13, color: cc.meta)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => askForPhonebook(context),
                  ),
              ]),
              section('Theme', [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_rounded),
                            label: Text('Auto')),
                        ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_rounded),
                            label: Text('Light')),
                        ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_rounded),
                            label: Text('Dark')),
                      ],
                      selected: {AppSettings.instance.themeMode},
                      onSelectionChanged: (v) =>
                          AppSettings.instance.themeMode = v.first,
                    ),
                  ),
                ),
              ]),
              section('Server', [
                ListTile(
                  title: const Text('Web app URL'),
                  subtitle: Text(
                    AppSettings.instance.hasApiBase
                        ? AppSettings.instance.apiBase
                        : 'Set nahi hai — messages bhejne ke liye zaroori',
                    style: TextStyle(
                        color: AppSettings.instance.hasApiBase
                            ? cc.meta
                            : Fmt.coral),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _editServer(context),
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  title: const Text('Full dashboard kholein'),
                  subtitle: Text('Broadcasts, flows, pipelines, settings',
                      style: TextStyle(color: cc.meta)),
                  trailing: const Icon(Icons.north_east_rounded, size: 18),
                  onTap: AppSettings.instance.hasApiBase
                      ? () => launchUrl(
                          Uri.parse('${AppSettings.instance.apiBase}/dashboard'),
                          mode: LaunchMode.externalApplication)
                      : null,
                ),
              ]),
              section('Account', [
                ListTile(
                  title: const Text('Logout',
                      style: TextStyle(color: Fmt.coral)),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Logout karein?'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel')),
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Logout',
                                  style: TextStyle(color: Fmt.coral))),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await Supabase.instance.client.auth.signOut();
                    }
                  },
                ),
              ]),
              const SizedBox(height: 28),
              const Center(child: FmtLogo(size: 20)),
              const SizedBox(height: 6),
              Center(
                child: Text('Version 1.1.0',
                    style: TextStyle(fontSize: 12, color: cc.meta)),
              ),
            ],
        ),
      ),
    );
  }
}

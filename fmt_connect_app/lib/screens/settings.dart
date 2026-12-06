import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/repo.dart';
import '../services/settings.dart';
import '../theme.dart';
import '../widgets/common.dart';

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
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 8),
                child: Text(title.toUpperCase(),
                    style: TextStyle(
                        fontSize: 11.5,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w600,
                        color: cc.meta)),
              ),
              Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Column(children: children),
              ),
            ],
          ),
        );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: AppSettings.instance,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 4),
                child: Text('Settings',
                    style:
                        TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Fmt.blue, Fmt.blueDeep],
                    ),
                  ),
                  child: Row(children: [
                    ContactAvatar(
                        name: name,
                        url: p?.avatarUrl,
                        seed: user?.id ?? name,
                        size: 54),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600)),
                          Text(user?.email ?? '',
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  fontSize: 13)),
                        ],
                      ),
                    ),
                    if (p?.role != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Fmt.orange,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          p!.role![0].toUpperCase() + p.role!.substring(1),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                  ]),
                ),
              ),
              section('Appearance', [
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
              section('Connection', [
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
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
                  leading: const Icon(Icons.open_in_browser_rounded),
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
                  leading: const Icon(Icons.logout_rounded, color: Fmt.coral),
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
                child: Text('Version 1.0.0',
                    style: TextStyle(fontSize: 12, color: cc.meta)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

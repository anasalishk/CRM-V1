import 'package:flutter/material.dart';

import '../services/device.dart';
import '../services/phonebook.dart';
import '../theme.dart';

/// Ask for contacts access. When Android no longer shows its dialog, point to
/// the one place where it can still be changed.
Future<void> askForPhonebook(BuildContext context) async {
  final answer = await Phonebook.instance.request();
  if (answer != 'blocked' || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Contacts ka access band hai'),
      content: const Text(
          'Phone ki settings mein Permissions, phir Contacts kholein aur Allow chunein.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abhi nahi')),
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            Device.openAppSettings();
          },
          child: const Text('Settings kholein'),
        ),
      ],
    ),
  );
}

/// Shown on top of the contacts list until access is given.
class PhonebookInvite extends StatelessWidget {
  const PhonebookInvite({super.key});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      decoration: BoxDecoration(
          color: cc.subtle, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Phone mein saved naam dikhayein',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text('Naam sirf is phone par rehte hain, server par nahi jaate.',
              style: TextStyle(fontSize: 13, color: cc.meta)),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => askForPhonebook(context),
              child: const Text('Contacts ka access dein'),
            ),
          ),
        ],
      ),
    );
  }
}

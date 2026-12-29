import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../theme.dart';
import 'common.dart';

/// Contact details sheet. [onStatus] is null when there's no conversation.
/// [onPrimary] shows a primary action button (e.g. "Open chat").
Future<void> showContactInfo(
  BuildContext context, {
  required Contact contact,
  String? status,
  ValueChanged<String>? onStatus,
  String? primaryLabel,
  IconData? primaryIcon,
  VoidCallback? onPrimary,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _ContactInfo(
      contact: contact,
      status: status,
      onStatus: onStatus,
      primaryLabel: primaryLabel,
      primaryIcon: primaryIcon,
      onPrimary: onPrimary,
    ),
  );
}

class _ContactInfo extends StatefulWidget {
  final Contact contact;
  final String? status;
  final ValueChanged<String>? onStatus;
  final String? primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  const _ContactInfo(
      {required this.contact,
      this.status,
      this.onStatus,
      this.primaryLabel,
      this.primaryIcon,
      this.onPrimary});

  @override
  State<_ContactInfo> createState() => _ContactInfoState();
}

class _ContactInfoState extends State<_ContactInfo> {
  late String? _status = widget.status;

  @override
  Widget build(BuildContext context) {
    final c = widget.contact;
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    final digits = c.phone.replaceAll(RegExp(r'[^0-9]'), '');

    Widget action(IconData icon, String label, VoidCallback? onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: cc.subtle,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(children: [
                Icon(icon, color: onTap == null ? cc.meta : cs.primary),
                const SizedBox(height: 4),
                Text(label,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500)),
              ]),
            ),
          ),
        );

    Widget row(IconData icon, String label, String? value) {
      if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: cc.meta),
        title: Text(value, style: const TextStyle(fontSize: 14.5)),
        subtitle: Text(label, style: TextStyle(fontSize: 12, color: cc.meta)),
        onLongPress: () {
          Clipboard.setData(ClipboardData(text: value));
          toast(context, 'Copy ho gaya');
        },
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(children: [
          ContactAvatar(
              name: c.displayName, url: c.avatarUrl, seed: c.id, size: 88),
          const SizedBox(height: 12),
          Text(c.displayName,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          if (c.phone.isNotEmpty && c.hasName)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(c.prettyPhone,
                  style: TextStyle(fontSize: 14, color: cc.meta)),
            ),
          if (c.tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in c.tags) TagChip(name: t.name, color: t.color)
              ],
            ),
          ],
          const SizedBox(height: 18),
          Row(children: [
            action(Icons.call_rounded, 'Call',
                digits.isEmpty ? null : () => launchUrl(Uri.parse('tel:+$digits'))),
            const SizedBox(width: 10),
            action(Icons.copy_rounded, 'Number copy', digits.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: '+$digits'));
                    toast(context, 'Number copy ho gaya');
                  }),
            const SizedBox(width: 10),
            action(
                Icons.mail_outline_rounded,
                'Email',
                (c.email ?? '').isEmpty
                    ? null
                    : () => launchUrl(Uri.parse('mailto:${c.email}'))),
          ]),
          if (widget.onPrimary != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onPrimary!();
              },
              icon: Icon(widget.primaryIcon ?? Icons.chat_rounded, size: 20),
              label: Text(widget.primaryLabel ?? 'Open chat'),
            ),
          ],
          if (widget.onStatus != null && _status != null) ...[
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Chat ka status',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: cc.meta)),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final s in const ['open', 'pending', 'closed'])
                    ButtonSegment(
                      value: s,
                      label: Text(StatusPill.labelFor(s)),
                      icon: Icon(Icons.circle,
                          size: 10, color: StatusPill.colorFor(s)),
                    ),
                ],
                selected: {_status!},
                onSelectionChanged: (v) {
                  setState(() => _status = v.first);
                  widget.onStatus!(v.first);
                },
              ),
            ),
          ],
          const SizedBox(height: 14),
          row(
              Icons.badge_outlined,
              'CRM mein naam',
              c.savedName != null && c.savedName != c.crmName
                  ? c.crmName
                  : null),
          row(Icons.phone_outlined, 'Phone',
              c.phone.isEmpty ? null : c.prettyPhone),
          row(Icons.mail_outline_rounded, 'Email', c.email),
          row(Icons.business_outlined, 'Company', c.company),
          row(Icons.alternate_email, 'WhatsApp username',
              c.waUsername == null ? null : '@${c.waUsername}'),
        ]),
      ),
    );
  }
}

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/repo.dart';
import '../theme.dart';

/// Attach menu: returns 'gallery' | 'camera' | 'document' | 'video'.
Future<String?> showAttachSheet(BuildContext context) {
  Widget item(BuildContext ctx, IconData icon, String label, Color color,
          String value) =>
      InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pop(ctx, value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color.withValues(alpha: 0.8), color],
                ),
              ),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(height: 8),
            Text(label,
                style:
                    const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
          ]),
        ),
      );

  return showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            item(ctx, Icons.photo_library_rounded, 'Gallery', Fmt.lilac, 'gallery'),
            item(ctx, Icons.photo_camera_rounded, 'Camera', Fmt.coral, 'camera'),
            item(ctx, Icons.videocam_rounded, 'Video', Fmt.orange, 'video'),
            item(ctx, Icons.insert_drive_file_rounded, 'Document', Fmt.blue,
                'document'),
          ],
        ),
      ),
    ),
  );
}

/// Preview + caption before sending a picked file. Returns the caption
/// (possibly empty) or null if cancelled.
Future<String?> showMediaPreview(
  BuildContext context, {
  required String kind,
  required String fileName,
  Uint8List? imageBytes,
}) {
  final caption = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 16,
            left: 16,
            right: 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (imageBytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.45),
                child: Image.memory(imageBytes, fit: BoxFit.contain),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ChatColors.of(ctx).subtle,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(children: [
                Icon(
                    kind == 'video'
                        ? Icons.videocam_rounded
                        : kind == 'audio'
                            ? Icons.audiotrack_rounded
                            : Icons.insert_drive_file_rounded,
                    color: cs.primary,
                    size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(fileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                ),
              ]),
            ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: TextField(
                controller: caption,
                enabled: kind != 'audio',
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: kind == 'audio' ? 'Audio par caption nahi jata' : 'Caption likhein (optional)',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(26)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(26),
                      borderSide: BorderSide(color: cs.outlineVariant)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(
                  backgroundColor: Fmt.blue,
                  minimumSize: const Size(52, 52)),
              onPressed: () => Navigator.pop(ctx, caption.text.trim()),
              icon: const Icon(Icons.send_rounded, color: Colors.white),
            ),
          ]),
        ]),
      );
    },
  );
}

/// Quick-reply picker — returns the snippet text.
Future<String?> showQuickReplies(BuildContext context) {
  final future = Repo.quickReplies();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      builder: (ctx, scroll) => FutureBuilder<List<QuickReply>>(
        future: future,
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data ?? [];
          return Column(children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(children: [
                Icon(Icons.bolt_rounded, color: Fmt.orange),
                SizedBox(width: 6),
                Text('Quick replies',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              ]),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(
                      child: Padding(
                      padding: EdgeInsets.all(30),
                      child: Text(
                          'Koi quick reply nahi hai. Web dashboard ke Settings → Quick replies mein banayein.',
                          textAlign: TextAlign.center),
                    ))
                  : ListView.separated(
                      controller: scroll,
                      itemCount: items.length,
                      separatorBuilder: (_, __) =>
                          const Divider(indent: 20, endIndent: 20),
                      itemBuilder: (_, i) {
                        final q = items[i];
                        return ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 20),
                          title: Text(q.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(q.contentText ?? '',
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          onTap: () => Navigator.pop(ctx, q.contentText ?? ''),
                        );
                      },
                    ),
            ),
          ]);
        },
      ),
    ),
  );
}

class TemplateChoice {
  final MessageTemplate template;
  final List<String> bodyParams;
  final String? headerText;
  TemplateChoice(this.template, this.bodyParams, this.headerText);
}

/// Pick an approved template and fill its {{n}} variables.
Future<TemplateChoice?> showTemplatePicker(BuildContext context,
    {String? contactName}) {
  return showModalBottomSheet<TemplateChoice>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (ctx, scroll) =>
          _TemplatePicker(scroll: scroll, contactName: contactName),
    ),
  );
}

class _TemplatePicker extends StatefulWidget {
  final ScrollController scroll;
  final String? contactName;
  const _TemplatePicker({required this.scroll, this.contactName});

  @override
  State<_TemplatePicker> createState() => _TemplatePickerState();
}

class _TemplatePickerState extends State<_TemplatePicker> {
  late final Future<List<MessageTemplate>> _future = Repo.approvedTemplates();
  MessageTemplate? _selected;
  final _params = <TextEditingController>[];
  final _header = TextEditingController();
  String _query = '';

  void _select(MessageTemplate t) {
    for (final c in _params) {
      c.dispose();
    }
    _params
      ..clear()
      ..addAll(List.generate(t.bodyParamCount, (i) {
        final c = TextEditingController();
        if (i == 0 && widget.contactName != null) c.text = widget.contactName!;
        c.addListener(() => setState(() {}));
        return c;
      }));
    _header.clear();
    setState(() => _selected = t);
  }

  @override
  void dispose() {
    for (final c in _params) {
      c.dispose();
    }
    _header.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    if (_selected != null) {
      final t = _selected!;
      final values = _params.map((c) => c.text).toList();
      final ready = values.every((v) => v.trim().isNotEmpty) &&
          (!t.headerHasParam || _header.text.trim().isNotEmpty);
      return ListView(
        controller: widget.scroll,
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        children: [
          Row(children: [
            IconButton(
              onPressed: () => setState(() => _selected = null),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: Text(t.name,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w600)),
            ),
          ]),
          const SizedBox(height: 8),
          // Preview bubble
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cc.wallpaper,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                decoration: BoxDecoration(
                  color: cc.outBubble,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(4),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (t.headerType == 'text' && (t.headerContent ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          t.headerContent!.replaceAll(
                              RegExp(r'\{\{\s*1\s*\}\}'),
                              _header.text.isEmpty ? '{{1}}' : _header.text),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: cc.outText),
                        ),
                      ),
                    Text(t.render(values),
                        style: TextStyle(
                            fontSize: 14.5, height: 1.35, color: cc.outText)),
                    if ((t.footerText ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(t.footerText!,
                            style: TextStyle(fontSize: 12, color: cc.outMeta)),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (t.headerHasParam) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _header,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Header {{1}}'),
            ),
          ],
          for (var i = 0; i < _params.length; i++) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _params[i],
              decoration: InputDecoration(labelText: 'Variable {{${i + 1}}}'),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: ready
                ? () => Navigator.pop(
                    context,
                    TemplateChoice(
                        t,
                        values,
                        t.headerHasParam ? _header.text.trim() : null))
                : null,
            icon: const Icon(Icons.send_rounded, size: 20),
            label: const Text('Template bhejein'),
          ),
        ],
      );
    }

    return FutureBuilder<List<MessageTemplate>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return const Center(child: Text('Templates load nahi hue'));
        }
        final all = snap.data ?? [];
        final items = _query.isEmpty
            ? all
            : all
                .where((t) =>
                    t.name.toLowerCase().contains(_query) ||
                    t.bodyText.toLowerCase().contains(_query))
                .toList();
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Row(children: [
              const Icon(Icons.description_outlined, color: Fmt.orange),
              const SizedBox(width: 8),
              const Text('Templates',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('${all.length} approved',
                  style: TextStyle(fontSize: 12.5, color: cc.meta)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.toLowerCase().trim()),
              decoration: const InputDecoration(
                hintText: 'Template search karein',
                prefixIcon: Icon(Icons.search_rounded),
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('Koi approved template nahi mila'))
                : ListView.builder(
                    controller: widget.scroll,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final t = items[i];
                      final catColor = t.category == 'Marketing'
                          ? Fmt.orange
                          : t.category == 'Authentication'
                              ? Fmt.lilac
                              : Fmt.mint;
                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 10),
                        color: cc.subtle,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _select(t),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Expanded(
                                    child: Text(t.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: catColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(t.category,
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: catColor)),
                                  ),
                                  if (t.language != null) ...[
                                    const SizedBox(width: 6),
                                    Text(t.language!,
                                        style: TextStyle(
                                            fontSize: 11, color: cc.meta)),
                                  ],
                                ]),
                                const SizedBox(height: 6),
                                Text(t.bodyText,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: cs.onSurface
                                            .withValues(alpha: 0.7))),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ]);
      },
    );
  }
}

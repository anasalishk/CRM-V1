import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api.dart';
import '../theme.dart';
import '../util/format.dart';

Future<void> openExternal(BuildContext context, String url) async {
  final uri = Uri.tryParse(Api.resolveUrl(url));
  if (uri == null) return;
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Open nahi ho paya')));
  }
}

class ImageBubble extends StatelessWidget {
  final String? url;
  final Uint8List? bytes;
  final String heroTag;
  const ImageBubble({super.key, this.url, this.bytes, required this.heroTag});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    Widget placeholder({bool broken = false}) => Container(
          width: 250,
          height: 190,
          color: cc.subtle,
          alignment: Alignment.center,
          child: broken
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.image_not_supported_outlined,
                      color: cc.meta, size: 34),
                  const SizedBox(height: 6),
                  Text('Image available nahi',
                      style: TextStyle(color: cc.meta, fontSize: 12)),
                ])
              : const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.2)),
        );

    Widget img;
    if (bytes != null) {
      img = Image.memory(bytes!, width: 250, fit: BoxFit.cover);
    } else if (url == null || url!.isEmpty) {
      return ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: placeholder(broken: true));
    } else {
      img = Image.network(
        Api.resolveUrl(url!),
        width: 250,
        fit: BoxFit.cover,
        loadingBuilder: (c, child, p) => p == null ? child : placeholder(),
        errorBuilder: (_, __, ___) => placeholder(broken: true),
      );
    }

    return GestureDetector(
      onTap: url == null || url!.isEmpty
          ? null
          : () => Navigator.of(context).push(PageRouteBuilder(
                opaque: false,
                barrierColor: Colors.black,
                pageBuilder: (_, __, ___) =>
                    ImageViewer(url: Api.resolveUrl(url!), heroTag: heroTag),
                transitionsBuilder: (_, a, __, child) =>
                    FadeTransition(opacity: a, child: child),
              )),
      child: Hero(
        tag: heroTag,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340, minWidth: 120),
            child: img,
          ),
        ),
      ),
    );
  }
}

class ImageViewer extends StatelessWidget {
  final String url;
  final String heroTag;
  const ImageViewer({super.key, required this.url, required this.heroTag});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Open',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => openExternal(context, url),
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Hero(
            tag: heroTag,
            child: Image.network(url, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

class VideoBubble extends StatelessWidget {
  final String? url;
  const VideoBubble({super.key, this.url});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: url == null ? null : () => openExternal(context, url!),
      child: Container(
        width: 250,
        height: 150,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
          ),
        ),
        child: Stack(alignment: Alignment.center, children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.play_arrow_rounded,
                color: Colors.white, size: 36),
          ),
          const Positioned(
            left: 10,
            bottom: 8,
            child: Row(children: [
              Icon(Icons.videocam_rounded, color: Colors.white70, size: 16),
              SizedBox(width: 4),
              Text('Video',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class DocumentBubble extends StatelessWidget {
  final String? url;
  final String? name;
  final bool outgoing;
  const DocumentBubble(
      {super.key, this.url, this.name, required this.outgoing});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final fileName = (name != null && name!.trim().isNotEmpty)
        ? name!
        : (url != null ? fileNameFromUrl(url!) : 'Document');
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toUpperCase()
        : 'FILE';
    final color = switch (ext) {
      'PDF' => Fmt.coral,
      'DOC' || 'DOCX' => Fmt.blue,
      'XLS' || 'XLSX' || 'CSV' => Fmt.mint,
      'PPT' || 'PPTX' => Fmt.orange,
      _ => Fmt.lilac,
    };
    return GestureDetector(
      onTap: url == null ? null : () => openExternal(context, url!),
      child: Container(
        width: 250,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: (outgoing ? Colors.white : cc.subtle)
              .withValues(alpha: outgoing ? 0.45 : 1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(ext.length > 4 ? ext.substring(0, 4) : ext,
                style: TextStyle(
                    color: color, fontSize: 10.5, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: outgoing ? cc.outText : cc.inText)),
                const SizedBox(height: 2),
                Text(url == null ? 'Unavailable' : 'Tap karke kholein',
                    style: TextStyle(fontSize: 11.5, color: cc.meta)),
              ],
            ),
          ),
          Icon(Icons.download_rounded, color: cc.meta, size: 22),
        ]),
      ),
    );
  }
}

class AudioBubble extends StatefulWidget {
  final String url;
  final bool outgoing;
  const AudioBubble({super.key, required this.url, required this.outgoing});

  @override
  State<AudioBubble> createState() => _AudioBubbleState();
}

class _AudioBubbleState extends State<AudioBubble> {
  final _player = AudioPlayer();
  final _subs = <StreamSubscription>[];
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _subs.add(_player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _pos = p);
    }));
    _subs.add(_player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _dur = d);
    }));
    _subs.add(_player.onPlayerStateChanged.listen((s) {
      if (!mounted) return;
      setState(() {
        _playing = s == PlayerState.playing;
        if (_playing) _loading = false;
      });
    }));
    _subs.add(_player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _playing = false;
        _pos = Duration.zero;
      });
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.pause();
      } else if (_pos > Duration.zero) {
        await _player.resume();
      } else {
        setState(() => _loading = true);
        await _player.play(UrlSource(Api.resolveUrl(widget.url)));
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    final max = _dur.inMilliseconds > 0 ? _dur.inMilliseconds.toDouble() : 1.0;
    final value = _pos.inMilliseconds.clamp(0, max.toInt()).toDouble();
    return SizedBox(
      width: 240,
      child: Row(children: [
        GestureDetector(
          onTap: _toggle,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: widget.outgoing ? Fmt.blue : Fmt.orange,
              shape: BoxShape.circle,
            ),
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(11),
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white, size: 26),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 12),
                  activeTrackColor: widget.outgoing ? Fmt.blue : Fmt.orange,
                  inactiveTrackColor: cs.onSurface.withValues(alpha: 0.15),
                  thumbColor: widget.outgoing ? Fmt.blue : Fmt.orange,
                ),
                child: Slider(
                  value: value,
                  max: max,
                  onChanged: (v) =>
                      _player.seek(Duration(milliseconds: v.toInt())),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Text(
                  _dur == Duration.zero
                      ? 'Voice message'
                      : (_playing || _pos > Duration.zero
                          ? _fmt(_pos)
                          : _fmt(_dur)),
                  style: TextStyle(fontSize: 11, color: cc.meta),
                ),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class LocationBubble extends StatelessWidget {
  final String? text;
  final bool outgoing;
  const LocationBubble({super.key, this.text, required this.outgoing});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final q = (text ?? '').trim();
    return GestureDetector(
      onTap: q.isEmpty
          ? null
          : () => openExternal(context,
              'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}'),
      child: Container(
        width: 240,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Fmt.mint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          const Icon(Icons.location_on_rounded, color: Fmt.coral, size: 30),
          const SizedBox(width: 8),
          Expanded(
            child: Text(q.isEmpty ? 'Location shared' : q,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13, color: outgoing ? cc.outText : cc.inText)),
          ),
        ]),
      ),
    );
  }
}

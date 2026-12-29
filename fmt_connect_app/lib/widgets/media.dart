import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/device.dart';
import '../services/media_cache.dart';
import '../theme.dart';
import '../util/format.dart';
import 'common.dart';

/// Photos and videos share one width, so a run of them lines up.
const double kMediaWidth = 256;

Future<void> openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  final ok = uri != null &&
      await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'Link nahi khula', error: true);
}

/// Download (or reuse) a chat file and hand it to the phone's own viewer.
Future<void> openMedia(BuildContext context, String url, String? mime) async {
  try {
    final file = await MediaCache.file(url);
    final type = (mime ?? '').split(';').first.trim();
    final ok = await Device.openFile(
        file.path, type.isNotEmpty ? type : mimeFor(fileNameFromUrl(url)));
    if (!ok && context.mounted) {
      toast(context, 'Is file ko kholne wali app phone mein nahi hai',
          error: true);
    }
  } on MediaException catch (e) {
    if (context.mounted) toast(context, failureText(e.reason), error: true);
  } catch (_) {
    if (context.mounted) toast(context, 'File nahi khuli', error: true);
  }
}

String failureText(MediaFailure reason, {DateTime? sentAt}) {
  switch (reason) {
    case MediaFailure.offline:
      return 'Internet check karein, phir dobara try karein';
    case MediaFailure.signedOut:
      return 'Login purana ho gaya. Logout karke dobara login karein';
    case MediaFailure.unavailable:
      final old =
          sentAt != null && DateTime.now().difference(sentAt).inDays >= 28;
      return old
          ? 'WhatsApp lagbhag 30 din baad purani files hata deta hai'
          : 'Server se file nahi mili';
  }
}

/// Icon and two lines, for anything that can't be shown as itself.
class NoteCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? detail;
  final bool outgoing;
  final VoidCallback? onRetry;

  /// Photo and video bubbles have almost no padding of their own.
  final bool inMediaBubble;
  const NoteCard(
      {super.key,
      required this.icon,
      required this.title,
      this.detail,
      required this.outgoing,
      this.onRetry,
      this.inMediaBubble = false});

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final fg = outgoing ? cc.outText : cc.inText;
    final soft = outgoing ? cc.outMeta : cc.meta;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onRetry,
      child: Container(
        width: kMediaWidth - (inMediaBubble ? 0 : 14),
        padding: inMediaBubble
            ? const EdgeInsets.fromLTRB(8, 7, 8, 2)
            : const EdgeInsets.only(top: 1),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 21, color: soft),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: fg)),
                if (detail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(detail!,
                        style: TextStyle(
                            fontSize: 12, height: 1.4, color: soft)),
                  ),
                if (onRetry != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Dobara try karein',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: outgoing
                                ? cc.outText
                                : Theme.of(context).colorScheme.primary)),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _Photo {
  final File file;
  final double ratio;
  const _Photo(this.file, this.ratio);
}

class ImageBubble extends StatefulWidget {
  final String? url;
  final Uint8List? bytes;
  final String heroTag;
  final bool outgoing;
  final DateTime sentAt;

  /// Why there is no file at all, when [url] is empty.
  final String missing;

  /// Painted on the photo's bottom edge (time and ticks).
  final Widget? stamp;

  /// The same, for when there is no photo to paint it on.
  final Widget? stampBelow;

  const ImageBubble({
    super.key,
    this.url,
    this.bytes,
    required this.heroTag,
    required this.outgoing,
    required this.sentAt,
    required this.missing,
    this.stamp,
    this.stampBelow,
  });

  /// Photos already sized, so scrolling back doesn't flash or jump.
  static final _known = <String, _Photo>{};
  static void forgetAll() => _known.clear();

  @override
  State<ImageBubble> createState() => _ImageBubbleState();
}

class _ImageBubbleState extends State<ImageBubble> {
  _Photo? _photo;
  MediaFailure? _failure;

  bool get _hasUrl => (widget.url ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant ImageBubble old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _start();
  }

  void _start() {
    if (!_hasUrl) return;
    // Android may have cleared the cache folder in the meantime.
    final known = ImageBubble._known[widget.url!];
    _photo = known != null && known.file.existsSync() ? known : null;
    if (_photo == null) _load();
  }

  Future<void> _load() async {
    final url = widget.url!;
    _Photo? photo;
    MediaFailure? failure;
    try {
      final file = await MediaCache.file(url);
      photo = _Photo(file, await _ratioOf(file));
      ImageBubble._known[url] = photo;
    } on MediaException catch (e) {
      failure = e.reason;
    } catch (_) {
      // Not a picture after all; don't keep the broken copy.
      await MediaCache.forget(url);
      failure = MediaFailure.unavailable;
    }
    if (!mounted || url != widget.url) return;
    setState(() {
      _photo = photo;
      _failure = failure;
    });
  }

  static Future<double> _ratioOf(File file) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(file.path);
    final info = await ui.ImageDescriptor.encoded(buffer);
    final ratio = info.width / math.max(1, info.height);
    info.dispose();
    buffer.dispose();
    return ratio;
  }

  void _retry() {
    setState(() => _failure = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);

    if (widget.bytes != null) {
      return _frame(
        Image.memory(widget.bytes!,
            width: kMediaWidth,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: (kMediaWidth * dpr).round()),
      );
    }
    if (!_hasUrl) {
      return NoteCard(
          icon: Icons.photo_camera_rounded,
          title: 'Photo',
          detail: widget.missing,
          outgoing: widget.outgoing,
          inMediaBubble: true);
    }
    if (_failure != null) {
      return _withStampBelow(NoteCard(
          icon: Icons.photo_camera_rounded,
          title: 'Photo load nahi hui',
          detail: failureText(_failure!, sentAt: widget.sentAt),
          outgoing: widget.outgoing,
          onRetry: _retry,
          inMediaBubble: true));
    }
    final photo = _photo;
    if (photo == null) {
      return _withStampBelow(ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: kMediaWidth,
          height: 190,
          color: widget.outgoing ? cc.outInset : cc.subtle,
          alignment: Alignment.center,
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: widget.outgoing ? cc.outText : null),
          ),
        ),
      ));
    }
    final height = (kMediaWidth / photo.ratio).clamp(110.0, 340.0);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (_, __, ___) => ImageViewer(
            file: photo.file, url: widget.url!, heroTag: widget.heroTag),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      )),
      child: _frame(
        Hero(
          tag: widget.heroTag,
          child: Image.file(
            photo.file,
            width: kMediaWidth,
            height: height,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: (math.max(kMediaWidth, height * photo.ratio) * dpr)
                .round()
                .clamp(1, 2000),
            frameBuilder: (_, child, frame, sync) => ColoredBox(
              color: widget.outgoing ? cc.outInset : cc.subtle,
              child: AnimatedOpacity(
                opacity: sync || frame != null ? 1 : 0,
                duration: Duration(milliseconds: sync ? 0 : 160),
                child: child,
              ),
            ),
            errorBuilder: (_, __, ___) => SizedBox(
              width: kMediaWidth,
              height: height,
              child: Icon(Icons.broken_image_outlined, color: cc.meta),
            ),
          ),
        ),
      ),
    );
  }

  Widget _withStampBelow(Widget child) => widget.stampBelow == null
      ? child
      : Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          child,
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 5, 2),
            child: widget.stampBelow,
          ),
        ]);

  Widget _frame(Widget image) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(children: [
          ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340), child: image),
          if (widget.stamp != null)
            Positioned(
              right: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0x8C0F172A),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: widget.stamp,
              ),
            ),
        ]),
      );
}

class ImageViewer extends StatelessWidget {
  final File file;
  final String url;
  final String heroTag;
  const ImageViewer(
      {super.key,
      required this.file,
      required this.url,
      required this.heroTag});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        actions: [
          IconButton(
            tooltip: 'Gallery mein kholein',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => openMedia(context, url, 'image/*'),
          ),
        ],
      ),
      body: SizedBox.expand(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Hero(
            tag: heroTag,
            child: Image.file(file, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

/// Runs [openMedia] on tap and lets the child show that it is downloading.
class _OpenOnTap extends StatefulWidget {
  final String url;
  final String? mime;
  final Widget Function(bool busy) builder;
  const _OpenOnTap({required this.url, this.mime, required this.builder});

  @override
  State<_OpenOnTap> createState() => _OpenOnTapState();
}

class _OpenOnTapState extends State<_OpenOnTap> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    await openMedia(context, widget.url, widget.mime);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) =>
      GestureDetector(onTap: _open, child: widget.builder(_busy));
}

class VideoBubble extends StatelessWidget {
  final String? url;
  final String? mime;
  final bool outgoing;
  final String missing;
  const VideoBubble(
      {super.key,
      this.url,
      this.mime,
      required this.outgoing,
      required this.missing});

  @override
  Widget build(BuildContext context) {
    if ((url ?? '').isEmpty) {
      return NoteCard(
          icon: Icons.videocam_rounded,
          title: 'Video',
          detail: missing,
          outgoing: outgoing,
          inMediaBubble: true);
    }
    return _OpenOnTap(
      url: url!,
      mime: mime ?? 'video/mp4',
      builder: (busy) => Container(
        width: kMediaWidth,
        height: 150,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Fmt.ink,
        ),
        child: Stack(alignment: Alignment.center, children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(15),
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: Fmt.ink))
                : const Icon(Icons.play_arrow_rounded,
                    color: Fmt.ink, size: 34),
          ),
          Positioned(
            left: 12,
            bottom: 9,
            child: Text(busy ? 'Video aa raha hai…' : 'Video',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}

class DocumentBubble extends StatelessWidget {
  final String? url;
  final String? name;
  final String? mime;
  final bool outgoing;
  final String missing;
  const DocumentBubble(
      {super.key,
      this.url,
      this.name,
      this.mime,
      required this.outgoing,
      required this.missing});

  /// "file.pdf" typed names win; a caption is not a file name.
  static String titleFor(String? url, String? name, String? mime) {
    final n = (name ?? '').trim();
    if (RegExp(r'\.[A-Za-z0-9]{2,5}$').hasMatch(n)) return n;
    if (url != null && !url.contains('/api/whatsapp/media/')) {
      return fileNameFromUrl(url);
    }
    return n.isEmpty ? 'Document' : n;
  }

  static String _kind(String title, String? mime) {
    if (RegExp(r'\.[A-Za-z0-9]{2,5}$').hasMatch(title)) {
      return title.split('.').last.toUpperCase();
    }
    final m = mime ?? '';
    if (m.contains('pdf')) return 'PDF';
    if (m.contains('word')) return 'DOC';
    if (m.contains('sheet') || m.contains('excel')) return 'XLS';
    if (m.contains('presentation') || m.contains('powerpoint')) return 'PPT';
    return 'FILE';
  }

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final title = titleFor(url, name, mime);
    if ((url ?? '').isEmpty) {
      return NoteCard(
          icon: Icons.description_rounded,
          title: title,
          detail: missing,
          outgoing: outgoing);
    }
    final kind = _kind(title, mime);
    final color = switch (kind) {
      'PDF' => Fmt.coral,
      'DOC' || 'DOCX' => Fmt.blue,
      'XLS' || 'XLSX' || 'CSV' => const Color(0xFF0B8A63),
      'PPT' || 'PPTX' => const Color(0xFFD2600B),
      _ => const Color(0xFF6D46D6),
    };
    return _OpenOnTap(
      url: url!,
      mime: mime,
      builder: (busy) => Container(
        width: kMediaWidth,
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: outgoing ? cc.outInset : cc.subtle,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(8)),
            child: Text(kind.length > 4 ? kind.substring(0, 4) : kind,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                        color: outgoing ? cc.outText : cc.inText)),
                const SizedBox(height: 2),
                Text(busy ? 'File aa rahi hai…' : 'Tap karke kholein',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: outgoing ? cc.outMeta : cc.meta)),
              ],
            ),
          ),
          if (busy)
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 4),
              child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: outgoing ? cc.outText : null)),
            ),
        ]),
      ),
    );
  }
}

class AudioBubble extends StatefulWidget {
  final String? url;
  final bool outgoing;
  final DateTime sentAt;
  final String missing;
  const AudioBubble(
      {super.key,
      this.url,
      required this.outgoing,
      required this.sentAt,
      required this.missing});

  @override
  State<AudioBubble> createState() => _AudioBubbleState();
}

class _AudioBubbleState extends State<AudioBubble> {
  AudioPlayer? _player;
  final _subs = <StreamSubscription>[];
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  bool _loading = false;
  MediaFailure? _failure;

  /// Created on first play — a long chat can hold dozens of voice notes.
  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = _player = AudioPlayer();
    _subs.add(p.onPositionChanged.listen((v) {
      if (mounted) setState(() => _pos = v);
    }));
    _subs.add(p.onDurationChanged.listen((v) {
      if (mounted) setState(() => _dur = v);
    }));
    _subs.add(p.onPlayerStateChanged.listen((s) {
      if (!mounted) return;
      setState(() {
        _playing = s == PlayerState.playing;
        if (_playing) _loading = false;
      });
    }));
    _subs.add(p.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _playing = false;
        _pos = Duration.zero;
      });
    }));
    return p;
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_loading) return;
    final player = _ensurePlayer();
    try {
      if (_playing) {
        await player.pause();
      } else if (_pos > Duration.zero) {
        await player.resume();
      } else {
        setState(() {
          _loading = true;
          _failure = null;
        });
        final file = await MediaCache.file(widget.url!);
        if (!mounted) return;
        await player.play(DeviceFileSource(file.path));
      }
    } on MediaException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failure = e.reason;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
        toast(context, 'Voice message nahi chala', error: true);
      }
    }
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cc = ChatColors.of(context);
    final out = widget.outgoing;
    if ((widget.url ?? '').isEmpty) {
      return NoteCard(
          icon: Icons.mic_rounded,
          title: 'Voice message',
          detail: widget.missing,
          outgoing: out);
    }
    if (_failure != null) {
      return NoteCard(
          icon: Icons.mic_rounded,
          title: 'Voice message load nahi hua',
          detail: failureText(_failure!, sentAt: widget.sentAt),
          outgoing: out,
          onRetry: _toggle);
    }
    final accent = out ? Colors.white : cs.primary;
    final onAccent = out ? Fmt.blue : cs.onPrimary;
    final max = _dur.inMilliseconds > 0 ? _dur.inMilliseconds.toDouble() : 1.0;
    final value = _pos.inMilliseconds.clamp(0, max.toInt()).toDouble();
    return SizedBox(
      width: kMediaWidth - 12,
      child: Row(children: [
        Semantics(
          button: true,
          label: _playing ? 'Pause' : 'Play',
          child: GestureDetector(
            onTap: _toggle,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              child: _loading
                  ? Padding(
                      padding: const EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: onAccent))
                  : Icon(
                      _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: onAccent,
                      size: 27),
            ),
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
                  activeTrackColor: accent,
                  inactiveTrackColor: (out ? Colors.white : cs.onSurface)
                      .withValues(alpha: out ? 0.35 : 0.15),
                  thumbColor: accent,
                ),
                child: Slider(
                  value: value,
                  max: max,
                  onChanged: (v) =>
                      _player?.seek(Duration(milliseconds: v.toInt())),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Text(
                  _dur == Duration.zero
                      ? 'Voice message'
                      : (_playing || _pos > Duration.zero
                          ? _fmt(_pos)
                          : _fmt(_dur)),
                  style: TextStyle(
                      fontSize: 11.5, color: out ? cc.outMeta : cc.meta),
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
  final String text;
  final bool outgoing;
  const LocationBubble({super.key, required this.text, required this.outgoing});

  /// The server stores "Name - Address - lat,lng". The coordinates find the
  /// exact spot; the words are what a person reads.
  static (String label, String query) split(String text) {
    final m = RegExp(r'(-?\d{1,3}\.\d+),\s*(-?\d{1,3}\.\d+)\s*$')
        .firstMatch(text);
    if (m == null) return (text, text);
    final label =
        text.substring(0, m.start).replaceFirst(RegExp(r'\s*-\s*$'), '').trim();
    return (label, '${m.group(1)},${m.group(2)}');
  }

  @override
  Widget build(BuildContext context) {
    final cc = ChatColors.of(context);
    final (label, query) = split(text.trim());
    return GestureDetector(
      onTap: query.isEmpty
          ? null
          : () => openLink(context,
              'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}'),
      child: Container(
        width: kMediaWidth,
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: outgoing ? cc.outInset : cc.subtle,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(children: [
          Icon(Icons.location_on_rounded,
              color: outgoing ? Colors.white : Fmt.coral, size: 28),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.isEmpty ? 'Location' : label,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: outgoing ? cc.outText : cc.inText)),
                if (query.isNotEmpty)
                  Text('Maps mein dekhein',
                      style: TextStyle(
                          fontSize: 12,
                          color: outgoing ? cc.outMeta : cc.meta)),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

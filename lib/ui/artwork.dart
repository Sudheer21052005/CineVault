import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:provider/provider.dart';

import '../catalogue/artwork_policy.dart';
import '../core/material.dart';
import '../core/performance.dart';
import 'artwork_palette.dart';
import 'artwork_theme.dart';
import 'design_system.dart';

Widget sharedArt(BuildContext context, String? tag, Widget child) {
  if (tag == null || MediaQuery.disableAnimationsOf(context)) return child;
  return Hero(
    tag: tag,
    transitionOnUserGestures: true,
    flightShuttleBuilder: (_, _, direction, from, to) =>
        ((direction == HeroFlightDirection.push ? from : to).widget as Hero)
            .child,
    child: child,
  );
}

class CineArt extends StatelessWidget {
  const CineArt({
    required this.path,
    this.kind = ArtworkKind.poster,
    this.alignment = Alignment.center,
    this.fit = BoxFit.cover,
    this.onReady,
    this.samplePalette = false,
    super.key,
  });

  final String? path;
  final ArtworkKind kind;
  final Alignment alignment;
  final BoxFit fit;
  final VoidCallback? onReady;
  final bool samplePalette;

  @override
  Widget build(BuildContext context) {
    final path = this.path;
    if (path == null || path.isEmpty) return _fallback(context);
    context.read<ArtworkPolicy>().loadConfiguration();
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.hasBoundedWidth ? box.maxWidth : 180.0;
        final ratio = MediaQuery.devicePixelRatioOf(context);
        final provider = context.select<ArtworkPolicy, ImageProvider<Object>>(
          (policy) => policy.provider(path, kind, width, ratio),
        );
        return _ProgressiveArt(
          key: ValueKey(provider),
          provider: provider,
          kind: kind,
          alignment: alignment,
          fit: fit,
          onReady: onReady,
          path: path,
          samplePalette: samplePalette,
        );
      },
    );
  }

  static Widget _fallback(BuildContext context) => ColoredBox(
    color: context.cine.elevated,
    child: Center(
      child: ExcludeSemantics(
        child: Icon(
          Icons.movie_creation_outlined,
          color: context.cine.muted,
          size: 26,
        ),
      ),
    ),
  );
}

class _ProgressiveArt extends StatefulWidget {
  const _ProgressiveArt({
    required this.provider,
    required this.kind,
    required this.alignment,
    required this.fit,
    required this.onReady,
    required this.path,
    required this.samplePalette,
    super.key,
  });

  final String path;
  final ImageProvider<Object> provider;
  final ArtworkKind kind;
  final Alignment alignment;
  final BoxFit fit;
  final VoidCallback? onReady;
  final bool samplePalette;

  @override
  State<_ProgressiveArt> createState() => _ProgressiveArtState();
}

class _ProgressiveArtState extends State<_ProgressiveArt> {
  Stopwatch? _elapsed;
  bool _seen = false;
  ImageStream? _paletteStream;
  ImageStreamListener? _paletteListener;
  bool _sampling = false;

  @override
  void initState() {
    super.initState();
    if (context.read<AppPerformance>().collecting) {
      _elapsed = Stopwatch()..start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.samplePalette || _sampling) return;
    _sampling = true;
    if (ArtworkTheme.cache[widget.path] case final color?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ArtworkTheme.publish(context, widget.path, color);
      });
      return;
    }
    _paletteStream = widget.provider.resolve(
      createLocalImageConfiguration(context),
    );
    _paletteListener = ImageStreamListener((info, _) {
      _detach();
      _readPalette(info);
    }, onError: (_, _) => _detach());
    _paletteStream!.addListener(_paletteListener!);
  }

  void _detach() {
    if (_paletteListener case final listener?) {
      _paletteStream?.removeListener(listener);
    }
    _paletteListener = null;
    _paletteStream = null;
  }

  Future<void> _readPalette(ImageInfo info) async {
    const size = 40;
    try {
      final source = info.image;
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(
        source,
        Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
        Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
        ui.Paint()..filterQuality = FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      final ui.Image small;
      try {
        small = await picture.toImage(size, size);
      } finally {
        picture.dispose();
      }
      final ByteData? bytes;
      try {
        bytes = await small.toByteData();
      } finally {
        small.dispose();
      }
      if (bytes == null || !mounted) return;
      final palette = ArtworkPalette.extract(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      if (palette != null) {
        ArtworkTheme.publish(
          context,
          widget.path,
          ArtworkTheme.cache.remember(widget.path, palette),
        );
      }
    } catch (_) {
      // Keep the default tone if a renderer cannot read an image's pixels.
    } finally {
      info.dispose();
    }
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Image(
    image: widget.provider,
    fit: widget.fit,
    alignment: widget.alignment,
    gaplessPlayback: true,
    filterQuality: FilterQuality.low,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => CineArt._fallback(context),
    frameBuilder: (context, child, frame, synchronous) {
      if (frame != null && !_seen) {
        _seen = true;
        if (_elapsed != null || widget.onReady != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (_elapsed case final elapsed?) {
              elapsed.stop();
              context.read<AppPerformance>().record(
                PerfSample(
                  PerfEvent.artworkReady,
                  elapsed.elapsed,
                  area: widget.kind.area,
                  outcome: PerfOutcome.success,
                ),
              );
            }
            widget.onReady?.call();
          });
        }
      }
      if (synchronous ||
          widget.kind != ArtworkKind.backdrop ||
          MediaQuery.disableAnimationsOf(context)) {
        return frame == null ? const CineSkeleton(radius: 0) : child;
      }
      if (frame == null) {
        return const CineSkeleton(
          key: ValueKey('image-placeholder'),
          radius: 0,
        );
      }
      return _Reveal(child: child);
    },
  );
}

class _Reveal extends StatelessWidget {
  const _Reveal({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: const Duration(milliseconds: 160),
    tween: Tween(begin: .7, end: 1),
    curve: Curves.easeOut,
    child: child,
    builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
  );
}

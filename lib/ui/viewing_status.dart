import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/material.dart';
import '../models/media.dart';
import '../models/watchlist_item.dart';
import '../providers/watchlist_provider.dart';
import 'artwork.dart';
import 'design_system.dart';

extension WatchStatusPresentation on WatchStatus {
  String get label => switch (this) {
    WatchStatus.unmarked => 'Unmarked',
    WatchStatus.wantToWatch => 'Want to Watch',
    WatchStatus.watched => 'Watched',
    WatchStatus.likedIt => 'Liked It',
    WatchStatus.lovedIt => 'Loved It',
  };

  Color color(BuildContext context) => switch (this) {
    WatchStatus.unmarked => context.cine.muted,
    WatchStatus.wantToWatch => context.cine.accent,
    WatchStatus.watched => context.cine.watched,
    WatchStatus.likedIt => context.cine.liked,
    WatchStatus.lovedIt => context.cine.loved,
  };
}

class ViewingStatusIcon extends StatelessWidget {
  const ViewingStatusIcon(this.status, {this.size = 20, super.key});
  final WatchStatus status;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: status.label,
    image: true,
    excludeSemantics: true,
    child: SizedBox.square(
      dimension: size,
      child: switch (status) {
        WatchStatus.lovedIt => Stack(
          children: [
            Align(
              alignment: Alignment.bottomLeft,
              child: Icon(
                Icons.favorite_rounded,
                size: size * .76,
                color: context.cine.loved,
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: Icon(
                Icons.favorite_rounded,
                size: size * .48,
                color: context.cine.loved,
              ),
            ),
          ],
        ),
        _ => Icon(
          switch (status) {
            WatchStatus.unmarked => Icons.bookmark_border_rounded,
            WatchStatus.wantToWatch => Icons.bookmark_rounded,
            WatchStatus.watched => Icons.thumb_up_rounded,
            _ => Icons.favorite_rounded,
          },
          size: size,
          color: status.color(context),
        ),
      },
    ),
  );
}

/// Controlled selector for both staged edits and immediate title actions.
class ViewingStatusSelector extends StatelessWidget {
  const ViewingStatusSelector({
    required this.title,
    required this.value,
    required this.onChanged,
    this.compact = false,
    super.key,
  });

  final String title;
  final WatchStatus value;
  final ValueChanged<WatchStatus>? onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: _options(context, value, onChanged),
    builder: (context, controller, _) {
      final label = 'Viewing status for $title · ${value.label}';
      final icon = ExcludeSemantics(child: ViewingStatusIcon(value));
      final toggle = onChanged == null
          ? null
          : () => controller.isOpen ? controller.close() : controller.open();
      if (compact) {
        return IconButton(
          tooltip: label,
          onPressed: toggle,
          icon: icon,
          style: IconButton.styleFrom(
            backgroundColor: context.cine.canvas.withValues(alpha: .80),
            minimumSize: const Size.square(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: context.cine.outline),
            ),
          ),
        );
      }
      return Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: OutlinedButton.icon(
          onPressed: toggle,
          icon: icon,
          style: OutlinedButton.styleFrom(
            backgroundColor: context.cine.canvas.withValues(alpha: .77),
          ),
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(value.label, semanticsLabel: label)),
              const SizedBox(width: 4),
              const Icon(Icons.expand_more_rounded, size: 18),
            ],
          ),
        ),
      );
    },
  );
}

List<Widget> _options(
  BuildContext context,
  WatchStatus value,
  ValueChanged<WatchStatus>? onChanged,
) => [
  for (final status in WatchStatus.values)
    Semantics(
      selected: value == status,
      child: MenuItemButton(
        onPressed: () => onChanged?.call(status),
        leadingIcon: ExcludeSemantics(child: ViewingStatusIcon(status)),
        trailingIcon: status == value
            ? Icon(Icons.check_rounded, color: context.cine.accent)
            : null,
        child: Text(status.label),
      ),
    ),
];

WatchStatus? _watchStatus(BuildContext context, Media media) =>
    context.select<WatchlistProvider, WatchStatus?>(
      (library) =>
          library.initialized ? library.statusOf(media.id, media.type) : null,
    );

Future<void> _change(
  BuildContext context,
  Media media,
  WatchStatus status,
) async {
  try {
    await context.read<WatchlistProvider>().setStatus(media, status);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to save viewing status. Please retry.'),
        ),
      );
    }
  }
}

class TitleStatusSelector extends StatelessWidget {
  const TitleStatusSelector({
    required this.media,
    this.compact = false,
    super.key,
  });
  final Media media;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final status = _watchStatus(context, media);
    return ViewingStatusSelector(
      title: media.title,
      value: status ?? WatchStatus.unmarked,
      compact: compact,
      onChanged: status == null
          ? null
          : (next) => _change(context, media, next),
    );
  }
}

/// Keep the badge outside the artwork Hero and the detail button's semantics.
/// The card owns the ordinary tap. Long press and secondary click open the menu.
class StatusPoster extends StatefulWidget {
  const StatusPoster({
    required this.media,
    required this.child,
    this.small = false,
    this.focusableCard = false,
    super.key,
  });
  final Media media;
  final Widget child;
  final bool small;
  final bool focusableCard;

  @override
  State<StatusPoster> createState() => _StatusPosterState();
}

class _StatusPosterState extends State<StatusPoster> {
  final _menu = MenuController();
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final media = widget.media;
    final status = _watchStatus(context, media);
    final marked = status != null && status != WatchStatus.unmarked;
    final small = widget.small;
    void open([Offset? position]) {
      if (status != null) _menu.open(position: position ?? const Offset(8, 42));
    }

    return MenuAnchor(
      controller: _menu,
      consumeOutsideTap: true,
      menuChildren: status == null
          ? const []
          : _options(context, status, (next) => _change(context, media, next)),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.contextMenu): open,
          const SingleActivator(LogicalKeyboardKey.f10, shift: true): open,
        },
        child: Focus(
          // A thumbnail inside a ListTile has no focusable child of its own.
          skipTraversal: widget.focusableCard || marked || status == null,
          onFocusChange: (focused) => setState(() => _focus = focused),
          child: MouseRegion(
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Semantics(
                  onLongPressHint: status == null
                      ? null
                      : 'change viewing status for ${media.title}',
                  onLongPress: status == null ? null : open,
                  child: GestureDetector(
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.translucent,
                    onLongPressStart: status == null
                        ? null
                        : (event) => open(event.localPosition),
                    onSecondaryTapUp: status == null
                        ? null
                        : (event) => open(event.localPosition),
                    child: widget.child,
                  ),
                ),
                if (status != null && (marked || _hover || _focus))
                  Positioned(
                    top: 0,
                    right: 0,
                    child: IconButton(
                      tooltip:
                          'Change status for ${media.title} · ${status.label}',
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints.tightFor(
                        width: small ? 40 : 48,
                        height: small ? 40 : 48,
                      ),
                      onPressed: () => open(
                        Offset(
                          context.size!.width - (small ? 40 : 48),
                          small ? 38 : 46,
                        ),
                      ),
                      icon: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: context.cine.canvas.withValues(alpha: .9),
                          border: Border.all(color: context.cine.outline),
                        ),
                        child: SizedBox.square(
                          dimension: small ? 26 : 33,
                          child: Center(
                            child: marked
                                ? ExcludeSemantics(
                                    child: ViewingStatusIcon(
                                      status,
                                      size: small ? 16 : 20,
                                    ),
                                  )
                                : Icon(
                                    Icons.more_horiz_rounded,
                                    size: small ? 18 : 22,
                                    color: context.cine.ink,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StatusThumbnail extends StatelessWidget {
  const StatusThumbnail({required this.media, super.key});
  final Media media;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    height: 56,
    child: StatusPoster(
      media: media,
      small: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: CineArt(path: media.posterPath),
      ),
    ),
  );
}

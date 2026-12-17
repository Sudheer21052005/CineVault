import 'package:provider/provider.dart';

import '../core/material.dart';
import '../models/media.dart';
import '../models/watchlist_item.dart';
import '../providers/watchlist_provider.dart';
import 'design_system.dart';

extension WatchStatusPresentation on WatchStatus {
  String get label => switch (this) {
    WatchStatus.unmarked => 'Unmarked',
    WatchStatus.wantToWatch => 'Want to Watch',
    WatchStatus.watched => 'Watched',
    WatchStatus.likedIt => 'Liked It',
    WatchStatus.lovedIt => 'Loved It',
  };

  Color get color => switch (this) {
    WatchStatus.unmarked => muted,
    WatchStatus.wantToWatch => blue,
    WatchStatus.watched => watched,
    WatchStatus.likedIt => liked,
    WatchStatus.lovedIt => loved,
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
                color: loved,
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: Icon(
                Icons.favorite_rounded,
                size: size * .48,
                color: loved,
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
          color: status.color,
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
    menuChildren: [
      for (final status in WatchStatus.values)
        Semantics(
          selected: value == status,
          child: MenuItemButton(
            onPressed: () => onChanged?.call(status),
            leadingIcon: ExcludeSemantics(child: ViewingStatusIcon(status)),
            trailingIcon: status == value
                ? const Icon(Icons.check_rounded, color: blue)
                : null,
            child: Text(status.label),
          ),
        ),
    ],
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
            backgroundColor: canvas.withValues(alpha: .80),
            minimumSize: const Size.square(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: outline),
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
            backgroundColor: canvas.withValues(alpha: .77),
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

/// Subscribe only to the requested movie or series, even on dense surfaces.
class LibraryTitleAction extends StatelessWidget {
  const LibraryTitleAction({
    required this.media,
    this.compact = false,
    super.key,
  });
  final Media media;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (ready, status) = context
        .select<WatchlistProvider, (bool, WatchStatus)>(
          (library) =>
              (library.initialized, library.statusOf(media.id, media.type)),
        );
    return ViewingStatusSelector(
      title: media.title,
      value: status,
      compact: compact,
      onChanged: !ready
          ? null
          : (next) async {
              try {
                await context.read<WatchlistProvider>().setStatus(media, next);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Unable to save viewing status. Please retry.',
                      ),
                    ),
                  );
                }
              }
            },
    );
  }
}

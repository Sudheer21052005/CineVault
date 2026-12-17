import 'package:provider/provider.dart';

import '../core/material.dart';
import '../library/library_repository.dart';
import '../models/media.dart';
import '../providers/browsing_preferences.dart';
import '../providers/watchlist_provider.dart';
import 'design_system.dart';

SnackBar _notice(
  CineColors colors,
  String text, {
  required bool mobile,
  SnackBarAction? action,
}) => SnackBar(
  width: mobile ? null : 440,
  behavior: mobile ? SnackBarBehavior.fixed : SnackBarBehavior.floating,
  backgroundColor: colors.elevated,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
    side: BorderSide(color: colors.outline),
  ),
  content: Text(
    text,
    style: TextStyle(color: colors.ink),
    maxLines: 3,
    overflow: TextOverflow.ellipsis,
  ),
  action: action,
);

class QuickLogButton extends StatelessWidget {
  const QuickLogButton({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final enabled = context.select<BrowsingPreferences, bool>(
      (p) => p.quickLogEnabled,
    );
    final label = enabled ? 'Exit Quick Log' : 'Quick Log';
    void toggle() {
      context.read<BrowsingPreferences>().toggleQuickLog();
      final messenger = ScaffoldMessenger.of(context);
      messenger.removeCurrentSnackBar();
      if (!enabled) {
        messenger.showSnackBar(
          _notice(
            context.cine,
            'Tap posters to log. Tap badges to react.',
            mobile: CineLayout.widthOf(context) == CineWidth.compact,
          ),
        );
      }
    }

    final icon = Icon(enabled ? Icons.bolt_rounded : Icons.bolt_outlined);
    return compact
        ? IconButton(
            tooltip: label,
            onPressed: toggle,
            style: IconButton.styleFrom(
              foregroundColor: enabled
                  ? context.cine.canvas
                  : context.cine.muted,
              backgroundColor: enabled ? context.cine.watched : null,
            ),
            icon: icon,
          )
        : TextButton.icon(
            icon: icon,
            label: Text(label),
            style: TextButton.styleFrom(
              foregroundColor: enabled
                  ? context.cine.canvas
                  : context.cine.accent,
              backgroundColor: enabled ? context.cine.watched : null,
            ),
            onPressed: toggle,
          );
  }
}

// Watched posters still open details. Their badge edits reactions as usual.
bool canQuickLog(BuildContext context, Media media) =>
    context.select<BrowsingPreferences?, bool>(
      (p) => p?.quickLogEnabled ?? false,
    ) &&
    context.select<WatchlistProvider, bool>(
      (library) =>
          library.initialized &&
          !library.statusOf(media.id, media.type).countsAsWatched,
    );

Future<void> quickLog(BuildContext context, Media media) async {
  final colors = context.cine;
  final library = context.read<WatchlistProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final mobile = CineLayout.widthOf(context) == CineWidth.compact;
  void feedback(String message, {SnackBarAction? action}) {
    if (!messenger.mounted) return;
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(_notice(colors, message, mobile: mobile, action: action));
  }

  try {
    final entry = await library.quickLog(media);
    if (entry == null) return;
    feedback(
      'Watched · ${media.title}',
      action: SnackBarAction(
        label: 'Undo',
        textColor: colors.watched,
        onPressed: () async {
          try {
            await library.undoQuickLog(entry);
          } on LibraryEditConflict {
            feedback(
              'This title changed since you logged it. Kept the newer edit.',
            );
          } catch (_) {
            feedback('Could not undo. Check the status on the poster.');
          }
        },
      ),
    );
  } catch (_) {
    feedback('Could not mark ${media.title} watched. Please retry.');
  }
}

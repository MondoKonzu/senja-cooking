import 'package:flutter/material.dart';

import '../../data/recipe_repository.dart';
import '../../domain/drafts.dart';
import '../../l10n/app_localizations.dart';
import '../photo_image.dart';
import '../theme.dart';

/// A recipe in a list: cover, title and total time. Drafts untouched for
/// [staleDraftAge] say so instead of showing the time.
class RecipeTile extends StatelessWidget {
  const RecipeTile(
    this.summary, {
    super.key,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
    this.trailing,
    this.subtitle,
  });

  final RecipeSummary summary;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Shows a check mark over the cover.
  final bool selected;

  /// Replaces the favorite marker.
  final Widget? trailing;

  /// Replaces the total time (or stale draft notice).
  final Widget? subtitle;

  static const _cover = 64.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final recipe = summary.recipe;
    final total = recipe.totalMinutes;
    final cover = summary.coverPath;
    final stale =
        recipe.isDraft && isStaleDraft(recipe.updatedAt, DateTime.now());
    final glaze = KitchenColors.of(context).glazeFor(recipe.id);
    final subtitleStyle = Theme.of(context).listTileTheme.subtitleTextStyle;
    return ListTile(
      selected: selected,
      selectedTileColor: scheme.primaryContainer.withValues(alpha: 0.5),
      contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 8),
      minVerticalPadding: 10,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox.square(
          dimension: _cover,
          child: _buildCover(scheme, glaze, cover),
        ),
      ),
      title: recipe.title.isEmpty
          ? Text(l10n.untitled,
              style: const TextStyle(fontStyle: FontStyle.italic))
          : Text(recipe.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: subtitle ??
          _buildDefaultSubtitle(
            l10n: l10n,
            scheme: scheme,
            stale: stale,
            total: total,
            iconColor: subtitleStyle?.color,
          ),
      trailing: trailing ??
          (recipe.isFavorite
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Icon(Icons.favorite, size: 20, color: scheme.tertiary),
                )
              : null),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }

  Widget _buildCover(ColorScheme scheme, Glaze glaze, String? cover) {
    if (selected) {
      return ColoredBox(
        color: scheme.primary,
        child: Icon(Icons.check, color: scheme.onPrimary),
      );
    }
    if (cover == null) {
      return ColoredBox(
        color: glaze.background,
        child: Icon(Icons.restaurant,
            color: glaze.foreground.withValues(alpha: 0.6)),
      );
    }
    return PhotoImage(cover, width: _cover, height: _cover);
  }

  Widget? _buildDefaultSubtitle({
    required AppLocalizations l10n,
    required ColorScheme scheme,
    required bool stale,
    required int? total,
    required Color? iconColor,
  }) {
    if (stale) {
      return Text(l10n.staleDraft(staleDraftAge.inDays),
          style: TextStyle(color: scheme.error));
    }
    if (total == null) return null;
    return Row(children: [
      Icon(Icons.schedule, size: 15, color: iconColor),
      const SizedBox(width: 4),
      Text(l10n.minutes(total)),
    ]);
  }
}

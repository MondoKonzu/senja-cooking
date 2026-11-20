import 'season.dart';
import 'units.dart';

/// Editable state of a recipe, as filled in by the editor. Plain data with
/// no database types, so it can be validated and tested on its own.
class RecipeInput {
  const RecipeInput({
    this.title = '',
    this.description,
    this.servings,
    this.prepMinutes,
    this.cookMinutes,
    this.totalMinutesOverride,
    this.notes,
    this.source,
    this.ingredients = const [],
    this.steps = const [],
    this.tools = const [],
    this.photos = const [],
    this.tags = const [],
    this.seasons = const {},
  });

  final String title;
  final String? description;
  final int? servings;
  final int? prepMinutes;
  final int? cookMinutes;
  final int? totalMinutesOverride;
  final String? notes;
  final String? source;
  final List<IngredientInput> ingredients;

  /// Step bodies, in order.
  final List<String> steps;

  /// Tool names, in order, such as "24 cm cake tin".
  final List<String> tools;

  /// Photo paths relative to photo storage, in order. The first is the cover.
  final List<String> photos;

  /// Tag names; unknown ones are created on save.
  final List<String> tags;

  /// Empty means no season chosen; all four means "all year".
  final Set<Season> seasons;

  /// Ingredients and steps with blank names or bodies removed, which is what
  /// gets stored. Lets the editor keep empty rows while the user is typing.
  RecipeInput cleaned() => RecipeInput(
        title: title.trim(),
        description: _blankToNull(description),
        servings: servings,
        prepMinutes: prepMinutes,
        cookMinutes: cookMinutes,
        totalMinutesOverride: totalMinutesOverride,
        notes: _blankToNull(notes),
        source: _blankToNull(source),
        ingredients: [
          for (final i in ingredients)
            if (i.name.trim().isNotEmpty)
              IngredientInput(
                name: i.name.trim(),
                quantity: i.quantity,
                unit: i.unit,
                note: _blankToNull(i.note),
              ),
        ],
        steps: [
          for (final s in steps)
            if (s.trim().isNotEmpty) s.trim(),
        ],
        tools: [
          for (final t in tools)
            if (t.trim().isNotEmpty) t.trim(),
        ],
        photos: photos,
        tags: _uniqueIgnoringCase(tags),
        seasons: seasons,
      );

  /// The same recipe with other photos, e.g. once imported ones are stored,
  /// and optionally another title.
  RecipeInput withPhotos(List<String> photos, {String? title}) => RecipeInput(
        title: title ?? this.title,
        description: description,
        servings: servings,
        prepMinutes: prepMinutes,
        cookMinutes: cookMinutes,
        totalMinutesOverride: totalMinutesOverride,
        notes: notes,
        source: source,
        ingredients: ingredients,
        steps: steps,
        tools: tools,
        photos: photos,
        tags: tags,
        seasons: seasons,
      );

  bool get isEmpty {
    final c = cleaned();
    return c.title.isEmpty &&
        c.description == null &&
        c.servings == null &&
        c.prepMinutes == null &&
        c.cookMinutes == null &&
        c.totalMinutesOverride == null &&
        c.notes == null &&
        c.source == null &&
        c.ingredients.isEmpty &&
        c.steps.isEmpty &&
        c.tools.isEmpty &&
        c.photos.isEmpty &&
        c.tags.isEmpty &&
        c.seasons.isEmpty;
  }

  /// Minimal validation for publishing a draft.
  PublishProblem? get publishProblem {
    final c = cleaned();
    if (c.title.isEmpty) return PublishProblem.missingTitle;
    if (c.ingredients.isEmpty && c.steps.isEmpty) {
      return PublishProblem.missingContent;
    }
    return null;
  }
}

class IngredientInput {
  const IngredientInput({
    required this.name,
    this.quantity,
    this.unit,
    this.note,
  });

  final String name;

  /// Null for "to taste".
  final double? quantity;

  /// Null for a plain count.
  final Unit? unit;
  final String? note;
}

enum PublishProblem { missingTitle, missingContent }

/// Total time is prep + cook unless the user set an override.
/// Null when nothing is known.
int? totalMinutesFor({int? prep, int? cook, int? override}) {
  if (override != null) return override;
  if (prep == null && cook == null) return null;
  return (prep ?? 0) + (cook ?? 0);
}

/// Trimmed, without blanks, keeping the first spelling of duplicates.
List<String> _uniqueIgnoringCase(List<String> names) {
  final seen = <String>{};
  return [
    for (final n in names.map((n) => n.trim()))
      if (n.isNotEmpty && seen.add(n.toLowerCase())) n,
  ];
}

String? _blankToNull(String? s) {
  final t = s?.trim();
  return (t == null || t.isEmpty) ? null : t;
}

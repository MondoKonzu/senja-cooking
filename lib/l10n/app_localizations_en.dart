// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Senja';

  @override
  String get navHome => 'Home';

  @override
  String get navRecipes => 'Recipes';

  @override
  String get navCook => 'What can I cook?';

  @override
  String get navCookShort => 'Cook';

  @override
  String get navShopping => 'Shopping';

  @override
  String seasonalTitle(String season) {
    return 'In season: $season';
  }

  @override
  String get seasonSpring => 'Spring';

  @override
  String get seasonSummer => 'Summer';

  @override
  String get seasonAutumn => 'Autumn';

  @override
  String get seasonWinter => 'Winter';

  @override
  String get emptyRecipes => 'No recipes yet';

  @override
  String get emptyRecipesHint => 'Tap + to write down your first one.';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'Same as device';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get untitled => 'Untitled';

  @override
  String get drafts => 'Drafts';

  @override
  String get draft => 'Draft';

  @override
  String get publish => 'Publish';

  @override
  String get draftReadHint =>
      'Not shown on Home, in search, collections or Cook.';

  @override
  String minutes(int count) {
    return '$count min';
  }

  @override
  String servingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servings',
      one: '1 serving',
    );
    return '$_temp0';
  }

  @override
  String get newRecipe => 'New recipe';

  @override
  String get editRecipe => 'Edit recipe';

  @override
  String get fieldTitle => 'Title';

  @override
  String get fieldDescription => 'Description';

  @override
  String get fieldServings => 'Servings';

  @override
  String get fieldPrep => 'Prep (min)';

  @override
  String get fieldCook => 'Cooking (min)';

  @override
  String get fieldTotal => 'Total (min)';

  @override
  String get fieldTotalHelper => 'Leave empty to use prep + cooking';

  @override
  String get fieldNotes => 'Notes';

  @override
  String get fieldSource => 'Source (link or text)';

  @override
  String get ingredients => 'Ingredients';

  @override
  String get steps => 'Steps';

  @override
  String get addIngredient => 'Add ingredient';

  @override
  String get addStep => 'Add step';

  @override
  String get tools => 'Tools';

  @override
  String get addTool => 'Add tool';

  @override
  String get toolLabel => 'Tool';

  @override
  String get toolHint => 'e.g. 24 cm cake tin';

  @override
  String get ingredientQuantity => 'Qty';

  @override
  String get ingredientUnit => 'Unit';

  @override
  String get ingredientName => 'Ingredient';

  @override
  String get ingredientNote => 'Note (e.g. finely chopped)';

  @override
  String stepLabel(int number) {
    return 'Step $number';
  }

  @override
  String get unitNone => '—';

  @override
  String unitName(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'g': 'g',
      'kg': 'kg',
      'ml': 'ml',
      'cl': 'cl',
      'dl': 'dl',
      'l': 'l',
      'pcs': 'pcs',
      'tsp': 'tsp',
      'tbsp': 'tbsp',
      'cup': 'cup',
      'pinch': 'pinch',
      'clove': 'clove',
      'bunch': 'bunch',
      'can': 'can',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get toTaste => 'to taste';

  @override
  String get prep => 'Prep';

  @override
  String get cook => 'Cooking';

  @override
  String get total => 'Total';

  @override
  String get source => 'Source';

  @override
  String get saveAs => 'Save as';

  @override
  String get saveAsRecipe => 'Recipe';

  @override
  String get saveAsRecipeHint =>
      'Shown on Home, in search, collections and Cook.';

  @override
  String get saveAsDraft => 'Draft';

  @override
  String get saveAsDraftHint =>
      'Only in the Recipes tab under Drafts, to finish later.';

  @override
  String get draftSaved => 'Draft saved';

  @override
  String get movedToDraft => 'Moved to drafts';

  @override
  String get published => 'Recipe published';

  @override
  String get publishMissingTitle => 'Add a title before publishing';

  @override
  String get publishMissingContent => 'Add at least one ingredient or step';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get remove => 'Remove';

  @override
  String get deleteRecipeTitle => 'Delete recipe?';

  @override
  String deleteRecipeBody(String title) {
    return '\"$title\" will be permanently deleted.';
  }

  @override
  String get recipeDeleted => 'Recipe deleted';

  @override
  String deleteRecipesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count recipes?',
      one: 'Delete 1 recipe?',
    );
    return '$_temp0';
  }

  @override
  String deleteRecipesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The selected recipes will be permanently deleted.',
      one: 'The selected recipe will be permanently deleted.',
    );
    return '$_temp0';
  }

  @override
  String recipesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recipes deleted',
      one: '1 recipe deleted',
    );
    return '$_temp0';
  }

  @override
  String get recipeNotFound => 'This recipe no longer exists';

  @override
  String get errorGeneric => 'Something went wrong';

  @override
  String get photoAdd => 'Add photos';

  @override
  String get photoFromCamera => 'Take a photo';

  @override
  String get photoFromGallery => 'Choose from gallery';

  @override
  String get photoSetCover => 'Use as cover';

  @override
  String get photoCover => 'Cover';

  @override
  String get photoAddFailed => 'Couldn\'t add the photo';

  @override
  String get publishedNotSaved =>
      'Changes aren\'t saved until the recipe has a title and at least one ingredient or step. Save it as a draft to keep working on it.';

  @override
  String get tags => 'Tags';

  @override
  String get addTag => 'Add tag';

  @override
  String get collections => 'Collections';

  @override
  String get newCollection => 'New collection';

  @override
  String get newTag => 'New tag';

  @override
  String get labelName => 'Name';

  @override
  String get create => 'Create';

  @override
  String get save => 'Save';

  @override
  String get rename => 'Rename';

  @override
  String get collectionColor => 'Color';

  @override
  String get colorHue => 'Hue';

  @override
  String get colorSaturation => 'Saturation';

  @override
  String get colorLightness => 'Lightness';

  @override
  String get colorHex => 'Hex code';

  @override
  String get nameTaken => 'That name is already used';

  @override
  String get seasons => 'Season';

  @override
  String get allYear => 'All year';

  @override
  String get addFavorite => 'Add to favorites';

  @override
  String get removeFavorite => 'Remove from favorites';

  @override
  String get manageLabels => 'Tags and collections';

  @override
  String recipeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recipes',
      one: '1 recipe',
      zero: 'No recipes',
    );
    return '$_temp0';
  }

  @override
  String get deleteTagTitle => 'Delete tag?';

  @override
  String deleteTagBody(String name) {
    return '\"$name\" will be removed from its recipes. The recipes are kept.';
  }

  @override
  String get deleteCollectionTitle => 'Delete collection?';

  @override
  String deleteCollectionBody(String name) {
    return '\"$name\" will be deleted. Its recipes are kept.';
  }

  @override
  String get noTags => 'No tags yet';

  @override
  String get noCollections => 'No collections yet';

  @override
  String get seeAllCollections => 'See all';

  @override
  String get allCollections => 'All collections';

  @override
  String get reorderHint => 'Drag to reorder';

  @override
  String deleteCollectionsTitle(int count) {
    return 'Delete $count collections?';
  }

  @override
  String get deleteCollectionsBody => 'Their recipes are kept.';

  @override
  String get searchHint => 'Search recipes';

  @override
  String get favorites => 'Favorites';

  @override
  String get filterTime => 'Time';

  @override
  String upToMinutes(int count) {
    return 'Up to $count min';
  }

  @override
  String get filterCollection => 'Collection';

  @override
  String get anyOption => 'Any';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get noResults => 'No recipes match';

  @override
  String unitNamePlural(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'g': 'g',
      'kg': 'kg',
      'ml': 'ml',
      'cl': 'cl',
      'dl': 'dl',
      'l': 'l',
      'pcs': 'pcs',
      'tsp': 'tsp',
      'tbsp': 'tbsp',
      'cup': 'cups',
      'pinch': 'pinches',
      'clove': 'cloves',
      'bunch': 'bunches',
      'can': 'cans',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get servingsLess => 'Fewer servings';

  @override
  String get servingsMore => 'More servings';

  @override
  String servingsReset(int count) {
    return 'Back to $count';
  }

  @override
  String get undo => 'Undo';

  @override
  String get addToCollection => 'Add to collection';

  @override
  String get removeFromCollection => 'Remove from collection';

  @override
  String removedFromCollection(String name) {
    return 'Removed from \"$name\"';
  }

  @override
  String addedToCollection(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recipes added to \"$name\"',
      one: '1 recipe added to \"$name\"',
      zero: 'Already in \"$name\"',
    );
    return '$_temp0';
  }

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get clearSelection => 'Clear selection';

  @override
  String get emptyCollection =>
      'No recipes here yet. Add them from a recipe\'s page, or long-press recipes in the list.';

  @override
  String get sortBy => 'Sort';

  @override
  String get sortManual => 'Custom order';

  @override
  String get sortAlphabetical => 'A to Z';

  @override
  String get sortMostOpened => 'Most opened';

  @override
  String get draftNeedsTitle => 'Add a title to save this draft.';

  @override
  String get leaveWithoutTitleTitle => 'Add a title to keep this draft';

  @override
  String get leaveWithoutTitleNew =>
      'Without a title, this recipe won\'t be saved.';

  @override
  String get leaveWithoutTitleExisting =>
      'Without a title, your latest changes won\'t be saved.';

  @override
  String get discard => 'Discard';

  @override
  String get addTitle => 'Add title';

  @override
  String staleDraft(int days) {
    return 'Not edited for over $days days';
  }

  @override
  String get allRecipes => 'All recipes';

  @override
  String get cookHint => 'Search ingredients';

  @override
  String get cookEmptyHint =>
      'Pick ingredients to see which recipes you can make.';

  @override
  String get cookNeedsRecipes =>
      'Publish some recipes to search them by ingredient.';

  @override
  String get cookNoResults => 'No recipes use these ingredients';

  @override
  String get cookShowMissing => 'Show recipes with missing ingredients';

  @override
  String get cookSkipStaples => 'Skip salt, oil, water';

  @override
  String get cookMissingTitle => 'Missing ingredients';

  @override
  String get cookMissingNone => 'Nothing missing';

  @override
  String cookMissingUpTo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Up to $count missing',
      one: 'Up to 1 missing',
    );
    return '$_temp0';
  }

  @override
  String cookCoverage(int have, int total) {
    return '$have of $total ingredients';
  }

  @override
  String cookMissingList(String names) {
    return 'Missing: $names';
  }

  @override
  String get cookComplete => 'You have everything';

  @override
  String get cookClear => 'Clear ingredients';

  @override
  String cookShowRecipes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count recipes',
      one: 'Show 1 recipe',
      zero: 'No matching recipes',
    );
    return '$_temp0';
  }

  @override
  String get cookEditIngredients => 'Edit ingredients';

  @override
  String get cookNoIngredients => 'No ingredients match';

  @override
  String get newShoppingList => 'New list';

  @override
  String newShoppingListNamed(String name) {
    return 'New list “$name”';
  }

  @override
  String get shoppingQrHint =>
      'Scan it with Senja on the other phone: Shopping → Import → Scan QR code. Any camera app shows it as text.';

  @override
  String get shoppingDefaultName => 'Shopping';

  @override
  String get shoppingEmpty => 'No shopping lists yet';

  @override
  String get shoppingEmptyHint => 'Tap + to start one.';

  @override
  String shoppingToBuy(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count to buy',
      one: '1 to buy',
      zero: 'Nothing to buy',
    );
    return '$_temp0';
  }

  @override
  String get shoppingAddHint => 'Add an item, e.g. flour 500 g';

  @override
  String get shoppingAddItem => 'Add to list';

  @override
  String shoppingAddPreview(String name, String amount) {
    return 'Adds $name · $amount';
  }

  @override
  String shoppingAddPreviewName(String name) {
    return 'Adds $name';
  }

  @override
  String get shoppingAddNeedsName =>
      'Add a name too, before or after the amount';

  @override
  String get shoppingInCart => 'In the cart';

  @override
  String get shoppingClearChecked => 'Clear checked items';

  @override
  String shoppingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items cleared',
      one: '1 item cleared',
    );
    return '$_temp0';
  }

  @override
  String get shoppingItemDeleted => 'Item deleted';

  @override
  String get shoppingListEmpty => 'Nothing on this list yet';

  @override
  String get shoppingListEmptyHint =>
      'Type above, or add ingredients from a recipe.';

  @override
  String get deleteListTitle => 'Delete list?';

  @override
  String deleteListBody(String name) {
    return '\"$name\" and its items will be deleted.';
  }

  @override
  String get shoppingList => 'List';

  @override
  String get shoppingItemName => 'Item';

  @override
  String get editItem => 'Edit item';

  @override
  String get share => 'Share';

  @override
  String get shareAsQr => 'As QR code';

  @override
  String get shareAsQrHint => 'For a phone with Senja right here';

  @override
  String get qrTooLarge => 'Too large for a QR code';

  @override
  String get recipeQrScanHint =>
      'Scan it with Senja on the other phone: Recipes → Import → Scan QR code.';

  @override
  String qrAnimatedHint(int seconds) {
    return 'An animated code: keep the other phone\'s camera on it until its bar is full (about $seconds s).';
  }

  @override
  String get qrIncludePhotos => 'Include photos';

  @override
  String get qrIncludePhotosHint =>
      'Covers only, reduced: share the file for the originals';

  @override
  String get qrPhotosTooLarge => 'With photos it is too large for a QR code';

  @override
  String qrReceiving(int percent) {
    return 'Receiving… $percent %';
  }

  @override
  String get qrTransferFailed => 'The code was misread: keep the camera on it';

  @override
  String get shareFile => 'Share file';

  @override
  String get open => 'Open';

  @override
  String get addToShoppingList => 'Add to shopping list';

  @override
  String get addMissingToShoppingList => 'Add missing to shopping list';

  @override
  String addItemsButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count items',
      one: 'Add 1 item',
    );
    return '$_temp0';
  }

  @override
  String addedToShoppingList(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items added to \"$name\"',
      one: '1 item added to \"$name\"',
    );
    return '$_temp0';
  }

  @override
  String shareRecipes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Share $count recipes',
      one: 'Share recipe',
    );
    return '$_temp0';
  }

  @override
  String get shareAsFileRecipesHint =>
      'For any phone with Senja, original photos included';

  @override
  String get shareAsFileListHint =>
      'For any phone with Senja; it also opens in notes apps';

  @override
  String get shareAsFile => 'As file';

  @override
  String get importFailed => 'This file can\'t be read';

  @override
  String get recipesFileName => 'recipes';

  @override
  String get seasonalAllYear => 'Good all year';

  @override
  String get seasonalOthers => 'Other recipes';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get recentlyOpened => 'Recently opened';

  @override
  String get clearHistory => 'Clear';

  @override
  String get removeFromHistory => 'Remove';

  @override
  String seasonalEmpty(String season) {
    return 'Nothing marked for $season yet';
  }

  @override
  String get seasonalEmptyHint =>
      'Pick seasons in the recipe editor to see suggestions here.';

  @override
  String get settings => 'Settings';

  @override
  String get hemisphere => 'Hemisphere';

  @override
  String get hemisphereNorth => 'Northern';

  @override
  String get hemisphereSouth => 'Southern';

  @override
  String get hemisphereHint => 'Decides which season it is for suggestions';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Device language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageItalian => 'Italiano';

  @override
  String get backupSection => 'Backup';

  @override
  String get exportLibrary => 'Back up library';

  @override
  String get exportLibraryHint =>
      'All recipes, photos, lists and settings in one file';

  @override
  String get importLibrary => 'Restore a backup';

  @override
  String get importLibraryHint => 'From a .snjbackup file, e.g. on a new phone';

  @override
  String get importLibraryTitle => 'Replace your library?';

  @override
  String get importLibraryBody =>
      'Everything in the app is replaced by the export: recipes, photos, tags, collections, shopping lists and settings.';

  @override
  String get replace => 'Replace';

  @override
  String get libraryRestored => 'Library restored';

  @override
  String get libraryFileName => 'recipes-library';

  @override
  String appVersion(String version) {
    return 'Version $version';
  }

  @override
  String get importMenu => 'Import';

  @override
  String get importFromLink => 'From a link';

  @override
  String get importFromFile => 'From a file';

  @override
  String get scanQr => 'Scan QR code';

  @override
  String get scanQrHint => 'Point at a recipe\'s or shopping list\'s QR code';

  @override
  String get scanQrUnknown => 'This QR code holds no recipe or shopping list';

  @override
  String get linkDialogTitle => 'Import from link';

  @override
  String get linkLabel => 'Web address';

  @override
  String get linkHint => 'Works with most recipe sites';

  @override
  String get importButton => 'Import';

  @override
  String get linkInvalid => 'Enter a web address';

  @override
  String get linkUnreachable =>
      'Couldn\'t load this page. Check the address and your connection.';

  @override
  String get linkNoRecipe => 'No recipe found on this page';

  @override
  String get importedFromLink =>
      'Imported as a draft. Check it before saving it as a recipe.';

  @override
  String get nothingToShare => 'No published recipes to share';

  @override
  String get shareCollection => 'Share collection';

  @override
  String get shareTag => 'Share recipes with this tag';

  @override
  String get importHow => 'How do you want to import?';

  @override
  String importWhatLibrary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Library backup with $count recipes',
      one: 'Library backup with 1 recipe',
    );
    return '$_temp0';
  }

  @override
  String importWhatCollection(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Collection \"$name\" with $count recipes',
      one: 'Collection \"$name\" with 1 recipe',
    );
    return '$_temp0';
  }

  @override
  String importWhatCollections(int count, int collections) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$collections collections with $count recipes',
      one: '$collections collections with 1 recipe',
    );
    return '$_temp0';
  }

  @override
  String importWhatRecipes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recipes',
      one: '1 recipe',
    );
    return '$_temp0';
  }

  @override
  String importMatching(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count are already in your recipes',
      one: '1 is already in your recipes',
    );
    return '$_temp0';
  }

  @override
  String importExistingCollections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You already have $count collections with these names',
      one: 'You already have a collection with this name',
    );
    return '$_temp0';
  }

  @override
  String get importDuplicate => 'Add as copies';

  @override
  String get importDuplicateHint =>
      'Everything is added as new, even recipes you already have';

  @override
  String get importMerge => 'Merge';

  @override
  String get importMergeHint =>
      'Adds what is new and fills your collections. A recipe that differs from yours is added as \"(imported)\"';

  @override
  String get importReplace => 'Replace';

  @override
  String get importReplaceHint =>
      'Your recipes and collections that match are overwritten by the file\'s';

  @override
  String get importReplaceLibraryHint =>
      'Everything in the app is replaced by the backup, settings included';

  @override
  String get importedSuffix => 'imported';

  @override
  String importSummary(int added, int updated, int unchanged) {
    return 'Imported: $added new, $updated updated, $unchanged unchanged';
  }

  @override
  String get noRecipesInFile => 'No recipes in this file';

  @override
  String get tutorialSkip => 'Skip';

  @override
  String get tutorialNext => 'Next';

  @override
  String get tutorialStart => 'Start';

  @override
  String get tutorialGuide => 'Guide';

  @override
  String get tutorialGuideHint => 'How Senja works';

  @override
  String get tutorialWelcomeTitle => 'Welcome to Senja';

  @override
  String get tutorialWelcomeBody =>
      'Your recipes, on your phone. No account and no internet: everything stays here.';

  @override
  String get tutorialRecipesTitle => 'Write and collect recipes';

  @override
  String get tutorialRecipesBody =>
      'Tap + to write one: it saves by itself and stays a draft until you publish it. From Import you can also bring one in from a link, a file or a QR code.';

  @override
  String get tutorialHomeTitle => 'Find them again';

  @override
  String get tutorialHomeBody =>
      'Search by title, ingredient or tag, and filter by season and time. Collections group recipes like playlists, in the order you like.';

  @override
  String get tutorialCookTitle => 'What can I cook?';

  @override
  String get tutorialCookBody =>
      'Tick what you have at home and see which recipes you can make, and what is missing.';

  @override
  String get tutorialShoppingTitle => 'Shopping lists';

  @override
  String get tutorialShoppingBody =>
      'Add a recipe\'s ingredients to one of your lists, scaled to the servings; the same items add up. Tick them off as you shop.';

  @override
  String get tutorialShareTitle => 'Share and back up';

  @override
  String get tutorialShareBody =>
      'Share recipes and lists as a file or a QR code. Settings → Backup saves the whole library in one file.';
}

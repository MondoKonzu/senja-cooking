import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('it'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Senja'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navRecipes.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get navRecipes;

  /// No description provided for @navCook.
  ///
  /// In en, this message translates to:
  /// **'What can I cook?'**
  String get navCook;

  /// No description provided for @navCookShort.
  ///
  /// In en, this message translates to:
  /// **'Cook'**
  String get navCookShort;

  /// No description provided for @navShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get navShopping;

  /// No description provided for @seasonalTitle.
  ///
  /// In en, this message translates to:
  /// **'In season: {season}'**
  String seasonalTitle(String season);

  /// No description provided for @seasonSpring.
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get seasonSpring;

  /// No description provided for @seasonSummer.
  ///
  /// In en, this message translates to:
  /// **'Summer'**
  String get seasonSummer;

  /// No description provided for @seasonAutumn.
  ///
  /// In en, this message translates to:
  /// **'Autumn'**
  String get seasonAutumn;

  /// No description provided for @seasonWinter.
  ///
  /// In en, this message translates to:
  /// **'Winter'**
  String get seasonWinter;

  /// No description provided for @emptyRecipes.
  ///
  /// In en, this message translates to:
  /// **'No recipes yet'**
  String get emptyRecipes;

  /// No description provided for @emptyRecipesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap + to write down your first one.'**
  String get emptyRecipesHint;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Same as device'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @untitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get untitled;

  /// No description provided for @drafts.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get drafts;

  /// No description provided for @draft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get draft;

  /// No description provided for @publish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get publish;

  /// No description provided for @draftReadHint.
  ///
  /// In en, this message translates to:
  /// **'Not shown on Home, in search, collections or Cook.'**
  String get draftReadHint;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String minutes(int count);

  /// No description provided for @servingsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 serving} other{{count} servings}}'**
  String servingsCount(int count);

  /// No description provided for @newRecipe.
  ///
  /// In en, this message translates to:
  /// **'New recipe'**
  String get newRecipe;

  /// No description provided for @editRecipe.
  ///
  /// In en, this message translates to:
  /// **'Edit recipe'**
  String get editRecipe;

  /// No description provided for @fieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get fieldTitle;

  /// No description provided for @fieldDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get fieldDescription;

  /// No description provided for @fieldServings.
  ///
  /// In en, this message translates to:
  /// **'Servings'**
  String get fieldServings;

  /// No description provided for @fieldPrep.
  ///
  /// In en, this message translates to:
  /// **'Prep (min)'**
  String get fieldPrep;

  /// No description provided for @fieldCook.
  ///
  /// In en, this message translates to:
  /// **'Cooking (min)'**
  String get fieldCook;

  /// No description provided for @fieldTotal.
  ///
  /// In en, this message translates to:
  /// **'Total (min)'**
  String get fieldTotal;

  /// No description provided for @fieldTotalHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use prep + cooking'**
  String get fieldTotalHelper;

  /// No description provided for @fieldNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get fieldNotes;

  /// No description provided for @fieldSource.
  ///
  /// In en, this message translates to:
  /// **'Source (link or text)'**
  String get fieldSource;

  /// No description provided for @ingredients.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get ingredients;

  /// No description provided for @steps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get steps;

  /// No description provided for @addIngredient.
  ///
  /// In en, this message translates to:
  /// **'Add ingredient'**
  String get addIngredient;

  /// No description provided for @addStep.
  ///
  /// In en, this message translates to:
  /// **'Add step'**
  String get addStep;

  /// No description provided for @tools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get tools;

  /// No description provided for @addTool.
  ///
  /// In en, this message translates to:
  /// **'Add tool'**
  String get addTool;

  /// No description provided for @toolLabel.
  ///
  /// In en, this message translates to:
  /// **'Tool'**
  String get toolLabel;

  /// No description provided for @toolHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 24 cm cake tin'**
  String get toolHint;

  /// No description provided for @ingredientQuantity.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get ingredientQuantity;

  /// No description provided for @ingredientUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get ingredientUnit;

  /// No description provided for @ingredientName.
  ///
  /// In en, this message translates to:
  /// **'Ingredient'**
  String get ingredientName;

  /// No description provided for @ingredientNote.
  ///
  /// In en, this message translates to:
  /// **'Note (e.g. finely chopped)'**
  String get ingredientNote;

  /// No description provided for @stepLabel.
  ///
  /// In en, this message translates to:
  /// **'Step {number}'**
  String stepLabel(int number);

  /// No description provided for @unitNone.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get unitNone;

  /// Short label for a Unit.code
  ///
  /// In en, this message translates to:
  /// **'{code, select, g{g} kg{kg} ml{ml} cl{cl} dl{dl} l{l} pcs{pcs} tsp{tsp} tbsp{tbsp} cup{cup} pinch{pinch} clove{clove} bunch{bunch} can{can} other{{code}}}'**
  String unitName(String code);

  /// No description provided for @toTaste.
  ///
  /// In en, this message translates to:
  /// **'to taste'**
  String get toTaste;

  /// No description provided for @prep.
  ///
  /// In en, this message translates to:
  /// **'Prep'**
  String get prep;

  /// No description provided for @cook.
  ///
  /// In en, this message translates to:
  /// **'Cooking'**
  String get cook;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @source.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get source;

  /// No description provided for @saveAs.
  ///
  /// In en, this message translates to:
  /// **'Save as'**
  String get saveAs;

  /// No description provided for @saveAsRecipe.
  ///
  /// In en, this message translates to:
  /// **'Recipe'**
  String get saveAsRecipe;

  /// No description provided for @saveAsRecipeHint.
  ///
  /// In en, this message translates to:
  /// **'Shown on Home, in search, collections and Cook.'**
  String get saveAsRecipeHint;

  /// No description provided for @saveAsDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get saveAsDraft;

  /// No description provided for @saveAsDraftHint.
  ///
  /// In en, this message translates to:
  /// **'Only in the Recipes tab under Drafts, to finish later.'**
  String get saveAsDraftHint;

  /// No description provided for @draftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved'**
  String get draftSaved;

  /// No description provided for @movedToDraft.
  ///
  /// In en, this message translates to:
  /// **'Moved to drafts'**
  String get movedToDraft;

  /// No description provided for @published.
  ///
  /// In en, this message translates to:
  /// **'Recipe published'**
  String get published;

  /// No description provided for @publishMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a title before publishing'**
  String get publishMissingTitle;

  /// No description provided for @publishMissingContent.
  ///
  /// In en, this message translates to:
  /// **'Add at least one ingredient or step'**
  String get publishMissingContent;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @deleteRecipeTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete recipe?'**
  String get deleteRecipeTitle;

  /// No description provided for @deleteRecipeBody.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" will be permanently deleted.'**
  String deleteRecipeBody(String title);

  /// No description provided for @recipeDeleted.
  ///
  /// In en, this message translates to:
  /// **'Recipe deleted'**
  String get recipeDeleted;

  /// No description provided for @deleteRecipesTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete 1 recipe?} other{Delete {count} recipes?}}'**
  String deleteRecipesTitle(int count);

  /// No description provided for @deleteRecipesBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The selected recipe will be permanently deleted.} other{The selected recipes will be permanently deleted.}}'**
  String deleteRecipesBody(int count);

  /// No description provided for @recipesDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recipe deleted} other{{count} recipes deleted}}'**
  String recipesDeleted(int count);

  /// No description provided for @recipeNotFound.
  ///
  /// In en, this message translates to:
  /// **'This recipe no longer exists'**
  String get recipeNotFound;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorGeneric;

  /// No description provided for @photoAdd.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get photoAdd;

  /// No description provided for @photoFromCamera.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get photoFromCamera;

  /// No description provided for @photoFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get photoFromGallery;

  /// No description provided for @photoSetCover.
  ///
  /// In en, this message translates to:
  /// **'Use as cover'**
  String get photoSetCover;

  /// No description provided for @photoCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get photoCover;

  /// No description provided for @photoAddFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add the photo'**
  String get photoAddFailed;

  /// No description provided for @publishedNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes aren\'t saved until the recipe has a title and at least one ingredient or step. Save it as a draft to keep working on it.'**
  String get publishedNotSaved;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @addTag.
  ///
  /// In en, this message translates to:
  /// **'Add tag'**
  String get addTag;

  /// No description provided for @collections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get collections;

  /// No description provided for @newCollection.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get newCollection;

  /// No description provided for @newTag.
  ///
  /// In en, this message translates to:
  /// **'New tag'**
  String get newTag;

  /// No description provided for @labelName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get labelName;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @collectionColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get collectionColor;

  /// No description provided for @colorHue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get colorHue;

  /// No description provided for @colorSaturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get colorSaturation;

  /// No description provided for @colorLightness.
  ///
  /// In en, this message translates to:
  /// **'Lightness'**
  String get colorLightness;

  /// No description provided for @colorHex.
  ///
  /// In en, this message translates to:
  /// **'Hex code'**
  String get colorHex;

  /// No description provided for @nameTaken.
  ///
  /// In en, this message translates to:
  /// **'That name is already used'**
  String get nameTaken;

  /// No description provided for @seasons.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get seasons;

  /// No description provided for @allYear.
  ///
  /// In en, this message translates to:
  /// **'All year'**
  String get allYear;

  /// No description provided for @addFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addFavorite;

  /// No description provided for @removeFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFavorite;

  /// No description provided for @manageLabels.
  ///
  /// In en, this message translates to:
  /// **'Tags and collections'**
  String get manageLabels;

  /// No description provided for @recipeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No recipes} =1{1 recipe} other{{count} recipes}}'**
  String recipeCount(int count);

  /// No description provided for @deleteTagTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete tag?'**
  String get deleteTagTitle;

  /// No description provided for @deleteTagBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be removed from its recipes. The recipes are kept.'**
  String deleteTagBody(String name);

  /// No description provided for @deleteCollectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete collection?'**
  String get deleteCollectionTitle;

  /// No description provided for @deleteCollectionBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be deleted. Its recipes are kept.'**
  String deleteCollectionBody(String name);

  /// No description provided for @noTags.
  ///
  /// In en, this message translates to:
  /// **'No tags yet'**
  String get noTags;

  /// No description provided for @noCollections.
  ///
  /// In en, this message translates to:
  /// **'No collections yet'**
  String get noCollections;

  /// No description provided for @seeAllCollections.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAllCollections;

  /// No description provided for @allCollections.
  ///
  /// In en, this message translates to:
  /// **'All collections'**
  String get allCollections;

  /// No description provided for @reorderHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder'**
  String get reorderHint;

  /// No description provided for @deleteCollectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} collections?'**
  String deleteCollectionsTitle(int count);

  /// No description provided for @deleteCollectionsBody.
  ///
  /// In en, this message translates to:
  /// **'Their recipes are kept.'**
  String get deleteCollectionsBody;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search recipes'**
  String get searchHint;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @filterTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get filterTime;

  /// No description provided for @upToMinutes.
  ///
  /// In en, this message translates to:
  /// **'Up to {count} min'**
  String upToMinutes(int count);

  /// No description provided for @filterCollection.
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get filterCollection;

  /// No description provided for @anyOption.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get anyOption;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No recipes match'**
  String get noResults;

  /// Unit label after quantities above 1
  ///
  /// In en, this message translates to:
  /// **'{code, select, g{g} kg{kg} ml{ml} cl{cl} dl{dl} l{l} pcs{pcs} tsp{tsp} tbsp{tbsp} cup{cups} pinch{pinches} clove{cloves} bunch{bunches} can{cans} other{{code}}}'**
  String unitNamePlural(String code);

  /// No description provided for @servingsLess.
  ///
  /// In en, this message translates to:
  /// **'Fewer servings'**
  String get servingsLess;

  /// No description provided for @servingsMore.
  ///
  /// In en, this message translates to:
  /// **'More servings'**
  String get servingsMore;

  /// No description provided for @servingsReset.
  ///
  /// In en, this message translates to:
  /// **'Back to {count}'**
  String servingsReset(int count);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @addToCollection.
  ///
  /// In en, this message translates to:
  /// **'Add to collection'**
  String get addToCollection;

  /// No description provided for @removeFromCollection.
  ///
  /// In en, this message translates to:
  /// **'Remove from collection'**
  String get removeFromCollection;

  /// No description provided for @removedFromCollection.
  ///
  /// In en, this message translates to:
  /// **'Removed from \"{name}\"'**
  String removedFromCollection(String name);

  /// No description provided for @addedToCollection.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Already in \"{name}\"} =1{1 recipe added to \"{name}\"} other{{count} recipes added to \"{name}\"}}'**
  String addedToCollection(int count, String name);

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @clearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get clearSelection;

  /// No description provided for @emptyCollection.
  ///
  /// In en, this message translates to:
  /// **'No recipes here yet. Add them from a recipe\'s page, or long-press recipes in the list.'**
  String get emptyCollection;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortBy;

  /// No description provided for @sortManual.
  ///
  /// In en, this message translates to:
  /// **'Custom order'**
  String get sortManual;

  /// No description provided for @sortAlphabetical.
  ///
  /// In en, this message translates to:
  /// **'A to Z'**
  String get sortAlphabetical;

  /// No description provided for @sortMostOpened.
  ///
  /// In en, this message translates to:
  /// **'Most opened'**
  String get sortMostOpened;

  /// No description provided for @draftNeedsTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a title to save this draft.'**
  String get draftNeedsTitle;

  /// No description provided for @leaveWithoutTitleTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a title to keep this draft'**
  String get leaveWithoutTitleTitle;

  /// No description provided for @leaveWithoutTitleNew.
  ///
  /// In en, this message translates to:
  /// **'Without a title, this recipe won\'t be saved.'**
  String get leaveWithoutTitleNew;

  /// No description provided for @leaveWithoutTitleExisting.
  ///
  /// In en, this message translates to:
  /// **'Without a title, your latest changes won\'t be saved.'**
  String get leaveWithoutTitleExisting;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @addTitle.
  ///
  /// In en, this message translates to:
  /// **'Add title'**
  String get addTitle;

  /// No description provided for @staleDraft.
  ///
  /// In en, this message translates to:
  /// **'Not edited for over {days} days'**
  String staleDraft(int days);

  /// No description provided for @allRecipes.
  ///
  /// In en, this message translates to:
  /// **'All recipes'**
  String get allRecipes;

  /// No description provided for @cookHint.
  ///
  /// In en, this message translates to:
  /// **'Search ingredients'**
  String get cookHint;

  /// No description provided for @cookEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Pick ingredients to see which recipes you can make.'**
  String get cookEmptyHint;

  /// No description provided for @cookNeedsRecipes.
  ///
  /// In en, this message translates to:
  /// **'Publish some recipes to search them by ingredient.'**
  String get cookNeedsRecipes;

  /// No description provided for @cookNoResults.
  ///
  /// In en, this message translates to:
  /// **'No recipes use these ingredients'**
  String get cookNoResults;

  /// No description provided for @cookShowMissing.
  ///
  /// In en, this message translates to:
  /// **'Show recipes with missing ingredients'**
  String get cookShowMissing;

  /// No description provided for @cookSkipStaples.
  ///
  /// In en, this message translates to:
  /// **'Skip salt, oil, water'**
  String get cookSkipStaples;

  /// No description provided for @cookMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'Missing ingredients'**
  String get cookMissingTitle;

  /// No description provided for @cookMissingNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing missing'**
  String get cookMissingNone;

  /// No description provided for @cookMissingUpTo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Up to 1 missing} other{Up to {count} missing}}'**
  String cookMissingUpTo(int count);

  /// No description provided for @cookCoverage.
  ///
  /// In en, this message translates to:
  /// **'{have} of {total} ingredients'**
  String cookCoverage(int have, int total);

  /// No description provided for @cookMissingList.
  ///
  /// In en, this message translates to:
  /// **'Missing: {names}'**
  String cookMissingList(String names);

  /// No description provided for @cookComplete.
  ///
  /// In en, this message translates to:
  /// **'You have everything'**
  String get cookComplete;

  /// No description provided for @cookClear.
  ///
  /// In en, this message translates to:
  /// **'Clear ingredients'**
  String get cookClear;

  /// No description provided for @cookShowRecipes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No matching recipes} =1{Show 1 recipe} other{Show {count} recipes}}'**
  String cookShowRecipes(int count);

  /// No description provided for @cookEditIngredients.
  ///
  /// In en, this message translates to:
  /// **'Edit ingredients'**
  String get cookEditIngredients;

  /// No description provided for @cookNoIngredients.
  ///
  /// In en, this message translates to:
  /// **'No ingredients match'**
  String get cookNoIngredients;

  /// No description provided for @newShoppingList.
  ///
  /// In en, this message translates to:
  /// **'New list'**
  String get newShoppingList;

  /// No description provided for @newShoppingListNamed.
  ///
  /// In en, this message translates to:
  /// **'New list “{name}”'**
  String newShoppingListNamed(String name);

  /// No description provided for @shoppingQrHint.
  ///
  /// In en, this message translates to:
  /// **'Scan it with Senja on the other phone: Shopping → Import → Scan QR code. Any camera app shows it as text.'**
  String get shoppingQrHint;

  /// No description provided for @shoppingDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get shoppingDefaultName;

  /// No description provided for @shoppingEmpty.
  ///
  /// In en, this message translates to:
  /// **'No shopping lists yet'**
  String get shoppingEmpty;

  /// No description provided for @shoppingEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Tap + to start one.'**
  String get shoppingEmptyHint;

  /// No description provided for @shoppingToBuy.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing to buy} =1{1 to buy} other{{count} to buy}}'**
  String shoppingToBuy(int count);

  /// No description provided for @shoppingAddHint.
  ///
  /// In en, this message translates to:
  /// **'Add an item, e.g. flour 500 g'**
  String get shoppingAddHint;

  /// No description provided for @shoppingAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add to list'**
  String get shoppingAddItem;

  /// No description provided for @shoppingAddPreview.
  ///
  /// In en, this message translates to:
  /// **'Adds {name} · {amount}'**
  String shoppingAddPreview(String name, String amount);

  /// No description provided for @shoppingAddPreviewName.
  ///
  /// In en, this message translates to:
  /// **'Adds {name}'**
  String shoppingAddPreviewName(String name);

  /// No description provided for @shoppingAddNeedsName.
  ///
  /// In en, this message translates to:
  /// **'Add a name too, before or after the amount'**
  String get shoppingAddNeedsName;

  /// No description provided for @shoppingInCart.
  ///
  /// In en, this message translates to:
  /// **'In the cart'**
  String get shoppingInCart;

  /// No description provided for @shoppingClearChecked.
  ///
  /// In en, this message translates to:
  /// **'Clear checked items'**
  String get shoppingClearChecked;

  /// No description provided for @shoppingCleared.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item cleared} other{{count} items cleared}}'**
  String shoppingCleared(int count);

  /// No description provided for @shoppingItemDeleted.
  ///
  /// In en, this message translates to:
  /// **'Item deleted'**
  String get shoppingItemDeleted;

  /// No description provided for @shoppingListEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this list yet'**
  String get shoppingListEmpty;

  /// No description provided for @shoppingListEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Type above, or add ingredients from a recipe.'**
  String get shoppingListEmptyHint;

  /// No description provided for @deleteListTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete list?'**
  String get deleteListTitle;

  /// No description provided for @deleteListBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" and its items will be deleted.'**
  String deleteListBody(String name);

  /// No description provided for @shoppingList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get shoppingList;

  /// No description provided for @shoppingItemName.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get shoppingItemName;

  /// No description provided for @editItem.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get editItem;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @shareAsQr.
  ///
  /// In en, this message translates to:
  /// **'As QR code'**
  String get shareAsQr;

  /// No description provided for @shareAsQrHint.
  ///
  /// In en, this message translates to:
  /// **'For a phone with Senja right here'**
  String get shareAsQrHint;

  /// No description provided for @qrTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Too large for a QR code'**
  String get qrTooLarge;

  /// No description provided for @recipeQrScanHint.
  ///
  /// In en, this message translates to:
  /// **'Scan it with Senja on the other phone: Recipes → Import → Scan QR code.'**
  String get recipeQrScanHint;

  /// No description provided for @qrAnimatedHint.
  ///
  /// In en, this message translates to:
  /// **'An animated code: keep the other phone\'s camera on it until its bar is full (about {seconds} s).'**
  String qrAnimatedHint(int seconds);

  /// No description provided for @qrIncludePhotos.
  ///
  /// In en, this message translates to:
  /// **'Include photos'**
  String get qrIncludePhotos;

  /// No description provided for @qrIncludePhotosHint.
  ///
  /// In en, this message translates to:
  /// **'Covers only, reduced: share the file for the originals'**
  String get qrIncludePhotosHint;

  /// No description provided for @qrPhotosTooLarge.
  ///
  /// In en, this message translates to:
  /// **'With photos it is too large for a QR code'**
  String get qrPhotosTooLarge;

  /// No description provided for @qrReceiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving… {percent} %'**
  String qrReceiving(int percent);

  /// No description provided for @qrTransferFailed.
  ///
  /// In en, this message translates to:
  /// **'The code was misread: keep the camera on it'**
  String get qrTransferFailed;

  /// No description provided for @shareFile.
  ///
  /// In en, this message translates to:
  /// **'Share file'**
  String get shareFile;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @addToShoppingList.
  ///
  /// In en, this message translates to:
  /// **'Add to shopping list'**
  String get addToShoppingList;

  /// No description provided for @addMissingToShoppingList.
  ///
  /// In en, this message translates to:
  /// **'Add missing to shopping list'**
  String get addMissingToShoppingList;

  /// No description provided for @addItemsButton.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Add 1 item} other{Add {count} items}}'**
  String addItemsButton(int count);

  /// No description provided for @addedToShoppingList.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item added to \"{name}\"} other{{count} items added to \"{name}\"}}'**
  String addedToShoppingList(int count, String name);

  /// No description provided for @shareRecipes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Share recipe} other{Share {count} recipes}}'**
  String shareRecipes(int count);

  /// No description provided for @shareAsFileRecipesHint.
  ///
  /// In en, this message translates to:
  /// **'For any phone with Senja, original photos included'**
  String get shareAsFileRecipesHint;

  /// No description provided for @shareAsFileListHint.
  ///
  /// In en, this message translates to:
  /// **'For any phone with Senja; it also opens in notes apps'**
  String get shareAsFileListHint;

  /// No description provided for @shareAsFile.
  ///
  /// In en, this message translates to:
  /// **'As file'**
  String get shareAsFile;

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'This file can\'t be read'**
  String get importFailed;

  /// No description provided for @recipesFileName.
  ///
  /// In en, this message translates to:
  /// **'recipes'**
  String get recipesFileName;

  /// No description provided for @seasonalAllYear.
  ///
  /// In en, this message translates to:
  /// **'Good all year'**
  String get seasonalAllYear;

  /// No description provided for @seasonalOthers.
  ///
  /// In en, this message translates to:
  /// **'Other recipes'**
  String get seasonalOthers;

  /// No description provided for @recentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get recentSearches;

  /// No description provided for @recentlyOpened.
  ///
  /// In en, this message translates to:
  /// **'Recently opened'**
  String get recentlyOpened;

  /// No description provided for @clearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearHistory;

  /// No description provided for @removeFromHistory.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeFromHistory;

  /// No description provided for @seasonalEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing marked for {season} yet'**
  String seasonalEmpty(String season);

  /// No description provided for @seasonalEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Pick seasons in the recipe editor to see suggestions here.'**
  String get seasonalEmptyHint;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @hemisphere.
  ///
  /// In en, this message translates to:
  /// **'Hemisphere'**
  String get hemisphere;

  /// No description provided for @hemisphereNorth.
  ///
  /// In en, this message translates to:
  /// **'Northern'**
  String get hemisphereNorth;

  /// No description provided for @hemisphereSouth.
  ///
  /// In en, this message translates to:
  /// **'Southern'**
  String get hemisphereSouth;

  /// No description provided for @hemisphereHint.
  ///
  /// In en, this message translates to:
  /// **'Decides which season it is for suggestions'**
  String get hemisphereHint;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Device language'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageItalian.
  ///
  /// In en, this message translates to:
  /// **'Italiano'**
  String get languageItalian;

  /// No description provided for @backupSection.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backupSection;

  /// No description provided for @exportLibrary.
  ///
  /// In en, this message translates to:
  /// **'Back up library'**
  String get exportLibrary;

  /// No description provided for @exportLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'All recipes, photos, lists and settings in one file'**
  String get exportLibraryHint;

  /// No description provided for @importLibrary.
  ///
  /// In en, this message translates to:
  /// **'Restore a backup'**
  String get importLibrary;

  /// No description provided for @importLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'From a .snjbackup file, e.g. on a new phone'**
  String get importLibraryHint;

  /// No description provided for @importLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace your library?'**
  String get importLibraryTitle;

  /// No description provided for @importLibraryBody.
  ///
  /// In en, this message translates to:
  /// **'Everything in the app is replaced by the export: recipes, photos, tags, collections, shopping lists and settings.'**
  String get importLibraryBody;

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @libraryRestored.
  ///
  /// In en, this message translates to:
  /// **'Library restored'**
  String get libraryRestored;

  /// No description provided for @libraryFileName.
  ///
  /// In en, this message translates to:
  /// **'recipes-library'**
  String get libraryFileName;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String appVersion(String version);

  /// No description provided for @importMenu.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importMenu;

  /// No description provided for @importFromLink.
  ///
  /// In en, this message translates to:
  /// **'From a link'**
  String get importFromLink;

  /// No description provided for @importFromFile.
  ///
  /// In en, this message translates to:
  /// **'From a file'**
  String get importFromFile;

  /// No description provided for @scanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get scanQr;

  /// No description provided for @scanQrHint.
  ///
  /// In en, this message translates to:
  /// **'Point at a recipe\'s or shopping list\'s QR code'**
  String get scanQrHint;

  /// No description provided for @scanQrUnknown.
  ///
  /// In en, this message translates to:
  /// **'This QR code holds no recipe or shopping list'**
  String get scanQrUnknown;

  /// No description provided for @linkDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from link'**
  String get linkDialogTitle;

  /// No description provided for @linkLabel.
  ///
  /// In en, this message translates to:
  /// **'Web address'**
  String get linkLabel;

  /// No description provided for @linkHint.
  ///
  /// In en, this message translates to:
  /// **'Works with most recipe sites'**
  String get linkHint;

  /// No description provided for @importButton.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importButton;

  /// No description provided for @linkInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a web address'**
  String get linkInvalid;

  /// No description provided for @linkUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this page. Check the address and your connection.'**
  String get linkUnreachable;

  /// No description provided for @linkNoRecipe.
  ///
  /// In en, this message translates to:
  /// **'No recipe found on this page'**
  String get linkNoRecipe;

  /// No description provided for @importedFromLink.
  ///
  /// In en, this message translates to:
  /// **'Imported as a draft. Check it before saving it as a recipe.'**
  String get importedFromLink;

  /// No description provided for @nothingToShare.
  ///
  /// In en, this message translates to:
  /// **'No published recipes to share'**
  String get nothingToShare;

  /// No description provided for @shareCollection.
  ///
  /// In en, this message translates to:
  /// **'Share collection'**
  String get shareCollection;

  /// No description provided for @shareTag.
  ///
  /// In en, this message translates to:
  /// **'Share recipes with this tag'**
  String get shareTag;

  /// No description provided for @importHow.
  ///
  /// In en, this message translates to:
  /// **'How do you want to import?'**
  String get importHow;

  /// No description provided for @importWhatLibrary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Library backup with 1 recipe} other{Library backup with {count} recipes}}'**
  String importWhatLibrary(int count);

  /// No description provided for @importWhatCollection.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Collection \"{name}\" with 1 recipe} other{Collection \"{name}\" with {count} recipes}}'**
  String importWhatCollection(int count, String name);

  /// No description provided for @importWhatCollections.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{collections} collections with 1 recipe} other{{collections} collections with {count} recipes}}'**
  String importWhatCollections(int count, int collections);

  /// No description provided for @importWhatRecipes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recipe} other{{count} recipes}}'**
  String importWhatRecipes(int count);

  /// No description provided for @importMatching.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 is already in your recipes} other{{count} are already in your recipes}}'**
  String importMatching(int count);

  /// No description provided for @importExistingCollections.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You already have a collection with this name} other{You already have {count} collections with these names}}'**
  String importExistingCollections(int count);

  /// No description provided for @importDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Add as copies'**
  String get importDuplicate;

  /// No description provided for @importDuplicateHint.
  ///
  /// In en, this message translates to:
  /// **'Everything is added as new, even recipes you already have'**
  String get importDuplicateHint;

  /// No description provided for @importMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get importMerge;

  /// No description provided for @importMergeHint.
  ///
  /// In en, this message translates to:
  /// **'Adds what is new and fills your collections. A recipe that differs from yours is added as \"(imported)\"'**
  String get importMergeHint;

  /// No description provided for @importReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get importReplace;

  /// No description provided for @importReplaceHint.
  ///
  /// In en, this message translates to:
  /// **'Your recipes and collections that match are overwritten by the file\'s'**
  String get importReplaceHint;

  /// No description provided for @importReplaceLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'Everything in the app is replaced by the backup, settings included'**
  String get importReplaceLibraryHint;

  /// No description provided for @importedSuffix.
  ///
  /// In en, this message translates to:
  /// **'imported'**
  String get importedSuffix;

  /// No description provided for @importSummary.
  ///
  /// In en, this message translates to:
  /// **'Imported: {added} new, {updated} updated, {unchanged} unchanged'**
  String importSummary(int added, int updated, int unchanged);

  /// No description provided for @noRecipesInFile.
  ///
  /// In en, this message translates to:
  /// **'No recipes in this file'**
  String get noRecipesInFile;

  /// No description provided for @tutorialSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get tutorialSkip;

  /// No description provided for @tutorialNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get tutorialNext;

  /// No description provided for @tutorialStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get tutorialStart;

  /// No description provided for @tutorialGuide.
  ///
  /// In en, this message translates to:
  /// **'Guide'**
  String get tutorialGuide;

  /// No description provided for @tutorialGuideHint.
  ///
  /// In en, this message translates to:
  /// **'How Senja works'**
  String get tutorialGuideHint;

  /// No description provided for @tutorialWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Senja'**
  String get tutorialWelcomeTitle;

  /// No description provided for @tutorialWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Your recipes, on your phone. No account and no internet: everything stays here.'**
  String get tutorialWelcomeBody;

  /// No description provided for @tutorialRecipesTitle.
  ///
  /// In en, this message translates to:
  /// **'Write and collect recipes'**
  String get tutorialRecipesTitle;

  /// No description provided for @tutorialRecipesBody.
  ///
  /// In en, this message translates to:
  /// **'Tap + to write one: it saves by itself and stays a draft until you publish it. From Import you can also bring one in from a link, a file or a QR code.'**
  String get tutorialRecipesBody;

  /// No description provided for @tutorialHomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Find them again'**
  String get tutorialHomeTitle;

  /// No description provided for @tutorialHomeBody.
  ///
  /// In en, this message translates to:
  /// **'Search by title, ingredient or tag, and filter by season and time. Collections group recipes like playlists, in the order you like.'**
  String get tutorialHomeBody;

  /// No description provided for @tutorialCookTitle.
  ///
  /// In en, this message translates to:
  /// **'What can I cook?'**
  String get tutorialCookTitle;

  /// No description provided for @tutorialCookBody.
  ///
  /// In en, this message translates to:
  /// **'Tick what you have at home and see which recipes you can make, and what is missing.'**
  String get tutorialCookBody;

  /// No description provided for @tutorialShoppingTitle.
  ///
  /// In en, this message translates to:
  /// **'Shopping lists'**
  String get tutorialShoppingTitle;

  /// No description provided for @tutorialShoppingBody.
  ///
  /// In en, this message translates to:
  /// **'Add a recipe\'s ingredients to one of your lists, scaled to the servings; the same items add up. Tick them off as you shop.'**
  String get tutorialShoppingBody;

  /// No description provided for @tutorialShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share and back up'**
  String get tutorialShareTitle;

  /// No description provided for @tutorialShareBody.
  ///
  /// In en, this message translates to:
  /// **'Share recipes and lists as a file or a QR code. Settings → Backup saves the whole library in one file.'**
  String get tutorialShareBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

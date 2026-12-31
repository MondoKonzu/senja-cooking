// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get appTitle => 'Senja';

  @override
  String get navHome => 'Home';

  @override
  String get navRecipes => 'Ricette';

  @override
  String get navCook => 'Cosa posso cucinare?';

  @override
  String get navCookShort => 'Cucina';

  @override
  String get navShopping => 'Spesa';

  @override
  String seasonalTitle(String season) {
    return 'Di stagione: $season';
  }

  @override
  String get seasonSpring => 'Primavera';

  @override
  String get seasonSummer => 'Estate';

  @override
  String get seasonAutumn => 'Autunno';

  @override
  String get seasonWinter => 'Inverno';

  @override
  String get emptyRecipes => 'Ancora nessuna ricetta';

  @override
  String get emptyRecipesHint => 'Tocca + per scrivere la prima.';

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Come il dispositivo';

  @override
  String get themeLight => 'Chiaro';

  @override
  String get themeDark => 'Scuro';

  @override
  String get untitled => 'Senza titolo';

  @override
  String get drafts => 'Bozze';

  @override
  String get draft => 'Bozza';

  @override
  String get publish => 'Pubblica';

  @override
  String get draftReadHint =>
      'Non compare nella Home, nella ricerca, nelle raccolte né in Cucina.';

  @override
  String minutes(int count) {
    return '$count min';
  }

  @override
  String servingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count porzioni',
      one: '1 porzione',
    );
    return '$_temp0';
  }

  @override
  String get newRecipe => 'Nuova ricetta';

  @override
  String get editRecipe => 'Modifica ricetta';

  @override
  String get fieldTitle => 'Titolo';

  @override
  String get fieldDescription => 'Descrizione';

  @override
  String get fieldServings => 'Porzioni';

  @override
  String get fieldPrep => 'Preparazione (min)';

  @override
  String get fieldCook => 'Cottura (min)';

  @override
  String get fieldTotal => 'Totale (min)';

  @override
  String get fieldTotalHelper =>
      'Lascia vuoto per usare preparazione + cottura';

  @override
  String get fieldNotes => 'Note';

  @override
  String get fieldSource => 'Fonte (link o testo)';

  @override
  String get ingredients => 'Ingredienti';

  @override
  String get steps => 'Procedimento';

  @override
  String get addIngredient => 'Aggiungi ingrediente';

  @override
  String get addStep => 'Aggiungi passaggio';

  @override
  String get tools => 'Utensili';

  @override
  String get addTool => 'Aggiungi utensile';

  @override
  String get toolLabel => 'Utensile';

  @override
  String get toolHint => 'es. tortiera da 24 cm';

  @override
  String get ingredientQuantity => 'Q.tà';

  @override
  String get ingredientUnit => 'Unità';

  @override
  String get ingredientName => 'Ingrediente';

  @override
  String get ingredientNote => 'Nota (es. tritato finemente)';

  @override
  String stepLabel(int number) {
    return 'Passaggio $number';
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
      'pcs': 'pz',
      'tsp': 'cucchiaino',
      'tbsp': 'cucchiaio',
      'cup': 'tazza',
      'pinch': 'pizzico',
      'clove': 'spicchio',
      'bunch': 'mazzetto',
      'can': 'lattina',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get toTaste => 'q.b.';

  @override
  String get prep => 'Preparazione';

  @override
  String get cook => 'Cottura';

  @override
  String get total => 'Totale';

  @override
  String get source => 'Fonte';

  @override
  String get saveAs => 'Salva come';

  @override
  String get saveAsRecipe => 'Ricetta';

  @override
  String get saveAsRecipeHint =>
      'Visibile nella Home, nella ricerca, nelle raccolte e in Cucina.';

  @override
  String get saveAsDraft => 'Bozza';

  @override
  String get saveAsDraftHint =>
      'Solo nella scheda Ricette, tra le bozze, da finire più tardi.';

  @override
  String get draftSaved => 'Bozza salvata';

  @override
  String get movedToDraft => 'Spostata nelle bozze';

  @override
  String get published => 'Ricetta pubblicata';

  @override
  String get publishMissingTitle => 'Aggiungi un titolo prima di pubblicare';

  @override
  String get publishMissingContent =>
      'Aggiungi almeno un ingrediente o un passaggio';

  @override
  String get edit => 'Modifica';

  @override
  String get delete => 'Elimina';

  @override
  String get cancel => 'Annulla';

  @override
  String get remove => 'Rimuovi';

  @override
  String get deleteRecipeTitle => 'Eliminare la ricetta?';

  @override
  String deleteRecipeBody(String title) {
    return '\"$title\" verrà eliminata definitivamente.';
  }

  @override
  String get recipeDeleted => 'Ricetta eliminata';

  @override
  String deleteRecipesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminare $count ricette?',
      one: 'Eliminare 1 ricetta?',
    );
    return '$_temp0';
  }

  @override
  String deleteRecipesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le ricette selezionate verranno eliminate definitivamente.',
      one: 'La ricetta selezionata verrà eliminata definitivamente.',
    );
    return '$_temp0';
  }

  @override
  String recipesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ricette eliminate',
      one: '1 ricetta eliminata',
    );
    return '$_temp0';
  }

  @override
  String get recipeNotFound => 'Questa ricetta non esiste più';

  @override
  String get errorGeneric => 'Qualcosa è andato storto';

  @override
  String get photoAdd => 'Aggiungi foto';

  @override
  String get photoFromCamera => 'Scatta una foto';

  @override
  String get photoFromGallery => 'Scegli dalla galleria';

  @override
  String get photoSetCover => 'Usa come copertina';

  @override
  String get photoCover => 'Copertina';

  @override
  String get photoAddFailed => 'Impossibile aggiungere la foto';

  @override
  String get publishedNotSaved =>
      'Le modifiche non vengono salvate finché la ricetta non ha un titolo e almeno un ingrediente o passaggio. Salvala come bozza per continuare a lavorarci.';

  @override
  String get tags => 'Tag';

  @override
  String get addTag => 'Aggiungi tag';

  @override
  String get collections => 'Raccolte';

  @override
  String get newCollection => 'Nuova raccolta';

  @override
  String get newTag => 'Nuovo tag';

  @override
  String get labelName => 'Nome';

  @override
  String get create => 'Crea';

  @override
  String get save => 'Salva';

  @override
  String get rename => 'Rinomina';

  @override
  String get collectionColor => 'Colore';

  @override
  String get colorHue => 'Tonalità';

  @override
  String get colorSaturation => 'Saturazione';

  @override
  String get colorLightness => 'Luminosità';

  @override
  String get colorHex => 'Codice esadecimale';

  @override
  String get nameTaken => 'Nome già in uso';

  @override
  String get seasons => 'Stagione';

  @override
  String get allYear => 'Tutto l\'anno';

  @override
  String get addFavorite => 'Aggiungi ai preferiti';

  @override
  String get removeFavorite => 'Rimuovi dai preferiti';

  @override
  String get manageLabels => 'Tag e raccolte';

  @override
  String recipeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ricette',
      one: '1 ricetta',
      zero: 'Nessuna ricetta',
    );
    return '$_temp0';
  }

  @override
  String get deleteTagTitle => 'Eliminare il tag?';

  @override
  String deleteTagBody(String name) {
    return '\"$name\" verrà tolto dalle sue ricette. Le ricette restano.';
  }

  @override
  String get deleteCollectionTitle => 'Eliminare la raccolta?';

  @override
  String deleteCollectionBody(String name) {
    return '\"$name\" verrà eliminata. Le sue ricette restano.';
  }

  @override
  String get noTags => 'Ancora nessun tag';

  @override
  String get noCollections => 'Ancora nessuna raccolta';

  @override
  String get seeAllCollections => 'Vedi tutte';

  @override
  String get allCollections => 'Tutte le raccolte';

  @override
  String get reorderHint => 'Trascina per riordinare';

  @override
  String deleteCollectionsTitle(int count) {
    return 'Eliminare $count raccolte?';
  }

  @override
  String get deleteCollectionsBody => 'Le loro ricette vengono mantenute.';

  @override
  String get searchHint => 'Cerca ricette';

  @override
  String get favorites => 'Preferiti';

  @override
  String get filterTime => 'Tempo';

  @override
  String upToMinutes(int count) {
    return 'Fino a $count min';
  }

  @override
  String get filterCollection => 'Raccolta';

  @override
  String get anyOption => 'Qualsiasi';

  @override
  String get clearFilters => 'Azzera filtri';

  @override
  String get noResults => 'Nessuna ricetta trovata';

  @override
  String unitNamePlural(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'g': 'g',
      'kg': 'kg',
      'ml': 'ml',
      'cl': 'cl',
      'dl': 'dl',
      'l': 'l',
      'pcs': 'pz',
      'tsp': 'cucchiaini',
      'tbsp': 'cucchiai',
      'cup': 'tazze',
      'pinch': 'pizzichi',
      'clove': 'spicchi',
      'bunch': 'mazzetti',
      'can': 'lattine',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get servingsLess => 'Meno porzioni';

  @override
  String get servingsMore => 'Più porzioni';

  @override
  String servingsReset(int count) {
    return 'Torna a $count';
  }

  @override
  String get undo => 'Annulla';

  @override
  String get addToCollection => 'Aggiungi a una raccolta';

  @override
  String get removeFromCollection => 'Rimuovi dalla raccolta';

  @override
  String removedFromCollection(String name) {
    return 'Rimossa da \"$name\"';
  }

  @override
  String addedToCollection(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ricette aggiunte a \"$name\"',
      one: '1 ricetta aggiunta a \"$name\"',
      zero: 'Già in \"$name\"',
    );
    return '$_temp0';
  }

  @override
  String selectedCount(int count) {
    return '$count selezionate';
  }

  @override
  String get clearSelection => 'Annulla selezione';

  @override
  String get emptyCollection =>
      'Ancora nessuna ricetta. Aggiungile dalla pagina di una ricetta, o tieni premute le ricette nell\'elenco.';

  @override
  String get sortBy => 'Ordina';

  @override
  String get sortManual => 'Ordine personalizzato';

  @override
  String get sortAlphabetical => 'Dalla A alla Z';

  @override
  String get sortMostOpened => 'Più aperte';

  @override
  String get draftNeedsTitle => 'Aggiungi un titolo per salvare questa bozza.';

  @override
  String get leaveWithoutTitleTitle => 'Aggiungi un titolo per tenere la bozza';

  @override
  String get leaveWithoutTitleNew =>
      'Senza titolo, questa ricetta non verrà salvata.';

  @override
  String get leaveWithoutTitleExisting =>
      'Senza titolo, le ultime modifiche non verranno salvate.';

  @override
  String get discard => 'Scarta';

  @override
  String get addTitle => 'Aggiungi titolo';

  @override
  String staleDraft(int days) {
    return 'Non modificata da più di $days giorni';
  }

  @override
  String get allRecipes => 'Tutte le ricette';

  @override
  String get cookHint => 'Cerca un ingrediente';

  @override
  String get cookEmptyHint =>
      'Scegli gli ingredienti per vedere quali ricette puoi preparare.';

  @override
  String get cookNeedsRecipes =>
      'Pubblica qualche ricetta per cercarla per ingrediente.';

  @override
  String get cookNoResults => 'Nessuna ricetta usa questi ingredienti';

  @override
  String get cookShowMissing => 'Mostra ricette con ingredienti mancanti';

  @override
  String get cookSkipStaples => 'Ignora sale, olio, acqua';

  @override
  String get cookMissingTitle => 'Ingredienti mancanti';

  @override
  String get cookMissingNone => 'Niente di mancante';

  @override
  String cookMissingUpTo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Al massimo $count mancanti',
      one: 'Al massimo 1 mancante',
    );
    return '$_temp0';
  }

  @override
  String cookCoverage(int have, int total) {
    return '$have di $total ingredienti';
  }

  @override
  String cookMissingList(String names) {
    return 'Mancano: $names';
  }

  @override
  String get cookComplete => 'Hai tutto';

  @override
  String get cookClear => 'Togli gli ingredienti';

  @override
  String cookShowRecipes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mostra $count ricette',
      one: 'Mostra 1 ricetta',
      zero: 'Nessuna ricetta corrispondente',
    );
    return '$_temp0';
  }

  @override
  String get cookEditIngredients => 'Modifica ingredienti';

  @override
  String get cookNoIngredients => 'Nessun ingrediente corrisponde';

  @override
  String get newShoppingList => 'Nuova lista';

  @override
  String newShoppingListNamed(String name) {
    return 'Nuova lista «$name»';
  }

  @override
  String get shoppingQrHint =>
      'Inquadralo con Senja sull\'altro telefono: Spesa → Importa → Scansiona QR code. Qualsiasi app fotocamera lo mostra come testo.';

  @override
  String get shoppingDefaultName => 'Spesa';

  @override
  String get shoppingEmpty => 'Ancora nessuna lista della spesa';

  @override
  String get shoppingEmptyHint => 'Tocca + per crearne una.';

  @override
  String shoppingToBuy(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count da comprare',
      one: '1 da comprare',
      zero: 'Niente da comprare',
    );
    return '$_temp0';
  }

  @override
  String get shoppingAddHint => 'Aggiungi, es. farina 500 g';

  @override
  String get shoppingAddItem => 'Aggiungi alla lista';

  @override
  String shoppingAddPreview(String name, String amount) {
    return 'Aggiunge $name · $amount';
  }

  @override
  String shoppingAddPreviewName(String name) {
    return 'Aggiunge $name';
  }

  @override
  String get shoppingAddNeedsName =>
      'Scrivi anche il nome, prima o dopo la quantità';

  @override
  String get shoppingInCart => 'Nel carrello';

  @override
  String get shoppingClearChecked => 'Togli gli articoli spuntati';

  @override
  String shoppingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count articoli tolti',
      one: '1 articolo tolto',
    );
    return '$_temp0';
  }

  @override
  String get shoppingItemDeleted => 'Articolo eliminato';

  @override
  String get shoppingListEmpty => 'Questa lista è vuota';

  @override
  String get shoppingListEmptyHint =>
      'Scrivi qui sopra, o aggiungi gli ingredienti da una ricetta.';

  @override
  String get deleteListTitle => 'Eliminare la lista?';

  @override
  String deleteListBody(String name) {
    return '\"$name\" e i suoi articoli verranno eliminati.';
  }

  @override
  String get shoppingList => 'Lista';

  @override
  String get shoppingItemName => 'Articolo';

  @override
  String get editItem => 'Modifica articolo';

  @override
  String get share => 'Condividi';

  @override
  String get shareAsQr => 'Come QR code';

  @override
  String get shareAsQrHint => 'Per un telefono con Senja qui vicino';

  @override
  String get qrTooLarge => 'Troppo grande per un QR code';

  @override
  String get recipeQrScanHint =>
      'Inquadralo con Senja sull\'altro telefono: Ricette → Importa → Scansiona QR code.';

  @override
  String qrAnimatedHint(int seconds) {
    return 'Un codice animato: tieni la fotocamera dell\'altro telefono puntata finché la barra non è piena (circa $seconds s).';
  }

  @override
  String get qrIncludePhotos => 'Includi le foto';

  @override
  String get qrIncludePhotosHint =>
      'Solo le copertine, ridotte: condividi il file per gli originali';

  @override
  String get qrPhotosTooLarge => 'Con le foto è troppo grande per un QR code';

  @override
  String qrReceiving(int percent) {
    return 'Ricezione… $percent %';
  }

  @override
  String get qrTransferFailed =>
      'Il codice è stato letto male: continua a inquadrarlo';

  @override
  String get shareFile => 'Condividi file';

  @override
  String get open => 'Apri';

  @override
  String get addToShoppingList => 'Aggiungi alla lista della spesa';

  @override
  String get addMissingToShoppingList =>
      'Aggiungi i mancanti alla lista della spesa';

  @override
  String addItemsButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aggiungi $count articoli',
      one: 'Aggiungi 1 articolo',
    );
    return '$_temp0';
  }

  @override
  String addedToShoppingList(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count articoli aggiunti a \"$name\"',
      one: '1 articolo aggiunto a \"$name\"',
    );
    return '$_temp0';
  }

  @override
  String shareRecipes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Condividi $count ricette',
      one: 'Condividi ricetta',
    );
    return '$_temp0';
  }

  @override
  String get shareAsFileRecipesHint =>
      'Per qualsiasi telefono con Senja, foto originali incluse';

  @override
  String get shareAsFileListHint =>
      'Per qualsiasi telefono con Senja; si apre anche nelle app di note';

  @override
  String get shareAsFile => 'Come file';

  @override
  String get importFailed => 'Impossibile leggere questo file';

  @override
  String get recipesFileName => 'ricette';

  @override
  String get seasonalAllYear => 'Buone tutto l\'anno';

  @override
  String get seasonalOthers => 'Altre ricette';

  @override
  String get recentSearches => 'Ricerche recenti';

  @override
  String get recentlyOpened => 'Aperte di recente';

  @override
  String get clearHistory => 'Cancella';

  @override
  String get removeFromHistory => 'Rimuovi';

  @override
  String seasonalEmpty(String season) {
    return 'Ancora niente per la stagione: $season';
  }

  @override
  String get seasonalEmptyHint =>
      'Scegli le stagioni nell\'editor delle ricette per vedere qui i suggerimenti.';

  @override
  String get settings => 'Impostazioni';

  @override
  String get hemisphere => 'Emisfero';

  @override
  String get hemisphereNorth => 'Boreale (nord)';

  @override
  String get hemisphereSouth => 'Australe (sud)';

  @override
  String get hemisphereHint => 'Stabilisce la stagione per i suggerimenti';

  @override
  String get language => 'Lingua';

  @override
  String get languageSystem => 'Lingua del dispositivo';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageItalian => 'Italiano';

  @override
  String get backupSection => 'Backup';

  @override
  String get exportLibrary => 'Fai il backup della libreria';

  @override
  String get exportLibraryHint =>
      'Tutte le ricette, foto, liste e impostazioni in un file';

  @override
  String get importLibrary => 'Ripristina un backup';

  @override
  String get importLibraryHint =>
      'Da un file .snjbackup, ad esempio su un nuovo telefono';

  @override
  String get importLibraryTitle => 'Sostituire la libreria?';

  @override
  String get importLibraryBody =>
      'Tutto il contenuto dell\'app viene sostituito dall\'esportazione: ricette, foto, tag, raccolte, liste della spesa e impostazioni.';

  @override
  String get replace => 'Sostituisci';

  @override
  String get libraryRestored => 'Libreria ripristinata';

  @override
  String get libraryFileName => 'libreria-ricette';

  @override
  String appVersion(String version) {
    return 'Versione $version';
  }

  @override
  String get importMenu => 'Importa';

  @override
  String get importFromLink => 'Da un link';

  @override
  String get importFromFile => 'Da un file';

  @override
  String get scanQr => 'Scansiona QR code';

  @override
  String get scanQrHint =>
      'Inquadra il QR code di una ricetta o di una lista della spesa';

  @override
  String get scanQrUnknown =>
      'Questo QR code non contiene una ricetta né una lista della spesa';

  @override
  String get linkDialogTitle => 'Importa da link';

  @override
  String get linkLabel => 'Indirizzo web';

  @override
  String get linkHint => 'Funziona con la maggior parte dei siti di ricette';

  @override
  String get importButton => 'Importa';

  @override
  String get linkInvalid => 'Inserisci un indirizzo web';

  @override
  String get linkUnreachable =>
      'Impossibile caricare la pagina. Controlla l\'indirizzo e la connessione.';

  @override
  String get linkNoRecipe => 'Nessuna ricetta trovata in questa pagina';

  @override
  String get importedFromLink =>
      'Importata come bozza. Controllala prima di salvarla come ricetta.';

  @override
  String get nothingToShare => 'Nessuna ricetta pubblicata da condividere';

  @override
  String get shareCollection => 'Condividi raccolta';

  @override
  String get shareTag => 'Condividi le ricette con questo tag';

  @override
  String get importHow => 'Come vuoi importare?';

  @override
  String importWhatLibrary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Backup della libreria con $count ricette',
      one: 'Backup della libreria con 1 ricetta',
    );
    return '$_temp0';
  }

  @override
  String importWhatCollection(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Raccolta \"$name\" con $count ricette',
      one: 'Raccolta \"$name\" con 1 ricetta',
    );
    return '$_temp0';
  }

  @override
  String importWhatCollections(int count, int collections) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$collections raccolte con $count ricette',
      one: '$collections raccolte con 1 ricetta',
    );
    return '$_temp0';
  }

  @override
  String importWhatRecipes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ricette',
      one: '1 ricetta',
    );
    return '$_temp0';
  }

  @override
  String importMatching(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sono già tra le tue ricette',
      one: '1 è già tra le tue ricette',
    );
    return '$_temp0';
  }

  @override
  String importExistingCollections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hai già $count raccolte con questi nomi',
      one: 'Hai già una raccolta con questo nome',
    );
    return '$_temp0';
  }

  @override
  String get importDuplicate => 'Aggiungi come copie';

  @override
  String get importDuplicateHint =>
      'Tutto viene aggiunto come nuovo, anche le ricette che hai già';

  @override
  String get importMerge => 'Unisci';

  @override
  String get importMergeHint =>
      'Aggiunge le novità e completa le tue raccolte. Una ricetta diversa dalla tua viene aggiunta come \"(importata)\"';

  @override
  String get importReplace => 'Sostituisci';

  @override
  String get importReplaceHint =>
      'Le tue ricette e raccolte corrispondenti vengono sovrascritte da quelle del file';

  @override
  String get importReplaceLibraryHint =>
      'Tutto il contenuto dell\'app viene sostituito dal backup, impostazioni comprese';

  @override
  String get importedSuffix => 'importata';

  @override
  String importSummary(int added, int updated, int unchanged) {
    return 'Importate: $added nuove, $updated aggiornate, $unchanged invariate';
  }

  @override
  String get noRecipesInFile => 'Nessuna ricetta in questo file';

  @override
  String get tutorialSkip => 'Salta';

  @override
  String get tutorialNext => 'Avanti';

  @override
  String get tutorialStart => 'Inizia';

  @override
  String get tutorialGuide => 'Guida';

  @override
  String get tutorialGuideHint => 'Come funziona Senja';

  @override
  String get tutorialWelcomeTitle => 'Benvenuto in Senja';

  @override
  String get tutorialWelcomeBody =>
      'Le tue ricette, sul telefono. Niente account e niente internet: tutto resta qui.';

  @override
  String get tutorialRecipesTitle => 'Scrivi e raccogli ricette';

  @override
  String get tutorialRecipesBody =>
      'Tocca + per scriverne una: si salva da sola e resta una bozza finché non la pubblichi. Da Importa puoi anche aggiungerne una da un link, un file o un QR code.';

  @override
  String get tutorialHomeTitle => 'Ritrovale';

  @override
  String get tutorialHomeBody =>
      'Cerca per titolo, ingrediente o tag e filtra per stagione e tempo. Le raccolte raggruppano le ricette come playlist, nell\'ordine che vuoi.';

  @override
  String get tutorialCookTitle => 'Cosa posso cucinare?';

  @override
  String get tutorialCookBody =>
      'Spunta quello che hai in casa e scopri quali ricette puoi preparare, e cosa manca.';

  @override
  String get tutorialShoppingTitle => 'Liste della spesa';

  @override
  String get tutorialShoppingBody =>
      'Aggiungi gli ingredienti di una ricetta a una delle tue liste, in base alle porzioni; le stesse voci si sommano. Spuntale mentre fai la spesa.';

  @override
  String get tutorialShareTitle => 'Condividi e fai il backup';

  @override
  String get tutorialShareBody =>
      'Condividi ricette e liste come file o QR code. Impostazioni → Backup salva tutta la libreria in un solo file.';
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:senja/data/collection_repository.dart';
import 'package:senja/data/database.dart';
import 'package:senja/data/label_repository.dart';
import 'package:senja/data/library_backup.dart';
import 'package:senja/data/photo_storage.dart';
import 'package:senja/data/recipe_file.dart';
import 'package:senja/data/providers.dart';
import 'package:senja/data/recipe_repository.dart';
import 'package:senja/data/settings_storage.dart';
import 'package:senja/data/shopping_repository.dart';
import 'package:senja/domain/collection_sort.dart';
import 'package:senja/ui/cook/cook_page.dart';
import 'package:flutter_zxing/flutter_zxing.dart' show BarcodeView;
import 'package:senja/ui/qr.dart';
import 'package:senja/ui/recipes/recipe_detail_page.dart';
import 'package:senja/domain/qr_frames.dart';
import 'package:senja/domain/recipe_input.dart';
import 'package:senja/domain/season.dart';
import 'package:senja/domain/units.dart';
import 'package:senja/main.dart';

void main() {
  late AppDatabase db;
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('recipes_widget_test');
    // Synchronous stream cleanup avoids pending timers at the end of a test.
    db = AppDatabase(DatabaseConnection(NativeDatabase.memory(),
        closeStreamsSynchronously: true));
  });
  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  /// Files shared through the share sheet, by name.
  late Map<String, Uint8List> sharedFiles;

  /// What the file picker returns next.
  Uint8List? pickedFile;

  /// What the QR scanner reads next.
  ScannedQr? scanned;

  /// A QR code holding [text].
  ScannedQr textQr(String text) => (text: text, bytes: utf8.encode(text));

  /// Web pages for import from link, by address.
  final pages = <String, http.Response>{};

  /// Files "opened with" the app.
  late StreamController<Uint8List> incoming;

  /// The app's settings; [pumpApp] starts with the tutorial already seen
  /// unless [freshInstall].
  late SettingsStorage settings;

  Future<void> pumpApp(WidgetTester tester, {bool freshInstall = false}) async {
    settings =
        SettingsStorage(null, {if (!freshInstall) tutorialSeenKey: true});
    sharedFiles = {};
    incoming = StreamController();
    addTearDown(incoming.close);
    // A tall phone, so the whole editor fits without scrolling.
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        settingsStorageProvider.overrideWithValue(settings),
        photoStorageProvider.overrideWithValue(PhotoStorage(tmp)),
        shareFileProvider.overrideWithValue((bytes,
                {required fileName, required mimeType, subject, origin}) async =>
            sharedFiles[fileName] = bytes),
        pickFileProvider.overrideWithValue(() async => pickedFile),
        scanQrProvider.overrideWithValue((context) async => scanned),
        incomingFilesProvider.overrideWithValue(incoming.stream),
        httpClientProvider.overrideWithValue(MockClient((request) async =>
            pages[request.url.toString()] ?? http.Response('', 404))),
      ],
      child: const RecipeApp(),
    ));
    await tester.pumpAndSettle();
  }

  /// Taps the editor's Save button and picks [option] in the sheet.
  Future<void> saveAs(WidgetTester tester, String option) async {
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, option));
    await tester.pumpAndSettle();
  }

  /// Picks an action from the recipe page's overflow menu.
  Future<void> recipeMenu(WidgetTester tester, String action) async {
    await tester.tap(find.byTooltip('Show menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, action));
  }

  testWidgets('shows the tabs', (tester) async {
    await pumpApp(tester);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
  });

  testWidgets('the tutorial opens on the first launch and from settings',
      (tester) async {
    await pumpApp(tester, freshInstall: true);
    expect(find.text('Welcome to Senja'), findsOneWidget);
    expect(settings.getBool(tutorialSeenKey), isTrue);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Share and back up'), findsOneWidget);
    expect(find.text('Skip').hitTestable(), findsNothing);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationDestination), findsNWidgets(4));

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guide'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Senja'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Guide'), findsOneWidget, reason: 'back in settings');
  });

  testWidgets('the tutorial is not shown again once seen', (tester) async {
    await pumpApp(tester);
    expect(find.text('Welcome to Senja'), findsNothing);
  });

  testWidgets('what can I cook ranks recipes by ingredients',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    for (final (title, names) in [
      ('Pesto', ['basil', 'pine nuts', 'salt']),
      ('Caprese', ['tomatoes', 'mozzarella', 'basil']),
    ]) {
      await repo.publish(await repo.save(
          null,
          RecipeInput(title: title, ingredients: [
            for (final n in names) IngredientInput(name: n),
          ])));
    }

    await pumpApp(tester);
    await tester.tap(find.text('Cook').last);
    await tester.pumpAndSettle();
    expect(find.text('Pick ingredients to see which recipes you can make.'),
        findsOneWidget);
    // Every ingredient, A to Z under letter headers.
    final listed = [
      for (final t in tester.widgetList<CheckboxListTile>(
          find.byType(CheckboxListTile)))
        (t.title! as Text).data!,
    ];
    expect(listed, ['basil', 'mozzarella', 'pine nuts', 'salt', 'tomatoes']);
    expect(find.text('M'), findsOneWidget);

    await tester.tap(find.widgetWithText(CheckboxListTile, 'basil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 2 recipes'));
    await tester.pumpAndSettle();
    List<String> shown() => [
          for (final t in tester.widgetList<ListTile>(find.byType(ListTile)))
            (t.title! as Text).data!,
        ];
    expect(shown(), ['Pesto', 'Caprese']);
    expect(find.text('1 of 2 ingredients'), findsOneWidget);
    expect(find.text('Missing: tomatoes, mozzarella'), findsOneWidget);

    // Back to the list; typing only narrows it (nothing can be added).
    await tester.tap(find.text('Edit ingredients'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nut');
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'pine nuts'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'chocolate');
    await tester.pumpAndSettle();
    expect(find.text('No ingredients match'), findsOneWidget);
    expect(find.text('Add "chocolate"'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Show 2 recipes'), findsOneWidget);

    // How many may be missing is set before showing the recipes.
    await tester.tap(find.text('Missing ingredients'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nothing missing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 1 recipe'));
    await tester.pumpAndSettle();
    expect(shown(), ['Pesto']);
    expect(find.text('You have everything'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove').first);
    await tester.pumpAndSettle();
    expect(find.text('No recipes use these ingredients'), findsOneWidget);
    await tester.tap(find.text('Show recipes with missing ingredients'));
    await tester.pumpAndSettle();
    expect(shown(), ['Pesto']);
    expect(find.text('Missing: basil'), findsOneWidget);
  });

  testWidgets('cook groups ingredients that differ by preparation',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    for (final (title, names) in [
      ('Soup', ['ginger', 'carrots']),
      ('Tea', ['fresh ginger', 'lemon']),
    ]) {
      await repo.publish(await repo.save(
          null,
          RecipeInput(title: title, ingredients: [
            for (final n in names) IngredientInput(name: n),
          ])));
    }

    await pumpApp(tester);
    await tester.tap(find.text('Cook').last);
    await tester.pumpAndSettle();
    final listed = [
      for (final t in tester.widgetList<CheckboxListTile>(
          find.byType(CheckboxListTile)))
        (t.title! as Text).data!,
    ];
    expect(listed, ['carrots', 'ginger', 'lemon']);
    expect(find.text('fresh ginger'), findsOneWidget, reason: 'as a variant');

    await tester.enterText(find.byType(TextField), 'fresh');
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'ginger'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 2 recipes'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 ingredients'), findsNWidgets(2));
  });

  testWidgets('the cook ingredient list only builds what is visible',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    await repo.publish(await repo.save(
        null,
        RecipeInput(title: 'Everything', ingredients: [
          for (var i = 0; i < 500; i++)
            IngredientInput(name: 'spice ${i.toString().padLeft(3, '0')}'),
        ])));

    await pumpApp(tester);
    await tester.tap(find.text('Cook').last);
    await tester.pumpAndSettle();
    final built = find.byType(CheckboxListTile).evaluate().length;
    expect(built, greaterThan(0));
    expect(built, lessThan(200), reason: 'not all 500 at once');

    // Scrolling down reaches the end.
    await tester.scrollUntilVisible(find.text('spice 499'), 1000,
        scrollable: find.descendant(
            of: find.byType(CookPage), matching: find.byType(Scrollable)).last);
    expect(find.text('spice 499'), findsOneWidget);
    expect(find.text('spice 000'), findsNothing, reason: 'scrolled away');
  });

  testWidgets('shopping list: add, merge, check off, clear and share',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Shopping').last);
    await tester.pumpAndSettle();
    expect(find.text('No shopping lists yet'), findsOneWidget);

    await tester.tap(find.byTooltip('New list'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'Weekend');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing on this list yet'), findsOneWidget);

    Future<void> type(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await type('500 g flour');
    // The amount can come after the name too; the field shows how it reads.
    await tester.enterText(find.byType(TextField), 'Flour 1 kg');
    await tester.pump();
    expect(find.text('Adds Flour · 1 kg'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1 kg');
    await tester.pump();
    expect(find.text('Add a name too, before or after the amount'),
        findsOneWidget);
    await type('Flour 1 kg');
    // The + adds too.
    await tester.enterText(find.byType(TextField), 'eggs 2');
    await tester.pump();
    await tester.tap(find.byTooltip('Add to list'));
    await tester.pumpAndSettle();
    expect(find.text('eggs'), findsOneWidget);
    expect(find.text('flour'), findsOneWidget);
    expect(find.text('1.5 kg'), findsOneWidget);

    await tester.tap(find.text('eggs'));
    await tester.pumpAndSettle();
    expect(find.text('In the cart'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Clear checked items'));
    await tester.pumpAndSettle();
    expect(find.text('eggs'), findsNothing);
    await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
    await tester.pumpAndSettle();
    expect(find.text('eggs'), findsOneWidget);

    const markdown = '# Weekend\n\n- [ ] 1.5 kg flour\n- [x] 2 eggs\n';
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(BottomSheet), matching: find.byType(ListTile)),
        findsNWidgets(3),
        reason: 'the title, then only As file and As QR code');
    expect(find.text('As QR code'), findsOneWidget);
    await tester.tap(find.text('As file'));
    await tester.pumpAndSettle();
    expect(sharedFiles.keys, ['weekend.md']);
    expect(utf8.decode(sharedFiles['weekend.md']!), markdown);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Weekend'), findsOneWidget);
    expect(find.text('1 to buy'), findsOneWidget);
  });

  testWidgets('Recipes and Shopping have the same Import menu', (tester) async {
    await pumpApp(tester);
    Future<List<String>> items(String tab) async {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Import'));
      await tester.pumpAndSettle();
      final labels = [
        for (final t in tester.widgetList<ListTile>(find.descendant(
            of: find.byType(PopupMenuItem<VoidCallback>),
            matching: find.byType(ListTile))))
          (t.title! as Text).data!,
      ];
      await tester.tapAt(Offset.zero); // close the menu
      await tester.pumpAndSettle();
      return labels;
    }

    expect(await items('Recipes'),
        ['Scan QR code', 'From a file', 'From a link']);
    expect(await items('Shopping'), ['Scan QR code', 'From a file']);
  });

  testWidgets('shopping lists import from Markdown files', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Shopping').last);
    await tester.pumpAndSettle();

    Future<void> importList(String text) async {
      pickedFile = Uint8List.fromList(utf8.encode(text));
      await tester.tap(find.byTooltip('Import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('From a file'));
      await tester.pumpAndSettle();
    }

    Future<List<String>> lists() async => [
          for (final l in await db.select(db.shoppingLists).get())
            '${l.name}: ${[
              for (final i in await (db.select(db.shoppingItems)
                    ..where((i) => i.listId.equals(l.id)))
                  .get())
                '${i.quantity} ${i.unit} ${i.name}${i.isChecked ? ' (x)' : ''}',
            ].join(', ')}',
        ];

    const file = '# Weekend\n\n- [ ] 500 g flour\n- [x] 2 eggs\n';
    await importList(file);
    expect(find.widgetWithText(DropdownButton<int>, 'New list “Weekend”'),
        findsOneWidget);
    await tester.tap(find.text('Add 2 items'));
    await tester.pumpAndSettle();
    expect(find.text('2 items added to "Weekend"'), findsOneWidget);
    expect(await lists(), ['Weekend: 500.0 g flour, 2.0 null eggs (x)']);

    // The name is taken: a copy, or the items go into the existing list.
    await importList(file);
    await tester.tap(find.text('Add 2 items'));
    await tester.pumpAndSettle();
    expect(find.text('2 items added to "Weekend (imported)"'), findsOneWidget);
    await importList('- 1 kg flour');
    await tester.tap(
        find.widgetWithText(DropdownButton<int>, 'New list “Shopping”'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekend').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 item'));
    await tester.pumpAndSettle();
    expect(await lists(), [
      'Weekend: 1.5 kg flour, 2.0 null eggs (x)',
      'Weekend (imported): 500.0 g flour, 2.0 null eggs (x)',
    ]);

    await importList('Just some notes');
    expect(find.text("This file can't be read"), findsOneWidget);
  });

  testWidgets('shopping lists travel by QR code', (tester) async {
    final shopping = ShoppingRepository(db);
    final weekend = (await shopping.createList('Weekend'))!;
    await shopping.addItems(weekend, [
      const ShoppingItemInput('flour', quantity: 500, unit: Unit.g),
    ]);
    final big = (await shopping.createList('Party'))!;
    await shopping.addItems(big, [
      for (var i = 0; i < 80; i++) ShoppingItemInput('item number $i'),
    ]);

    await pumpApp(tester);
    await tester.tap(find.text('Shopping').last);
    await tester.pumpAndSettle();

    Future<void> shareAsQr(String list) async {
      await tester.tap(find.text(list));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Share'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('As QR code'));
      // The QR code is encoded natively and shows progress meanwhile, so
      // the page never settles here.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await shareAsQr('Weekend');
    expect(find.textContaining('Scan it with Senja'), findsOneWidget);
    expect(find.byType(BarcodeView), findsOneWidget);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Too long for one QR code: an animated one.
    await shareAsQr('Party');
    expect(find.textContaining('An animated code'), findsOneWidget);
    final first = tester.widget<BarcodeView>(find.byType(BarcodeView)).bytes;
    await tester.pump(qrFrameInterval);
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.widget<BarcodeView>(find.byType(BarcodeView)).bytes,
        isNot(first), reason: 'the next frame');
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pageBack();
    await tester.pumpAndSettle();

    Future<void> scan(String? text) async {
      scanned = text == null ? null : textQr(text);
      await tester.tap(find.byTooltip('Import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan QR code'));
      await tester.pumpAndSettle();
    }

    await scan('# Dinner\n\n- [ ] 2 eggs\n- [x] bread');
    expect(find.widgetWithText(DropdownButton<int>, 'New list “Dinner”'),
        findsOneWidget);
    await tester.tap(find.text('Add 2 items'));
    await tester.pumpAndSettle();
    expect(find.text('2 items added to "Dinner"'), findsOneWidget);
    final dinner = (await db.select(db.shoppingLists).get())
        .singleWhere((l) => l.name == 'Dinner');
    expect([
      for (final i in await (db.select(db.shoppingItems)
            ..where((i) => i.listId.equals(dinner.id)))
          .get())
        (i.name, i.quantity, i.isChecked),
    ], [('eggs', 2.0, false), ('bread', null, true)]);

    await scan('https://example.com');
    expect(find.text('This QR code holds no recipe or shopping list'),
        findsOneWidget);
    await scan(null); // closed the scanner
    expect(await db.select(db.shoppingLists).get(), hasLength(3));
  });

  testWidgets('ingredients go to the shopping list from a recipe and cook',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    await repo.publish(await repo.save(
        null,
        const RecipeInput(title: 'Pesto', servings: 2, ingredients: [
          IngredientInput(name: 'basil', quantity: 50, unit: Unit.g),
          IngredientInput(name: 'pine nuts', quantity: 20, unit: Unit.g),
          IngredientInput(name: 'salt'),
        ])));

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesto'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More servings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to shopping list'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'salt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 2 items'));
    await tester.pumpAndSettle();
    expect(find.text('2 items added to "Shopping"'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cook').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'basil'));
    await tester.pumpAndSettle();
    // The "added" snackbar would cover the button (time stands still here).
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 1 recipe'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add missing to shopping list'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(DropdownButton<int>, 'Shopping'),
        findsOneWidget);
    await tester.tap(find.text('Add 1 item'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SnackBarAction, 'Open'));
    await tester.pumpAndSettle();

    // 50 g scaled to 3 servings, and 30 g + 20 g of pine nuts merged.
    expect(find.text('75 g'), findsOneWidget);
    expect(find.text('50 g'), findsOneWidget);
    expect(find.text('salt'), findsNothing);
  });

  testWidgets('switches between light and dark', (tester) async {
    await pumpApp(tester);
    Brightness brightness() =>
        Theme.of(tester.element(find.byType(NavigationBar))).brightness;
    expect(brightness(), Brightness.light);

    await tester.tap(find.byTooltip('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);

    await tester.tap(find.byTooltip('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.light);
  });

  testWidgets('create, publish and delete a recipe', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    expect(find.text('No recipes yet'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Pesto');
    await tester.enterText(
        find.widgetWithText(TextField, 'Ingredient'), 'Basil');
    await tester.enterText(find.widgetWithText(TextField, 'Qty'), '50');
    await tester.enterText(find.widgetWithText(TextField, 'Step 1'), 'Blend');
    await tester.tap(find.text('Add tool'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Tool'), 'Mortar');
    await saveAs(tester, 'Recipe');

    // Now on the detail page.
    expect(find.text('Pesto'), findsOneWidget);
    expect(find.text('Basil'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('Blend'), findsOneWidget);
    expect(find.text('Tools'), findsOneWidget);
    expect(find.text('Mortar'), findsOneWidget);

    await recipeMenu(tester, 'Delete');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Recipe deleted'), findsOneWidget);
    expect(find.text('No recipes yet'), findsOneWidget);
    expect(await db.select(db.recipes).get(), isEmpty);
  });

  testWidgets('leaving the editor keeps the recipe as a draft',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextField, 'Title'), 'Half done');
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Drafts'), findsOneWidget);
    expect(find.text('Half done'), findsOneWidget);
    final saved = await db.select(db.recipes).getSingle();
    expect(saved.isDraft, isTrue);
  });

  testWidgets('an untouched new recipe is not saved', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('No recipes yet'), findsOneWidget);
    expect(await db.select(db.recipes).get(), isEmpty);
  });

  group('a draft needs a title', () {
    Future<void> newRecipeWithoutTitle(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Recipes').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Step 1'), 'Blend');
      await tester.pump(const Duration(seconds: 1)); // past the autosave
      expect(find.text('Add a title to save this draft.'), findsOneWidget);
      expect(await db.select(db.recipes).get(), isEmpty);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Add a title to keep this draft'), findsOneWidget);
    }

    testWidgets('discard leaves without saving', (tester) async {
      await newRecipeWithoutTitle(tester);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('No recipes yet'), findsOneWidget);
      expect(await db.select(db.recipes).get(), isEmpty);
    });

    testWidgets('add title goes back to the editor', (tester) async {
      await newRecipeWithoutTitle(tester);
      await tester.tap(find.text('Add title'));
      await tester.pumpAndSettle();
      final title = find.widgetWithText(TextField, 'Title');
      expect(
          tester.widget<TextField>(title).focusNode!.hasFocus, isTrue);

      await tester.enterText(title, 'Pesto');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Pesto'), findsOneWidget);
      expect((await db.select(db.recipes).getSingle()).title, 'Pesto');
    });
  });

  testWidgets('stale drafts are marked and can be deleted from the list',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final id = await repo.save(null, const RecipeInput(title: 'Old idea'));
    await (db.update(db.recipes)..where((r) => r.id.equals(id))).write(
        RecipesCompanion(
            updatedAt: Value(DateTime.now().subtract(const Duration(days: 61)))));
    await repo.save(null, const RecipeInput(title: 'New idea'));

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    expect(find.text('Not edited for over 60 days'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Old idea'), findsNothing);
    expect(find.text('New idea'), findsOneWidget);
    expect(find.text('Recipe deleted'), findsOneWidget);
  });

  testWidgets('selected recipes can be deleted together', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    for (final title in ['Pesto', 'Carbonara', 'Lasagne']) {
      await repo.publish(await repo.save(
          null, RecipeInput(title: title, steps: const ['x'])));
    }

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Pesto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carbonara'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete 2 recipes?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('2 recipes deleted'), findsOneWidget);
    expect(find.text('2 selected'), findsNothing);
    expect(find.text('Pesto'), findsNothing);
    expect(find.text('Carbonara'), findsNothing);
    expect(find.text('Lasagne'), findsOneWidget);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Pesto'), findsOneWidget);
    expect(find.text('Carbonara'), findsOneWidget);
  });

  testWidgets('collections work like playlists', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    for (final title in ['Pesto', 'Carbonara']) {
      await repo.publish(await repo.save(
          null, RecipeInput(title: title, steps: const ['x'])));
    }
    await LabelRepository(db).create(LabelKind.collection, 'Pasta');

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();

    // Select both recipes and add them to the collection.
    await tester.longPress(find.text('Pesto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carbonara'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.byTooltip('Add to collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Pasta'));
    await tester.pumpAndSettle();
    expect(find.text('2 recipes added to "Pasta"'), findsOneWidget);
    expect(find.text('2 selected'), findsNothing);

    // Opening Carbonara makes it the most opened.
    await tester.tap(find.text('Carbonara'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pasta'));
    await tester.pumpAndSettle();
    List<String> shown() => [
          for (final t in tester.widgetList<ListTile>(find.byType(ListTile)))
            (t.title! as Text).data!,
        ];
    expect(shown(), ['Pesto', 'Carbonara'],
        reason: 'recipes added together keep their order');

    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(
        CheckedPopupMenuItem<CollectionSort>, 'Most opened'));
    await tester.pumpAndSettle();
    expect(shown(), ['Carbonara', 'Pesto']);

    await tester.tap(find.byTooltip('Remove from collection').first);
    await tester.pumpAndSettle();
    expect(shown(), ['Pesto']);
    await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
    await tester.pumpAndSettle();
    expect(shown(), ['Carbonara', 'Pesto']);

    // Pick the collection's color from the menu.
    await tester.tap(find.byTooltip('Show menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Color'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CircleAvatar).at(5)); // olive
    await tester.pumpAndSettle();
    expect(find.text('6B7A2E'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect((await db.select(db.collections).getSingle()).color, 0xFF6B7A2E);

    // Any color, by its hex code.
    await tester.tap(find.byTooltip('Show menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Color'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1e90ff');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect((await db.select(db.collections).getSingle()).color, 0xFF1E90FF);
  });

  testWidgets('save a new recipe as a draft', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Pesto');
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    // Nothing to cook yet, so it can't be a recipe.
    expect(
        tester.widget<ListTile>(find.widgetWithText(ListTile, 'Recipe')).enabled,
        isFalse);
    expect(find.text('Add at least one ingredient or step'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Draft'));
    await tester.pumpAndSettle();

    expect(find.text('Draft saved'), findsOneWidget);
    expect(find.text('Drafts'), findsOneWidget);
    expect(find.text('Pesto'), findsOneWidget);
    final saved = await db.select(db.recipes).getSingle();
    expect(saved.title, 'Pesto');
    expect(saved.isDraft, isTrue);
  });

  testWidgets('move a published recipe back to drafts, then undo',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final id = await repo.save(
        null, const RecipeInput(title: 'Pesto', steps: ['Blend']));
    await repo.publish(id);

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    expect(find.text('Drafts'), findsNothing);
    await tester.tap(find.text('Pesto'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    // Edits a recipe couldn't keep are fine for a draft.
    await tester.enterText(find.widgetWithText(TextField, 'Step 1'), '');
    await tester.pump();
    await saveAs(tester, 'Draft');

    // Back on the recipe page, which now shows the draft.
    expect(find.byTooltip('Edit'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Publish'), findsOneWidget);
    expect(find.text('Moved to drafts'), findsOneWidget);
    var saved = await db.select(db.recipes).getSingle();
    expect(saved.isDraft, isTrue);
    expect(await db.select(db.steps).get(), isEmpty);

    // Undo can't publish it without a step; add one back first.
    await repo.save(id, const RecipeInput(title: 'Pesto', steps: ['Blend']));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    saved = await db.select(db.recipes).getSingle();
    expect(saved.isDraft, isFalse);
    expect(find.widgetWithText(FilledButton, 'Publish'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Drafts'), findsNothing);
  });

  testWidgets('drafts open in read mode and can be published from there',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    await repo.save(null, const RecipeInput(title: 'Pesto'));

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesto'));
    await tester.pumpAndSettle();

    // Read mode, with the title in the page and a way to publish.
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Pesto'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Publish'));
    await tester.pumpAndSettle();
    expect(find.text('Add at least one ingredient or step'), findsOneWidget);
    expect((await db.select(db.recipes).getSingle()).isDraft, isTrue);

    // Publishing from the editor goes back to this same page.
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Step 1'), 'Blend');
    await tester.pump();
    await saveAs(tester, 'Recipe');
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Blend'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Publish'), findsNothing);
    expect((await db.select(db.recipes).getSingle()).isDraft, isFalse);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Drafts'), findsNothing,
        reason: 'one recipe page on the stack, now back on the list');
    expect(find.text('All recipes'), findsOneWidget);
  });

  testWidgets('invalid edits to a published recipe are not saved',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final id = await repo.save(
        null, const RecipeInput(title: 'Pesto', steps: ['Blend']));
    await repo.publish(id);

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesto'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Title'), '');
    await tester.pump();
    expect(find.textContaining("Changes aren't saved"), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final saved = await db.select(db.recipes).getSingle();
    expect(saved.title, 'Pesto');
  });

  testWidgets('tags, collections, season and favorite', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Pesto');
    await tester.enterText(find.widgetWithText(TextField, 'Step 1'), 'Blend');
    await tester.tap(find.widgetWithText(FilterChip, 'Summer'));
    await tester.enterText(find.widgetWithText(TextField, 'Add tag'), 'Quick');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Quick'), findsOneWidget);
    expect(find.text('Collections'), findsNothing,
        reason: 'collections are not edited in the editor');

    await saveAs(tester, 'Recipe');

    expect(find.text('Summer'), findsOneWidget);
    expect(find.text('Quick'), findsOneWidget);

    await recipeMenu(tester, 'Add to collection');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'New collection'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'Weeknight');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<CheckboxListTile>(
                find.widgetWithText(CheckboxListTile, 'Weeknight'))
            .value,
        isTrue);
    await tester.tapAt(const Offset(10, 10)); // close the sheet
    await tester.pumpAndSettle();
    expect(find.text('Weeknight'), findsOneWidget);

    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    expect((await db.select(db.recipes).getSingle()).isFavorite, isTrue);
  });

  testWidgets('select collections on home, reorder them on their page',
      (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    // Home shows its empty state until there's a recipe.
    await repo.publish(await repo.save(
        null, const RecipeInput(title: 'Ragù', steps: ['Cook'])));
    final labels = LabelRepository(db);
    await labels.create(LabelKind.collection, 'Pasta');
    await labels.create(LabelKind.collection, 'Soups');
    double left(String text) => tester.getTopLeft(find.text(text)).dx;

    await pumpApp(tester);
    expect(left('Soups'), lessThan(left('Pasta')), reason: 'newest first');

    // Select one: rename and recolor it.
    await tester.longPress(find.text('Pasta'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.byTooltip('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'Noodles');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Noodles'), findsOneWidget);
    await tester.tap(find.byTooltip('Color'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(BottomSheet), matching: find.byType(TextField)),
        'AA3366');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(
        (await (db.select(db.collections)
                  ..where((c) => c.name.equals('Noodles')))
                .getSingle())
            .color,
        0xFFAA3366);

    // The system back gesture clears the selection.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsNothing);

    // The page with all of them: drag Noodles to the top.
    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();
    expect(find.text('All collections'), findsOneWidget);
    final handles = find.byIcon(Icons.drag_handle);
    final gesture = await tester.startGesture(tester.getCenter(handles.at(1)));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -150));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Noodles')).dy,
        lessThan(tester.getTopLeft(find.text('Soups')).dy));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(left('Noodles'), lessThan(left('Soups')),
        reason: 'home follows the order');

    // Select both and delete them at once; recipes would be kept.
    await tester.longPress(find.text('Noodles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soups'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.byTooltip('Rename'), findsNothing, reason: 'one at a time');
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete 2 collections?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(await db.select(db.collections).get(), isEmpty);
    expect(find.text('2 selected'), findsNothing);
  });

  testWidgets('rename and delete a collection', (tester) async {
    final labels = LabelRepository(db);
    final id = (await labels.create(LabelKind.collection, 'Xmas'))!;
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final recipe = await repo.save(
        null, const RecipeInput(title: 'Panettone', steps: ['Bake']));
    await repo.publish(recipe);
    await CollectionRepository(db).add(id, [recipe]);

    await pumpApp(tester);
    await tester.tap(find.byTooltip('Tags and collections'));
    await tester.pumpAndSettle();
    expect(find.text('1 recipe'), findsOneWidget);

    await tester.tap(find.byTooltip('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'Christmas');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Christmas'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('No collections yet'), findsOneWidget);
    expect(await db.select(db.recipes).get(), hasLength(1),
        reason: 'recipes are kept');
  });

  group('search and filters', () {
    Future<void> seed() async {
      final repo = RecipeRepository(db, PhotoStorage(tmp));
      final tag = (await LabelRepository(db).create(LabelKind.tag, 'Vegan'))!;
      final pasta = await repo.save(
        null,
        const RecipeInput(
          title: 'Pasta al pomodoro',
          ingredients: [IngredientInput(name: 'Pomodoro')],
          seasons: {Season.summer},
          prepMinutes: 5,
          cookMinutes: 15,
        ),
      );
      await repo.publish(pasta);
      final soup = await repo.save(
        null,
        const RecipeInput(
          title: 'Minestrone',
          ingredients: [IngredientInput(name: 'Carrots')],
          tags: ['Vegan'],
          seasons: {Season.winter},
          prepMinutes: 20,
          cookMinutes: 60,
        ),
      );
      await repo.publish(soup);
      await repo.setFavorite(soup, true);
      await repo.save(null, const RecipeInput(title: 'Pomodoro draft'));
      expect(tag, isPositive);
    }

    Future<void> openHome(WidgetTester tester) async {
      await seed();
      await pumpApp(tester);
    }

    testWidgets('search matches ingredients and hides drafts',
        (tester) async {
      await openHome(tester);

      await tester.enterText(find.byType(SearchBar), 'pomodori');
      await tester.pumpAndSettle();
      expect(find.text('Pasta al pomodoro'), findsOneWidget);
      expect(find.text('Minestrone'), findsNothing);
      expect(find.text('Pomodoro draft'), findsNothing);

      await tester.enterText(find.byType(SearchBar), 'carrot');
      await tester.pumpAndSettle();
      expect(find.text('Minestrone'), findsOneWidget);
      expect(find.text('Pasta al pomodoro'), findsNothing);
    });

    testWidgets('favorites, season, time and tag filters', (tester) async {
      await openHome(tester);

      await tester.tap(find.widgetWithText(FilterChip, 'Favorites'));
      await tester.pumpAndSettle();
      expect(find.text('Minestrone'), findsOneWidget);
      expect(find.text('Pasta al pomodoro'), findsNothing);
      await tester.tap(find.widgetWithText(FilterChip, 'Favorites'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Season'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(RadioListTile<(Season?,)>, 'Summer'));
      await tester.pumpAndSettle();
      expect(find.text('Pasta al pomodoro'), findsOneWidget);
      expect(find.text('Minestrone'), findsNothing);

      await tester.tap(find.widgetWithText(ActionChip, 'Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Collections'), findsOneWidget,
          reason: 'without filters Home shows collections and the season');

      await tester.tap(find.widgetWithText(FilterChip, 'Time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Up to 30 min'));
      await tester.pumpAndSettle();
      expect(find.text('Pasta al pomodoro'), findsOneWidget);
      expect(find.text('Minestrone'), findsNothing);
      await tester.tap(find.widgetWithText(ActionChip, 'Clear filters'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.widgetWithText(FilterChip, 'Tags'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Tags'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Vegan'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10)); // close the sheet
      await tester.pumpAndSettle();
      expect(find.text('Minestrone'), findsOneWidget);
      expect(find.text('Pasta al pomodoro'), findsNothing);
    });

    testWidgets('results can be selected and shared', (tester) async {
      await openHome(tester);
      await tester.tap(find.widgetWithText(FilterChip, 'Time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Up to 60 min'));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Pasta al pomodoro'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.byType(SearchBar), findsNothing);
      await tester.tap(find.byTooltip('Share'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('As file'));
      await tester.pumpAndSettle();
      expect(sharedFiles.keys, ['pasta-al-pomodoro.snj']);
    });

    testWidgets('the Recipes tab lists drafts and recipes, unfiltered',
        (tester) async {
      await openHome(tester);
      await tester.enterText(find.byType(SearchBar), 'carrot');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recipes').last);
      await tester.pumpAndSettle();
      expect(find.text('Pomodoro draft'), findsOneWidget);
      expect(find.text('Pasta al pomodoro'), findsOneWidget);
      expect(find.text('Minestrone'), findsOneWidget);
    });

    testWidgets('no results offers to clear', (tester) async {
      await openHome(tester);
      await tester.enterText(find.byType(SearchBar), 'sushi');
      await tester.pumpAndSettle();
      expect(find.text('No recipes match'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Collections'), findsOneWidget);
      expect(
          tester.widget<SearchBar>(find.byType(SearchBar)).controller!.text,
          isEmpty);
    });
  });

  testWidgets('servings stepper scales ingredients', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final id = await repo.save(
      null,
      const RecipeInput(
        title: 'Aglio e olio',
        servings: 4,
        ingredients: [
          IngredientInput(name: 'Spaghetti', quantity: 320, unit: Unit.g),
          IngredientInput(name: 'Garlic', quantity: 2, unit: Unit.clove),
          IngredientInput(name: 'Salt'),
        ],
      ),
    );
    await repo.publish(id);

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aglio e olio'));
    await tester.pumpAndSettle();
    expect(find.text('4 servings'), findsOneWidget);
    expect(find.text('320 g'), findsOneWidget);
    expect(find.text('2 cloves'), findsOneWidget);
    expect(find.text('to taste'), findsOneWidget);

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('More servings'));
      await tester.pump();
    }
    expect(find.text('6 servings'), findsOneWidget);
    expect(find.text('480 g'), findsOneWidget);
    expect(find.text('3 cloves'), findsOneWidget);

    await tester.tap(find.text('Back to 4'));
    await tester.pumpAndSettle();
    expect(find.text('320 g'), findsOneWidget);
  });

  testWidgets('a deleted recipe can be restored with undo', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final id = await repo.save(
        null, const RecipeInput(title: 'Pesto', steps: ['Blend']));
    await repo.publish(id);

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesto'));
    await tester.pumpAndSettle();
    await recipeMenu(tester, 'Delete');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('No recipes yet'), findsOneWidget);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Pesto'), findsOneWidget);
    final restored = await repo.getRecipe(id);
    expect(restored!.steps.single.body, 'Blend');
  });

  testWidgets('share a recipe as text and as a file', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final id = await repo.save(
        null,
        const RecipeInput(
          title: 'Pasta e fagioli',
          servings: 2,
          prepMinutes: 10,
          ingredients: [
            IngredientInput(name: 'Beans', quantity: 400, unit: Unit.g),
            IngredientInput(name: 'Salt'),
          ],
          steps: ['Cook the beans', 'Add the pasta'],
        ));
    await repo.publish(id);

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pasta e fagioli'));
    await tester.pumpAndSettle();

    await recipeMenu(tester, 'Share');
    await tester.pumpAndSettle();
    expect(find.text('Share recipe'), findsOneWidget);
    // Two ways only, the same everywhere.
    expect(find.text('As text'), findsNothing);
    expect(find.text('As QR code'), findsOneWidget);
    await tester.tap(find.text('As file'));
    await tester.pumpAndSettle();
    final file = RecipeFile.decode(sharedFiles['pasta-e-fagioli.snj']!);
    expect(file.recipes.single['title'], 'Pasta e fagioli');
  });

  testWidgets('a recipe travels by QR code', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    await repo.publish(await repo.save(
        null,
        const RecipeInput(title: 'Pesto', steps: ['Blend basil and oil'])));
    final random = Random(1);
    String noise(int length) => String.fromCharCodes(
        [for (var j = 0; j < length; j++) 97 + random.nextInt(26)]);
    // Random text doesn't compress: too long for one QR code, then for an
    // animated one.
    await repo.publish(await repo.save(null,
        RecipeInput(title: 'Long', steps: [for (var i = 0; i < 40; i++) noise(80)])));
    await repo.publish(await repo.save(null,
        RecipeInput(title: 'Epic', steps: [for (var i = 0; i < 120; i++) noise(1000)])));

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();

    Future<void> shareAsQr(String title) async {
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      await recipeMenu(tester, 'Share');
      await tester.pumpAndSettle();
      await tester.tap(find.text('As QR code'));
      // Encoded natively, with progress meanwhile: never settles.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> leaveQr() async {
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await shareAsQr('Pesto');
    expect(find.byType(BarcodeView), findsOneWidget);
    expect(find.textContaining('Recipes → Import'), findsOneWidget);
    expect(find.textContaining('An animated code'), findsNothing);
    expect(find.text('Include photos'), findsNothing, reason: 'none to add');
    await leaveQr();

    await shareAsQr('Long');
    expect(find.byType(BarcodeView), findsOneWidget);
    expect(find.textContaining('An animated code'), findsOneWidget);
    await leaveQr();

    await shareAsQr('Epic');
    expect(find.text('Too large for a QR code'), findsOneWidget);
    await tester.tap(find.widgetWithText(SnackBarAction, 'Share file'));
    await tester.pumpAndSettle();
    expect(sharedFiles.keys, ['epic.snj']);
    await tester.pageBack();
    await tester.pumpAndSettle();

    Future<void> scan(ScannedQr? code) async {
      scanned = code;
      await tester.tap(find.byTooltip('Import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan QR code'));
      await tester.pumpAndSettle();
    }

    final bytes = RecipeFile(RecipeFileKind.recipes, {
      'recipes': [
        {'title': 'Gazpacho', 'steps': ['Blend']},
      ],
    }).encode();
    await scan((text: '', bytes: bytes));
    expect(find.byType(RecipeDetailPage), findsOneWidget);
    expect(find.text('Gazpacho'), findsWidgets);
    final gazpacho = (await db.select(db.recipes).get())
        .singleWhere((r) => r.title == 'Gazpacho');
    expect(gazpacho.isDraft, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await scan(textQr('hello'));
    expect(find.text('This QR code holds no recipe or shopping list'),
        findsOneWidget);
  });

  testWidgets('a QR code can carry the reduced cover', (tester) async {
    final storage = PhotoStorage(tmp);
    final repo = RecipeRepository(db, storage);
    await tester.runAsync(() async {
      // Colored squares: a blank image would shrink to almost nothing.
      final random = Random(1);
      final image = img.Image(width: 1200, height: 900);
      for (var y = 0; y < 900; y += 100) {
        for (var x = 0; x < 1200; x += 100) {
          img.fillRect(image, x1: x, y1: y, x2: x + 99, y2: y + 99,
              color: img.ColorRgb8(random.nextInt(256), random.nextInt(256),
                  random.nextInt(256)));
        }
      }
      final picked = File('${tmp.path}/picked.jpg')
        ..writeAsBytesSync(img.encodeJpg(image));
      final photo = await storage.import(picked.path);
      await repo.publish(await repo.save(
          null,
          RecipeInput(
              title: 'Pesto', steps: const ['Blend'], photos: [photo])));
    });

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesto'));
    await tester.pumpAndSettle();
    await recipeMenu(tester, 'Share');
    await tester.pumpAndSettle();
    await tester.tap(find.text('As QR code'));
    await tester.pump();
    // The cover is read and shrunk for real (file IO, an isolate): each
    // step completes in runAsync and goes on at the next pump.
    bool loading() =>
        find.text('Include photos').evaluate().isEmpty ||
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
    for (var i = 0; i < 50 && loading(); i++) {
      await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));

    SwitchListTile photos() =>
        tester.widget(find.widgetWithText(SwitchListTile, 'Include photos'));
    expect(photos().value, isTrue);
    expect(find.textContaining('An animated code'), findsOneWidget,
        reason: 'a photo needs more than one code');
    await tester.tap(find.text('Include photos'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(photos().value, isFalse);
    expect(find.textContaining('An animated code'), findsNothing);
    expect(find.byType(BarcodeView), findsOneWidget);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('share several selected recipes', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    for (final title in ['Pesto', 'Soup']) {
      await repo.publish(
          await repo.save(null, RecipeInput(title: title, steps: ['Cook'])));
    }

    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Pesto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soup'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(find.text('Share 2 recipes'), findsOneWidget);
    expect(find.text('As QR code'), findsOneWidget);
    await tester.tap(find.text('As file'));
    await tester.pumpAndSettle();
    final file = RecipeFile.decode(sharedFiles['recipes.snj']!);
    expect(file.recipes.map((r) => r['title']), ['Pesto', 'Soup']);
  });

  testWidgets('share a whole collection and a whole tag', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final labels = LabelRepository(db);
    final collection = (await labels.create(LabelKind.collection, 'Pasta'))!;
    final ids = <int>[];
    for (final title in ['Pesto', 'Carbonara']) {
      final id = await repo.save(null,
          RecipeInput(title: title, steps: const ['Cook'], tags: ['Quick']));
      await repo.publish(id);
      ids.add(id);
    }
    // Drafts are left out.
    await repo.save(null, const RecipeInput(title: 'Draft', tags: ['Quick']));
    await CollectionRepository(db).add(collection, ids);

    await pumpApp(tester);
    await tester.tap(find.text('Pasta'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share collection'));
    await tester.pumpAndSettle();
    expect(find.text('Share 2 recipes'), findsOneWidget);
    await tester.tap(find.text('As file'));
    await tester.pumpAndSettle();
    var file = RecipeFile.decode(sharedFiles.remove('pasta.snj')!);
    expect(file.recipes.map((r) => r['title']), ['Pesto', 'Carbonara'],
        reason: 'in the collection order');
    expect(file.collections.single.name, 'Pasta');
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Several collections in one file.
    final soups = (await labels.create(LabelKind.collection, 'Soups'))!;
    final soup = await repo.save(
        null, const RecipeInput(title: 'Minestrone', steps: ['Cook']));
    await repo.publish(soup);
    await CollectionRepository(db).add(soups, [soup]);
    // Collections are shared from their page or a long-press selection,
    // not from the labels screen.
    await tester.tap(find.byTooltip('Tags and collections'));
    await tester.pumpAndSettle();
    expect(find.text('Share collections'), findsNothing);
    expect(find.byTooltip('Share collection'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Pasta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soups'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(find.text('Share 3 recipes'), findsOneWidget);
    await tester.tap(find.text('As file'));
    await tester.pumpAndSettle();
    // Newer collections come first.
    file = RecipeFile.decode(sharedFiles.remove('soups-pasta.snj')!);
    expect(file.collections.map((c) => c.name), ['Soups', 'Pasta']);
    expect(file.recipes, hasLength(3));

    await tester.tap(find.byTooltip('Tags and collections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tags'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share recipes with this tag'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('As file'));
    await tester.pumpAndSettle();
    file = RecipeFile.decode(sharedFiles['quick.snj']!);
    expect(file.recipes.map((r) => r['title']), ['Carbonara', 'Pesto']);
  });

  testWidgets('import a recipe file, then the same file again',
      (tester) async {
    pickedFile = RecipeFile(RecipeFileKind.recipes, {
      'recipes': [
        {
          'title': 'Tiramisu',
          'steps': ['Layer'],
        },
      ],
    }).encode();
    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('From a file'));
    await tester.pumpAndSettle();

    // Nothing to ask: it's published and opens right away.
    expect(find.text('Imported: 1 new, 0 updated, 0 unchanged'),
        findsOneWidget);
    expect(find.widgetWithText(RecipeDetailPage, 'Tiramisu'), findsOneWidget);
    final [recipe] = await db.select(db.recipes).get();
    expect(recipe.isDraft, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // The same recipe again asks how.
    await tester.tap(find.byTooltip('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('From a file'));
    await tester.pumpAndSettle();
    expect(find.text('How do you want to import?'), findsOneWidget);
    expect(find.textContaining('1 is already in your recipes'),
        findsOneWidget);
    await tester.tap(find.text('Add as copies'));
    await tester.pumpAndSettle();
    expect(find.text('Imported: 1 new, 0 updated, 0 unchanged'),
        findsOneWidget);
    expect(await db.select(db.recipes).get(), hasLength(2));
    await tester.pageBack();
    await tester.pumpAndSettle();

    pickedFile = Uint8List.fromList('nonsense'.codeUnits);
    await tester.tap(find.byTooltip('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('From a file'));
    await tester.pumpAndSettle();
    expect(find.text("This file can't be read"), findsOneWidget);
  });

  testWidgets('home remembers searches and opened recipes', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    for (final title in ['Carbonara', 'Pesto', 'Minestrone']) {
      await repo.publish(await repo.save(
          null, RecipeInput(title: title, steps: const ['Cook'])));
    }
    // Drafts are never in the history.
    final draft = await repo.save(null, const RecipeInput(title: 'Idea'));
    await repo.markOpened(draft);

    await pumpApp(tester);
    expect(find.text('Recently opened'), findsNothing);
    expect(find.text('Recent searches'), findsNothing);

    // Opening a search result remembers the search and the recipe.
    await tester.enterText(find.byType(SearchBar), 'carb');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carbonara'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    // Submitting from the keyboard remembers it too.
    await tester.enterText(find.byType(SearchBar), 'pes');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    // Emptying the focused field shows them, newest first.
    await tester.enterText(find.byType(SearchBar), '');
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsOneWidget);
    expect(tester.getTopLeft(find.text('pes')).dy,
        lessThan(tester.getTopLeft(find.text('carb')).dy));
    await tester.tap(find.byTooltip('Remove').first);
    await tester.pumpAndSettle();
    expect(find.text('pes'), findsNothing);
    await tester.tap(find.text('carb'));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsNothing);
    expect(find.text('Pesto'), findsNothing, reason: 'searching "carb"');
    expect(find.text('Carbonara'), findsOneWidget);

    // Back to Home without filters: the recipe opened lately.
    await tester.tap(find.text('Clear filters').first);
    await tester.pumpAndSettle();
    expect(find.text('Recently opened'), findsOneWidget);
    await tester.tap(find.text('Minestrone'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    final recent = find.ancestor(
        of: find.text('Recently opened'), matching: find.byType(Column)).first;
    double left(String title) => tester
        .getTopLeft(find.descendant(of: recent, matching: find.text(title)))
        .dx;
    expect(left('Minestrone'), lessThan(left('Carbonara')),
        reason: 'newest first');
    expect(find.descendant(of: recent, matching: find.text('Pesto')),
        findsNothing, reason: 'never opened');
    expect(find.descendant(of: recent, matching: find.text('Idea')),
        findsNothing);

    await tester.tap(find.descendant(of: recent, matching: find.text('Clear')));
    await tester.pumpAndSettle();
    expect(find.text('Recently opened'), findsNothing);
  });

  testWidgets('home shows recipes for the current season first',
      (tester) async {
    final now = seasonFor(DateTime.now());
    final other = Season.values.firstWhere((s) => s != now);
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    for (final (title, seasons) in [
      ('In season', {now}),
      ('Any time', Season.values.toSet()),
      ('Out of season', {other}),
      ('No season', <Season>{}),
    ]) {
      await repo.publish(await repo.save(null,
          RecipeInput(title: title, steps: const ['Cook'], seasons: seasons)));
    }
    // Drafts are never suggested.
    await repo.save(null, RecipeInput(title: 'Draft', seasons: {now}));

    double top(String text) => tester.getTopLeft(find.text(text)).dy;

    await pumpApp(tester);
    // In season, then good all year, then everything else.
    expect(top('In season'), lessThan(top('Good all year')));
    expect(top('Good all year'), lessThan(top('Any time')));
    expect(top('Any time'), lessThan(top('Other recipes')));
    expect(top('Other recipes'), lessThan(top('No season')));
    expect(top('Other recipes'), lessThan(top('Out of season')));
    expect(find.text('Draft'), findsNothing);

    // The other hemisphere has the opposite season.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hemisphere'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Southern'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(top('Any time'), lessThan(top('Other recipes')));
    expect(top('Other recipes'), lessThan(top('In season')));
  });

  testWidgets('settings switch the language', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Italiano'));
    await tester.pumpAndSettle();
    expect(find.text('Impostazioni'), findsOneWidget);
    expect(find.text('Lingua'), findsOneWidget);
  });

  testWidgets('export and import the library from settings', (tester) async {
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final id = await repo.save(
        null, const RecipeInput(title: 'Pesto', steps: ['Blend']));
    await repo.publish(id);

    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Backup'), findsOneWidget);
    await tester.tap(find.text('Back up library'));
    await tester.pumpAndSettle();
    final MapEntry(key: name, value: backup) = sharedFiles.entries.single;
    expect(name, startsWith('recipes-library-'));
    expect(name, endsWith('.snjbackup'));

    await repo.save(null, const RecipeInput(title: 'Made later'));
    pickedFile = backup;
    await tester.tap(find.text('Restore a backup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Library backup with 1 recipe'), findsOneWidget);
    await tester.tap(find.text('Replace'));
    await tester.pumpAndSettle();
    expect(find.text('Replace your library?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Replace'));
    // Restoring touches the photo folder, which is real file IO.
    for (var i = 0; i < 100 && find.text('Library restored').evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Library restored'), findsOneWidget);
    expect((await db.select(db.recipes).get()).map((r) => r.title), ['Pesto']);

    // Merging the backup back changes nothing.
    await tester.tap(find.text('Restore a backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Merge'));
    for (var i = 0;
        i < 100 && find.textContaining('Imported:').evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Imported: 0 new, 0 updated, 1 unchanged'),
        findsOneWidget);
    expect((await db.select(db.recipes).get()).map((r) => r.title), ['Pesto']);
  });

  testWidgets('import a recipe from a link as a draft', (tester) async {
    pages['https://example.com/news'] = http.Response('<p>News</p>', 200);
    pages['https://example.com/pesto'] = http.Response('''
<script type="application/ld+json">
{"@type": "Recipe", "name": "Pesto", "recipeYield": "4",
 "recipeIngredient": ["50 g basil", "Salt to taste"],
 "recipeInstructions": ["Blend everything."]}
</script>''', 200);
    await pumpApp(tester);
    await tester.tap(find.text('Recipes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('From a link'));
    await tester.pumpAndSettle();

    Future<void> submit(String link) async {
      await tester.enterText(find.byType(TextField), link);
      await tester.tap(find.widgetWithText(FilledButton, 'Import'));
      await tester.pumpAndSettle();
    }

    await submit('not a link');
    expect(find.text('Enter a web address'), findsOneWidget);
    await submit('example.com/missing');
    expect(find.textContaining("Couldn't load this page"), findsOneWidget);
    await submit('example.com/news');
    expect(find.text('No recipe found on this page'), findsOneWidget);

    await submit('example.com/pesto');
    expect(find.text('Imported as a draft. Check it before saving it as a recipe.'),
        findsOneWidget);
    expect(find.widgetWithText(TextField, 'Pesto'), findsOneWidget);
    final [recipe] = await db.select(db.recipes).get();
    expect(recipe.isDraft, isTrue);
    expect(recipe.source, 'https://example.com/pesto');
    expect(recipe.servings, 4);
  });

  testWidgets('files opened with the app are imported', (tester) async {
    await pumpApp(tester);
    incoming.add(RecipeFile(RecipeFileKind.recipes, {
      'recipes': [
        {'title': 'Focaccia', 'steps': ['Bake']},
      ],
    }).encode());
    await tester.pumpAndSettle();
    expect(find.text('Imported: 1 new, 0 updated, 0 unchanged'),
        findsOneWidget);
    expect(find.widgetWithText(RecipeDetailPage, 'Focaccia'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // A library export asks how, and before replacing everything.
    final repo = RecipeRepository(db, PhotoStorage(tmp));
    final backup = await LibraryBackup(db, PhotoStorage(tmp), SettingsStorage())
        .export();
    await repo.save(null, const RecipeInput(title: 'Made later'));
    incoming.add(backup);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace'));
    await tester.pumpAndSettle();
    expect(find.text('Replace your library?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await db.select(db.recipes).get(), hasLength(2));

    incoming.add(Uint8List.fromList([1, 2, 3]));
    await tester.pumpAndSettle();
    expect(find.text("This file can't be read"), findsOneWidget);
  });
}

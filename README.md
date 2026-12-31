# Senja

Senja is a local-first mobile app (Flutter) to store, organize, search and share your recipes. No accounts, no cloud, no tracking.

## Install (Android)

Signed APKs are attached to each [GitHub release](https://github.com/MondoKonzu/senja-cooking/releases), one per CPU type: `arm64-v8a` fits almost every recent phone.

To get updates automatically, add the app to [Obtainium](https://github.com/ImranR98/Obtainium) with this repository's URL, `https://github.com/MondoKonzu/senja-cooking`.

## Principles

- **Fully local**: no authentication, no sync, no backend. All data lives on the device.
- **Essentials only**: every feature must earn its place. When in doubt, leave it out.
- **Works offline, always**: the only optional network use is importing a recipe from a link (see [Open questions](#open-questions)).

## Key features

### 1. Recipe management (CRUD)
- Create, view, edit and delete recipes.
- Fields: title, description, ingredients, tools (e.g. a 24 cm cake tin, a wok), steps, servings, duration, notes, source (URL or free text), photos, tags, season.
- **Duration** is stored with every recipe as minutes: preparation, cooking and total (total is computed unless overridden). Shown in lists and usable as a filter.
- **Ingredients** are stored as individual structured entries (quantity, unit, name, optional note such as "finely chopped"), not as free text, so they can be searched, matched and added to the shopping list.
- Delete asks for confirmation (optionally with undo).

### 2. Photos
- Attach one or more photos to a recipe, from camera or gallery.
- One photo is the cover image shown in lists.
- Photos are copied into app storage so they survive gallery changes.

### 3. Collections and tags
- **Collections**: user-defined groups (e.g. "Christmas", "Weeknight dinners") that work like playlists. A collection is created on its own, then recipes are added to it without editing the recipe: from the recipe detail page ("Add to collection", pick one or more) or by multi-selecting recipes in the list (long press). A recipe can belong to many collections. Only published recipes can be added. Collections are not edited in the recipe editor.
- Collections appear as a strip at the top of the Home tab, in the user's order (new ones first); each opens its own page, where recipes can be removed and the collection renamed, recolored or deleted.
- Long-pressing collections on Home (or on the collections page) selects them, to rename (one at a time), recolor, share or delete them together.
- "See all" opens a page with every collection, where they're reordered by dragging; Home follows that order.
- Each collection has a color for its tile: any color, from quick picks, sliders or a hex code (automatic until chosen).
- Recipes in a collection can be sorted alphabetically, in a manual order (drag to reorder; newly added recipes go to the top), or by how often they were opened (an on-device open counter, never sent anywhere).
- **Tags**: free-form labels (e.g. "vegetarian", "quick", "dessert").
- Create, rename and delete both. Deleting a collection or tag never deletes recipes.

### 4. Search and filter
- Full-text search across title, ingredients and tags.
- Filter by tag, collection, season, total time and favorites.
- Filters can be combined with search.

### 4b. History
- Recent searches: the last 10 searches (remembered when submitted or when a result is opened) show under the empty search bar while it's focused; tap one to search again, remove one, or clear them all.
- Recently opened: a strip on Home with the last 10 published recipes opened, newest first, with a clear button.
- Both stay on the device (recent searches are saved with the settings, so they're in library backups; so is the open history).

### 5. Seasonal suggestions
- Home screen shows recipes suited to the current season first, then the ones good all year, then all the other recipes.
- Each recipe can be marked with one or more seasons (or "all year").
- Season is derived from the device date (hemisphere configurable in settings).

### 6. Sharing
- Share one or many recipes, a whole collection (from its page), several collections (long-press selection on Home or "See all"), or every recipe with a tag (labels screen).
- Everything in the app is shared in exactly two ways, with the same sheet everywhere, and no others (no plain text):
  - **File** (`.snj`, photos included, compressed losslessly; not a zip, so other apps don't unpack it and its photos don't show up in the gallery): can be re-imported by this app. Shared collections keep their name, order and sort mode.
  - **QR code**: the recipe file shown on screen for another phone to scan with Senja (Recipes tab → Import → Scan QR code), which imports it like a file (a single recipe opens). Up to 1200 bytes it is one code; past that an animated one, a sequence of codes in a loop that the scanner collects with a progress bar (a fountain code, so missed frames don't matter; about 64 KB at most, 20–30 seconds). "Include photos" adds each recipe's cover reduced to 400 px (about 25 KB each); original photos only travel in the file. Anything larger is offered as a file instead.
- Import: the Recipes and Shopping tabs have the same Import menu (Scan QR code, From a file; Recipes also From a link), plus "Open with" on Android. One flow handles every file and code, whatever it holds: recipes, a shopping list or a library backup.
- Each recipe has a hidden stable id that travels in files, so a recipe imported again is recognized (older files and other people's recipes fall back to the same title).
- Library backups, collections, and files with recipes already in the app ask how to import:
  - **Add as copies**: everything is added as new; collections and shopping lists whose name is taken get "(imported)".
  - **Merge**: new recipes are added, identical ones left alone; a recipe that differs from yours is added as "Title (imported)". Collections with the same name get the new recipes at the end, shopping lists with the same name the unchecked items. Settings stay.
  - **Replace**: matching recipes and same-named collections are overwritten by the file's (favorites and open counts kept). For a library backup, everything in the app is replaced, settings included, after a confirmation.
- Other files import straight away, and a single recipe opens.

### 7. Import from link (nice to have)
- Paste a URL and pre-fill a new recipe from the page's structured data (schema.org `Recipe` / JSON-LD).
- Preparation words move from the ingredient name to its note ("2 finely chopped onions" becomes onions, note "finely chopped"; "cipolla tritata" becomes cipolla, note "tritata"), so the same ingredient has the same name across recipes, in "What can I cook?" and the shopping list. Words that name another product stay ("ground beef", "pomodori pelati").
- The user can review and edit before saving.
- This is the single feature that needs internet access.

### 8. Search by ingredients you have ("What can I cook?")
- The user ticks the ingredients they have at home in an alphabetical list of every ingredient used in their recipes (with letter headings; typing only narrows it, since the page searches recipes and nothing typed is added). Ingredients share one row with the shortest ingredient they contain, ignoring preparation and size words ("zenzero fresco" under "zenzero", "farina di mandorle" under "farina"), with the variants written under it; ticking the row covers all of them, as the matching does. The missing-ingredients option is set on the same screen, then the user taps "Show N recipes". "Edit ingredients" goes back to the list.
- Results are ranked by how many of the recipe's ingredients are covered (e.g. "7 of 8 ingredients").
- Each result shows which ingredients are missing, with a one-tap action to add them to the shopping list.
- Option to show only recipes with everything available, or allow up to N missing ingredients.
- Matching uses a normalized ingredient name (case, plurals, accents ignored) so "Tomatoes" matches "tomato".
- Basic staples (salt, pepper, water, oil) can be ignored in the matching.

### 9. Shopping list (shareable)
- An in-app list of ingredients to buy.
- Add items from a recipe (all or selected ingredients, optionally scaled to servings), from the "missing ingredients" of a search, or manually. A typed item takes its amount before or after the name ("500 g flour", "flour 500 g", "aglio 2 spicchi"), and the field shows how it reads before adding.
- Check items off, edit, delete, and clear checked items.
- Identical ingredients (same normalized name) are merged: quantities are summed and compatible units converted (g/kg, ml/cl/dl/l); plain counts merge with counts; other units (spoons, pinch) merge only with the same unit. Items without a quantity merge with any entry of the same name.
- Share the list, with the same two ways as recipes: as a Markdown file (`.md`, a task list: `- [ ] 500 g flour`, checked items as `- [x]`; it also opens in notes apps), or as a QR code (the same Markdown text) for another phone to scan with Senja (Shopping or Recipes tab → Import → Scan QR code), which proposes a new list like a file import; any camera app shows it as text. A longer list (over 1200 bytes) becomes an animated QR code, like recipes; the camera apps can't read that one. Scanning runs on the device (zxing), without network or Google services.
- Import such a file (Shopping tab → Import, any import entry point, or "Open with" on Android): the "Add to shopping list" sheet proposes a new list named after the file's heading, or adds the items to an existing list (merging like any other addition). Checked items stay checked. Any Markdown or text list reads (`-`, `*`, `+`, `1.`, `[ ]`); other lines are skipped.
- Several named lists (e.g. "Weekend", "Christmas dinner"); when adding items the user picks the list.

### 10. Drafts
- Any recipe can be saved as a draft, even when incomplete: only a title is required. Nothing is written until a title is entered.
- Leaving the editor with content but no title asks "Add a title to keep this draft" (add title / discard).
- Many drafts can exist at the same time.
- Drafts are saved automatically while editing, so nothing is lost if the app is closed.
- Drafts have their own section and are excluded from search, suggestions and sharing until published.
- The editor's Save button asks whether to save as a draft or as a recipe. Saving as a recipe (publishing) runs minimal validation (title and at least one ingredient or step). A published recipe can be moved back to the drafts the same way; it keeps its collections and reappears in them once saved as a recipe again.
- Recipes imported from a link open as drafts to be reviewed first. Recipes imported from a file keep the file's state: shared recipes are published (unless they fail the publish validation), a backup's drafts stay drafts.
- No limit and no automatic deletion. Drafts untouched for 60 days get a "stale" badge with a quick delete action.

### 11. Library backup
- Settings → Backup → "Back up library": one `.snjbackup` file with all recipes (drafts included), photos, tags, collections, shopping lists and settings, sent through the share sheet.
- "Restore a backup" takes such a file (or any recipe file, older `.json` and `.zip` ones included) through the same import flow as shared files, with the add as copies / merge / replace choice. It reuses the recipe file format from sharing.
- Manual only: no automatic or cloud backup.

### 12. Settings
- Hemisphere (for seasonal suggestions), language (system, Italian, English), library export and import.

### 13. Tutorial
- A few welcome pages (what each tab does, sharing and backup) open on the first launch, can be skipped, and are always available from Settings → Guide.

## Non-goals

- User accounts, cloud sync or backup service
- Social features (comments, ratings, public feed)
- Meal planning (possible future work)
- Barcode scanning, supermarket integrations, price tracking
- Ads or analytics

## Suggested technical approach

| Area | Proposal |
| --- | --- |
| Platforms | Android and iOS |
| Storage | SQLite (e.g. `drift`) for data, app documents folder for photos |
| State management | Riverpod (or Bloc, to be decided) |
| Sharing | `share_plus` |
| Link import | `http` + JSON-LD parsing, isolated behind one service so it can be removed |
| Localization | Italian and English from the start (`intl`) |

## Data model (draft)

- **Recipe**: id, title, description, servings, prepMinutes, cookMinutes, totalMinutesOverride (total = prep + cook unless set), notes, source, seasons, isFavorite, isDraft, openCount, createdAt, updatedAt
- **Ingredient**: id, recipeId, quantity, unit, name, normalizedName, note, position
- **Step**: id, recipeId, body, position
- **RecipeTool**: id, recipeId, name, position
- **Photo**: id, recipeId, path, isCover, position
- **Tag**: id, name (many-to-many with Recipe via RecipeTag)
- **Collection**: id, name, sortMode (alphabetical, manual, most opened) (many-to-many with Recipe via RecipeCollection: recipeId, collectionId, position)
- **ShoppingList**: id, name, createdAt
- **ShoppingItem**: id, listId, name, normalizedName, quantity, unit, isChecked, sourceRecipeId (optional), position

## MVP scope

1. Recipe CRUD with structured ingredients, duration and photos
2. Drafts (autosave, multiple drafts)
3. Tags and collections
4. Search and filters
5. Search by available ingredients
6. Shopping list with sharing
7. Recipe sharing (text first, then file)
8. Seasonal suggestions and settings
9. Library backup
10. Import from link

## Open questions

- [x] "No online" vs. import from link: is a one-off network request for importing acceptable? → Yes, only for link import.
- [x] Which languages must the app support? → Italian and English.
- [x] Should there be a local backup/export of the whole library (to move to a new phone)? → Yes, manual export/import from settings (see Library backup).
- [x] Unit system: metric only, or metric and imperial with conversion? → Metric only (plus counts and spoons as plain units).
- [x] Should recipes be scalable by servings? → Yes. Quantities are numeric; "to taste" ingredients have no quantity.
- [x] "In-app list of ingredients": is this a shopping list, a pantry (ingredients you currently have, reused for "What can I cook?"), or both? → Shopping list only; "What can I cook?" ingredients are picked per search (pantry may come later).
- [x] One shopping list or several named lists? → Several named lists.
- [x] Should the shopping list merge quantities (2 eggs + 3 eggs = 5 eggs) and convert units, or just group by name? → Merge and convert compatible units.
- [x] Should a shared shopping list be re-importable by another copy of the app, or is plain text enough? → Re-importable as Markdown (a `.md` task list, readable in any notes app); was plain text only until December 2026.
- [x] Drafts: any limit or automatic cleanup of old drafts? → No limit or auto-delete; drafts untouched for 60 days get a "stale" badge with quick delete.

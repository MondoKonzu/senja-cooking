<div align="center">

<img src="assets/icon/icon.png" width="96" alt="Senja icon">

# Senja

**Your recipes, on your phone and nowhere else.**

You don't need an account, nothing goes to the cloud and nothing is tracked.<br>
Write your recipes, find them again, cook with what you have at home and share them with friends.

[![Latest release](https://img.shields.io/github/v/release/MondoKonzu/senja-cooking?label=release&color=1D5A5A)](https://github.com/MondoKonzu/senja-cooking/releases/latest)
![Android 7.0+](https://img.shields.io/badge/Android-7.0%2B-F59100)
![Italian and English](https://img.shields.io/badge/languages-Italian%20%C2%B7%20English-1D5A5A)

[<img src="https://raw.githubusercontent.com/ImranR98/Obtainium/main/assets/graphics/badge_obtainium.png" height="54" alt="Get it on Obtainium">](#install-with-obtainium-recommended)

</div>

## A quick tour

The screenshots follow your system's light or dark theme, as the app does.

<table>
<tr>
<td width="50%" valign="middle">

### Find the right recipe

Home shows the recipes for the season you're in first: winter soups in December, salads in July.

- **Search** by title, ingredient or tag, and filter by favorites, season, time or collection.
- **Collections** group recipes like playlists ("Christmas", "Weeknight dinners"), each with its own color and order.
- **Recently opened** brings back the recipes you were just looking at.

</td>
<td width="50%" align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/home_dark.png">
  <img src="docs/screenshots/home_light.png" width="260" alt="Home: search, collections, recently opened and seasonal recipes">
</picture>
</td>
</tr>
<tr>
<td width="50%" align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/recipe_dark.png">
  <img src="docs/screenshots/recipe_light.png" width="260" alt="A recipe with its times, seasons, tags and ingredients">
</picture>
</td>
<td width="50%" valign="middle">

### Your recipes, your way

- Ingredients with amounts and notes, the tools you need, steps, preparation and cooking time, the source, photos, tags and seasons.
- **Change the servings** and every amount follows.
- **Drafts**: start a recipe and finish it later. It saves as you type, and a draft stays private until you publish it.
- **Import from a link**: paste the address of a recipe web page and Senja fills in a draft for you to check. This is the only feature that uses the internet.

</td>
</tr>
<tr>
<td width="50%" valign="middle">

### What can I cook?

Tick the ingredients you have at home, and Senja lists what you can make right now, then the recipes that are only missing a few.

- Each recipe shows how many of its ingredients you have and which ones are missing.
- Salt, oil and water can be skipped, since you probably have them.
- One tap puts the missing ingredients on a shopping list.

</td>
<td width="50%" align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/cook_dark.png">
  <img src="docs/screenshots/cook_light.png" width="260" alt="What can I cook: recipes ranked by the ingredients you have">
</picture>
</td>
</tr>
<tr>
<td width="50%" align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/shopping_dark.png">
  <img src="docs/screenshots/shopping_light.png" width="260" alt="A shopping list with items to buy and items in the cart">
</picture>
</td>
<td width="50%" valign="middle">

### Shopping lists

- Keep as many lists as you like ("Weekend", "Christmas dinner").
- Add a recipe's ingredients, scaled to your servings, or type an item with its amount: "flour 500 g".
- The same items are merged, so 200 g and 300 g of flour become 500 g.
- Tick what's in the cart and clear it when you're home.

</td>
</tr>
</table>

### And also

- **Sharing**: send recipes, collections and shopping lists as a file, or show them as a QR code that another phone scans with Senja. Shopping lists are shared as Markdown files, which notes apps can also open.
- **Backup**: save your whole library (recipes, photos, collections, lists and settings) to one file, and restore it on a new phone.
- **Light and dark theme**, Italian and English, and a short guide on the first launch.

## Install with Obtainium (recommended)

[Obtainium](https://github.com/ImranR98/Obtainium) installs apps from their GitHub releases and tells you when there's an update. Senja is not on the Play Store, so Obtainium is the easiest way to keep it up to date.

1. Install Obtainium on your phone, following the instructions on its page.
2. In Obtainium, tap **Add app**.
3. In **App source URL**, paste:
   ```
   https://github.com/MondoKonzu/senja-cooking
   ```
4. Tap **Add**, then **Install**. The first time, Android asks you to allow Obtainium to install apps: allow it.

From then on, Obtainium checks for new versions. When it finds one, tap **Update**: your recipes stay where they are.

## Install by hand

1. Open the [latest release](https://github.com/MondoKonzu/senja-cooking/releases/latest) on your phone.
2. Download `senja-X.Y.Z.apk`, where X.Y.Z is the version number.
3. Open the file and allow your browser or file manager to install apps when Android asks.

To update, install the APK of the new release over the old one in the same way.

You need Android 7.0 or newer. Each release also has a `SHA256SUMS` file, which lets you check that the APK you downloaded is the one that was published.

## Keep your recipes safe

> [!WARNING]
> **Don't uninstall Senja to fix an update problem.** Uninstalling deletes every recipe on the phone.

- **Make a backup from time to time**: Settings → Backup → Back up library. Keep the file somewhere other than the phone, for example on your computer. Settings → Backup → Restore a backup brings everything back, on this phone or on a new one.
- Install Senja only from this repository's releases. A copy from somewhere else is signed with a different key, so Android won't let it update your Senja.

import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:http/http.dart' as http;

import '../domain/recipe_input.dart';
import '../domain/web_recipe.dart';
import 'photo_storage.dart';

enum LinkImportProblem {
  /// Not an http(s) address.
  invalidLink,

  /// No connection, timeout, or an error page.
  unreachable,

  /// The page loaded but has no schema.org recipe in it.
  noRecipe,
}

class LinkImportException implements Exception {
  const LinkImportException(this.problem);

  final LinkImportProblem problem;

  @override
  String toString() => 'LinkImportException(${problem.name})';
}

/// Import from link: the only feature that uses the network, kept in this
/// one class (and [recipeFromHtml]) so it can be removed. It downloads a
/// page, reads its schema.org recipe and the first photo that loads. Saving
/// is up to the caller; imported recipes are meant to become drafts.
class LinkImporter {
  LinkImporter(this._client, this._photos);

  final http.Client _client;
  final PhotoStorage _photos;

  static const _timeout = Duration(seconds: 20);
  static const _maxPageBytes = 5 << 20;
  static const _maxPhotoBytes = 15 << 20;
  static const _maxPhotoCandidates = 3;
  static const _headers = {
    // Some sites refuse requests without a browser-like user agent.
    'User-Agent': 'Mozilla/5.0 (Linux; Android 14) RecipeApp',
    'Accept': 'text/html,application/xhtml+xml',
  };

  /// Reads "example.com/pasta" as well as full addresses.
  static Uri? parseLink(String text) {
    text = text.trim();
    if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
    if (!text.contains('://')) text = 'https://$text';
    final uri = Uri.tryParse(text);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return null;
    }
    return uri.host.contains('.') ? uri : null;
  }

  /// The recipe at [link], with its photo (if one could be downloaded)
  /// already in photo storage. Throws a [LinkImportException].
  Future<RecipeInput> fetch(String link) async {
    final uri = parseLink(link);
    if (uri == null) {
      throw const LinkImportException(LinkImportProblem.invalidLink);
    }
    final String html;
    try {
      final response =
          await _client.get(uri, headers: _headers).timeout(_timeout);
      if (response.statusCode != 200 ||
          response.bodyBytes.length > _maxPageBytes) {
        throw const LinkImportException(LinkImportProblem.unreachable);
      }
      // Pages are almost always UTF-8, whatever the header says.
      html = utf8.decode(response.bodyBytes, allowMalformed: true);
    } on LinkImportException {
      rethrow;
    } catch (e) {
      log('Could not load $uri', error: e);
      throw const LinkImportException(LinkImportProblem.unreachable);
    }
    final recipe = recipeFromHtml(html, uri);
    if (recipe == null) {
      throw const LinkImportException(LinkImportProblem.noRecipe);
    }
    final photo = await _downloadPhoto(recipe.images);
    return recipe.input.withPhotos([?photo]);
  }

  /// Stores the first image that downloads, or returns null.
  Future<String?> _downloadPhoto(List<Uri> images) async {
    for (final url in images.take(_maxPhotoCandidates)) {
      try {
        final response = await _client.get(url).timeout(_timeout);
        final extension = _imageExtension(response.headers['content-type']);
        if (response.statusCode != 200 ||
            extension == null ||
            response.bodyBytes.length > _maxPhotoBytes) {
          continue;
        }
        return await _photos.importBytes(response.bodyBytes, extension);
      } catch (e) {
        log('Could not load photo $url', error: e);
      }
    }
    return null;
  }

  /// The file extension for an image content type, or null if unsupported.
  static String? _imageExtension(String? contentType) {
    return switch ((contentType ?? '').split(';').first.trim()) {
      'image/jpeg' => '.jpg',
      'image/png' => '.png',
      'image/webp' => '.webp',
      'image/gif' => '.gif',
      _ => null,
    };
  }
}

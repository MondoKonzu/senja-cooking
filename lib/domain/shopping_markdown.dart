import 'shopping.dart';
import 'units.dart';

/// One line of a shopping list in a Markdown file.
typedef ShoppingLine = ({
  String name,
  double? quantity,
  Unit? unit,
  bool checked,
});

/// A shopping list read from Markdown. [name] is the first heading, null
/// when the file has none.
typedef ShoppingMarkdown = ({String? name, List<ShoppingLine> items});

/// Writes a list as a Markdown task list: the name as a heading, the items
/// to buy as "- [ ] 500 g flour", then the checked ones as "- [x] …".
/// [amount] writes a quantity the way the app shows it ("500 g",
/// "2 spicchi", "3"), so the file reads naturally in the user's language;
/// [parseShoppingMarkdown] reads those back.
String shoppingListMarkdown(String name, List<ShoppingLine> items,
    String Function(double quantity, Unit? unit) amount) {
  String line(ShoppingLine i) {
    final text = _oneLine(i.name);
    final q = i.quantity;
    return '- [${i.checked ? 'x' : ' '}] '
        '${q == null ? text : '${amount(q, i.unit)} $text'}';
  }

  return [
    '# ${_oneLine(name)}',
    '',
    for (final i in items) if (!i.checked) line(i),
    for (final i in items) if (i.checked) line(i),
    '',
  ].join('\n');
}

/// Reads a shopping list from Markdown or plain text: task list items
/// ("- [ ] …", "- [x] …", or a bare "[ ] …") and other list items ("- ",
/// "* ", "+ ", "1. ") are items, read like a typed entry
/// ([parseShoppingEntry], amount before or after the name). The first
/// heading before the items names the list; other lines (prose, other
/// headings, rules) are skipped, so any text without a list is not a
/// shopping list. Returns null when there are no items.
ShoppingMarkdown? parseShoppingMarkdown(String text) {
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  String? name;
  final items = <ShoppingLine>[];
  for (final raw in text.split(RegExp(r'\r\n|\r|\n'))) {
    final line = raw.trim();
    if (_rule.hasMatch(line)) continue;
    if (_heading.firstMatch(line) case final m?) {
      if (items.isEmpty && name == null && m[1]!.trim().isNotEmpty) {
        name = m[1]!.trim();
      }
      continue;
    }
    final m = _item.firstMatch(line);
    if (m == null) continue;
    final content = m[3]!.trim();
    if (content.isEmpty) continue;
    final checked = m[1] != null || m[2] != null;
    final entry = parseShoppingEntry(content);
    items.add(entry.name.isEmpty
        ? (name: content, quantity: null, unit: null, checked: checked)
        : (
            name: entry.name,
            quantity: entry.quantity,
            unit: entry.unit,
            checked: checked,
          ));
  }
  return items.isEmpty ? null : (name: name, items: items);
}

String _oneLine(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

final _heading = RegExp(r'^#{1,6}\s+(.*?)\s*#*$');

/// "---", "***", "___" and longer.
final _rule = RegExp(r'^([-*_])(\s*\1){2,}$');

/// A bullet or number with an optional checkbox (group 1 when checked), or
/// a bare checkbox (group 2 when checked), then the text (group 3).
final _item = RegExp(r'^(?:(?:[-*+]|\d+[.)])(?:\s+|$)(?:\[(?:([xX])|\s)\]\s*)?'
    r'|\[(?:([xX])|\s)\]\s*)(.*)$');

/// What a list's QR code holds: its [shoppingListMarkdown], without the
/// final newline, so any camera app shows the list as text.
String shoppingQrPayload(String markdown) => markdown.trimRight();


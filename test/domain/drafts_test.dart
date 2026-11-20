import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/drafts.dart';

void main() {
  test('a draft is stale after 60 days without edits', () {
    final now = DateTime(2026, 10, 25);
    expect(isStaleDraft(now.subtract(const Duration(days: 59)), now), isFalse);
    expect(isStaleDraft(now.subtract(const Duration(days: 60)), now), isTrue);
    expect(isStaleDraft(DateTime(2025, 1, 1), now), isTrue);
  });
}

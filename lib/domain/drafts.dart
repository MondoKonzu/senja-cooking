/// Drafts are never deleted automatically; ones untouched for this long are
/// only marked as stale, with a quick way to delete them.
const staleDraftAge = Duration(days: 60);

bool isStaleDraft(DateTime updatedAt, DateTime now) =>
    now.difference(updatedAt) >= staleDraftAge;

/// How a collection's recipes are ordered. Stored per collection by name.
enum CollectionSort {
  /// The user's own order; newly added recipes go to the top.
  manual,
  alphabetical,

  /// By how often each recipe's page was opened, most first.
  mostOpened,
}

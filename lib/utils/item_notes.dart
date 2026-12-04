/// Notes typed per item in the product sheet ("Add order notes").
///
/// The cart API has no item-level note, only the order note sent at checkout,
/// which the vendor and kitchen apps show ("Order Notes"). So an item's note is
/// kept here when the item is added, and [compose] folds the notes of the items
/// still in the cart into that order note as "Item: note" lines.
class ItemNotes {
  ItemNotes._();

  static final Map<String, String> _notes = {};

  /// Remembers [note] for [item]; an empty note removes it.
  static void add(String item, String note) {
    final key = item.trim();
    if (key.isEmpty) return;
    final text = note.trim();
    if (text.isEmpty) {
      _notes.remove(key);
    } else {
      _notes[key] = text;
    }
  }

  static void clear() => _notes.clear();

  /// [orderNote] followed by one "Item: note" line for each remembered note
  /// whose item is still in the cart ([cartNames]; all when it is unknown).
  static String compose(String orderNote, Iterable<String> cartNames) {
    final names = [
      for (final name in cartNames)
        if (name.trim().isNotEmpty) name.trim().toLowerCase(),
    ];
    bool inCart(String item) {
      if (names.isEmpty) return true;
      final key = item.toLowerCase();
      return names.any((name) => name.contains(key) || key.contains(name));
    }

    return [
      orderNote.trim(),
      for (final entry in _notes.entries)
        if (inCart(entry.key)) '${entry.key}: ${entry.value}',
    ].where((line) => line.isNotEmpty).join('\n');
  }
}

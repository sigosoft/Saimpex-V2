/// Position of the category with [id] in [categories], or 0 ("All") when none
/// is selected or the category is not in the list any more.
///
/// The categories depend on the delivery location, so after a reload the
/// selected one can sit at another position or be gone: the screens keep the
/// selected id, not only its position (CAT-02).
int selectedCategoryIndex(List<Map<String, dynamic>> categories, int? id) {
  if (id == null || id == 0) return 0;
  final index = categories.indexWhere((c) => '${c['id']}' == '$id');
  return index < 0 ? 0 : index;
}

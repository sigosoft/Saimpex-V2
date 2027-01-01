import 'package:saimpex_v2/widgets/keyboard_aware_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/network/api_constants.dart';
import '../../models/food_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/toast_helper.dart';

import '../../utils/app_fonts.dart';
import '../../utils/item_notes.dart';
import '../../utils/voice_input.dart';
import 'mic_button.dart';
import 'package:saimpex_v2/utils/selling_price.dart';

/// Group id for the item's extras; the API gives extras no option_group_id.
const int _extrasGroupId = -1;

/// Trimmed text of an item field; empty when the API sent nothing.
String _text(Object? value) => (value ?? '').toString().trim();

/// Full customize popup (opened from a card's ADD or the detail sheet).
/// Portions come from the item's `items` and option groups from `option_groups`.
Future<void> showFoodItemCustomizeSheet({
  required BuildContext context,
  required Map<String, dynamic> food,
  required Future<void> Function(
    BuildContext sheetContext, {
    required int variantId,
    required List<int> optionIds,
    required List<int> extraIds,
    required String portion,
    required int price,
    required int quantity,
    String? itemNote,
  })
  onAddToCart,
}) {
  return showKeyboardAwareSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (context) =>
        _FoodItemCustomizeSheet(food: food, onAddToCart: onAddToCart),
  );
}

List<Map<String, dynamic>> _mapsOf(dynamic raw) => raw is List
    ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

int _intOf(dynamic value) => int.tryParse('${value ?? ''}') ?? 0;

/// Leading number of a price such as 100, "100.00" or "100.00 MRU".
int _priceOf(dynamic value) {
  final match = RegExp(r'\d+(\.\d+)?').firstMatch('${value ?? ''}');
  return match == null ? 0 : double.parse(match.group(0)!).round();
}

String _localizedText(Map<String, dynamic> map, String key) {
  for (final code in [apiLanguageCode(), 'en', 'fr', 'ar']) {
    final value = map['${key}_$code']?.toString().trim() ?? '';
    if (value.isNotEmpty && value != 'null') return value;
  }
  return '';
}

int _variantPrice(Map<String, dynamic> variant) =>
    sellingPriceOf(variant['price'], variant['discount_price']).round();

String _variantLabel(Map<String, dynamic>? variant) {
  if (variant == null) return 'core_food_regular'.tr;
  final name = _localizedText(variant, 'variant_name');
  if (name.isNotEmpty) return name;
  final attribute = variant['attribute_value']?.toString().trim() ?? '';
  return attribute.isNotEmpty && attribute != 'null'
      ? attribute
      : 'core_food_regular'.tr;
}

Widget _radio({required bool selected}) {
  return Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: selected ? const Color(0xFFFF5216) : const Color(0xFFC8C2BC),
        width: 1.6,
      ),
    ),
    padding: const EdgeInsets.all(3.5),
    child: selected
        ? Container(
            decoration: const BoxDecoration(
              color: Color(0xFFFF5216),
              shape: BoxShape.circle,
            ),
          )
        : null,
  );
}

Widget _networkImage(
  String? url, {
  required double width,
  required double height,
  required BorderRadius radius,
}) {
  final fallback = Container(
    width: width,
    height: height,
    color: const Color(0xFFFFE8DC),
  );
  if (url == null || url.isEmpty) return fallback;
  return ClipRRect(
    borderRadius: radius,
    child: Image.network(
      url,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    ),
  );
}

/// Section title with a badge and a status pill on the right.
Widget _sectionHeader({
  required String title,
  required String badge,
  required String trailing,
  required bool trailingHighlight,
  bool badgeHighlight = true,
}) {
  final titleText = Text(
    title,
    maxLines: 1,
    softWrap: false,
    style: AppFonts.outfit(
      fontSize: 15,
      fontWeight: FontWeight.w800,
      color: const Color(0xFF1A1A1A),
    ),
  );
  return LayoutBuilder(
    builder: (context, constraints) {
      // Pill = text + 10px padding on each side
      final pillsWidth =
          _textWidth(badge, 11, FontWeight.w600) +
          _textWidth(trailing, 11, FontWeight.w600) +
          40;
      final fitsOneRow =
          _textWidth(title, 15, FontWeight.w800) + 10 + pillsWidth <=
          constraints.maxWidth;
      if (fitsOneRow) {
        return Row(
          children: [
            titleText,
            const SizedBox(width: 10),
            _sectionPill(badge, highlight: badgeHighlight),
            const Spacer(),
            _sectionPill(trailing, highlight: trailingHighlight),
          ],
        );
      }
      // Too long for one row: scroll sideways so the whole title stays visible
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            titleText,
            const SizedBox(width: 10),
            _sectionPill(badge, highlight: badgeHighlight),
            const SizedBox(width: 10),
            _sectionPill(trailing, highlight: trailingHighlight),
          ],
        ),
      );
    },
  );
}

Widget _sectionPill(String text, {required bool highlight}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: highlight ? const Color(0xFFFFE8EC) : const Color(0xFFE6E6E6),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: AppFonts.outfit(
        color: highlight ? const Color(0xFFE5484D) : const Color(0xFF1A1A1A),
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

Widget _portionCard({
  required String label,
  required String price,
  required bool selected,
  required String? image,
  required VoidCallback onTap,
}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? const Color(0xFFFF5216) : Colors.transparent,
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _networkImage(
            image,
            width: 42,
            height: 42,
            radius: BorderRadius.circular(10),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: AppFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  price,
                  style: AppFonts.outfit(
                    color: const Color(0xFFFF5216),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          _radio(selected: selected),
        ],
      ),
    ),
  );
}

class _FoodItemCustomizeSheet extends StatefulWidget {
  final Map<String, dynamic> food;
  final Future<void> Function(
    BuildContext sheetContext, {
    required int variantId,
    required List<int> optionIds,
    required List<int> extraIds,
    required String portion,
    required int price,
    required int quantity,
    String? itemNote,
  })
  onAddToCart;

  const _FoodItemCustomizeSheet({
    required this.food,
    required this.onAddToCart,
  });

  @override
  State<_FoodItemCustomizeSheet> createState() =>
      _FoodItemCustomizeSheetState();
}

class _FoodItemCustomizeSheetState extends State<_FoodItemCustomizeSheet> {
  int _variantIndex = 0;
  int _quantity = 1;
  // Chosen option ids, keyed by option group id
  final Map<int, Set<int>> _selectedOptions = {};
  final TextEditingController _notesController = TextEditingController();
  final VoiceInput _voice = VoiceInput();
  String _notesBase = '';

  void _dictateNote() {
    if (!_voice.listening.value) _notesBase = _notesController.text.trim();
    _voice.toggle(
      onWords: (words, isFinal) {
        if (!mounted) return;
        final text = _notesBase.isEmpty ? words : '$_notesBase $words';
        _notesController.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      },
    );
  }

  /// "Customize your quantity here": a number typed here sets the quantity,
  /// the same as the + / - buttons (and the cart's own quantity box).
  final TextEditingController _qtyController = TextEditingController();

  @override
  void dispose() {
    _voice.dispose();
    _notesController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  void _onQuantityTyped(String value) {
    final parsed = int.tryParse(value.trim());
    // An empty or zero box keeps the current quantity (at least 1).
    if (parsed == null || parsed < 1 || parsed == _quantity) return;
    setState(() => _quantity = parsed);
  }

  /// Moves the quantity with the buttons and keeps a typed number in step.
  void _setQuantity(int value) {
    final next = value < 1 ? 1 : value;
    setState(() => _quantity = next);
    if (_qtyController.text.trim().isNotEmpty) {
      final text = '$next';
      _qtyController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  Map<String, dynamic> get _raw {
    final raw = widget.food['raw'];
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  List<Map<String, dynamic>> get _variants => _mapsOf(_raw['items']);

  /// Option groups from the API, then the item's extras as one more group.
  List<Map<String, dynamic>> get _optionGroups => [
    for (final group in _mapsOf(_raw['option_groups'])) _withIds(group),
    ?_extrasGroup,
  ];

  /// Option groups and options come as `id` in the list response, but the
  /// selection code reads `option_group_id` / `option_id`. Without these keys
  /// every option reads as id 0, so picking one looks like picking them all.
  Map<String, dynamic> _withIds(Map<String, dynamic> group) => {
    ...group,
    'option_group_id': group['option_group_id'] ?? group['id'],
    'options': [
      for (final option in _mapsOf(group['options']))
        {...option, 'option_id': option['option_id'] ?? option['id']},
    ],
  };

  /// The API `extras` block shaped like an option group, so it reuses the
  /// same selection, pricing and rendering as the other groups.
  Map<String, dynamic>? get _extrasGroup {
    final extras = _raw['extras'];
    if (extras is! Map) return null;
    final items = _mapsOf(extras['items']);
    if (items.isEmpty) return null;
    return {
      'option_group_id': _extrasGroupId,
      'name': 'core_food_add_extras'.tr,
      'selection_requirement': 'optional',
      'min_selections': 0,
      'max_selections': extras['max_selections'] ?? 0,
      'options': [
        for (final item in items)
          {
            'option_id': item['id'],
            'name': item['name'],
            'additional_price': item['additional_price'],
            'image': item['image'],
          },
      ],
    };
  }

  Map<String, dynamic>? get _selectedVariant {
    final variants = _variants;
    if (variants.isEmpty) return null;
    return variants[_variantIndex.clamp(0, variants.length - 1)];
  }

  Set<int> _chosen(Map<String, dynamic> group) =>
      _selectedOptions[_intOf(group['option_group_id'])] ?? <int>{};

  int get _unitPrice {
    final variant = _selectedVariant;
    var total = variant == null
        ? _priceOf(widget.food['price'])
        : _variantPrice(variant);
    for (final group in _optionGroups) {
      final chosen = _chosen(group);
      for (final option in _mapsOf(group['options'])) {
        if (chosen.contains(_intOf(option['option_id']))) {
          total += _priceOf(option['additional_price']);
        }
      }
    }
    return total;
  }

  Map<String, dynamic>? _missingRequiredGroup() {
    for (final group in _optionGroups) {
      final min = _intOf(group['min_selections']);
      if (min > 0 && _chosen(group).length < min) return group;
    }
    return null;
  }

  void _toggleOption(Map<String, dynamic> group, int optionId) {
    final groupId = _intOf(group['option_group_id']);
    final max = _intOf(group['max_selections']);
    final chosen = {..._chosen(group)};
    setState(() {
      if (max == 1) {
        _selectedOptions[groupId] = {optionId};
      } else if (chosen.remove(optionId)) {
        _selectedOptions[groupId] = chosen;
      } else if (max <= 0 || chosen.length < max) {
        chosen.add(optionId);
        _selectedOptions[groupId] = chosen;
      }
    });
  }

  /// Portions follow the item's own stock (has_stock, then stock).
  bool _variantInStock(Map<String, dynamic> variant) =>
      FoodRepository.itemInStock(_raw);

  String _variantPriceLabel(Map<String, dynamic> variant) =>
      _variantInStock(variant)
      ? 'mru'.trParams({'amount': '${_variantPrice(variant)}'})
      : 'core_food_out_of_stock'.tr;

  void _selectVariant(int index) {
    if (!_variantInStock(_variants[index])) {
      showAppToast('core_food_portion_out_of_stock'.tr);
      return;
    }
    setState(() => _variantIndex = index);
  }

  @override
  void initState() {
    super.initState();
    // Start on the first portion that can be ordered
    final index = _variants.indexWhere(_variantInStock);
    if (index > 0) _variantIndex = index;
  }

  /// True while the add request runs: the button shows a spinner and a
  /// second tap is ignored.
  bool _adding = false;

  Future<void> _addToCart() async {
    if (_adding) return;
    final selected = _selectedVariant;
    if (selected != null && !_variantInStock(selected)) {
      showAppToast('core_food_portion_out_of_stock'.tr);
      return;
    }
    final missing = _missingRequiredGroup();
    if (missing != null) {
      showAppToast(
        'core_food_please_choose'.trParams({
          'name': '${missing['name'] ?? 'core_food_an_option'.tr}',
        }),
      );
      return;
    }
    // Option groups and extras are sent under different keys (option_ids / extra_ids)
    final optionIds = [
      for (final group in _optionGroups)
        if (_intOf(group['option_group_id']) != _extrasGroupId)
          ..._chosen(group),
    ];
    final extraIds = [
      for (final group in _optionGroups)
        if (_intOf(group['option_group_id']) == _extrasGroupId)
          ..._chosen(group),
    ];
    // The note goes to the vendor and kitchen with the order (ItemNotes).
    ItemNotes.add(
      '${widget.food['title'] ?? widget.food['name'] ?? ''}',
      _notesController.text,
    );
    setState(() => _adding = true);
    try {
      await widget.onAddToCart(
        context,
        variantId: _intOf(_selectedVariant?['item_id']),
        optionIds: optionIds,
        extraIds: extraIds,
        portion: _variantLabel(_selectedVariant),
        price: _unitPrice,
        quantity: _quantity,
        // "Add Order Notes" for this dish, for the kitchen and the vendor
        // (BUG-002, backend #192).
        itemNote: _notesController.text.trim(),
      );
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  /// A portion's own photo only; no photo means the plain placeholder.
  String? _variantImage(Map<String, dynamic> variant) =>
      ApiConstants.mediaUrl(variant['image']?.toString());

  Widget _portionSection(String? image) {
    final variants = _variants;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          title: 'core_food_choose_portion'.tr,
          badge: 'core_food_mandatory'.tr,
          trailing: 'core_food_select_one'.tr,
          trailingHighlight: false,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            // Room for the full name: image, text, radio and padding
            final needed = [
              for (final variant in variants)
                _textWidth(_variantLabel(variant), 13, FontWeight.w700) + 120,
            ];
            final half = (constraints.maxWidth - 10) / 2;
            final sideBySide =
                variants.length <= 2 && needed.every((width) => width <= half);
            if (sideBySide) {
              return Row(
                children: [
                  for (var i = 0; i < variants.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _portionCard(
                        label: _variantLabel(variants[i]),
                        price: _variantPriceLabel(variants[i]),
                        selected: _variantIndex == i,
                        image: _variantImage(variants[i]),
                        onTap: () => _selectVariant(i),
                      ),
                    ),
                  ],
                ],
              );
            }
            return SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: variants.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) => SizedBox(
                  width: needed[i] > 180 ? needed[i] : 180,
                  child: _portionCard(
                    label: _variantLabel(variants[i]),
                    price: _variantPriceLabel(variants[i]),
                    selected: _variantIndex == i,
                    image: _variantImage(variants[i]),
                    onTap: () => _selectVariant(i),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _optionGroupSection(Map<String, dynamic> group) {
    final options = _mapsOf(group['options']);
    final min = _intOf(group['min_selections']);
    final max = _intOf(group['max_selections']);
    final required = min > 0 || group['selection_requirement'] == 'required';
    // Extras always list as rows (as in the design); other single-choice groups are cards
    final isExtras = _intOf(group['option_group_id']) == _extrasGroupId;
    final single = max == 1 && !isExtras;
    final trailing = required
        ? 'core_food_min_required'.trParams({'count': '${min > 0 ? min : 1}'})
        : single
        ? 'core_food_select_one'.tr
        : 'core_food_max_items'.trParams({
            'count': '${max > 0 ? max : options.length}',
          });
    final chosen = _chosen(group);

    Widget optionCard(Map<String, dynamic> option) {
      final id = _intOf(option['option_id']);
      final price = _priceOf(option['additional_price']);
      final name = option['name']?.toString() ?? '';
      final image = ApiConstants.mediaUrl(option['image']?.toString());
      return single
          ? _sideCardFor(name, price, image, chosen.contains(id), () {
              _toggleOption(group, id);
            })
          : Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _extraRowFor(name, price, image, chosen.contains(id), () {
                _toggleOption(group, id);
              }),
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          title: group['name']?.toString() ?? '',
          badge: required ? 'core_food_mandatory'.tr : 'core_food_optional'.tr,
          badgeHighlight: required,
          trailing: trailing,
          trailingHighlight: required,
        ),
        const SizedBox(height: 12),
        if (single)
          SizedBox(
            height: 148,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: options.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => optionCard(options[index]),
            ),
          )
        else
          for (final option in options) optionCard(option),
      ],
    );
  }

  Widget _sideCardFor(
    String name,
    int price,
    String? image,
    bool selected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: _sideCardWidth(name),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                _networkImage(
                  image,
                  width: 110,
                  height: 96,
                  radius: BorderRadius.circular(16),
                ),
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: _radio(selected: selected),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              name,
              maxLines: 1,
              softWrap: false,
              style: AppFonts.outfit(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            Text(
              price > 0
                  ? 'core_food_plus_price'.trParams({'amount': '$price'})
                  : 'core_food_included'.tr,
              style: AppFonts.outfit(
                color: const Color(0xFFFF5216),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _extraRowFor(
    String name,
    int price,
    String? image,
    bool selected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            _networkImage(
              image,
              width: 48,
              height: 48,
              radius: BorderRadius.circular(10),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    softWrap: false,
                    style: AppFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    price > 0
                        ? 'core_food_plus_price'.trParams({'amount': '$price'})
                        : 'core_food_included'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFFFF5216),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            _radio(selected: selected),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;
    final image = food['image']?.toString() ?? '';
    const closeSize = 44.0;
    const closeGap = 12.0; // space between close button and sheet top
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.90;

    return SizedBox(
      height: sheetHeight + closeSize + closeGap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          // Sheet sits fully below the close button (gap above container)
          Positioned(
            top: closeSize + closeGap,
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(
                color: Color(0xFFFDF8F1),
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Full-bleed hero — flush to top/left/right, no padding
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              SizedBox(
                                width: double.infinity,
                                height: 260,
                                // contain: show the whole dish. cover zoomed in and
                                // cut the top and bottom off a square photo.
                                child: ColoredBox(
                                  color: const Color(0xFFFFFFFF),
                                  child: Image.network(
                                    image,
                                    fit: BoxFit.contain,
                                    alignment: Alignment.center,
                                    errorBuilder: (_, _, _) => Container(
                                      color: const Color(0xFFFFE8DC),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 16,
                                right: 16,
                                bottom: -42,
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    12,
                                    14,
                                    12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.08,
                                        ),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              food['title']?.toString() ?? '',
                                              style: AppFonts.outfit(
                                                color: const Color(0xFF1A1A1A),
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          if (_text(
                                            food['rating'],
                                          ).isNotEmpty) ...[
                                            const Icon(
                                              Icons.star_rounded,
                                              color: Color(0xFFFFAE00),
                                              size: 15,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              _text(food['rating']),
                                              style: AppFonts.outfit(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (_text(
                                              food['reviews'],
                                            ).isNotEmpty)
                                              Text(
                                                ' (${_text(food['reviews'])})',
                                                style: AppFonts.outfit(
                                                  color: const Color(
                                                    0xFF7A6A60,
                                                  ),
                                                  fontSize: 11,
                                                ),
                                              ),
                                          ],
                                        ],
                                      ),
                                      if (_text(
                                        food['description'],
                                      ).isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          _text(food['description']),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppFonts.outfit(
                                            color: const Color(0xFF7A6A60),
                                            fontSize: 11.5,
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 58),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_variants.isNotEmpty) ...[
                                  _portionSection(image),
                                  const SizedBox(height: 12),
                                ],
                                Container(
                                  height: 46,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(23),
                                  ),
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextField(
                                    controller: _qtyController,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.done,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(3),
                                    ],
                                    onChanged: _onQuantityTyped,
                                    style: AppFonts.outfit(
                                      fontSize: 13,
                                      color: const Color(0xFF1A1A1A),
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'core_food_qty_hint'.tr,
                                      hintStyle: AppFonts.outfit(
                                        color: const Color(0xFFA59A94),
                                        fontSize: 13,
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                for (final group in _optionGroups) ...[
                                  const SizedBox(height: 22),
                                  _optionGroupSection(group),
                                ],
                                const SizedBox(height: 10),
                                Text(
                                  'core_food_add_order_notes'.tr,
                                  style: AppFonts.outfit(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Stack(
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      padding:
                                          const EdgeInsetsDirectional.fromSTEB(
                                            14,
                                            12,
                                            48,
                                            12,
                                          ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: TextField(
                                        controller: _notesController,
                                        maxLines: 3,
                                        style: AppFonts.outfit(
                                          fontSize: 13,
                                          color: const Color(0xFF1A1A1A),
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'core_food_notes_hint'.tr,
                                          hintStyle: AppFonts.outfit(
                                            color: const Color(0xFFA59A94),
                                            fontSize: 13,
                                          ),
                                          border: InputBorder.none,
                                          isDense: true,
                                        ),
                                      ),
                                    ),
                                    PositionedDirectional(
                                      end: 10,
                                      bottom: 10,
                                      // Mic: dictate the note; the words are
                                      // added after what is already typed.
                                      child: ValueListenableBuilder<bool>(
                                        valueListenable: _voice.listening,
                                        builder: (context, listening, _) =>
                                            MicButton(
                                              listening: listening,
                                              size: 32,
                                              iconSize: 16,
                                              idleColor: const Color(
                                                0xFFFF5216,
                                              ),
                                              idleIconColor: Colors.white,
                                              onTap: _dictateNote,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Sticky footer — qty + gradient ADD
                  Container(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 14 + bottomPad),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 12,
                          offset: const Offset(0, -3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF9F1),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  if (_quantity > 1) {
                                    _setQuantity(_quantity - 1);
                                  }
                                },
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.remove,
                                    color: Color(0xFFFF5216),
                                    size: 16,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                child: Text(
                                  '$_quantity',
                                  style: AppFonts.outfit(
                                    color: const Color(0xFF2C2520),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => _setQuantity(_quantity + 1),
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF5216),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.add,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: _addToCart,
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFF5216),
                                    Color(0xFFFFAE00),
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFFF5216,
                                    ).withValues(alpha: 0.32),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: _adding
                                  ? const Center(
                                      child: SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.shopping_cart_outlined,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'core_food_add'.tr,
                                          style: AppFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Close button — centered above the sheet with clear gap
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: closeSize,
                  height: closeSize,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.close,
                    color: Color(0xFFFF5216),
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Side cards are 110 wide, widened when the option name needs more room.
double _sideCardWidth(String name) {
  final textWidth = _textWidth(name, 12, FontWeight.w600) + 2;
  return textWidth > 110 ? textWidth : 110;
}

/// Width of one line of text in the app's font, so rows can fit it.
double _textWidth(String text, double fontSize, FontWeight weight) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: AppFonts.outfit(fontSize: fontSize, fontWeight: weight),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  return painter.width;
}

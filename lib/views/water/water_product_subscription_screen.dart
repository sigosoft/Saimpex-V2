import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../core/network/api_exception.dart';
import '../../models/water_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/store_labels.dart';
import '../../utils/toast_helper.dart';
import '../../widgets/app_back_button.dart';

import 'water_subscription_cart_screen.dart';

import '../../utils/app_fonts.dart';
import 'package:saimpex_v2/utils/mauritania_time.dart';
class WaterProductSubscriptionScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  final Map<String, dynamic>? supplier;

  const WaterProductSubscriptionScreen({
    super.key,
    required this.product,
    this.supplier,
  });

  @override
  State<WaterProductSubscriptionScreen> createState() =>
      _WaterProductSubscriptionScreenState();
}

class _WaterProductSubscriptionScreenState
    extends State<WaterProductSubscriptionScreen> {
  int quantity = 1;
  int selectedTypeIndex = 0;
  int? selectedSlotIndex = 0;
  bool slotsExpanded = true;
  String? selectedDuration;
  late DateTime startDate;
  late DateTime endDate;

  // The supplier's plans from water/plans; a subscription needs one of them.
  List<Map<String, dynamic>> _plans = const [];
  bool _plansLoading = true;
  String? _plansError;

  static const _typeNames = {
    'daily': 'Daily',
    'weekly': 'Weekly',
    'custom': 'Custom',
  };

  /// This product's plans (all of the supplier's when the product is
  /// unknown).
  Iterable<Map<String, dynamic>> get _productPlans => _productId > 0
      ? _plans.where((plan) => plan['productId'] == _productId)
      : _plans;

  /// The subscription types the supplier offers (water/plans →
  /// subscription_types), in Figma's order; all three until plans load.
  List<String> get subscriptionTypes {
    final keys = <String>{
      for (final plan in _productPlans)
        ...((plan['subscriptionTypes'] as List?) ?? const []).cast<String>(),
    };
    return [
      for (final key in const ['daily', 'weekly', 'custom'])
        if (keys.isEmpty || keys.contains(key)) _typeNames[key]!,
    ];
  }

  // Display text for the internal type and duration values above and below.
  static const _labelKeys = {
    'Daily': 'pw_type_daily',
    'Weekly': 'pw_type_weekly',
    'Custom': 'pw_type_custom',
    '1 Week': 'pw_duration_1_week',
    '2 Weeks': 'pw_duration_2_weeks',
    '1 Month': 'pw_duration_1_month',
    '3 Months': 'pw_duration_3_months',
    '6 Months': 'pw_duration_6_months',
    'Late night': 'pw_late_night',
  };

  String _label(String value) => _labelKeys[value]?.tr ?? value;

  @override
  void initState() {
    super.initState();
    final today = mauritaniaNow();
    startDate = DateTime(today.year, today.month, today.day + 1);
    endDate = startDate.add(const Duration(days: 30));
    _loadPlans();
  }

  int get _vendorId =>
      int.tryParse(
        '${widget.product['vendorId'] ?? widget.supplier?['id'] ?? ''}',
      ) ??
      0;

  int get _productId =>
      int.tryParse('${widget.product['productId'] ?? ''}') ?? 0;

  Future<void> _loadPlans() async {
    if (_vendorId <= 0) {
      setState(() {
        _plansLoading = false;
        _plansError = 'pw_no_subscription_plans'.tr;
      });
      return;
    }
    try {
      final plans = await Get.find<WaterRepository>().fetchPlans(
        waterVendorId: _vendorId,
        language: apiLanguageCode(),
      );
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _plansLoading = false;
        _plansError = plans.isEmpty ? 'pw_no_subscription_plans'.tr : null;
        // Open on the first type that has a plan for this product (it
        // opened on Daily and said "no daily plan" when only weekly and
        // monthly plans exist), and on the supplier's first delivery slot.
        final types = subscriptionTypes;
        selectedTypeIndex = 0;
        for (var i = 0; i < types.length; i++) {
          selectedTypeIndex = i;
          if (_selectedPlan != null) break;
        }
        if (_selectedPlan == null) selectedTypeIndex = 0;
        selectedSlotIndex = timeSlots.isEmpty ? null : 0;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _plansLoading = false;
        _plansError = error.message;
      });
    }
  }

  /// The plan for this product and the chosen type. Custom matches any plan
  /// that isn't daily or weekly (bi-weekly, monthly, every N days).
  Map<String, dynamic>? get _selectedPlan {
    final types = subscriptionTypes;
    if (selectedTypeIndex >= types.length) return null;
    final type = types[selectedTypeIndex].toLowerCase();
    for (final plan in _productPlans) {
      final key = plan['frequencyKey'];
      final matches = type == 'custom'
          ? key != 'daily' && key != 'weekly'
          : key == type;
      if (matches) return plan;
    }
    return null;
  }

  final durations = ['1 Week', '2 Weeks', '1 Month', '3 Months', '6 Months'];

  /// The delivery windows the supplier serves (water/plans →
  /// delivery_slots), sent back as `delivery_slot`. A fixed list before,
  /// with a "12–2 PM" the supplier doesn't serve and without "6-8 PM".
  List<String> get timeSlots {
    final plan = _selectedPlan;
    final source = plan == null ? _productPlans : [plan];
    final slots = <String>[];
    for (final p in source) {
      for (final slot in ((p['deliverySlots'] as List?) ?? const [])) {
        if (!slots.contains('$slot')) slots.add('$slot');
      }
    }
    return slots;
  }

  String get _planPriceText {
    if (_plansLoading) return '…';
    final plan = _selectedPlan;
    if (plan == null) return 'mru'.trParams({'amount': '—'});
    return 'pw_price_per_delivery'.trParams({'price': '${plan['price']}'});
  }

  String? get _planNotice {
    if (_plansLoading) return null;
    if (_plansError != null) return _plansError;
    if (_selectedPlan == null) {
      return 'pw_no_type_plan'.trParams({
        'type': _label(subscriptionTypes[selectedTypeIndex]).toLowerCase(),
      });
    }
    return null;
  }

  int parsePrice(String priceStr) {
    final clean = priceStr.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(clean) ?? 0;
  }

  String _formatDate(DateTime date) {
    const months = [
      'pw_month_jan',
      'pw_month_feb',
      'pw_month_mar',
      'pw_month_apr',
      'pw_month_may',
      'pw_month_jun',
      'pw_month_jul',
      'pw_month_aug',
      'pw_month_sep',
      'pw_month_oct',
      'pw_month_nov',
      'pw_month_dec',
    ];
    final day = date.day.toString().padLeft(2, '0');
    return '$day -${months[date.month - 1].tr} -${date.year}';
  }

  String _formatCartDate(DateTime date) {
    const months = [
      'pw_month_jan',
      'pw_month_feb',
      'pw_month_mar',
      'pw_month_apr',
      'pw_month_may',
      'pw_month_jun',
      'pw_month_jul',
      'pw_month_aug',
      'pw_month_sep',
      'pw_month_oct',
      'pw_month_nov',
      'pw_month_dec',
    ];
    final day = date.day.toString().padLeft(2, '0');
    return '$day-${months[date.month - 1].tr}-${date.year}';
  }

  DateTime _endDateFromDuration(DateTime start, String duration) {
    switch (duration) {
      case '1 Week':
        return start.add(const Duration(days: 7));
      case '2 Weeks':
        return start.add(const Duration(days: 14));
      case '1 Month':
        return DateTime(start.year, start.month + 1, start.day);
      case '3 Months':
        return DateTime(start.year, start.month + 3, start.day);
      case '6 Months':
        return DateTime(start.year, start.month + 6, start.day);
      default:
        return start.add(const Duration(days: 30));
    }
  }

  void _applyDurationToEndDate([String? duration]) {
    final value = duration ?? selectedDuration;
    if (value == null) return;
    endDate = _endDateFromDuration(startDate, value);
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? startDate : endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: isStart ? mauritaniaToday() : startDate,
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFFF5216),
              onPrimary: Colors.white,
              surface: Color(0xFFFFF9F5),
              onSurface: Color(0xFF2C2520),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        startDate = picked;
        if (selectedDuration != null) {
          _applyDurationToEndDate();
        } else if (endDate.isBefore(startDate)) {
          endDate = startDate.add(const Duration(days: 30));
        }
      } else {
        endDate = picked.isBefore(startDate) ? startDate : picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final image = (product['image'] ?? 'lib/assets/images/19Lbottle.png')
        .toString();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFFFBF5),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFBF5),
        body: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: SizedBox(
                        height: 180,
                        child: image.startsWith('http')
                            ? Image.network(
                                image,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(
                                      Icons.water_drop_outlined,
                                      color: Color(0xFF2E9FE6),
                                      size: 80,
                                    ),
                              )
                            : Image.asset(
                                image,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(
                                      Icons.water_drop_outlined,
                                      color: Color(0xFF2E9FE6),
                                      size: 80,
                                    ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (product['title'] ?? '').toString(),
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (product['rating'] != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFFFAE00),
                            size: 15,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${product['rating']}',
                            style: AppFonts.outfit(
                              color: const Color(0xFF7A6A60),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _planPriceText,
                            style: AppFonts.outfit(
                              color: const Color(0xFFFF5216),
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        _buildQuantitySelector(),
                      ],
                    ),
                    if (_planNotice != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _planNotice!,
                        style: AppFonts.outfit(
                          color: const Color(0xFFEF4444),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      'pw_subscription_type'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: List.generate(subscriptionTypes.length, (i) {
                        final selected = selectedTypeIndex == i;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              selectedTypeIndex = i;
                              // Each plan has its own slots.
                              selectedSlotIndex = timeSlots.isEmpty ? null : 0;
                            }),
                            child: Container(
                              height: 40,
                              margin: EdgeInsetsDirectional.only(
                                end: i == subscriptionTypes.length - 1 ? 0 : 8,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected
                                    ? const Color(0xFFFF5216)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: const Color(
                                            0xFFFF5216,
                                          ).withValues(alpha: 0.22),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ]
                                    : [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.03,
                                          ),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                              ),
                              child: Text(
                                _label(subscriptionTypes[i]),
                                style: AppFonts.outfit(
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFF7A6A60),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildDateField(
                            label: 'pw_start_date'.tr,
                            value: _formatDate(startDate),
                            onTap: () => _pickDate(isStart: true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildDateField(
                            label: 'pw_end_date'.tr,
                            value: _formatDate(endDate),
                            onTap: () => _pickDate(isStart: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'pw_subscription_duration'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildDurationDropdown(),
                    const SizedBox(height: 16),
                    _buildDeliverySlots(),
                    const SizedBox(height: 16),
                    _buildReturnBottleCard(),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: GestureDetector(
                  onTap: () {
                    final plan = _selectedPlan;
                    if (plan == null) {
                      showAppToast(
                        _plansLoading
                            ? 'pw_loading_plans'.tr
                            : (_planNotice ?? 'pw_choose_a_plan'.tr),
                        backgroundColor: const Color(0xFFEF4444),
                      );
                      return;
                    }
                    // The supplier's own slot text, as water/plans sent it
                    // (no made-up "8:00 - 10:00 AM" when none is picked).
                    final slots = timeSlots;
                    if (slots.isNotEmpty &&
                        (selectedSlotIndex == null ||
                            selectedSlotIndex! >= slots.length)) {
                      showAppToast(
                        'pw_choose_delivery_slot'.tr,
                        backgroundColor: const Color(0xFFEF4444),
                      );
                      return;
                    }
                    final slotLabel = slots.isEmpty
                        ? ''
                        : slots[selectedSlotIndex!];

                    // Supplier rows carry `name` (not `title`), so the
                    // cart's "From …" line was always empty.
                    final storeName =
                        '${widget.supplier?['name'] ?? widget.supplier?['title'] ?? product['supplier'] ?? ''}'
                            .trim();
                    Get.to(
                      () => WaterSubscriptionCartScreen(
                        planId: plan['id'] as int,
                        storeName: storeName,
                        itemName: (product['title'] ?? 'pw_drinking_water'.tr)
                            .toString()
                            .replaceAll(RegExp(r'\s+\d+L$'), ''),
                        itemSize: (product['size'] ?? '').toString(),
                        itemImage:
                            (product['image'] ??
                                    'lib/assets/images/19Lbottle.png')
                                .toString(),
                        pricePerDelivery: (plan['priceValue'] as num).round(),
                        quantity: quantity,
                        startDate: startDate,
                        endDate: endDate,
                        startDateLabel: _formatCartDate(startDate),
                        endDateLabel: _formatCartDate(endDate),
                        timeSlot: slotLabel,
                        // The server's label is English only.
                        subscriptionType: waterFrequencyLabel(
                          '${plan['frequencyKey'] ?? ''}',
                          '${plan['frequencyLabel'] ?? ''}',
                        ),
                      ),
                    );
                  },
                  child: Container(
                    height: 52,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFFFF5216,
                          ).withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.shopping_cart_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'pw_add_caps'.tr,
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 8,
        16,
        8,
      ),
      child: Row(
        children: [
          AppBackButton(onTap: () => Get.back()),
          Expanded(
            child: Text(
              'pw_subscription'.tr,
              textAlign: TextAlign.center,
              style: AppFonts.outfit(
                color: const Color(0xFF2C2520),
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 40),
        ],
      ),
    );
  }

  Widget _buildQuantitySelector() {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFF5216), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () {
              if (quantity > 1) setState(() => quantity--);
            },
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: Color(0xFFFFE8DC),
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
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '$quantity',
              style: AppFonts.outfit(
                color: const Color(0xFF2C2520),
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => quantity++),
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: Color(0xFFFF5216),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateField({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppFonts.outfit(
            color: const Color(0xFF7A6A60),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.calendar_today_outlined,
                  color: Color(0xFFA59A94),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDurationDropdown() {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedDuration,
          isExpanded: true,
          hint: Text(
            'pw_select_duration'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFFA59A94),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Color(0xFFA59A94),
          ),
          items: durations
              .map(
                (d) => DropdownMenuItem(
                  value: d,
                  child: Text(
                    _label(d),
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              selectedDuration = value;
              _applyDurationToEndDate(value);
            });
          },
        ),
      ),
    );
  }

  Widget _buildDeliverySlots() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFFFE8DC)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => setState(() => slotsExpanded = !slotsExpanded),
            child: Row(
              children: [
                Text(
                  'pw_delivery_time_slot'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Icon(
                  slotsExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: const Color(0xFF7A6A60),
                ),
              ],
            ),
          ),
          if (slotsExpanded) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List.generate(timeSlots.length, (index) {
                final selected = selectedSlotIndex == index;
                return GestureDetector(
                  onTap: () => setState(() => selectedSlotIndex = index),
                  child: Container(
                    width:
                        (MediaQuery.sizeOf(context).width - 32 - 32 - 10) / 2,
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFFFF5216)
                            : Colors.transparent,
                        width: selected ? 1.2 : 0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          color: selected
                              ? const Color(0xFFFF5216)
                              : const Color(0xFF8A7F77),
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          slotRangeLabel(timeSlots[index]),
                          style: AppFonts.outfit(
                            color: selected
                                ? const Color(0xFF2C2520)
                                : const Color(0xFF6B5E56),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReturnBottleCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.recycling_rounded,
                color: Color(0xFF00A859),
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                'pw_return_empty_bottle'.tr,
                style: AppFonts.outfit(
                  color: const Color(0xFFFF5216),
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'pw_return_empty_bottle_body'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF7A6A60),
              fontSize: 11,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

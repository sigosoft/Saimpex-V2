import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../controllers/service_booking_draft.dart';
import 'home_cleaning_cart_screen.dart';
import 'home_cleaning_choose_slot_sheet.dart';
import '../../widgets/app_back_button.dart';

import '../../controllers/service_booking_draft.dart';
import '../../utils/api_language.dart';
import '../../utils/app_fonts.dart';
import 'service_booking_submit.dart';

class HomeCleaningServiceConfigureScreen extends StatefulWidget {
  final Map<String, String> service;
  final String providerName;

  const HomeCleaningServiceConfigureScreen({
    super.key,
    required this.service,
    this.providerName = '',
  });

  @override
  State<HomeCleaningServiceConfigureScreen> createState() =>
      _HomeCleaningServiceConfigureScreenState();
}

class _HomeCleaningServiceConfigureScreenState
    extends State<HomeCleaningServiceConfigureScreen> {
  String _propertyType = '';

  /// Chosen quantity per catalog row, by the row's key (its id).
  final Map<String, int> _spaceCounts = {};
  final Map<String, int> _addonCounts = {};

  /// `self` = customer provides, `provider` = provider provides (+supply fee)
  String _productsProvider = 'self';
  final _notesController = TextEditingController();
  final Set<String> _selectedPests = {};

  @override
  void initState() {
    super.initState();
    final types = _propertyTypes;
    if (types.isNotEmpty) _propertyType = types.first;
  }

  /// The picked service exactly as customer/serviceProvider returned it.
  /// Everything priced on this screen comes from it, so the total is the
  /// one the server charges (HS-02).
  static Map<String, dynamic> get _item => ServiceBookingDraft.item;

  static int _money(dynamic value) =>
      (num.tryParse('${value ?? ''}') ?? 0).round();

  /// The provider's priced rows for [key] (`spaces` or `addons`).
  static List<Map<String, Object>> _catalog(String key) => [
    for (final entry in (_item[key] as List? ?? const []))
      if (entry is Map && '${entry['name'] ?? ''}'.trim().isNotEmpty)
        {
          'key': '${entry['id'] ?? entry['name']}',
          'id': entry['id'] ?? '',
          'label': '${entry['name']}'.trim(),
          'unitLabel': '${entry['unit'] ?? ''}'.toLowerCase().contains('room')
              ? 'svc_rate_per_room'
              : 'svc_rate_per_unit',
          'rate': _money(entry['price']),
        },
  ];

  List<Map<String, Object>> get _roomRates => _catalog('spaces');

  List<Map<String, Object>> get _extraClean => _catalog('addons');

  static List<String> _texts(String key) => [
    for (final entry in (_item[key] as List? ?? const []))
      if ('$entry'.trim().isNotEmpty) '$entry'.trim(),
  ];

  List<String> get _propertyTypes => _texts('property_types');

  /// What the provider says about cleaning products, e.g. "Cleaning
  /// products included".
  List<String> get _supplyNotes => _texts('product_supply');

  /// Extra charged when the provider brings the products; 0 = not offered.
  int get _supplyFee => _money(_item['supply_fee']);

  /// The provider's pest issues, with the app's icon when one matches.
  List<Map<String, Object>> get _pestOptions => [
    for (final name in _texts('issues'))
      {
        ..._pestIssues.firstWhere(
          (pest) =>
              (pest['label'] as String).toLowerCase() == name.toLowerCase(),
          orElse: () => const <String, String>{},
        ),
        'id': name,
        'label': name,
      },
  ];

  static List<String> _textList(String key) {
    final raw = _item[key];
    if (raw is! List) return const [];
    return [
      for (final entry in raw)
        if ('$entry'.trim().isNotEmpty) '$entry'.trim(),
    ];
  }

  /// The provider's pest issues, with the bundled picture for known ones.
  static List<Map<String, Object>> _issueRows() {
    const pictures = {
      'cockroach': 'lib/assets/images/Cockroach.png',
      'ant': 'lib/assets/images/Ant.png',
      'bed bug': 'lib/assets/images/BedBug.png',
      'mosquito': 'lib/assets/images/Mosquito.png',
      'rodent': 'lib/assets/images/Rodent.png',
      'termite': 'lib/assets/images/Termite.png',
      'disinfection': 'lib/assets/images/BlueShield.png',
      'fl': 'lib/assets/images/Fly.png',
    };
    return [
      for (final name in _textList('issues'))
        {
          'id': name,
          'label': name,
          'display': homeCleaningLabelText(name),
          for (final entry in pictures.entries)
            if (name.toLowerCase().startsWith(entry.key)) 'image': entry.value,
        },
    ];
  }

  static int get _supplyFee =>
      num.tryParse('${_item['supply_fee'] ?? ''}')?.round() ?? 0;

  /// The provider can bring the products: a fee or a product list is set.
  static bool get _offersProducts =>
      _supplyFee > 0 || _textList('product_supply').isNotEmpty;

  String get _title => widget.service['title'] ?? '';

  bool get _isPestControl =>
      _texts('issues').isNotEmpty ||
      _title.toLowerCase().contains('pest') ||
      _title.toLowerCase().contains('disinfection') ||
      _pestIssues.isNotEmpty;

  /// The service's own price, charged when no space or add-on is chosen.
  int get _basePrice {
    final price = _money(_item['price']);
    if (price > 0) return price;
    final raw = widget.service['price'] ?? '';
    return int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }

  int get _baseDurationMin =>
      _parseDurationMinutes(widget.service['duration'] ?? '');

  int _sum(List<Map<String, Object>> rows, Map<String, int> qty) =>
      rows.fold<int>(
        0,
        (sum, row) => sum + (row['rate'] as int) * (qty[row['key']] ?? 0),
      );

  static int _linesTotal(
    List<Map<String, Object>> rows,
    Map<String, int> counts,
  ) => rows.fold<int>(
    0,
    (sum, row) => sum + (row['rate'] as int) * (counts[row['key']] ?? 0),
  );

  int get _roomsPrice => _linesTotal(_roomRates, _spaceCounts);

  int get _productsPrice =>
      _productsProvider == 'provider' && !_isPestControl ? _supplyFee : 0;

  int get _extrasPrice =>
      _isPestControl ? 0 : _linesTotal(_extraClean, _addonCounts);

  /// Same rule as customer/service/quote: the chosen spaces and add-ons when
  /// any are priced, otherwise the service's own price; plus the products fee.
  int get _totalPrice {
    final lines = _roomsPrice + _extrasPrice;
    return (lines > 0 ? lines : _basePrice) + _productsPrice;
  }

  int get _totalDurationMin => _baseDurationMin;

  /// Rows the cart sends to service/quote and service/book.
  List<Map<String, dynamic>> _selectedRows(
    List<Map<String, Object>> rows,
    Map<String, int> qty,
  ) => [
    for (final row in rows)
      if ((qty[row['key']] ?? 0) > 0)
        {
          'label': row['label'],
          'display': row['display'],
          'rate': row['rate'],
          'qty': qty[row['key']],
        },
  ];

  String get _heroImage {
    final image = widget.service['image'];
    if (image != null && image.isNotEmpty) return image;
    return 'lib/assets/images/cleanproelitee.jpg';
  }

  bool get _heroIsNetwork => _heroImage.startsWith('http');

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  static int _parseDurationMinutes(String raw) {
    var hours = 0;
    var mins = 0;
    final hourMatch = RegExp(r'(\d+)\s*hr').firstMatch(raw);
    final minMatch = RegExp(r'(\d+)\s*min').firstMatch(raw);
    if (hourMatch != null) hours = int.parse(hourMatch.group(1)!);
    if (minMatch != null) mins = int.parse(minMatch.group(1)!);
    if (hours == 0 && mins == 0) return 0;
    return hours * 60 + mins;
  }

  // "10-12 PM" is 10 AM to noon; the shared formatter keeps the start in the
  // morning so the booking is not sent as 22:00.
  String _slotRangeFromLabel(String label) => formatServiceSlotLabel(label);

  /// The rows with a quantity, as the cart and service/book take them.
  static List<Map<String, dynamic>> _chosenRows(
    List<Map<String, Object>> rows,
    Map<String, int> counts,
  ) => [
    for (final row in rows)
      if ((counts[row['key']] ?? 0) > 0)
        {
          'id': row['id'],
          'label': row['label'],
          'rate': row['rate'],
          'qty': counts[row['key']],
        },
  ];

  Future<void> _openSlotAndGoToCart() async {
    final result = await HomeCleaningChooseSlotSheet.show(context);
    if (result == null || !mounted) return;

    final date = result['date'] as DateTime;
    final slot = _slotRangeFromLabel(result['slot'] as String);

    Get.to(
      () => HomeCleaningCartScreen(
        providerName: widget.providerName,
        serviceTitle: _title,
        serviceImage: _heroImage,
        serviceDescription: _isPestControl
            ? 'svc_pest_service_desc'.tr
            : 'svc_regular_service_desc'.tr,
        spaces: _chosenRows(_roomRates, _spaceCounts),
        extras: _isPestControl
            ? const []
            : _chosenRows(_extraClean, _addonCounts),
        productsProvider: _productsPrice > 0 ? 'provider' : 'self',
        propertyType: _propertyType,
        notes: _notesController.text,
        productsFee: _isPestControl ? 0 : _supplyFee,
        selectedPests: _isPestControl
            ? _pestOptions
                  .where((p) => _selectedPests.contains(p['id']))
                  .map(
                    (p) => {
                      'id': p['id'],
                      'label': p['label'],
                      if (p['image'] != null) 'image': p['image'],
                    },
                  )
                  .toList()
            : const [],
        basePrice: _basePrice,
        baseDurationMin: _totalDurationMin,
        slotDate: date,
        slotLabel: slot,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFFEDE5),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFEDE5), Color(0xFFFAF6F0), Color(0xFFFAF6F0)],
            stops: [0.0, 0.22, 1.0],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildAppBar(),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      12 + bottomInset + 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHero(),
                        const SizedBox(height: 12),
                        _buildInfoChips(),
                        const SizedBox(height: 22),
                        // Only what the provider's catalog offers.
                        if (_propertyTypes.isNotEmpty) ...[
                          _buildPropertyType(),
                          const SizedBox(height: 22),
                        ],
                        if (_isPestControl) ...[
                          if (_pestOptions.isNotEmpty) ...[
                            _buildPestFacing(),
                            const SizedBox(height: 22),
                          ],
                          if (_roomRates.isNotEmpty) ...[
                            _buildAreasToTreat(),
                            const SizedBox(height: 22),
                          ],
                          _buildSpecialNotes(),
                        ] else ...[
                          if (_roomRates.isNotEmpty) ...[
                            _buildHomeDetails(),
                            const SizedBox(height: 22),
                          ],
                          if (_supplyFee > 0 || _supplyNotes.isNotEmpty) ...[
                            _buildCleaningProducts(),
                            const SizedBox(height: 22),
                          ],
                          if (_extraClean.isNotEmpty) ...[
                            _buildAddons(),
                            const SizedBox(height: 22),
                          ],
                          _buildSpecialNotes(),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: _buildBottomBar(bottomInset),
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppBackButton(onTap: () => Get.back()),
          ),
          Text(
            _title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.outfit(
              color: const Color(0xFF1B2B4A),
              fontSize: _isPestControl ? 15.5 : 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: _heroIsNetwork
            ? Image.network(
                _heroImage,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Image.asset(
                  'lib/assets/images/cleanproelitee.jpg',
                  fit: BoxFit.cover,
                ),
              )
            : Image.asset(
                _heroImage,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Image.asset(
                  'lib/assets/images/cleanproelitee.jpg',
                  fit: BoxFit.cover,
                ),
              ),
      ),
    );
  }

  Widget _buildInfoChips() {
    return Row(
      children: [
        _infoChip(
          imageAsset: 'lib/assets/images/currency.png',
          label: 'svc_from_price'.trParams({'amount': '$_basePrice'}),
        ),
      ],
    );
  }

  Widget _infoChip({
    IconData? icon,
    String? imageAsset,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F2FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (imageAsset != null)
            Image.asset(
              imageAsset,
              width: 15,
              height: 15,
              color: const Color(0xFFFF5216),
              errorBuilder: (_, _, _) => const Icon(
                Icons.account_balance_wallet_outlined,
                size: 15,
                color: Color(0xFFFF5216),
              ),
            )
          else
            Icon(icon, size: 15, color: const Color(0xFFFF5216)),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppFonts.outfit(
              color: const Color(0xFF2B5A9E),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: AppFonts.outfit(
        color: const Color(0xFF1B2B4A),
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _sectionTitleWithOptional(String title) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: title,
            style: AppFonts.outfit(
              color: const Color(0xFF1A1A1A),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          TextSpan(
            text: ' (${'svc_optional'.tr})',
            style: AppFonts.outfit(
              color: const Color(0xFF6B6B6B),
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPropertyType() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitleWithOptional('svc_property_type'.tr),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final type in _propertyTypes)
                  SizedBox(
                    width: width,
                    child: _propertyCard(type: type, icon: _propertyIcon(type)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  static IconData _propertyIcon(String type) {
    final name = type.toLowerCase();
    if (name.contains('villa') || name.contains('house')) {
      return Icons.home_rounded;
    }
    if (name.contains('office')) return Icons.business_rounded;
    return Icons.apartment_rounded;
  }

  static String _propertyLabel(String type) {
    const keys = {
      'apartment': 'svc_apartment',
      'villa': 'svc_villa',
      'office': 'svc_office',
    };
    final key = keys[type.toLowerCase()];
    return key == null ? type : key.tr;
  }

  Widget _propertyCard({required String type, required IconData icon}) {
    final selected = _propertyType == type;
    return GestureDetector(
      onTap: () => setState(() {
        // Property type is mandatory — switch between options, never clear.
        _propertyType = type;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF3EB) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? const Color(0xFFFF5216) : const Color(0xFFE8DFD6),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected
                  ? const Color(0xFFFF5216)
                  : const Color(0xFFB0A59C),
              size: 20,
            ),
            const SizedBox(width: 10),
            Icon(
              icon,
              color: selected
                  ? const Color(0xFFFF5216)
                  : const Color(0xFF8A7E76),
              size: 22,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _propertyLabel(type),
                style: AppFonts.outfit(
                  color: selected
                      ? const Color(0xFFFF5216)
                      : const Color(0xFF1B2B4A),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('svc_tell_us_home'.tr),
        const SizedBox(height: 12),
        _buildRoomRatesCard(),
      ],
    );
  }

  Widget _buildAreasToTreat() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('svc_select_areas_to_treat'.tr),
        const SizedBox(height: 12),
        for (var i = 0; i < _roomRates.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _areaTreatCard(_roomRates[i]),
        ],
      ],
    );
  }

  Widget _buildRoomRatesCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          for (var i = 0; i < _roomRates.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: Color(0xFFF0E8DF),
                indent: 16,
                endIndent: 16,
              ),
            _roomRateRow(_roomRates[i]),
          ],
        ],
      ),
    );
  }

  Widget _areaTreatCard(Map<String, Object> room) {
    final key = room['key'] as String;
    final rate = room['rate'] as int;
    final count = _roomCountFor(key);
    final lineTotal = count * rate;

    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room['display'] as String,
                  style: AppFonts.outfit(
                    color: const Color(0xFF1B2B4A),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  (room['unitLabel'] as String).trParams({'rate': '$rate'}),
                  style: AppFonts.outfit(
                    color: const Color(0xFF9A8E86),
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          _areaStepper(
            value: count,
            onMinus: () => _setRoomCount(key, count - 1),
            onPlus: () => _setRoomCount(key, count + 1),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 72,
            child: Text(
              'mru'.trParams({'amount': '$lineTotal'}),
              textAlign: TextAlign.end,
              style: AppFonts.outfit(
                color: const Color(0xFF1B2B4A),
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Pest mock: minus/plus without beige pill wrapper
  Widget _areaStepper({
    required int value,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _stepperButton(
          icon: Icons.remove_rounded,
          filled: false,
          onTap: onMinus,
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: AppFonts.outfit(
              color: const Color(0xFF1B2B4A),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        _stepperButton(icon: Icons.add_rounded, filled: true, onTap: onPlus),
      ],
    );
  }

  Widget _buildPestFacing() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('svc_what_facing'.tr),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _pestOptions.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.92,
          ),
          itemBuilder: (context, index) {
            final item = _pestOptions[index];
            final id = item['id'] as String;
            final selected = _selectedPests.contains(id);
            return GestureDetector(
              onTap: () => setState(() {
                if (selected) {
                  _selectedPests.remove(id);
                } else {
                  _selectedPests.add(id);
                }
              }),
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFFFF5216)
                        : const Color(0xFFEDE4DA),
                    width: selected ? 1.5 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFFFF0E6)
                            : const Color(0xFFE8F2FF),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: item['image'] != null
                          ? Padding(
                              padding: const EdgeInsets.all(8),
                              child: Image.asset(
                                item['image'] as String,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.bug_report_outlined,
                                  size: 22,
                                  color: selected
                                      ? const Color(0xFFFF5216)
                                      : const Color(0xFF2B5A9E),
                                ),
                              ),
                            )
                          : Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? const Color(0xFFFF5216)
                                      : const Color(0xFF1B2B4A),
                                  width: 1.6,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.north_east_rounded,
                                size: 14,
                                color: selected
                                    ? const Color(0xFFFF5216)
                                    : const Color(0xFF1B2B4A),
                              ),
                            ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item['display'] as String,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: const Color(0xFF1B2B4A),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  int _roomCountFor(String key) => _spaceCounts[key] ?? 0;

  void _setRoomCount(String key, int value) =>
      setState(() => _spaceCounts[key] = value < 0 ? 0 : value);

  Widget _roomRateRow(Map<String, Object> room) {
    final key = room['key'] as String;
    final rate = room['rate'] as int;
    final count = _roomCountFor(key);
    final lineTotal = count * rate;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room['display'] as String,
                  style: AppFonts.outfit(
                    color: const Color(0xFF1B2B4A),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  (room['unitLabel'] as String).trParams({'rate': '$rate'}),
                  style: AppFonts.outfit(
                    color: const Color(0xFF9A8E86),
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          _pillStepper(
            value: count,
            onMinus: () => _setRoomCount(key, count - 1),
            onPlus: () => _setRoomCount(key, count + 1),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 72,
            child: Text(
              'mru'.trParams({'amount': '$lineTotal'}),
              textAlign: TextAlign.end,
              style: AppFonts.outfit(
                color: const Color(0xFF1B2B4A),
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillStepper({
    required int value,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F0E8),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepperButton(
            icon: Icons.remove_rounded,
            filled: false,
            onTap: onMinus,
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: AppFonts.outfit(
                color: const Color(0xFF1B2B4A),
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          _stepperButton(icon: Icons.add_rounded, filled: true, onTap: onPlus),
        ],
      ),
    );
  }

  Widget _buildCleaningProducts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('svc_who_provides_products'.tr),
        const SizedBox(height: 12),
        if (_supplyFee > 0) ...[
          _productOptionCard(
            id: 'self',
            title: 'svc_self_provides_products'.tr,
            description: 'svc_self_products_hint'.tr,
            priceLabel: 'mru'.trParams({'amount': '0'}),
            priceOrange: false,
          ),
          const SizedBox(height: 12),
          _productOptionCard(
            id: 'provider',
            title: 'svc_provider_provides_products'.tr,
            description: 'svc_provider_products_hint'.tr,
            priceLabel: 'svc_plus_mru'.trParams({'amount': '$_supplyFee'}),
            priceOrange: true,
          ),
        ] else
          // No products fee: show what the provider says about products.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3EB),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFFFD8C2)),
            ),
            child: Text(
              _supplyNotes.join('\n'),
              style: AppFonts.outfit(
                color: const Color(0xFF1A1A1A),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _productOptionCard({
    required String id,
    required String title,
    required String description,
    required String priceLabel,
    required bool priceOrange,
  }) {
    final selected = _productsProvider == id;
    return GestureDetector(
      onTap: () => setState(() => _productsProvider = id),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: selected ? const Color(0xFFFF5216) : const Color(0xFFEDE4DA),
            width: selected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? const Color(0xFFFF5216)
                      : const Color(0xFFC4B8AF),
                  width: 1.8,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF5216),
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppFonts.outfit(
                      color: const Color(0xFF1B2B4A),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: AppFonts.outfit(
                      color: const Color(0xFF8A7E76),
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              priceLabel,
              style: AppFonts.outfit(
                color: priceOrange
                    ? const Color(0xFFFF5216)
                    : const Color(0xFF1B2B4A),
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperButton({
    required IconData icon,
    required bool filled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: filled ? const Color(0xFFFF5216) : Colors.white,
          shape: BoxShape.circle,
          boxShadow: filled
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
        ),
        child: Icon(
          icon,
          size: 16,
          color: filled ? Colors.white : const Color(0xFFFF5216),
        ),
      ),
    );
  }

  Widget _buildSpecialNotes() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('svc_special_notes'.tr),
        const SizedBox(height: 12),
        Container(
          height: 120,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Stack(
            children: [
              TextField(
                controller: _notesController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: AppFonts.outfit(
                  color: const Color(0xFF1B2B4A),
                  fontSize: 13.5,
                ),
                decoration: InputDecoration(
                  hintText: 'svc_notes_example_kitchen'.tr,
                  hintStyle: AppFonts.outfit(
                    color: const Color(0xFFB0A59C),
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(
                    16,
                    14,
                    52,
                    14,
                  ),
                ),
              ),
              PositionedDirectional(
                top: 10,
                end: 10,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF0E6),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Image.asset(
                    'lib/assets/images/Voice.png',
                    width: 15,
                    height: 15,
                    color: const Color(0xFFFF5216),
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.settings_voice_rounded,
                      color: Color(0xFFFF5216),
                      size: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAddons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitleWithOptional('svc_extra_clean'.tr),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              for (var i = 0; i < _extraClean.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _extraCleanRow(_extraClean[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  int _extraCountFor(String key) => _addonCounts[key] ?? 0;

  void _setExtraCount(String key, int value) =>
      setState(() => _addonCounts[key] = value < 0 ? 0 : value);

  Widget _extraCleanRow(Map<String, Object> item) {
    final key = item['key'] as String;
    final rate = item['rate'] as int;
    final count = _extraCountFor(key);
    final lineTotal = count * rate;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F5F2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['display'] as String,
                  style: AppFonts.outfit(
                    color: const Color(0xFF1A1A1A),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  (item['unitLabel'] as String).trParams({'rate': '$rate'}),
                  style: AppFonts.outfit(
                    color: const Color(0xFF9A8E86),
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          _pillStepper(
            value: count,
            onMinus: () => _setExtraCount(key, count - 1),
            onPlus: () => _setExtraCount(key, count + 1),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 64,
            child: Text(
              'mru'.trParams({'amount': '$lineTotal'}),
              textAlign: TextAlign.end,
              style: AppFonts.outfit(
                color: const Color(0xFF1A1A1A),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(double bottomInset) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomInset),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
        ),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'svc_total_upper'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF9A8E86),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'mru'.trParams({'amount': '$_totalPrice'}),
                      style: AppFonts.outfit(
                        color: const Color(0xFFFF5216),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _openSlotAndGoToCart,
            child: Container(
              width: double.infinity,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF5216).withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                'svc_choose_your_slot'.tr,
                style: AppFonts.outfit(
                  color: Colors.white,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

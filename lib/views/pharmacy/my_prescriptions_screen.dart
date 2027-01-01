import 'package:flutter/material.dart';
import '../../utils/store_labels.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../models/pharmacy_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/toast_helper.dart';
import '../../widgets/app_back_button.dart';
import 'quotation_detail_screen.dart';
import 'widgets/pharmacy_background.dart';

import '../../utils/app_fonts.dart';
import 'package:saimpex_v2/utils/mauritania_time.dart';

class MyPrescriptionsScreen extends StatefulWidget {
  const MyPrescriptionsScreen({super.key});

  @override
  State<MyPrescriptionsScreen> createState() => _MyPrescriptionsScreenState();
}

class _MyPrescriptionsScreenState extends State<MyPrescriptionsScreen>
    with WidgetsBindingObserver {
  static const _filters = <(String, String?)>[
    ('pw_filter_all', null),
    ('pw_filter_under_review', 'uploaded'),
    ('pw_filter_quoted', 'quoted'),
    ('pw_filter_accepted', 'accepted'),
    ('pw_filter_ordered', 'ordered'),
    ('pw_filter_rejected', 'rejected'),
  ];

  int _filterIndex = 0;
  bool _loading = false;
  int _requestId = 0;
  List<Map<String, dynamic>> _items = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back in the app: the quotation may have arrived meanwhile.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(quiet: true);
  }

  /// [quiet] keeps the list on screen and shows no error.
  Future<void> _load({bool quiet = false}) async {
    if (!Get.isRegistered<PharmacyRepository>()) return;
    final requestId = ++_requestId;
    if (!quiet) setState(() => _loading = true);
    try {
      final result = await Get.find<PharmacyRepository>()
          .fetchPrescriptionsList(
            language: apiLanguageCode(),
            status: _filters[_filterIndex].$2,
            limit: 50,
          );
      if (!mounted || requestId != _requestId) return;
      setState(() => _items = result.prescriptions);
    } on ApiException catch (error) {
      if (!mounted || quiet || requestId != _requestId) return;
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  void _selectFilter(int index) {
    if (index == _filterIndex) return;
    setState(() => _filterIndex = index);
    _load();
  }

  Duration _expiresIn(String quoteExpiresAt) {
    final expiry = DateTime.tryParse(quoteExpiresAt);
    if (expiry == null) return Duration.zero;
    final remaining = toMauritaniaTime(expiry).difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Future<void> _openItem(Map<String, dynamic> item) async {
    if (!const {'quoted', 'accepted'}.contains(item['status'])) return;
    final id = item['prescriptionId'] as int;
    final declined = await Get.to<bool>(
      () => QuotationDetailScreen(
        orderId: '#$id',
        pharmacyName: '${item['pharmacyName']}',
        expiresIn: _expiresIn('${item['quoteExpiresAt']}'),
        prescriptionId: id,
        amount: '${item['quoteAmountText']}',
      ),
    );
    if (declined == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PharmacyBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppBackButton(onTap: () => Navigator.pop(context)),
                  ),
                  Text(
                    'pw_my_prescriptions'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        body: Column(
          children: [
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final selected = index == _filterIndex;
                  return GestureDetector(
                    onTap: () => _selectFilter(index),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFFF5216)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFE8DFD6)),
                      ),
                      child: Text(
                        _filters[index].$1.tr,
                        style: AppFonts.outfit(
                          color: selected
                              ? Colors.white
                              : const Color(0xFF2C2520),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildList(bottomInset)),
          ],
        ),
      ),
    );
  }

  Widget _buildList(double bottomInset) {
    if (_loading && _items.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF5216)),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Text(
          'pw_no_prescriptions'.tr,
          style: AppFonts.outfit(
            color: const Color(0xFFA59A94),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + bottomInset),
      itemCount: _items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) => _buildCard(_items[index]),
    );
  }

  /// "2026-11-06 11:27:48" (UTC, as the list sends it) → "06 Nov 2026,
  /// 12:27 PM" in the phone's time zone; it showed the raw server text.
  static String _date(Object? raw) {
    return readableDateTime(raw);
  }

  Widget _buildCard(Map<String, dynamic> item) {
    // "accepted" is a quote the customer accepted but hasn't paid yet
    // ("Quotation Ready"); it opens too, so it can be paid or declined.
    final quoted = const {'quoted', 'accepted'}.contains(item['status']);
    final amount = '${item['quoteAmountText']}';
    final pharmacy = '${item['pharmacyName']}'.trim();

    return GestureDetector(
      onTap: quoted ? () => _openItem(item) : null,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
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
                    pharmacy.isEmpty ? 'pw_pharmacy'.tr : pharmacy,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'pw_prescription_no_date'.trParams({
                      'id': '${item['prescriptionId']}',
                      'date': _date(item['createdAt']),
                    }),
                    style: AppFonts.outfit(
                      color: const Color(0xFFA59A94),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${item['statusLabel'] ?? ''}'.isEmpty
                        ? '${item['status']}'
                        : '${item['statusLabel']}',
                    style: AppFonts.outfit(
                      color: const Color(0xFFFF5216),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (amount.isNotEmpty)
              Text(
                amount,
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            if (quoted) ...[
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFFA59A94)),
            ],
          ],
        ),
      ),
    );
  }
}

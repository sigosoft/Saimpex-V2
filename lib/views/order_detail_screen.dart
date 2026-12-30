import '../utils/currency.dart';
import '../widgets/help_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';
import '../core/network/api_exception.dart';
import '../models/order_repository.dart';
import '../utils/toast_helper.dart';
import '../core/network/api_constants.dart';
import '../models/order_tracking.dart';
import 'track_order_screen.dart';
import '../widgets/app_back_button.dart';
import '../widgets/cancel_order_bottom_sheet.dart';
import '../widgets/cancel_reason_note.dart';
import '../utils/order_status_label.dart';
import 'widgets/scheduled_for_banner.dart';
import 'widgets/order_modified_notice.dart';
import 'widgets/tracking_widgets.dart';

import '../utils/app_fonts.dart';
import '../utils/api_language.dart';
import '../utils/store_labels.dart';
import '../utils/wallet_balance.dart';
import '../widgets/order_invoice_button.dart';

class OrderDetailScreen extends StatelessWidget {
  final String orderId;

  /// Food order from customer/catalog/orderDetail.
  final Map<String, dynamic> detail;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final orderId = '${detail['order_code'] ?? this.orderId}';
    // Numeric id for the cancel API.
    final apiOrderId = int.tryParse('${detail['id'] ?? detail['order_id']}');
    final isSelfPickup =
        '${detail['is_self_pickup']}' == '1' ||
        detail['is_self_pickup'] == true;
    // Order status codes: 9 delivered, 10 cancelled.
    final status = int.tryParse('${detail['status'] ?? ''}');
    final isCancelled = status == 10;
    final isFinished = status == 9 || isCancelled;
    // The backend refuses a cancel from status 3 (preparing) on, so the
    // button is hidden from then (BUG-027).
    final canCancel = isOrderCancellable(status);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFFFFF7F2),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFFF7F2),
        body: Column(
          children: [
            SizedBox(height: topInset + 10),

            // 1. App Bar Header Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppBackButton(onTap: () => Navigator.pop(context)),
                  ),
                  Text(
                    'orders_order_code'.trParams({'code': orderId}),
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: GestureDetector(
                      onTap: () => HelpSheet.show(
                        orderCode: orderId,
                        orderId: apiOrderId,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(
                              0xFFFF5216,
                            ).withValues(alpha: 0.35),
                            width: 1.0,
                          ),
                        ),
                        child: Text(
                          'subs_help'.tr,
                          style: AppFonts.outfit(
                            color: const Color(0xFFFF5216),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Scrollable Body
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    ScheduledForBanner(detail: detail),
                    OrderModifiedNotice(detail: detail),

                    // 2. Order Status Stepper Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'orders_order_status'.tr,
                                style: AppFonts.outfit(
                                  color: const Color(0xFF2C2520),
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                isSelfPickup
                                    ? 'orders_self_pickup'.tr
                                    : 'orders_delivery'.tr,
                                style: AppFonts.outfit(
                                  color: isSelfPickup
                                      ? const Color(0xFF007DFE)
                                      : const Color(0xFFFF5216),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          // Tighter under the title for the plain pickup status.
                          SizedBox(height: isSelfPickup ? 8 : 20),

                          // A cancelled order says so instead of showing
                          // its steps stuck at "placed".
                          if (isCancelled)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'core_status_10'.tr,
                                  style: AppFonts.outfit(
                                    color: const Color(0xFFE03A3A),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                CancelReasonLoader(orderId: apiOrderId),
                              ],
                            )
                          else if (isSelfPickup)
                            _pickupStatus(status)
                          else
                            // Custom Stepper Progress Row
                            Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                // Connector Lines
                                Positioned(
                                  top: 18,
                                  left: 0,
                                  right: 0,
                                  // Five equal columns: the line runs from the
                                  // centre of the first to the centre of the
                                  // last, orange only up to the reached step
                                  // (it was fixed at "On the way", CA-18).
                                  child: Row(
                                    children: [
                                      const Spacer(),
                                      Expanded(
                                        flex: (_stepCount - 1) * 2,
                                        child: Row(
                                          children: [
                                            for (var i = 1; i < _stepCount; i++)
                                              Expanded(
                                                child: Container(
                                                  height: 2,
                                                  color: _stage >= i
                                                      ? const Color(0xFFFF5216)
                                                      : const Color(0xFFEAD8C9),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const Spacer(),
                                    ],
                                  ),
                                ),
                                // Nodes
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: _stepperNodes(isSelfPickup),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 3. Delivery Details Header & Card
                    Text(
                      isSelfPickup
                          ? 'orders_pickup_location'.tr
                          : 'orders_delivery_details'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),

                    if (isSelfPickup)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFF0EA),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.location_on_outlined,
                                color: Color(0xFFFF5216),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    // No sample store when the field is
                                    // missing.
                                    _apiText('vendor_name', ''),
                                    style: AppFonts.outfit(
                                      color: const Color(0xFF2C2520),
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  _PickupAddress(
                                    orderId: apiOrderId,
                                    fallback: _apiText('location', ''),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      // PIN, address and driver cards (PIN and driver come from trackOrder).
                      _DeliveryTracking(
                        orderId: apiOrderId,
                        isCancelled: isCancelled,
                        addressCard: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFFF0EA),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.home_outlined,
                                  color: Color(0xFFFF5216),
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _apiText('location', ''),
                                      style: AppFonts.outfit(
                                        color: const Color(0xFF2C2520),
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'orders_from_vendor'.trParams({
                                        'name': _apiText(
                                          'vendor_name',
                                          'orders_the_restaurant'.tr,
                                        ),
                                      }),
                                      style: AppFonts.outfit(
                                        color: const Color(0xFF8C7D73),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    const SizedBox(height: 18),

                    // 4. Order Summary Section
                    Text(
                      'orders_order_summary'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),

                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(children: _apiSummaryRows()),
                    ),

                    const SizedBox(height: 18),

                    // 5. Payment Details Card (Dark Container)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2C2520),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'orders_payment_details'.tr,
                            style: AppFonts.outfit(
                              color: const Color(0xFFFF5216),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (_paymentMethod.isNotEmpty) ...[
                            _buildPaymentRow(
                              'orders_payment_method'.tr,
                              _paymentMethod,
                            ),
                            const SizedBox(height: 8),
                          ],
                          _buildPaymentRow(
                            'orders_item_total'.tr,
                            _amount('sub_total', ''),
                          ),
                          // Coupon or goodwill discount; without it the lines
                          // did not add up to the total.
                          if (discountText(detail['discount'])
                              case final discount?) ...[
                            const SizedBox(height: 8),
                            _buildPaymentRow(
                              'st_discount'.tr,
                              discount,
                              isOrange: true,
                            ),
                          ],
                          // Store points used on the order (LOY-01).
                          if (discountText(detail['points_discount'])
                              case final points?) ...[
                            const SizedBox(height: 8),
                            _buildPaymentRow(
                              'cart_redeemed_points'.tr,
                              points,
                              isOrange: true,
                            ),
                          ],
                          if (!isSelfPickup) ...[
                            const SizedBox(height: 8),
                            _buildPaymentRow(
                              'cart_delivery_fee'.tr,
                              _amount('delivery_fee', ''),
                            ),
                          ],
                          const SizedBox(height: 8),
                          _buildPaymentRow('cart_tax'.tr, _amount('tax', '')),
                          const SizedBox(height: 14),
                          Container(height: 1, color: Colors.white12),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                // A cash order is still "to pay" until paid;
                                // a cancelled one shows a plain "Total".
                                isCancelled
                                    ? 'svc_total'.tr
                                    : _paid == true
                                    ? 'orders_total_paid'.tr
                                    : 'orders_to_pay'.tr,
                                style: AppFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _amount('total', ''),
                                style: AppFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // 6. Action Buttons — Cancel only for self pickup; Cancel + Track for delivery.
                    // None once the order is delivered or cancelled.
                    if (isFinished)
                      // A delivered order offers its invoice (R2-BUG-023).
                      (status == 9 && apiOrderId != null)
                          ? OrderInvoiceButton(orderId: apiOrderId)
                          : const SizedBox.shrink()
                    else if (isSelfPickup && !canCancel)
                      const SizedBox.shrink()
                    else if (isSelfPickup)
                      GestureDetector(
                        onTap: () {
                          showCancelOrderBottomSheet(
                            context,
                            orderId: orderId,
                            apiOrderId: apiOrderId,
                            paid: _paid,
                          );
                        },
                        child: Container(
                          width: double.infinity,
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6ECE5),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'cancel'.tr,
                            style: AppFonts.outfit(
                              color: const Color(0xFF2C2520),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      )
                    else
                      Row(
                        children: [
                          if (canCancel) ...[
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  showCancelOrderBottomSheet(
                                    context,
                                    orderId: orderId,
                                    apiOrderId: apiOrderId,
                                    paid: _paid,
                                  );
                                },
                                child: Container(
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF6ECE5),
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'cancel'.tr,
                                    style: AppFonts.outfit(
                                      color: const Color(0xFF2C2520),
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                          ],
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                Get.to(
                                  () => TrackOrderScreen(
                                    orderId: orderId,
                                    apiOrderId: apiOrderId,
                                    isSelfPickup: isSelfPickup,
                                  ),
                                );
                              },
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
                                      ).withValues(alpha: 0.3),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'orders_track_order_btn'.tr,
                                  style: AppFonts.outfit(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _apiText(String key, String fallback) {
    final value = detail[key]?.toString().trim() ?? '';
    return value.isEmpty || value == 'null' ? fallback : value;
  }

  /// The server's raw "2026-11-03 03:19:18" as "03 Nov 2026, 03:19 AM" (the
  /// tracking screen's form, month in the app language); other text as sent.
  /// The time is shown as the server sends it: it carries no time zone.
  // placed_at is UTC without a zone ("2026-11-12 10:26:04"); the shared
  // formatter converts it to the phone's time and lays it out for Arabic.
  static String _readableTime(String raw) => readableDateTime(raw);

  /// How the order is paid, from the numeric payment_type (C-B8); '' when
  /// the server sent none.
  String get _paymentMethod =>
      switch ('${detail['payment_type'] ?? ''}'.trim()) {
        paymentTypeCash => 'orders_cash_on_delivery'.tr,
        paymentTypeOnline => 'svc_online_payment'.tr,
        paymentTypeWallet => 'wallet_title'.tr,
        paymentTypePayAfterDelivery => 'pad_option'.tr,
        _ => '',
      };

  /// payment_status 2 = paid; null when the server didn't send it.
  bool? get _paid {
    final status = '${detail['payment_status'] ?? ''}'.trim();
    return status.isEmpty ? null : status == '2';
  }

  String _amount(String key, String fallback) =>
      detail.containsKey(key) ? _money(detail[key]) : fallback;

  /// An item's or extra's name in the app language, English when that is empty.
  static String _localName(Map row) {
    final local = '${row['name_${apiLanguageCode()}'] ?? ''}'.trim();
    return local.isNotEmpty ? local : '${row['name_en'] ?? ''}';
  }

  static String _money(dynamic value) {
    final number = double.tryParse('${value ?? ''}') ?? 0;
    return mruMoney(number);
  }

  /// A self-pickup order shows what the store is doing and when to collect it,
  /// not a delivery-style tracker.
  Widget _pickupStatus(int? status) {
    final text = orderStatusLabel(
      status,
      _apiText('status_label', ''),
      selfPickup: true,
    );
    final ready = status != null && status >= 4 && status < 9;
    final message = status == null || status >= 9
        ? ''
        : (ready
              ? 'core_tracking_pickup_ready_msg'.tr
              : 'core_tracking_pickup_wait_msg'.tr);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: AppFonts.outfit(
            color: const Color(0xFFFF5216),
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (message.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            message,
            style: AppFonts.outfit(
              color: const Color(0xFF8C7D73),
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  /// Delivery orders show five steps: placed, preparing, on the way, driver
  /// arrived, delivered.
  static const int _stepCount = 5;

  /// 0 placed, 1 preparing, 2 on the way, 3 driver arrived, 4 delivered.
  int get _stage {
    // The numeric status decides (the label text broke in French/Arabic and
    // left only "Order placed" ticked on an on-the-way order, BUG-011).
    if (int.tryParse('${detail['status'] ?? ''}') != null) {
      final code = int.parse('${detail['status']}');
      // A self-pickup order is ready for collection at status 4.
      final pickup =
          '${detail['is_self_pickup']}' == '1' ||
          detail['is_self_pickup'] == true;
      if (code >= 10) return 0; // cancelled
      if (pickup) {
        return code >= 9 ? 3 : (code >= 4 ? 2 : (code >= 2 ? 1 : 0));
      }
      return OrderTracking.fromJson(detail).deliveryStage;
    }
    final label = _apiText('status_label', '').toLowerCase();
    if (label.contains('deliver') || label.contains('complete')) return 4;
    if (label.contains('way') || label.contains('ready')) return 2;
    if (label.contains('prepar') || label.contains('accept')) return 1;
    return 0;
  }

  List<Widget> _stepperNodes(bool pickup) {
    final stage = _stage;
    final tracking = OrderTracking.fromJson(detail);
    final placedAt = detail['timeline'] is List
        ? tracking.placedAt
        : _readableTime(_apiText('placed_at', ''));
    // A time under every step the order has reached.
    final times = [
      placedAt,
      tracking.timeOf(3).isNotEmpty ? tracking.timeOf(3) : tracking.timeOf(2),
      pickup
          ? tracking.timeOf(4)
          // When the driver started the delivery (8); picked up (7) until then.
          : (tracking.timeOf(8).isNotEmpty
                ? tracking.timeOf(8)
                : tracking.timeOf(7)),
      if (!pickup) tracking.driverArrivedTime,
      tracking.timeOf(9),
    ];
    final titles = [
      'orders_step_placed'.tr,
      'orders_step_preparing'.tr,
      pickup ? 'orders_step_ready'.tr : 'orders_step_on_the_way'.tr,
      if (!pickup) 'orders_step_arrived'.tr,
      pickup ? 'core_status_9_pickup'.tr : 'orders_step_delivered'.tr,
    ];
    final assets = [
      null,
      'lib/assets/images/preparingfood.png',
      pickup
          ? 'lib/assets/images/readyforpickup.png'
          : 'lib/assets/images/ontheway.png',
      if (!pickup) null,
      null,
    ];
    return [
      for (var i = 0; i < titles.length; i++)
        // Equal columns so five steps fit a small screen.
        Expanded(
          child: _buildStepperNode(
            isActive: i <= stage,
            icon: !pickup && i == 3 ? Icons.location_on_outlined : Icons.check,
            iconAsset: assets[i],
            title: titles[i],
            time: times[i],
          ),
        ),
    ];
  }

  /// One row per food item: name, portion and chosen options, quantity and line total.
  List<Widget> _apiSummaryRows() {
    final items = detail['items'] is List
        ? (detail['items'] as List).whereType<Map>().toList()
        : const <Map>[];
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final options = (item['options'] as List? ?? const []).whereType<Map>();
      final extras = (item['extras'] as List? ?? const []).whereType<Map>();
      final variant = '${item['variant_name'] ?? ''}';
      final parts = [
        if (variant.isNotEmpty && variant != 'null') variant,
        for (final option in options) '${option['option_name']}',
        for (final extra in extras) _localName(extra),
      ];
      if (i > 0) {
        rows.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(color: Color(0xFFF3E7DC), height: 1),
          ),
        );
      }
      rows.add(
        _buildSummaryItem(
          title: _localName(item),
          weight: parts.join(' • '),
          quantity: 'x${item['quantity'] ?? 1}',
          price: _money(item['total_price']),
          imageUrl: ApiConstants.mediaUrl(item['image']?.toString()),
        ),
      );
    }
    return rows;
  }

  // Stepper Node Helper
  Widget _buildStepperNode({
    required bool isActive,
    required IconData icon,
    required String title,
    required String time,
    String? iconAsset,
    bool showGlow = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isActive
                  ? const Color(0xFFFF5216)
                  : const Color(0xFFEAD8C9),
              shape: BoxShape.circle,
              boxShadow: showGlow
                  ? [
                      BoxShadow(
                        color: const Color(0xFFFF5216).withValues(alpha: 0.4),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: iconAsset != null
                ? Image.asset(
                    iconAsset,
                    width: 18,
                    height: 18,
                    fit: BoxFit.contain,
                  )
                : Icon(
                    icon,
                    color: isActive ? Colors.white : const Color(0xFFC4B8B0),
                    size: 18,
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: AppFonts.outfit(
              color: isActive
                  ? const Color(0xFF2C2520)
                  : const Color(0xFF8C7D73),
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          if (time.isNotEmpty) ...[
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                time,
                maxLines: 1,
                softWrap: false,
                style: AppFonts.outfit(
                  color: const Color(0xFF8C7D73),
                  fontSize: 8,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Order Summary Item Row Helper
  Widget _buildSummaryItem({
    required String title,
    required String weight,
    required String quantity,
    required String price,
    String? assetPath,
    String? imageUrl,
  }) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 58,
            height: 58,
            child: imageUrl != null
                ? Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: const Color(0xFFF3E7DC),
                      child: const Icon(
                        Icons.fastfood_rounded,
                        color: Color(0xFFFF5216),
                        size: 24,
                      ),
                    ),
                  )
                : Image.asset(
                    assetPath ?? '',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: const Color(0xFFF3E7DC),
                      child: const Icon(
                        Icons.fastfood_rounded,
                        color: Color(0xFFFF5216),
                        size: 24,
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                weight,
                style: AppFonts.outfit(
                  color: const Color(0xFF8C7D73),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                quantity,
                style: AppFonts.outfit(
                  color: const Color(0xFFFF5216),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Text(
          price,
          style: AppFonts.outfit(
            color: const Color(0xFF2C2520),
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // Payment Details Row Helper
  Widget _buildPaymentRow(String label, String value, {bool isOrange = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppFonts.outfit(color: const Color(0xFFA59A94), fontSize: 12),
        ),
        Text(
          value,
          style: AppFonts.outfit(
            color: isOrange ? const Color(0xFFFF5216) : Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// The store's address for a self-pickup order, with a "Get directions"
/// button. The order details carry no store address, so it comes from
/// customer/trackOrder; until then (or if it fails) only the name above shows.
class _PickupAddress extends StatefulWidget {
  const _PickupAddress({required this.orderId, required this.fallback});

  final int? orderId;
  final String fallback;

  @override
  State<_PickupAddress> createState() => _PickupAddressState();
}

class _PickupAddressState extends State<_PickupAddress> {
  String _address = '';
  LatLng? _point;

  @override
  void initState() {
    super.initState();
    _address = widget.fallback;
    _load();
  }

  Future<void> _load() async {
    final id = widget.orderId;
    if (id == null || !Get.isRegistered<OrderRepository>()) return;
    try {
      final data = await Get.find<OrderRepository>().trackOrder(
        orderId: id,
        language: apiLanguageCode(),
      );
      final tracking = OrderTracking.fromJson(data);
      if (!mounted) return;
      setState(() {
        if (tracking.vendorAddress.isNotEmpty) {
          _address = tracking.vendorAddress;
        }
        _point = tracking.storeLocation;
      });
    } on ApiException catch (_) {
      // Keep what the order details sent.
    }
  }

  Future<void> _directions() async {
    final point = _point;
    if (point == null) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination='
      '${point.latitude},${point.longitude}',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      showAppToast('orders_directions_failed'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_address.isNotEmpty)
          Text(
            _address,
            style: AppFonts.outfit(
              color: const Color(0xFF8C7D73),
              fontSize: 11,
            ),
          ),
        if (_point != null) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _directions,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.directions_outlined,
                  color: Color(0xFFFF5216),
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  'orders_get_directions'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFFFF5216),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Under Delivery Details: the Delivery PIN card (once a driver is assigned,
/// until the order is delivered), the address card, and the driver card. The
/// PIN and driver come from customer/trackOrder; until that answers (or if it
/// fails) only the address card shows.
class _DeliveryTracking extends StatefulWidget {
  const _DeliveryTracking({
    required this.orderId,
    required this.isCancelled,
    required this.addressCard,
  });

  final int? orderId;
  final bool isCancelled;
  final Widget addressCard;

  @override
  State<_DeliveryTracking> createState() => _DeliveryTrackingState();
}

class _DeliveryTrackingState extends State<_DeliveryTracking> {
  OrderTracking? _tracking;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.orderId;
    if (id == null ||
        widget.isCancelled ||
        !Get.isRegistered<OrderRepository>()) {
      return;
    }
    try {
      final data = await Get.find<OrderRepository>().trackOrder(
        orderId: id,
        language: apiLanguageCode(),
      );
      if (!mounted) return;
      setState(() => _tracking = OrderTracking.fromJson(data));
    } on ApiException catch (_) {
      // Keep the address card alone.
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _tracking;
    // The PIN is for the door hand-over: needs a driver (or the trip under
    // way) and is gone once the order is finished.
    final showPin =
        data != null &&
        data.showsDeliveryPin &&
        !data.isFinished &&
        (data.hasDriver || data.stage >= 2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showPin) ...[
          TrackingSummary.pinCard(data.deliveryPin, orderCode: data.orderCode),
          const SizedBox(height: 10),
        ],
        widget.addressCard,
        if (data != null && data.hasDriver) ...[
          const SizedBox(height: 10),
          TrackingSummary.driverCard(context, data),
        ],
      ],
    );
  }
}

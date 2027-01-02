import 'package:get/get.dart';

import '../core/network/api_constants.dart';
import '../utils/api_language.dart';
import '../utils/store_labels.dart';
import 'service_repository.dart';

/// customer/service/booking: one service booking (car wash, home cleaning,
/// laundry, gas) with its status timeline, parsed for the detail screens.
class ServiceBookingDetail {
  ServiceBookingDetail._(this._data, this._timeline);

  factory ServiceBookingDetail.fromJson(Map<String, dynamic> data) {
    final booking = data['booking'];
    final timeline = data['timeline'];
    return ServiceBookingDetail._(
      booking is Map ? Map<String, dynamic>.from(booking) : const {},
      [
        if (timeline is List)
          for (final entry in timeline)
            if (entry is Map) Map<String, dynamic>.from(entry),
      ],
    );
  }

  final Map<String, dynamic> _data;
  final List<Map<String, dynamic>> _timeline;

  String _text(String key) => '${_data[key] ?? ''}'.trim();
  double _number(String key) => double.tryParse(_text(key)) ?? 0;

  int? get orderId => int.tryParse(_text('id'));
  String get orderCode => _text('order_code');
  String get vertical => _text('vertical');

  // Order status codes: 1 new, 2 accepted, 3 in progress, 4 ready,
  // 8 on the way, 6 arrived (car wash at the customer's place),
  // 9 completed/delivered, 10 cancelled.
  int get status => int.tryParse(_text('status')) ?? 0;
  String get statusLabel => bookingStatusLabel(status, _text('status_label'));
  bool get isCancelled => status == 10;
  bool get canCancel => _data['can_cancel'] == true;
  bool get canReschedule => _data['can_reschedule'] == true;

  String get serviceName => localizedName(_data, 'service_name');
  String get providerName => _text('provider_name');
  String get location => bookingPlaceLabel(_text('location'));
  String get address => _text('address');
  String get addressLabel => _text('address_label');
  String get slot =>
      _text('slot_window').isNotEmpty ? _text('slot_window') : _text('slot');
  String get notes => _text('notes');

  double get subtotal => _number('subtotal');
  double get tax => _number('tax');

  /// Gas only: what the customer pays for the delivery (0 for other services).
  double get deliveryFee => _number('delivery_fee');
  double get total => _number('total');
  double get totalPaid => _number('total_paid');
  bool get isPaid => int.tryParse(_text('payment_status')) == 2;
  String get paymentLabel => _text('payment_type_label');
  bool get paymentRequired => _data['payment_required'] == true;

  /// HS-21: `customer`, `provider`, `admin`, `system` (24 h auto-cancel) or
  /// '' on a booking that isn't cancelled (or from an older server).
  String get cancelledBy => _text('cancelled_by');

  /// The reject or cancel reason, '' when none was given.
  String get cancelReason =>
      _text('cancel_reason') == 'null' ? '' : _text('cancel_reason');

  /// False when the provider never accepted; null from an older server.
  bool? get wasAccepted {
    final value = _data['was_accepted'];
    return value is bool ? value : null;
  }

  /// Home cleaning: 'vendor' when the provider brings the products.
  String get productSupply => _text('product_supply');
  double get supplyFee => _number('supply_fee');

  /// Gas: empty cylinders the driver collects.
  int get emptyCylinders =>
      int.tryParse(_text('empty_cylinders_to_collect')) ?? 0;
  int get quantity => int.tryParse(_text('quantity')) ?? 1;

  /// A driver is on this booking and it is not finished: the customer needs
  /// the delivery PIN. Same rule as the food and grocery order page.
  bool get needsDeliveryPin {
    if (const {0, 9, 10}.contains(status)) return false;
    final driver = int.tryParse(_text('delivery_boy_id')) ?? 0;
    return driver > 0 || const {6, 7, 8}.contains(status);
  }

  /// Booked lines of one kind: space, addon, vehicle, garment, supply,
  /// distance, issue or property.
  List<ServiceBookingLine> lines(String kind) => [
    for (final line in _list('lines'))
      if ('${line['kind'] ?? ''}' == kind) ServiceBookingLine._(line),
  ];

  /// Home cleaning: the assigned cleaner, null until one is assigned.
  Map<String, dynamic>? get cleaner {
    final value = _data['cleaner'];
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  /// Raw booking fields for screens with vertical-specific extras (laundry).
  dynamic operator [](String key) => _data[key];

  List<Map<String, dynamic>> _list(String key) {
    final value = _data[key];
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  /// When the booking first reached [status], from the timeline, or ''.
  String timeOf(int status) {
    for (final entry in _timeline) {
      if (int.tryParse('${entry['status']}') == status) {
        final time = '${entry['created_at'] ?? entry['updated_at'] ?? ''}';
        return formatServiceTime(time);
      }
    }
    if (status == 1) return formatServiceTime(_text('placed_at'));
    return '';
  }

  /// True once the booking reached [status]. Statuses aren't strictly
  /// increasing (8 "on the way" comes before 3 "in progress" for home
  /// cleaning), so the timeline is checked too.
  bool reached(int status) {
    // A rejected booking was never confirmed (HS-21).
    if (isCancelled) return status == 1 && wasAccepted != false;
    if (this.status == status || this.status == 9) return true;
    return _timeline.any(
      (entry) => int.tryParse('${entry['status']}') == status,
    );
  }

  /// Car wash at the customer's home, workplace or another address: the
  /// washer travels there.
  bool get isCarWashVisit {
    if (vertical != 'car_wash' && _text('order_type') != '8') return false;
    final place = _text('place') == 'null' ? '' : _text('place');
    if (place.isNotEmpty) {
      return const {'home', 'workplace', 'other'}.contains(place);
    }
    return _text('location') == 'At Home/Workplace';
  }

  /// A step of [isCarWashVisit]: on the way (8), arrived (6), washing (3).
  /// The provider can skip one, so a later step also marks it done.
  bool visitStepDone(int status) {
    const order = [1, 8, 6, 3, 4, 9];
    if (isCancelled) return reached(status);
    return order.skip(order.indexOf(status)).any(reached);
  }
}

class ServiceBookingLine {
  const ServiceBookingLine._(this._data);

  final Map<String, dynamic> _data;

  String get name => '${_data['name'] ?? ''}'.trim();
  String get unit => '${_data['unit'] ?? ''}'.trim();
  double get quantity => double.tryParse('${_data['quantity'] ?? ''}') ?? 1;
  double get price => double.tryParse('${_data['price'] ?? ''}') ?? 0;
  double get total => price * quantity;
}

/// '2026-10-31 14:05:00' → '31 Oct 2026,\n2:05 PM'; other text unchanged.
String formatServiceTime(String value) {
  // Month and AM/PM in the app language, in Mauritania time (UTC) whatever
  // the phone's zone (readableDateTime keeps the server's own clock time).
  final readable = readableDateTime(value);
  return readable == value ? value : readable.replaceFirst(', ', ',\n');
}

/// Whole MRU amounts as the cards show them ("550 MRU").
/// [sign] ("+") goes next to the number, not before the whole text (it
/// moved to the far side in Arabic).
String serviceMru(double amount, {String sign = ''}) => 'mru'.trParams({
  'amount':
      sign +
      (amount == amount.roundToDouble()
          ? '${amount.round()}'
          : amount.toStringAsFixed(2)),
});

/// Loads customer/service/booking for a detail screen. Returns null when
/// there is no numeric id; API failures throw ApiException.
Future<ServiceBookingDetail?> loadServiceBooking(int? orderId) async {
  if (orderId == null || orderId < 1) return null;
  if (!Get.isRegistered<ServiceRepository>()) return null;
  final data = await Get.find<ServiceRepository>().fetchBooking(
    orderId: orderId,
    language: apiLanguageCode(),
  );
  return ServiceBookingDetail.fromJson(data);
}

/// The delivery PIN of [detail], or '' while the customer needs none. Throws
/// ApiException when the server can't be reached.
Future<String> loadDeliveryPin(ServiceBookingDetail detail) async {
  final orderId = detail.orderId;
  if (orderId == null || !detail.needsDeliveryPin) return '';
  if (!Get.isRegistered<ServiceRepository>()) return '';
  return Get.find<ServiceRepository>().fetchDeliveryPin(
    orderId: orderId,
    language: apiLanguageCode(),
  );
}

/// The cleaner's photo as a full URL, or ''.
String cleanerPhotoUrl(Map<String, dynamic> cleaner) {
  final url = '${cleaner['photo_url'] ?? ''}'.trim();
  if (url.isNotEmpty) return url;
  return ApiConstants.mediaUrl('${cleaner['photo'] ?? ''}') ?? '';
}

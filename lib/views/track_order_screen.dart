import '../widgets/help_sheet.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'widgets/pending_changes_notice.dart';
import '../models/order_tracking.dart';
import '../widgets/app_back_button.dart';
import 'widgets/tracking_widgets.dart';

import '../utils/app_fonts.dart';
import '../utils/map_style.dart';

class TrackOrderScreen extends StatefulWidget {
  final String orderId;

  /// Numeric order id for customer/trackOrder.
  final int? apiOrderId;

  /// From the order list or detail the customer came from: the trackOrder
  /// response itself does not say whether the order is self-pickup, so the
  /// screen uses this until it does.
  final bool isSelfPickup;

  const TrackOrderScreen({
    super.key,
    this.orderId = '',
    this.apiOrderId,
    this.isSelfPickup = false,
  });

  @override
  State<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends State<TrackOrderScreen>
    with OrderTrackingMixin<TrackOrderScreen> {
  GoogleMapController? _mapController;

  // Placeholder positions until the first tracking response arrives.
  LatLng restaurantLoc = const LatLng(18.0836, -15.9802);
  LatLng riderLoc = const LatLng(18.0858, -15.9768);
  LatLng homeLoc = const LatLng(18.0884, -15.9746);

  bool get _isPickup =>
      widget.isSelfPickup || (tracking?.isSelfPickup ?? false);

  @override
  void onTrackingUpdated(OrderTracking tracking) {
    final store = tracking.storeLocation ?? restaurantLoc;
    final home = tracking.deliveryLocation ?? homeLoc;
    // Without a driver location the rider pin is hidden (the store pin shows);
    // the route still starts at the store.
    // A delivered or cancelled order has no live driver: the last position
    // the driver app reported is where it was last heard from, and showing
    // the scooter back at the store contradicts the "Delivered" status.
    final live = !tracking.isFinished;
    final rider = (live ? tracking.driverLocation : null) ?? store;
    setState(() {
      restaurantLoc = store;
      homeLoc = home;
      riderLoc = rider;
      _hasDriverLocation = live && tracking.driverLocation != null;
    });
    _initMapData();
  }

  bool _hasDriverLocation = false;

  /// The status card covers the bottom of the map. Its real height (it
  /// changes with the status, the PIN and driver cards, the language and the
  /// screen) is measured so the route is fitted above it: a fixed 280 left
  /// the home pin hidden behind the card.
  final GlobalKey _panelKey = GlobalKey();
  double _panelHeight = 280;

  Set<Polyline> _polylines = {};
  Offset? _storeScreen;
  Offset? _riderScreen;
  Offset? _homeScreen;
  bool _updatingPins = false;
  bool _needsPinUpdate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initMapData();
      startTracking(widget.apiOrderId);
    });
  }

  Future<void> _initMapData() async {
    setState(() {
      _polylines = {
        Polyline(
          polylineId: const PolylineId('delivery_route'),
          points: routePoints(_curvedRoute(restaurantLoc, riderLoc, homeLoc)),
          color: const Color(0xFF3E342F),
          width: 4,
          geodesic: false,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
        ),
      };
    });

    await _fitRouteInView();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _updateMarkerScreens();
  }

  Future<void> _updateMarkerScreens() async {
    final controller = _mapController;
    if (controller == null || !mounted) return;
    if (_updatingPins) {
      _needsPinUpdate = true;
      return;
    }
    _updatingPins = true;
    try {
      final dpr = View.of(context).devicePixelRatio;
      final store = await controller.getScreenCoordinate(restaurantLoc);
      final rider = await controller.getScreenCoordinate(riderLoc);
      final home = await controller.getScreenCoordinate(homeLoc);
      if (!mounted) return;
      setState(() {
        _storeScreen = Offset(store.x / dpr, store.y / dpr);
        _riderScreen = Offset(rider.x / dpr, rider.y / dpr);
        _homeScreen = Offset(home.x / dpr, home.y / dpr);
      });
    } finally {
      _updatingPins = false;
      if (_needsPinUpdate) {
        _needsPinUpdate = false;
        _updateMarkerScreens();
      }
    }
  }

  List<LatLng> _curvedRoute(LatLng start, LatLng mid, LatLng end) {
    final c1 = _perpOffset(start, mid, 0.42);
    final c2 = _perpOffset(mid, end, -0.38);
    return [
      ..._quadraticPoints(start, c1, mid, 24),
      ..._quadraticPoints(mid, c2, end, 24).skip(1),
    ];
  }

  LatLng _perpOffset(LatLng a, LatLng b, double factor) {
    final midLat = (a.latitude + b.latitude) / 2;
    final midLng = (a.longitude + b.longitude) / 2;
    final dLat = b.latitude - a.latitude;
    final dLng = b.longitude - a.longitude;
    return LatLng(midLat - dLng * factor, midLng + dLat * factor);
  }

  List<LatLng> _quadraticPoints(LatLng p0, LatLng p1, LatLng p2, int steps) {
    final points = <LatLng>[];
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final u = 1 - t;
      points.add(
        LatLng(
          u * u * p0.latitude + 2 * u * t * p1.latitude + t * t * p2.latitude,
          u * u * p0.longitude +
              2 * u * t * p1.longitude +
              t * t * p2.longitude,
        ),
      );
    }
    return points;
  }

  void _measurePanel() {
    if (!mounted) return;
    final box = _panelKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final height = box.size.height;
    if ((height - _panelHeight).abs() < 1) return;
    setState(() => _panelHeight = height);
    // Changing the map padding does not move the camera by itself.
    _fitRouteInView().then((_) => _updateMarkerScreens());
  }

  Future<void> _fitRouteInView() async {
    final controller = _mapController;
    if (controller == null) return;

    final lats = [restaurantLoc.latitude, riderLoc.latitude, homeLoc.latitude];
    final lngs = [
      restaurantLoc.longitude,
      riderLoc.longitude,
      homeLoc.longitude,
    ];
    final bounds = LatLngBounds(
      southwest: LatLng(
        lats.reduce(math.min) - 0.0008,
        lngs.reduce(math.min) - 0.0008,
      ),
      northeast: LatLng(
        lats.reduce(math.max) + 0.0008,
        lngs.reduce(math.max) + 0.0008,
      ),
    );
    await controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 88));
  }

  Widget _routePin({
    required Offset? screen,
    required IconData icon,
    double size = 34,
  }) {
    if (screen == null) return const SizedBox.shrink();
    // Map screen coordinates are measured from the left edge in every
    // language, so the pin must not flip in Arabic (start = right in RTL put
    // the store and home pins in each other's place).
    return Positioned(
      left: screen.dx - size / 2,
      top: screen.dy - size / 2,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFFFF5216),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF5216).withValues(alpha: 0.35),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: size * 0.52),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePanel());
    return Scaffold(
      backgroundColor: const Color(0xFFFFFDF9),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          color: const Color(0xFFFFFDF9),
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 10,
            left: 16,
            right: 16,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppBackButton(onTap: () => Navigator.pop(context)),
              ),
              Text(
                'orders_track_order'.trParams({'code': widget.orderId}),
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  tooltip: 'ease_help_title'.tr,
                  icon: const Icon(
                    Icons.support_agent_rounded,
                    color: Color(0xFFFF5216),
                  ),
                  onPressed: () => HelpSheet.show(
                    orderCode: widget.orderId,
                    orderId: widget.apiOrderId,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      // A self-pickup order has no delivery route: no map, just the status
      // steps and where to collect it.
      body: _isPickup
          ? SingleChildScrollView(
              padding: const EdgeInsets.only(top: 8),
              child: _panel(context),
            )
          : Stack(
              children: [
                // 1. Google Map View
                Positioned.fill(
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: riderLoc,
                      zoom: 15.0,
                    ),
                    onMapCreated: (controller) async {
                      _mapController = controller;
                      await _fitRouteInView();
                      await _updateMarkerScreens();
                    },
                    onCameraMove: (_) => _updateMarkerScreens(),
                    onCameraIdle: _updateMarkerScreens,
                    style: lightMapStyle,
                    polylines: _polylines,
                    padding: EdgeInsets.only(bottom: _panelHeight, top: 8),
                    zoomControlsEnabled: false,
                    myLocationButtonEnabled: false,
                    compassEnabled: false,
                    mapToolbarEnabled: false,
                    rotateGesturesEnabled: false,
                    tiltGesturesEnabled: false,
                  ),
                ),

                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 220,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFFFFFDF9).withValues(alpha: 0),
                            const Color(0xFFFFFDF9).withValues(alpha: 0.55),
                            const Color(0xFFFFFDF9),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),

                _routePin(
                  screen: _storeScreen,
                  icon: Icons.restaurant,
                  size: 34,
                ),
                _routePin(
                  screen: _homeScreen,
                  icon: Icons.home_rounded,
                  size: 34,
                ),
                if (_hasDriverLocation)
                  _routePin(
                    screen: _riderScreen,
                    icon: Icons.delivery_dining_rounded,
                    size: 48,
                  ),

                // 2. Sliding bottom panel card overlay
                Align(
                  alignment: Alignment.bottomCenter,
                  child: KeyedSubtree(key: _panelKey, child: _panel(context)),
                ),
              ],
            ),
    );
  }

  Widget _panel(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewPaddingOf(context).bottom + 16,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF9),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFEAD8C9), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.apiOrderId != null && tracking?.isFinished != true)
            PendingChangesNotice(
              orderId: widget.apiOrderId!,
              orderCode: widget.orderId,
            ),
          TrackingSummary(
            tracking: tracking,
            error: trackingError,
            fallbackOrderCode: widget.orderId,
            selfPickup: _isPickup,
          ),
        ],
      ),
    );
  }
}

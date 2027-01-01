import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/select_location_controller.dart';
import '../../core/network/api_exception.dart';
import '../../models/service_repository.dart';
import '../../utils/api_language.dart';

import '../../utils/app_fonts.dart';

/// Loads a service vertical's providers near the selected location and
/// builds one card per provider, with loading, empty and error states.
class ServiceProviderList extends StatefulWidget {
  const ServiceProviderList({
    super.key,
    required this.vertical,
    required this.cardBuilder,
    this.emptyText,
  });

  final String vertical;
  final Widget Function(Map<String, String> provider) cardBuilder;

  /// Shown when no provider is found; defaults to a translated message.
  final String? emptyText;

  @override
  State<ServiceProviderList> createState() => _ServiceProviderListState();
}

class _ServiceProviderListState extends State<ServiceProviderList> {
  late Future<List<Map<String, String>>> _providers;
  late final Worker _locationWorker;

  @override
  void initState() {
    super.initState();
    _providers = _load();
    // The providers are those near the delivery address: a new address left
    // the old list on screen until the page was opened again (CAT-02).
    _locationWorker = ever<int>(SelectLocationController.locationRevision, (_) {
      if (mounted) _reload();
    });
  }

  @override
  void dispose() {
    _locationWorker.dispose();
    super.dispose();
  }

  // setState must not return the Future: that throws in debug builds, which
  // also kept Retry from doing anything there.
  void _reload() => setState(() {
    _providers = _load();
  });

  Future<List<Map<String, String>>> _load() {
    if (!Get.isRegistered<ServiceRepository>()) {
      return Future.value(const []);
    }
    return Get.find<ServiceRepository>().fetchProviders(
      vertical: widget.vertical,
      latitude: SelectLocationController.selectedLatitude,
      longitude: SelectLocationController.selectedLongitude,
      language: apiLanguageCode(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, String>>>(
      future: _providers,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: CircularProgressIndicator(color: Color(0xFFFF5216)),
            ),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return _message(
            error is ApiException
                ? error.message
                : 'svc_providers_load_failed'.tr,
            retry: true,
          );
        }
        final providers = snapshot.data ?? const [];
        if (providers.isEmpty) {
          return _message(widget.emptyText ?? 'svc_no_providers'.tr);
        }
        return Column(
          children: [
            for (var i = 0; i < providers.length; i++) ...[
              if (i > 0) const SizedBox(height: 14),
              widget.cardBuilder(providers[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _message(String text, {bool retry = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: AppFonts.outfit(
                color: const Color(0xFFA59A94),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (retry)
              TextButton(
                onPressed: _reload,
                child: Text(
                  'retry'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFFFF5216),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

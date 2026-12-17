import 'package:shared_preferences/shared_preferences.dart';

/// Texts for the system incoming-call screen. It can be shown from the
/// background isolate (app closed), where GetX translations are not loaded, so
/// the language is read from the saved app language (`AppLocale`).
class CallTexts {
  CallTexts._(this.accept, this.decline, this.missed, this.caller, this.order);

  final String accept;
  final String decline;
  final String missed;

  /// Who is calling when the push has no name.
  final String caller;

  /// "Order @code".
  final String order;

  static Future<CallTexts> load() async {
    String code = 'ar';
    try {
      final prefs = await SharedPreferences.getInstance();
      code = prefs.getString('app_language') ?? 'ar';
    } catch (_) {}
    return switch (code) {
      'en' => CallTexts._(
        'Accept',
        'Decline',
        'Missed call',
        'Your driver',
        'Order @code',
      ),
      'fr' => CallTexts._(
        'Répondre',
        'Refuser',
        'Appel manqué',
        'Votre livreur',
        'Commande @code',
      ),
      _ => CallTexts._('رد', 'رفض', 'مكالمة فائتة', 'سائقك', 'الطلب @code'),
    };
  }
}

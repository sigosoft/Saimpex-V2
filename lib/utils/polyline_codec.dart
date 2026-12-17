import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Decodes Google's encoded polyline (the `encoded_polyline` of
/// `GET customer/orderRoute`, API doc §6.61) into map points.
/// Returns an empty list for empty or malformed input.
List<LatLng> decodePolyline(String encoded) {
  final points = <LatLng>[];
  var index = 0;
  var lat = 0;
  var lng = 0;
  try {
    while (index < encoded.length) {
      for (var coord = 0; coord < 2; coord++) {
        var shift = 0;
        var result = 0;
        int byte;
        do {
          byte = encoded.codeUnitAt(index++) - 63;
          result |= (byte & 0x1f) << shift;
          shift += 5;
        } while (byte >= 0x20);
        final delta = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
        if (coord == 0) {
          lat += delta;
        } else {
          lng += delta;
        }
      }
      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
  } on RangeError {
    return const [];
  }
  return points;
}

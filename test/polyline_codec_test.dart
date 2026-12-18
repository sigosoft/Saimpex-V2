import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/utils/polyline_codec.dart';

void main() {
  test('decodes Google\'s documented example', () {
    // https://developers.google.com/maps/documentation/utilities/polylinealgorithm
    final points = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(points.length, 3);
    expect(points[0].latitude, closeTo(38.5, 1e-6));
    expect(points[0].longitude, closeTo(-120.2, 1e-6));
    expect(points[1].latitude, closeTo(40.7, 1e-6));
    expect(points[2].longitude, closeTo(-126.453, 1e-6));
  });

  test('empty or broken input gives no points', () {
    expect(decodePolyline(''), isEmpty);
    expect(decodePolyline('_p~iF~'), isEmpty);
  });
}

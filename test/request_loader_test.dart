import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:saimpex_v2/core/network/request_loader.dart';

RequestOptions _req(
  String method,
  String path, {
  Map<String, dynamic>? extra,
}) => RequestOptions(path: path, method: method, extra: extra);

void main() {
  bool show(String method, String path, {bool own = true}) =>
      RequestLoader.shouldShow(_req(method, path), isOwnApi: own);

  test('POSTs that act show the loader', () {
    for (final p in [
      'customer/addresses/save',
      'customer/catalog/cart/add',
      'customer/cart/item/delete',
      'customer/cancelOrder',
      'customer/catalog/checkout',
      'customer/orders/12/payOnline',
      'customer/wallet/topup',
      'customer/submitRating',
      'customer/updateProfile',
    ]) {
      expect(show('POST', p), isTrue, reason: p);
    }
  });

  test('reads, searches and background POSTs do not', () {
    for (final p in [
      'customer/homeHub',
      'customer/restaurantSearchV2',
      'customer/restaurant/items',
      'customer/courier/quote',
      'customer/updateLocation',
      'customer/chat/sendMessage',
      'customer/chatbot/message',
      'customer/calls/3/accept',
      'customer/cart/update',
      'customer/catalog/cart/update',
      'customer/favourites/toggle',
    ]) {
      expect(show('POST', p), isFalse, reason: p);
    }
  });

  test('GETs and other hosts never show it; extra can force either way', () {
    expect(show('GET', 'customer/addresses/save'), isFalse);
    expect(show('POST', 'customer/addresses/save', own: false), isFalse);
    expect(
      RequestLoader.shouldShow(
        _req('POST', 'customer/homeHub', extra: {RequestLoader.extraKey: true}),
        isOwnApi: true,
      ),
      isTrue,
    );
    expect(
      RequestLoader.shouldShow(
        _req(
          'POST',
          'customer/addresses/save',
          extra: {RequestLoader.extraKey: false},
        ),
        isOwnApi: true,
      ),
      isFalse,
    );
  });

  test('begin and end are safe to repeat', () {
    final o = _req('POST', 'customer/addresses/save');
    RequestLoader.begin(o);
    RequestLoader.begin(o); // a retry of the same request
    RequestLoader.end(o);
    RequestLoader.end(o); // already ended
    expect(o.extra['_request_loader_active'], isFalse);
  });

  widgetTests();
}

void widgetTests() {
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      GetMaterialApp(home: const Scaffold(body: Text('screen'))),
    );
    await tester.pump();
  }

  testWidgets('spinner appears after 250 ms and goes when the request ends', (
    tester,
  ) async {
    await pumpApp(tester);
    final o = _req('POST', 'customer/addresses/save');

    RequestLoader.begin(o);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    RequestLoader.end(o);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a fast request never shows it', (tester) async {
    await pumpApp(tester);
    final o = _req('POST', 'customer/addresses/save');
    RequestLoader.begin(o);
    await tester.pump(const Duration(milliseconds: 100));
    RequestLoader.end(o);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('overlapping requests share one spinner until both end', (
    tester,
  ) async {
    await pumpApp(tester);
    final a = _req('POST', 'customer/addresses/save');
    final b = _req('POST', 'customer/cancelOrder');
    RequestLoader.begin(a);
    RequestLoader.begin(b);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    RequestLoader.end(a);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    RequestLoader.end(b);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}

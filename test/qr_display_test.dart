import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flea_market/models/service_order_model.dart';
import 'package:flea_market/screens/provider/qr_display_dialog.dart';

void main() {
  testWidgets('QrDisplayDialog renders QR code without layout errors', (tester) async {
    final order = ServiceOrder(
      id: 'ord_test',
      offerId: 'offer_01',
      offerTitle: 'Plomería de emergencia en Riobamba',
      categoryName: 'Plomería',
      clientId: 'client_1',
      clientName: 'Johanna Párraga',
      providerId: 'prov_1',
      providerName: 'Mateo Yucta',
      providerPhone: '0998123456',
      agreedPrice: 25.0,
      scheduledDate: DateTime(2026, 12, 2),
      status: ServiceOrderStatus.enProgreso,
      qrVerificationCode: 'FM-VAL-123456',
      createdAt: DateTime(2026, 12, 2),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => QrDisplayDialog.show(context, order),
              child: const Text('Abrir QR'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir QR'));
    await tester.pumpAndSettle();

    expect(find.text('Código QR del Servicio'), findsOneWidget);
    expect(find.text('Token: FM-VAL-123456'), findsOneWidget);
    expect(find.byType(QrDisplayDialog), findsOneWidget);
  });

  testWidgets('QrDisplayDialog generates fallback token if qrVerificationCode is empty', (tester) async {
    final legacyOrder = ServiceOrder.fromJson({
      'id': 'ord_legacy',
      'offerId': 'offer_01',
      'offerTitle': 'Servicio legado',
      'categoryName': 'Varios',
      'clientId': 'c1',
      'clientName': 'Cliente',
      'providerId': 'p1',
      'providerName': 'Prestador',
      'providerPhone': '0990000000',
      'agreedPrice': 15.0,
      'scheduledDate': '2026-12-02T10:00:00.000',
      'status': 'enProgreso',
      'qrVerificationCode': '',
      'createdAt': '2026-12-02T10:00:00.000',
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => QrDisplayDialog.show(context, legacyOrder),
              child: const Text('Abrir QR'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir QR'));
    await tester.pumpAndSettle();

    expect(find.text('Token: FM-VAL-ord_legacy'), findsOneWidget);
  });
}

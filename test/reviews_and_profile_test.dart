import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flea_market/models/review_model.dart';
import 'package:flea_market/widgets/reviews_summary_card.dart';

void main() {
  testWidgets('ReviewsSummaryCard computes average and star distribution', (tester) async {
    final reviews = [
      ReviewModel(
        id: 'r1',
        orderId: 'o1',
        offerTitle: 'Electricidad',
        clientId: 'c1',
        clientName: 'Ana',
        providerId: 'p1',
        rating: 5.0,
        comment: 'Excelente',
        createdAt: DateTime(2026, 12, 1),
      ),
      ReviewModel(
        id: 'r2',
        orderId: 'o2',
        offerTitle: 'Plomería',
        clientId: 'c2',
        clientName: 'Luis',
        providerId: 'p1',
        rating: 3.0,
        comment: 'Aceptable',
        createdAt: DateTime(2026, 12, 2),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReviewsSummaryCard(reviews: reviews),
        ),
      ),
    );

    expect(find.text('4.0'), findsOneWidget);
    expect(find.text('2 reseñas'), findsOneWidget);
    expect(find.text('Verificadas QR'), findsOneWidget);
    expect(find.text('5★'), findsOneWidget);
    expect(find.text('1★'), findsOneWidget);
  });
}

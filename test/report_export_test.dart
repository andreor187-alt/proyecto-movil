import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flea_market/providers/admin_provider.dart';
import 'package:flea_market/services/report_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AdminProvider.generatePdfReport generates valid PDF bytes', () async {
    final adminProvider = AdminProvider();
    final bytes = await adminProvider.generatePdfReport(
      totalUsers: 10,
      totalOffers: 5,
      completedOrders: 3,
      activeOffers: 4,
      suspendedUsers: 1,
      adminName: 'Ing. Carlos Guamán',
    );

    expect(bytes.isNotEmpty, isTrue);
    // Valid PDF header starts with %PDF
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('ReportExportService.saveReportBytes handles MissingPluginException fallback cleanly', () async {
    final adminProvider = AdminProvider();
    final bytes = await adminProvider.generatePdfReport(
      totalUsers: 4,
      totalOffers: 2,
      completedOrders: 1,
    );

    final path = await ReportExportService().saveReportBytes(
      bytes: bytes,
      extension: 'pdf',
      customPrefix: 'test_reporte_fleamarket',
    );

    final savedFile = File(path);
    expect(await savedFile.exists(), isTrue);
    expect(await savedFile.length(), equals(bytes.length));
    await savedFile.delete();
  });
}

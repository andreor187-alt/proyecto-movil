import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/review_model.dart';
import '../models/service_order_model.dart';
import 'report_export_service.dart';

/// Genera y exporta el Comprobante Oficial PDF de Conformidad QR para órdenes completadas.
class QrReceiptPdfService {
  static final QrReceiptPdfService _instance = QrReceiptPdfService._internal();
  factory QrReceiptPdfService() => _instance;
  QrReceiptPdfService._internal();

  static const String _logoAssetPath =
      'assets/images/logo_escudo_sin_fondo.png';

  String _asciiSafe(String text) {
    return text
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('Á', 'A')
        .replaceAll('É', 'E')
        .replaceAll('Í', 'I')
        .replaceAll('Ó', 'O')
        .replaceAll('Ú', 'U')
        .replaceAll('Ü', 'U')
        .replaceAll('ñ', 'n')
        .replaceAll('Ñ', 'N')
        .replaceAll('¿', '')
        .replaceAll('¡', '')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('•', '-')
        .replaceAll('·', '-');
  }

  Future<pw.MemoryImage?> _loadShieldLogo(Uint8List? providedBytes) async {
    try {
      if (providedBytes != null && providedBytes.isNotEmpty) {
        return pw.MemoryImage(providedBytes);
      }
      final data = await rootBundle.load(_logoAssetPath);
      final bytes = data.buffer.asUint8List();
      if (bytes.isEmpty) return null;
      return pw.MemoryImage(bytes);
    } catch (_) {
      // En tests unitarios sin binding/assets se omite con fallback limpio.
      return null;
    }
  }

  pw.Widget _starIcon({required bool filled}) {
    final fillHex = filled ? '#D97706' : '#D6D3CD';
    final svg = '''
<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
  <path fill="$fillHex" d="M12 2.2l2.92 5.91 6.53.95-4.72 4.6 1.11 6.5L12 17.1l-5.84 3.06 1.11-6.5-4.72-4.6 6.53-.95L12 2.2z"/>
</svg>
''';
    return pw.SvgImage(svg: svg, width: 13, height: 13);
  }

  /// Construye los bytes PDF del acta oficial de conformidad del servicio validado con QR.
  Future<Uint8List> generateReceiptBytes(
    ServiceOrder order, {
    ReviewModel? review,
    Uint8List? logoBytes,
  }) async {
    final doc = pw.Document();
    final logoImage = await _loadShieldLogo(logoBytes);

    const petrol = PdfColor.fromInt(0xFF0A3845);
    const emerald = PdfColor.fromInt(0xFF0E7A77);
    const terracotta = PdfColor.fromInt(0xFFC4551A);
    const cream = PdfColor.fromInt(0xFFF7F5EF);
    const softTeal = PdfColor.fromInt(0xFFEAF4F4);
    const warmAmberBg = PdfColor.fromInt(0xFFFFFBEB);
    const warmAmberBorder = PdfColor.fromInt(0xFFE5C98B);
    const warmAmberText = PdfColor.fromInt(0xFFB45309);
    const borderCol = PdfColor.fromInt(0xFFE5DFD2);
    const muted = PdfColor.fromInt(0xFF5C6B73);

    final token = order.qrVerificationCode.trim().isNotEmpty
        ? order.qrVerificationCode.trim()
        : 'FM-VAL-${order.id}';
    final completedAt = order.completedAt ?? DateTime.now();
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    final categoryText = order.categoryName.trim().isNotEmpty
        ? _asciiSafe(order.categoryName.trim())
        : 'Oficio General';
    final phoneText = order.providerPhone.trim().isNotEmpty
        ? _asciiSafe(order.providerPhone.trim())
        : 'Contacto en plataforma';
    final summaryText = order.serviceSummary?.trim() ?? '';

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // 1. Cabecera institucional con escudo oficial
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
                decoration: pw.BoxDecoration(
                  color: petrol,
                  borderRadius: pw.BorderRadius.circular(12),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Expanded(
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Container(
                            width: 48,
                            height: 48,
                            padding: const pw.EdgeInsets.all(4),
                            decoration: pw.BoxDecoration(
                              color: PdfColors.white,
                              borderRadius: pw.BorderRadius.circular(10),
                            ),
                            child: logoImage != null
                                ? pw.Image(logoImage, fit: pw.BoxFit.contain)
                                : pw.Center(
                                    child: pw.Text(
                                      'FM',
                                      style: pw.TextStyle(
                                        color: petrol,
                                        fontSize: 16,
                                        fontWeight: pw.FontWeight.bold,
                                      ),
                                    ),
                                  ),
                          ),
                          pw.SizedBox(width: 12),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  'FLEAMARKET RIOBAMBA',
                                  style: pw.TextStyle(
                                    color: PdfColors.white,
                                    fontSize: 16,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  'COMPROBANTE OFICIAL DE CONFORMIDAD QR',
                                  style: pw.TextStyle(
                                    color: const PdfColor.fromInt(0xFFF7B27A),
                                    fontSize: 9.5,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  'Red de Oficios Calificados - Chimborazo, Ecuador',
                                  style: const pw.TextStyle(
                                    color: PdfColor.fromInt(0xFFCBD5E1),
                                    fontSize: 8.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(
                            color: emerald,
                            borderRadius: pw.BorderRadius.circular(6),
                          ),
                          child: pw.Text(
                            'VALIDADO QR',
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 9.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        pw.Text(
                          'Orden #${_asciiSafe(order.id)}',
                          style: const pw.TextStyle(
                            color: PdfColor.fromInt(0xFFE2E8F0),
                            fontSize: 8.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // 2. Datos de las Partes (Cliente y Prestador en 2 columnas)
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(12),
                      decoration: pw.BoxDecoration(
                        color: cream,
                        borderRadius: pw.BorderRadius.circular(9),
                        border: pw.Border.all(color: borderCol),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'DATOS DEL CLIENTE',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: emerald,
                            ),
                          ),
                          pw.SizedBox(height: 5),
                          pw.Text(
                            _asciiSafe(order.clientName),
                            style: pw.TextStyle(
                              fontSize: 11.5,
                              fontWeight: pw.FontWeight.bold,
                              color: petrol,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          _compactMeta(
                            'Ciudad:',
                            'Riobamba, Chimborazo',
                            muted,
                            petrol,
                          ),
                          _compactMeta(
                            'Solicitado:',
                            fmt.format(order.createdAt),
                            muted,
                            petrol,
                          ),
                        ],
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(12),
                      decoration: pw.BoxDecoration(
                        color: cream,
                        borderRadius: pw.BorderRadius.circular(9),
                        border: pw.Border.all(color: borderCol),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'DATOS DEL PRESTADOR / TECNICO',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: emerald,
                            ),
                          ),
                          pw.SizedBox(height: 5),
                          pw.Text(
                            _asciiSafe(order.providerName),
                            style: pw.TextStyle(
                              fontSize: 11.5,
                              fontWeight: pw.FontWeight.bold,
                              color: petrol,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          _compactMeta('Telefono:', phoneText, muted, petrol),
                          _compactMeta(
                            'Validado QR:',
                            fmt.format(completedAt),
                            muted,
                            petrol,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 14),

              // 3. Desglose del Servicio y Monto Acordado
              pw.Container(
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(10),
                  border: pw.Border.all(color: borderCol),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    // Cabecera de tabla
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: const pw.BoxDecoration(
                        color: softTeal,
                        borderRadius: pw.BorderRadius.only(
                          topLeft: pw.Radius.circular(9),
                          topRight: pw.Radius.circular(9),
                        ),
                      ),
                      child: pw.Row(
                        children: [
                          pw.Expanded(
                            flex: 5,
                            child: pw.Text(
                              'CONCEPTO / SERVICIO',
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                                color: petrol,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 3,
                            child: pw.Text(
                              'OFICIO',
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                                color: petrol,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 2,
                            child: pw.Text(
                              'IMPORTE',
                              textAlign: pw.TextAlign.right,
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                                color: petrol,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Fila de servicio
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Expanded(
                            flex: 5,
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  _asciiSafe(order.offerTitle),
                                  style: pw.TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: petrol,
                                  ),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  order.materialsMode != null
                                      ? _asciiSafe(
                                          'Modalidad: ${order.materialsMode!.label}',
                                        )
                                      : 'Servicio ocasional presencial - Acuerdo directo',
                                  style: const pw.TextStyle(
                                    fontSize: 8.5,
                                    color: muted,
                                  ),
                                ),
                                if (order.materialsDetail != null &&
                                    order.materialsDetail!.trim().isNotEmpty)
                                  pw.Padding(
                                    padding: const pw.EdgeInsets.only(top: 2),
                                    child: pw.Text(
                                      _asciiSafe(
                                        'Materiales: ${order.materialsDetail!.trim()}',
                                      ),
                                      style: const pw.TextStyle(
                                        fontSize: 8.5,
                                        color: petrol,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          pw.Expanded(
                            flex: 3,
                            child: pw.Text(
                              categoryText,
                              style: const pw.TextStyle(
                                fontSize: 9.5,
                                color: petrol,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 2,
                            child: pw.Text(
                              '\$${order.effectivePrice.toStringAsFixed(2)}',
                              textAlign: pw.TextAlign.right,
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: petrol,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Alcance / Resumen del cliente si existe
                    if (summaryText.isNotEmpty)
                      pw.Container(
                        margin: const pw.EdgeInsets.fromLTRB(14, 0, 14, 10),
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: const pw.BoxDecoration(
                          color: cream,
                          border: pw.Border(
                            left: pw.BorderSide(color: emerald, width: 3),
                          ),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'ALCANCE / RESUMEN DEL SERVICIO REQUERIDO',
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                                color: emerald,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              _asciiSafe(summaryText),
                              style: const pw.TextStyle(
                                fontSize: 9.5,
                                color: petrol,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Desglose de totales
                    pw.Divider(color: borderCol, height: 1, thickness: 1),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: const pw.BoxDecoration(
                        color: cream,
                        borderRadius: pw.BorderRadius.only(
                          bottomLeft: pw.Radius.circular(9),
                          bottomRight: pw.Radius.circular(9),
                        ),
                      ),
                      child: pw.Column(
                        children: [
                          if (order.materialsMode ==
                                  MaterialsResponsibility.provider &&
                              order.effectiveMaterialsCost > 0) ...[
                            _amountRow(
                              'Mano de obra',
                              '\$${order.effectiveLaborPrice.toStringAsFixed(2)} USD',
                              muted,
                              petrol,
                            ),
                            pw.SizedBox(height: 4),
                            _amountRow(
                              'Materiales provistos por el prestador',
                              '\$${order.effectiveMaterialsCost.toStringAsFixed(2)} USD',
                              muted,
                              terracotta,
                            ),
                          ] else
                            _amountRow(
                              order.materialsMode != null
                                  ? _asciiSafe(
                                      'Subtotal (${order.materialsMode!.shortLabel})',
                                    )
                                  : 'Subtotal del servicio',
                              '\$${order.effectivePrice.toStringAsFixed(2)} USD',
                              muted,
                              petrol,
                            ),
                          pw.SizedBox(height: 4),
                          _amountRow(
                            'Comision de plataforma FleaMarket',
                            '\$0.00 USD (0% - Acuerdo directo)',
                            muted,
                            emerald,
                          ),
                          pw.SizedBox(height: 6),
                          pw.Divider(color: borderCol, height: 1),
                          pw.SizedBox(height: 7),
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                order.hasFinalSettlement
                                    ? 'TOTAL REAL VALIDADO'
                                    : 'TOTAL ACORDADO',
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: petrol,
                                ),
                              ),
                              pw.Text(
                                '\$${order.effectivePrice.toStringAsFixed(2)} USD',
                                style: pw.TextStyle(
                                  fontSize: 16,
                                  fontWeight: pw.FontWeight.bold,
                                  color: terracotta,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // 4. Calificación y Reseña del Cliente
              if (review != null)
                pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: warmAmberBg,
                    borderRadius: pw.BorderRadius.circular(9),
                    border: pw.Border.all(color: warmAmberBorder),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'CALIFICACION DEL CLIENTE',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: warmAmberText,
                            ),
                          ),
                          pw.Row(
                            children: [
                              for (int i = 1; i <= 5; i++) ...[
                                _starIcon(filled: i <= review.rating.round()),
                                if (i < 5) pw.SizedBox(width: 2),
                              ],
                              pw.SizedBox(width: 6),
                              pw.Text(
                                '${review.rating.toStringAsFixed(1)} / 5.0',
                                style: pw.TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: petrol,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (review.comment.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 5),
                        pw.Text(
                          '"${_asciiSafe(review.comment.trim())}"',
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontStyle: pw.FontStyle.italic,
                            color: petrol,
                          ),
                        ),
                      ],
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Evaluado por ${_asciiSafe(review.clientName)} el ${fmt.format(review.createdAt)}',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                )
              else
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: pw.BoxDecoration(
                    color: cream,
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: borderCol),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'CALIFICACION DEL CLIENTE',
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: muted,
                        ),
                      ),
                      pw.Text(
                        'Pendiente de evaluacion en la plataforma',
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              pw.SizedBox(height: 14),

              // 5. Sello QR criptográfico verificable
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  borderRadius: pw.BorderRadius.circular(10),
                  border: pw.Border.all(color: emerald, width: 1.4),
                ),
                child: pw.Row(
                  children: [
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: token,
                      width: 82,
                      height: 82,
                      color: petrol,
                    ),
                    pw.SizedBox(width: 14),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'TRAZABILIDAD DE CONFORMIDAD',
                            style: pw.TextStyle(
                              fontSize: 9.5,
                              fontWeight: pw.FontWeight.bold,
                              color: emerald,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'Token QR: ${_asciiSafe(token)}',
                            style: pw.TextStyle(
                              fontSize: 10.5,
                              fontWeight: pw.FontWeight.bold,
                              color: petrol,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'Ambas partes confirman que el servicio ocasional descrito fue ejecutado a satisfaccion en Riobamba mediante validacion presencial por codigo QR en la plataforma FleaMarket.',
                            style: const pw.TextStyle(
                              fontSize: 8.8,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              pw.Spacer(),

              // 6. Firmas digitales de conformidad
              pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      children: [
                        pw.Divider(color: borderCol, thickness: 1),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          _asciiSafe(order.clientName),
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                            color: petrol,
                          ),
                        ),
                        pw.Text(
                          'Conformidad del Cliente (QR escaneado)',
                          style: const pw.TextStyle(
                            fontSize: 8,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 28),
                  pw.Expanded(
                    child: pw.Column(
                      children: [
                        pw.Divider(color: borderCol, thickness: 1),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          _asciiSafe(order.providerName),
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                            color: petrol,
                          ),
                        ),
                        pw.Text(
                          'Conformidad del Prestador (Red Riobamba)',
                          style: const pw.TextStyle(
                            fontSize: 8,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),

              // 7. Pie de página institucional
              pw.Divider(color: borderCol),
              pw.Text(
                'Documento generado automaticamente por FleaMarket Riobamba - ${fmt.format(DateTime.now())}',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 8.5, color: muted),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Acta digital de conformidad del servicio ocasional. No reemplaza factura tributaria SRI.',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(
                  fontSize: 7.5,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          );
        },
      ),
    );

    return Uint8List.fromList(await doc.save());
  }

  pw.Widget _compactMeta(
    String label,
    String value,
    PdfColor labelColor,
    PdfColor valueColor,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: labelColor)),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _amountRow(
    String label,
    String value,
    PdfColor labelColor,
    PdfColor valueColor,
  ) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 9.5, color: labelColor)),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  /// Genera y guarda físicamente el comprobante PDF en el dispositivo / descarga web.
  Future<String> exportReceiptPdf(
    ServiceOrder order, {
    ReviewModel? review,
  }) async {
    final bytes = await generateReceiptBytes(order, review: review);
    return ReportExportService().saveReportBytes(
      bytes: bytes,
      extension: 'pdf',
      customPrefix: 'comprobante_qr_${order.id}',
    );
  }
}

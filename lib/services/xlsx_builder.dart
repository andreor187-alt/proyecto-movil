import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';

/// Definición de una hoja de cálculo para el libro Excel (.xlsx).
class XlsxSheetData {
  final String name;
  final List<String> headers;
  final List<List<Object?>> rows;

  const XlsxSheetData({
    required this.name,
    required this.headers,
    required this.rows,
  });
}

/// Generador nativo de archivos Excel reales (.xlsx / Office Open XML)
/// usando `package:archive`, con múltiples hojas, encabezados estilizados
/// en Petróleo FleaMarket y soporte completo de caracteres UTF-8 en español.
class XlsxWorkbookBuilder {
  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _sanitizeSheetName(String raw, int index) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ')
        .trim();
    final safe = cleaned.isEmpty ? 'Hoja_$index' : cleaned;
    return safe.length > 31 ? safe.substring(0, 31) : safe;
  }

  static String _colLetters(int colIndexZeroBased) {
    int n = colIndexZeroBased + 1;
    final chars = <String>[];
    while (n > 0) {
      final rem = (n - 1) % 26;
      chars.add(String.fromCharCode(65 + rem));
      n = (n - 1) ~/ 26;
    }
    return chars.reversed.join();
  }

  static String _buildSheetXml(XlsxSheetData sheet) {
    final colCount = sheet.headers.length;
    final colWidths = List<int>.generate(
      colCount,
      (i) => (sheet.headers[i].length + 5).clamp(12, 42),
    );
    for (final row in sheet.rows) {
      for (int c = 0; c < row.length && c < colCount; c++) {
        final len = (row[c]?.toString() ?? '').length + 4;
        if (len > colWidths[c]) {
          colWidths[c] = len.clamp(12, 48);
        }
      }
    }

    final sb = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..writeln(
          '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
      ..writeln('<cols>');

    for (int c = 0; c < colCount; c++) {
      sb.writeln(
          '<col min="${c + 1}" max="${c + 1}" width="${colWidths[c]}" customWidth="1"/>');
    }
    sb
      ..writeln('</cols>')
      ..writeln('<sheetData>');

    // Fila 1: encabezados con estilo 1 (fondo petróleo #0A3845, texto blanco negrita)
    sb.write('<row r="1" ht="24" customHeight="1">');
    for (int c = 0; c < colCount; c++) {
      final ref = '${_colLetters(c)}1';
      sb.write(
        '<c r="$ref" t="inlineStr" s="1"><is><t>${_escapeXml(sheet.headers[c])}</t></is></c>',
      );
    }
    sb.writeln('</row>');

    // Filas de datos
    for (int r = 0; r < sheet.rows.length; r++) {
      final excelRow = r + 2;
      final row = sheet.rows[r];
      sb.write('<row r="$excelRow">');
      for (int c = 0; c < row.length; c++) {
        final ref = '${_colLetters(c)}$excelRow';
        final val = row[c];
        if (val == null) {
          sb.write('<c r="$ref" t="inlineStr"><is><t></t></is></c>');
        } else if (val is num && val.isFinite) {
          sb.write('<c r="$ref" s="2"><v>$val</v></c>');
        } else {
          sb.write(
            '<c r="$ref" t="inlineStr" s="2"><is><t>${_escapeXml(val.toString())}</t></is></c>',
          );
        }
      }
      sb.writeln('</row>');
    }

    sb
      ..writeln('</sheetData>')
      ..writeln('</worksheet>');
    return sb.toString();
  }

  /// Construye un archivo `.xlsx` válido en memoria listo para guardar o compartir.
  static Uint8List buildWorkbook(List<XlsxSheetData> sheets) {
    final archive = Archive();

    void addUtf8File(String path, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    // 1. [Content_Types].xml
    final contentTypes = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..writeln(
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
      ..writeln(
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
      ..writeln('<Default Extension="xml" ContentType="application/xml"/>')
      ..writeln(
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>')
      ..writeln(
          '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');
    for (int i = 0; i < sheets.length; i++) {
      contentTypes.writeln(
          '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
    }
    contentTypes.writeln('</Types>');
    addUtf8File('[Content_Types].xml', contentTypes.toString());

    // 2. _rels/.rels
    addUtf8File(
      '_rels/.rels',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
</Relationships>''',
    );

    // 3. xl/workbook.xml + xl/_rels/workbook.xml.rels
    final workbookXml = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..writeln(
          '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">')
      ..writeln('<sheets>');
    final wbRels = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..writeln(
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">')
      ..writeln(
          '<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>');

    for (int i = 0; i < sheets.length; i++) {
      final idx = i + 1;
      final safeName = _sanitizeSheetName(sheets[i].name, idx);
      workbookXml.writeln(
          '<sheet name="${_escapeXml(safeName)}" sheetId="$idx" r:id="rId$idx"/>');
      wbRels.writeln(
          '<Relationship Id="rId$idx" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$idx.xml"/>');
      addUtf8File('xl/worksheets/sheet$idx.xml', _buildSheetXml(sheets[i]));
    }

    workbookXml
      ..writeln('</sheets>')
      ..writeln('</workbook>');
    wbRels.writeln('</Relationships>');

    addUtf8File('xl/workbook.xml', workbookXml.toString());
    addUtf8File('xl/_rels/workbook.xml.rels', wbRels.toString());

    // 4. xl/styles.xml (Estilo 0 = default, Estilo 1 = Header Petróleo #0A3845 blanco negrita, Estilo 2 = celda limpia)
    addUtf8File(
      'xl/styles.xml',
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <fonts count="2">
    <font><sz val="11"/><color rgb="FF0F2429"/><name val="Calibri"/></font>
    <font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>
  </fonts>
  <fills count="3">
    <fill><patternFill patternType="none"/></fill>
    <fill><patternFill patternType="gray125"/></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FF0A3845"/><bgColor indexed="64"/></patternFill></fill>
  </fills>
  <borders count="2">
    <border><left/><right/><top/><bottom/><diagonal/></border>
    <border>
      <left style="thin"><color rgb="FFD8E2E0"/></left>
      <right style="thin"><color rgb="FFD8E2E0"/></right>
      <top style="thin"><color rgb="FFD8E2E0"/></top>
      <bottom style="thin"><color rgb="FFD8E2E0"/></bottom>
      <diagonal/>
    </border>
  </borders>
  <cellStyleXfs count="1">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>
  </cellStyleXfs>
  <cellXfs count="3">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
    <xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">
      <alignment horizontal="left" vertical="center" wrapText="1"/>
    </xf>
    <xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1">
      <alignment vertical="center" wrapText="1"/>
    </xf>
  </cellXfs>
</styleSheet>''',
    );

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }
}

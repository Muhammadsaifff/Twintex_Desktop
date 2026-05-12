import 'dart:io';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart';
import '../models/client.dart';
import '../models/summary.dart';
import '../models/bill.dart';
import '../models/income_statement.dart';
import 'firestore_service.dart';

class ExportService {
  final FirestoreService _firestoreService = FirestoreService();
  // Helper method to add professional header with logo (unused for now)
  // ignore: unused_element
  Future<double> _addProfessionalHeader(
    PdfPage page,
    PdfGraphics graphics,
    Size pageSize,
    String title,
    Client client,
  ) async {
    double yPosition = 30;

    // Load and add logo
    try {
      final logoData = await rootBundle.load('assets/logo.png');
      final logoBytes = logoData.buffer.asUint8List();
      final logoImage = PdfBitmap(logoBytes);

      // Draw logo in center
      final logoWidth = 80.0;
      final logoHeight = 60.0;
      final logoX = (pageSize.width - logoWidth) / 2;
      graphics.drawImage(
        logoImage,
        Rect.fromLTWH(logoX, yPosition, logoWidth, logoHeight),
      );
    } catch (e) {
      // If logo fails to load, draw a placeholder in center
      final logoWidth = 80.0;
      final logoHeight = 60.0;
      final logoX = (pageSize.width - logoWidth) / 2;
      graphics.drawRectangle(
        pen: PdfPen(PdfColor(0, 0, 0), width: 1),
        bounds: Rect.fromLTWH(logoX, yPosition, logoWidth, logoHeight),
      );
      graphics.drawString(
        'LOGO',
        PdfStandardFont(PdfFontFamily.helvetica, 10),
        bounds: Rect.fromLTWH(logoX + 20, yPosition + 25, 40, 15),
      );
    }

    // Company header (centered)
    graphics.drawString(
      'TWINTEX INDUSTRY',
      PdfStandardFont(PdfFontFamily.helvetica, 18, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 20),
    );
    yPosition += 25;

    // Company address (centered)
    graphics.drawString(
      'Industrial Area, Karachi, Pakistan',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 15),
    );
    yPosition += 15;

    graphics.drawString(
      'Phone: +92-21-1234567 | Email: info@twintex.com',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 15),
    );
    yPosition += 15;

    graphics.drawString(
      'NTN: B254948-5',
      PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 15),
    );
    yPosition += 30;

    // Document title
    graphics.drawString(
      title,
      PdfStandardFont(PdfFontFamily.helvetica, 16, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 20),
    );
    yPosition += 30;

    // Client information section
    graphics.drawRectangle(
      pen: PdfPen(PdfColor(0, 0, 0), width: 1),
      bounds: Rect.fromLTWH(30, yPosition, pageSize.width - 60, 60),
    );

    // Client header
    graphics.drawString(
      'CLIENT INFORMATION:',
      PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold),
      bounds: Rect.fromLTWH(40, yPosition + 10, 200, 15),
    );

    // Client details
    graphics.drawString(
      'Name: ${client.name}',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      bounds: Rect.fromLTWH(40, yPosition + 25, pageSize.width - 80, 15),
    );

    graphics.drawString(
      'Address: ${client.address}',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      bounds: Rect.fromLTWH(40, yPosition + 40, pageSize.width - 80, 15),
    );

    // Right side - Date info
    graphics.drawString(
      'Generated: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      bounds: Rect.fromLTWH(pageSize.width - 200, yPosition + 25, 150, 15),
    );

    graphics.drawString(
      'NTN: ${client.ntn}',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      bounds: Rect.fromLTWH(pageSize.width - 200, yPosition + 40, 150, 15),
    );

    yPosition += 70;
    return yPosition;
  }

  // Export Summary to PDF
  Future<String> exportSummaryToPdf(Summary summary, Client client) async {
    // Enrich summary with correct opening balances before exporting
    final enrichedSummary = await enrichSummaryWithOpeningBalances(
      summary,
      ({
        required String clientId,
        required String currentMonth,
        required String size,
        required String color,
        required String type,
        required DateTime currentSummaryDate,
      }) => _firestoreService.getPreviousMonthClosingBalance(
        clientId: clientId,
        currentMonth: currentMonth,
        size: size,
        color: color,
        type: type,
        currentSummaryDate: currentSummaryDate,
      ),
    );

    final PdfDocument document = PdfDocument();
    final PdfPage page = document.pages.add();
    final PdfGraphics graphics = page.graphics;

    // Title
    graphics.drawString(
      'Summary Report - ${client.name}',
      PdfStandardFont(PdfFontFamily.helvetica, 18, style: PdfFontStyle.bold),
      bounds: const Rect.fromLTRB(0, 0, 500, 30),
    );

    // Client details
    graphics.drawString(
      'Client: ${client.name}\nAddress: ${client.address}\nNTN: ${client.ntn}\nMonth: ${enrichedSummary.month}',
      PdfStandardFont(PdfFontFamily.helvetica, 12),
      bounds: const Rect.fromLTRB(0, 40, 500, 120),
    );

    // Summary details
    final itemsInfo = enrichedSummary.items
        .map(
          (item) =>
              'Size: ${item.size}, Color: ${item.color}, Type: ${item.type}',
        )
        .join('\n');
    graphics.drawString(
      'Items:\n$itemsInfo',
      PdfStandardFont(PdfFontFamily.helvetica, 12),
      bounds: const Rect.fromLTRB(0, 130, 500, 190),
    );

    // Table header
    final PdfGrid grid = PdfGrid();
    grid.columns.add(count: 6);
    grid.headers.add(1);

    final PdfGridRow headerRow = grid.headers[0];
    headerRow.cells[0].value = 'Date';
    headerRow.cells[1].value = 'T.Roll';
    headerRow.cells[2].value = 'Ch.#';
    headerRow.cells[3].value = 'Rec Pcs';
    headerRow.cells[4].value = 'Del Pcs';
    headerRow.cells[5].value = 'Balance';

    // Add data rows for all items
    for (final item in enrichedSummary.items) {
      // Add item header row
      final PdfGridRow itemHeaderRow = grid.rows.add();
      itemHeaderRow.cells[0].value =
          '${item.size} - ${item.color} - ${item.type}';
      itemHeaderRow.cells[1].value = '';
      itemHeaderRow.cells[2].value = '';
      itemHeaderRow.cells[3].value = '';
      itemHeaderRow.cells[4].value = '';
      itemHeaderRow.cells[5].value = 'Opening: ${item.openingBalance}';

      // Add item rows
      for (final row in item.rows) {
        final PdfGridRow dataRow = grid.rows.add();
        dataRow.cells[0].value = row.date;
        dataRow.cells[1].value = row.tRoll;
        dataRow.cells[2].value = row.chNumber;
        dataRow.cells[3].value = row.recPcs.toString();
        dataRow.cells[4].value = row.delPcs.toString();
        dataRow.cells[5].value = row.balance.toString();
      }

      // Add closing balance row
      final PdfGridRow closingRow = grid.rows.add();
      closingRow.cells[0].value = '';
      closingRow.cells[1].value = '';
      closingRow.cells[2].value = '';
      closingRow.cells[3].value = 'Total Rec: ${item.totalReceived}';
      closingRow.cells[4].value = 'Total Del: ${item.totalDelivered}';
      closingRow.cells[5].value = 'Closing: ${item.closingBalance}';
    }

    grid.draw(page: page, bounds: const Rect.fromLTRB(0, 200, 500, 500));

    // Save document
    final List<int> bytes = await document.save();
    document.dispose();

    final Directory directory = await getApplicationDocumentsDirectory();
    final String path =
        '${directory.path}/summary_${client.name}_${enrichedSummary.month}.pdf';
    final File file = File(path);
    await file.writeAsBytes(bytes);

    return path;
  }

  // Export Bill to PDF
  Future<String> exportBillToPdf(Bill bill, Client client) async {
    final PdfDocument document = PdfDocument();
    final PdfPage page = document.pages.add();
    final PdfGraphics graphics = page.graphics;

    // Title
    graphics.drawString(
      'Bill - ${client.name}',
      PdfStandardFont(PdfFontFamily.helvetica, 18, style: PdfFontStyle.bold),
      bounds: const Rect.fromLTRB(0, 0, 500, 30),
    );

    // Client details
    graphics.drawString(
      'Client: ${client.name}\nAddress: ${client.address}\nNTN: ${client.ntn}\nMonth: ${bill.month}',
      PdfStandardFont(PdfFontFamily.helvetica, 12),
      bounds: const Rect.fromLTRB(0, 40, 500, 120),
    );

    // Table
    final PdfGrid grid = PdfGrid();
    grid.columns.add(count: 5);
    grid.headers.add(1);

    final PdfGridRow headerRow = grid.headers[0];
    headerRow.cells[0].value = 'Size';
    headerRow.cells[1].value = 'PCS';
    headerRow.cells[2].value = 'LBS';
    headerRow.cells[3].value = 'Rate';
    headerRow.cells[4].value = 'Amount';

    // Add data rows
    for (final row in bill.rows) {
      final PdfGridRow dataRow = grid.rows.add();
      dataRow.cells[0].value = row.size;
      dataRow.cells[1].value = row.pcs.toString();
      dataRow.cells[2].value = row.lbs.toStringAsFixed(2);
      dataRow.cells[3].value = row.rate.toStringAsFixed(2);
      dataRow.cells[4].value = row.amount.toStringAsFixed(2);
    }

    grid.draw(page: page, bounds: const Rect.fromLTRB(0, 130, 500, 430));

    // Totals
    graphics.drawString(
      'Subtotal: ${bill.subtotal.toStringAsFixed(2)}\nGST (18%): ${bill.gst.toStringAsFixed(2)}\nTotal: ${bill.total.toStringAsFixed(2)}',
      PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold),
      bounds: const Rect.fromLTRB(300, 450, 500, 510),
    );

    // Save document
    final List<int> bytes = await document.save();
    document.dispose();

    final Directory directory = await getApplicationDocumentsDirectory();
    final String path =
        '${directory.path}/bill_${client.name}_${bill.month}.pdf';
    final File file = File(path);
    await file.writeAsBytes(bytes);

    return path;
  }

  // Export Summary to Excel
  Future<String> exportSummaryToExcel(Summary summary, Client client) async {
    // Enrich summary with correct opening balances before exporting
    final enrichedSummary = await enrichSummaryWithOpeningBalances(
      summary,
      ({
        required String clientId,
        required String currentMonth,
        required String size,
        required String color,
        required String type,
        required DateTime currentSummaryDate,
      }) => _firestoreService.getPreviousMonthClosingBalance(
        clientId: clientId,
        currentMonth: currentMonth,
        size: size,
        color: color,
        type: type,
        currentSummaryDate: currentSummaryDate,
      ),
    );

    final Workbook workbook = Workbook();
    final Worksheet worksheet = workbook.worksheets[0];

    // Title and headers
    worksheet.getRangeByName('A1').setText('Summary Report - ${client.name}');
    worksheet.getRangeByName('A1').cellStyle.fontSize = 16;
    worksheet.getRangeByName('A1').cellStyle.bold = true;

    worksheet.getRangeByName('A3').setText('Client: ${client.name}');
    worksheet.getRangeByName('A4').setText('Address: ${client.address}');
    worksheet.getRangeByName('A5').setText('NTN: ${client.ntn}');
    worksheet.getRangeByName('A6').setText('Month: ${enrichedSummary.month}');

    // Items info
    int currentRow = 8;
    for (int i = 0; i < enrichedSummary.items.length; i++) {
      final item = enrichedSummary.items[i];
      worksheet
          .getRangeByName('A$currentRow')
          .setText(
            'Item ${i + 1}: ${item.size} - ${item.color} - ${item.type}',
          );
      currentRow++;
    }

    // Table headers
    int headerRow = currentRow + 2;
    worksheet.getRangeByName('A$headerRow').setText('Date');
    worksheet.getRangeByName('B$headerRow').setText('T.Roll');
    worksheet.getRangeByName('C$headerRow').setText('Ch.#');
    worksheet.getRangeByName('D$headerRow').setText('Rec Pcs');
    worksheet.getRangeByName('E$headerRow').setText('Del Pcs');
    worksheet.getRangeByName('F$headerRow').setText('Balance');

    // Make headers bold
    final Range headerRange = worksheet.getRangeByName(
      'A$headerRow:F$headerRow',
    );
    headerRange.cellStyle.bold = true;

    // Add data for all items
    int dataRow = headerRow + 1;
    for (final item in enrichedSummary.items) {
      // Add item header
      worksheet
          .getRangeByName('A$dataRow')
          .setText('${item.size} - ${item.color} - ${item.type}');
      worksheet
          .getRangeByName('F$dataRow')
          .setText('Opening: ${item.openingBalance}');
      dataRow++;

      // Add item rows
      for (final row in item.rows) {
        worksheet.getRangeByName('A$dataRow').setText(row.date);
        worksheet.getRangeByName('B$dataRow').setText(row.tRoll);
        worksheet.getRangeByName('C$dataRow').setText(row.chNumber);
        worksheet.getRangeByName('D$dataRow').setNumber(row.recPcs.toDouble());
        worksheet.getRangeByName('E$dataRow').setNumber(row.delPcs.toDouble());
        worksheet.getRangeByName('F$dataRow').setNumber(row.balance.toDouble());
        dataRow++;
      }

      // Add totals row
      worksheet
          .getRangeByName('D$dataRow')
          .setText('Total: ${item.totalReceived}');
      worksheet
          .getRangeByName('E$dataRow')
          .setText('Total: ${item.totalDelivered}');
      worksheet
          .getRangeByName('F$dataRow')
          .setText('Closing: ${item.closingBalance}');
      dataRow += 2; // Add space between items
    }

    // Auto-fit columns
    worksheet.autoFitColumn(1);
    worksheet.autoFitColumn(2);
    worksheet.autoFitColumn(3);
    worksheet.autoFitColumn(4);
    worksheet.autoFitColumn(5);
    worksheet.autoFitColumn(6);

    // Save file
    final List<int> bytes = workbook.saveAsStream();
    workbook.dispose();

    final Directory directory = await getApplicationDocumentsDirectory();
    final String path =
        '${directory.path}/summary_${client.name}_${enrichedSummary.month}.xlsx';
    final File file = File(path);
    await file.writeAsBytes(bytes);

    return path;
  }

  // Export Income Statement to PDF
  Future<String> exportIncomeStatementToPdf(
    IncomeStatement incomeStatement,
  ) async {
    final PdfDocument document = PdfDocument();
    final PdfPage page = document.pages.add();
    final PdfGraphics graphics = page.graphics;

    // Title
    graphics.drawString(
      'INCOME STATEMENT – ${incomeStatement.month.toUpperCase()}',
      PdfStandardFont(PdfFontFamily.helvetica, 18, style: PdfFontStyle.bold),
      bounds: const Rect.fromLTRB(0, 0, 500, 30),
    );

    // Revenue
    graphics.drawString(
      'Revenue: ${incomeStatement.totalRevenue.toStringAsFixed(2)}',
      PdfStandardFont(PdfFontFamily.helvetica, 14, style: PdfFontStyle.bold),
      bounds: const Rect.fromLTRB(0, 50, 500, 70),
    );

    // Expenses
    graphics.drawString(
      'Expenses:',
      PdfStandardFont(PdfFontFamily.helvetica, 14, style: PdfFontStyle.bold),
      bounds: const Rect.fromLTRB(0, 80, 500, 100),
    );

    int yPosition = 100;
    for (final expense in incomeStatement.expenseBreakdown.entries) {
      graphics.drawString(
        '  ${expense.key}: ${expense.value.toStringAsFixed(2)}',
        PdfStandardFont(PdfFontFamily.helvetica, 12),
        bounds: Rect.fromLTRB(
          0,
          yPosition.toDouble(),
          500,
          yPosition.toDouble() + 20,
        ),
      );
      yPosition += 20;
    }

    // Total Expenses
    graphics.drawString(
      'Total Expenses: ${incomeStatement.totalExpenses.toStringAsFixed(2)}',
      PdfStandardFont(PdfFontFamily.helvetica, 14, style: PdfFontStyle.bold),
      bounds: Rect.fromLTRB(
        0,
        yPosition.toDouble() + 10,
        500,
        yPosition.toDouble() + 30,
      ),
    );

    // Net Income
    graphics.drawString(
      'Net Income: ${incomeStatement.netIncome.toStringAsFixed(2)}',
      PdfStandardFont(PdfFontFamily.helvetica, 16, style: PdfFontStyle.bold),
      bounds: Rect.fromLTRB(
        0,
        yPosition.toDouble() + 40,
        500,
        yPosition.toDouble() + 60,
      ),
    );

    // Save document
    final List<int> bytes = await document.save();
    document.dispose();

    final Directory directory = await getApplicationDocumentsDirectory();
    final String path =
        '${directory.path}/income_statement_${incomeStatement.month}.pdf';
    final File file = File(path);
    await file.writeAsBytes(bytes);

    return path;
  }
}

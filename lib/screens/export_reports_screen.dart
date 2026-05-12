import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; 
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as excel;
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import '../models/client.dart';
import '../models/summary.dart';
import '../models/bill.dart';
import '../models/invoice.dart';
import '../providers/data_provider.dart';
import '../services/firestore_service.dart';

class ExportReportsScreen extends StatefulWidget {
  const ExportReportsScreen({super.key});

  @override
  State<ExportReportsScreen> createState() => _ExportReportsScreenState();
}

class _ExportReportsScreenState extends State<ExportReportsScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  Client? _selectedClient;
  String _selectedReportType = 'Invoice';
  String? _selectedMonth;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DataProvider>(context, listen: false).loadClients();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Export Reports'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildSelectionPanel(),
          _buildExportButtons(),
          Expanded(child: _buildPreviewArea()),
        ],
      ),
    );
  }

  Widget _buildSelectionPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.black, width: 2)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(color: Colors.black),
            child: const Text(
              'EXPORT SELECTION',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),

          // Selection Row
          Row(
            children: [
              // Client Dropdown
              Expanded(
                child: Consumer<DataProvider>(
                  builder: (context, dataProvider, child) {
                    return DropdownButtonFormField<Client>(
                      value: _selectedClient,
                      decoration: const InputDecoration(
                        labelText: 'Select Client',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: dataProvider.clients.map((client) {
                        return DropdownMenuItem<Client>(
                          value: client,
                          child: Text(client.name),
                        );
                      }).toList(),
                      onChanged: (client) {
                        setState(() {
                          _selectedClient = client;
                        });
                      },
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),

              // Report Type Dropdown
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedReportType,
                  decoration: const InputDecoration(
                    labelText: 'Report Type',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Invoice', child: Text('Invoice')),
                    DropdownMenuItem(value: 'Summary', child: Text('Summary')),
                    DropdownMenuItem(value: 'Bill', child: Text('Bill')),
                  ],
                  onChanged: (type) {
                    setState(() {
                      _selectedReportType = type!;
                    });
                  },
                ),
              ),
              const SizedBox(width: 12),

              // Month Dropdown
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedMonth,
                  decoration: const InputDecoration(
                    labelText: 'Month',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: _getAvailableMonths().map((month) {
                    return DropdownMenuItem<String>(
                      value: month,
                      child: Text(month),
                    );
                  }).toList(),
                  onChanged: (month) {
                    setState(() {
                      _selectedMonth = month;
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExportButtons() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.black, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _canExport() && !_isExporting
                  ? () => _exportReport('PDF')
                  : null,
              icon: _isExporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf, color: Colors.white),
              label: Text(
                _isExporting ? 'Exporting...' : 'Export to PDF',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 244, 43, 43),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _canExport() && !_isExporting
                  ? () => _exportReport('Excel')
                  : null,
              icon: _isExporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.table_chart, color: Colors.white),
              label: Text(
                _isExporting ? 'Exporting...' : 'Export to Excel',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 29, 187, 84),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewArea() {
    if (_selectedClient == null || _selectedMonth == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.description, size: 48, color: Colors.grey.shade600),
            const SizedBox(height: 12),
            Text(
              'Select client, report type, and month to preview report',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.grey.shade100,
      child: Center(
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 800),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              _buildPreviewHeader(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Report preview will be shown here.\n\n'
                    'Selected:\n'
                    '• Client: ${_selectedClient!.name}\n'
                    '• Report Type: $_selectedReportType\n'
                    '• Month: $_selectedMonth\n\n'
                    'Click Export to PDF or Export to Excel to generate the report.',
                    style: const TextStyle(fontSize: 14, color: Colors.black),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Colors.black,
        border: Border(bottom: BorderSide(color: Colors.black, width: 1)),
      ),
      child: Column(
        children: [
          const Text(
            'TWINTEX INDUSTRY',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_selectedReportType.toUpperCase()} REPORT PREVIEW',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  List<String> _getAvailableMonths() {
    final months = <String>[];
    final now = DateTime.now();
    for (int i = 0; i < 12; i++) {
      final date = DateTime(now.year, now.month - i, 1);
      // Use MMMM yyyy format (e.g., "January 2024") which is Firestore-safe
      months.add(DateFormat('MMMM yyyy').format(date));
    }
    return months;
  }

  bool _canExport() {
    return _selectedClient != null && _selectedMonth != null;
  }

  Future<void> _exportReport(String format) async {
    if (!_canExport()) return;

    setState(() {
      _isExporting = true;
    });

    try {
      // Load the report data
      dynamic reportData;
      switch (_selectedReportType) {
        case 'Summary':
          final rawSummaries = await _firestoreService.getSummariesByMonth(
            _selectedClient!.id,
            _selectedMonth!,
          );

          // Enrich summaries with correct opening balances
          reportData = await Future.wait(
            rawSummaries.map(
              (summary) => enrichSummaryWithOpeningBalances(
                summary,
                _firestoreService.getPreviousMonthClosingBalance,
              ),
            ),
          );
          break;
        case 'Bill':
  // UPDATED: Get all bills for the month instead of single bill
  reportData = await _firestoreService.getBillsByMonth(
    _selectedClient!.id,
    _selectedMonth!,
  );
  break;
        case 'Invoice':
          final allInvoices = await _firestoreService.getAllInvoices(
            _selectedClient!.id,
          );
          reportData = allInvoices
              .where((invoice) => invoice.month == _selectedMonth)
              .toList();
          break;
      }

      if (reportData == null || (reportData is List && reportData.isEmpty)) {
        throw Exception(
          'No ${_selectedReportType.toLowerCase()} found for the selected month',
        );
      }

      // Export based on format
      if (format == 'PDF') {
        await _exportToPDF(reportData);
      } else {
        await _exportToExcel(reportData);
      }

      if (mounted &&
    !((_selectedReportType == 'Summary' || reportData is Summary || reportData is List<Summary>) &&
      format.toLowerCase() == 'pdf')) {
  String reportInfo = '';
  
  if (reportData is List<Bill>) {
    reportInfo = ' (${reportData.length} bills)';
  } else if (reportData is List<Invoice>) {
    reportInfo = ' (${reportData.length} invoices)';
  }
  
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        '$_selectedReportType$reportInfo exported successfully as $format',
        style: const TextStyle(color: Colors.white),
      ),
      backgroundColor: Colors.black,
      duration: const Duration(seconds: 3),
    ),
  );
}
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isExporting = false;
      });
    }
  }

Future<void> _exportToPDF(dynamic reportData) async {
  final PdfDocument document = PdfDocument();
  final PdfPage page = document.pages.add();
  final PdfGraphics graphics = page.graphics;
  final Size pageSize = page.getClientSize();

  double yPosition;
  if (_selectedReportType.toLowerCase() == 'bill') {
    yPosition = await _addBillHeader(
      page,
      graphics,
      pageSize,
      '',
    );
  } else {
    yPosition = await _addProfessionalHeader(
      page,
      graphics,
      pageSize,
      '${_selectedReportType.toUpperCase()} REPORT',
    );
  }
  yPosition += 30;
  
  // Add report-specific content
  if (reportData is List<Summary> || reportData is Summary) {
    // Show red SnackBar
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Summary can only be exported as Excel'),
        backgroundColor: Colors.red,
      ),
    );
    return; // Prevent further processing
  } else if (reportData is Bill) {
    await _addBillToPDF(document, graphics, reportData, yPosition, page);
  } else if (reportData is List<Bill>) {
    // NEW: Handle multiple bills
    await _addBillsToPDF(document, graphics, reportData, yPosition);
  } else if (reportData is List<Invoice>) {
    await _addInvoicesToPDF(document, graphics, reportData, yPosition);
  }

  // Save the document
  final List<int> bytes = await document.save();
  document.dispose();

  // Save file using file_picker
  await _saveFile(
    bytes,
    '${_selectedReportType}_${_selectedClient!.name}_$_selectedMonth.pdf',
    'application/pdf',
  );
}

Future<void> _addBillsToPDF(
  PdfDocument document,
  PdfGraphics graphics,
  List<Bill> bills,
  double yPosition,
) async {
  for (int i = 0; i < bills.length; i++) {
    final bill = bills[i];
    
    // Add new page for each bill (except first one)
    PdfPage currentPage;
    PdfGraphics currentGraphics;
    Size currentPageSize;
    
    if (i > 0) {
      currentPage = document.pages.add();
      currentGraphics = currentPage.graphics;
      currentPageSize = currentPage.getClientSize();
      yPosition = 0;
    } else {
      currentPage = document.pages[0];
      currentGraphics = graphics;
      currentPageSize = currentPage.getClientSize();
    }
    
    // Add header for each bill
    yPosition = await _addBillHeader(
      currentPage,
      currentGraphics,
      currentPageSize,
      '',
    );
    yPosition += 30;
    
    // Add bill content to the correct page
    await _addBillToPDF(document, currentGraphics, bill, yPosition, currentPage);
  }
}


  Future<double> _addProfessionalHeader(
    PdfPage page,
    PdfGraphics graphics,
    Size pageSize,
    String reportTitle,
  ) async {
    double yPosition = 0;

    // Load and add logo
    try {
      final logoData = await rootBundle.load('assets/report_logo.png');
      final logoBytes = logoData.buffer.asUint8List();
      final logoImage = PdfBitmap(logoBytes);

      // Draw logo in center
      final logoWidth = 450.0;
      final logoHeight = 100.0;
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
        bounds: Rect.fromLTWH(logoX + 20, yPosition + 15, 40, 15),
      );
    }

    // Skip space for logo
    yPosition += 70; // Logo height + spacing

    // Company header (centered)
    graphics.drawString(
      'TWINTEX INDUSTRY',
      PdfStandardFont(PdfFontFamily.helvetica, 18, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 20),
    );
    yPosition += 25;

    // Report title
    graphics.drawString(
      reportTitle,
      PdfStandardFont(PdfFontFamily.helvetica, 16, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 20),
    );
    yPosition += 30;

    // Client information section
    if (_selectedClient != null) {
      // Client details box
      graphics.drawRectangle(
        pen: PdfPen(PdfColor(0, 0, 0), width: 1),
        bounds: Rect.fromLTWH(30, yPosition, pageSize.width - 60, 60),
      );

      // Client details
      graphics.drawString(
        'Client: ${_selectedClient!.name}',
        PdfStandardFont(PdfFontFamily.helvetica, 10, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(40, yPosition + 25, pageSize.width - 250, 15),
      );

      graphics.drawString(
        'Address: ${_selectedClient!.address}',
        PdfStandardFont(PdfFontFamily.helvetica, 10),
        bounds: Rect.fromLTWH(40, yPosition + 840, pageSize.width - 250, 15),
      );

      // Right side - Month and date info
      graphics.drawString(
        'Month: $_selectedMonth',
        PdfStandardFont(PdfFontFamily.helvetica, 10, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(pageSize.width - 200, yPosition + 25, 150, 15),
      );

      graphics.drawString(
        'Generated: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
        PdfStandardFont(PdfFontFamily.helvetica, 10),
        bounds: Rect.fromLTWH(pageSize.width - 200, yPosition + 40, 150, 15),
      );

      yPosition += 50;
    }

    return yPosition;
  }

  Future<double> _addInvoiceHeader(
    PdfPage page,
    Size pageSize,
    Invoice invoice,
  ) async {
    final graphics = page.graphics;
    double yPosition = 0;

    // Load and add logo
    try {
      final logoData = await rootBundle.load('assets/report_logo.png');
      final logoBytes = logoData.buffer.asUint8List();
      final logoImage = PdfBitmap(logoBytes);

      // Draw logo in center
      final logoWidth = 450.0;
      final logoHeight = 100.0;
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

    // Skip space for logo
    yPosition += 40; // Logo height + spacing

    // Company header (centered)
    graphics.drawString(
      'TWINTEX INDUSTRY',
      PdfStandardFont(PdfFontFamily.helvetica, 18, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 20),
    );
    yPosition += 45;

    graphics.drawString(
      'NTN: B254948-5',
      PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 15),
    );
    yPosition += 25;

    // Sales Tax Invoice title (replacing "INVOICE DETAILS")
    graphics.drawString(
      'SALES TAX INVOICE',
      PdfStandardFont(PdfFontFamily.helvetica, 16, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.center),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 20),
    );
    yPosition += 30;

    // Invoice and client information in a structured layout
    final invoiceNumber = invoice.invoiceNumber;
    final invoiceDate = DateFormat('dd/MM/yyyy').format(invoice.date);

    // Draw information boxes
    // Left box - Client information
    graphics.drawRectangle(
      pen: PdfPen(PdfColor(0, 0, 0), width: 1),
      bounds: Rect.fromLTWH(30, yPosition, pageSize.width - 60, 60),
    );

    // Client details
    graphics.drawString(
      'Client: ${_selectedClient!.name}',
      PdfStandardFont(PdfFontFamily.helvetica, 10, style: PdfFontStyle.bold),
      bounds: Rect.fromLTWH(40, yPosition + 10, pageSize.width - 250, 15),
    );

    graphics.drawString(
      'Address: ${_selectedClient!.address}',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      bounds: Rect.fromLTWH(40, yPosition + 25, pageSize.width - 250, 15),
    );

    graphics.drawString(
      'NTN: ${_selectedClient!.ntn}',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      bounds: Rect.fromLTWH(40, yPosition + 40, pageSize.width - 250, 15),
    );


    // Right side - Month and date info
    graphics.drawString(
      'Invoice Number: $invoiceNumber',
      PdfStandardFont(PdfFontFamily.helvetica, 10, style: PdfFontStyle.bold),
      bounds: Rect.fromLTWH(pageSize.width - 200, yPosition + 10, 150, 15),
    );

    graphics.drawString(
      'HS Code: ${_selectedClient?.hsCode ?? ''}',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      bounds: Rect.fromLTWH(pageSize.width - 200, yPosition + 25, 150, 15),
    );

    graphics.drawString(
      'Date: $invoiceDate',
      PdfStandardFont(PdfFontFamily.helvetica, 10),
      bounds: Rect.fromLTWH(pageSize.width - 200, yPosition + 40, 150, 15),
    );

    yPosition += 50;

    return yPosition;
  }


Future<double> _addBillHeader(
  PdfPage page,
  PdfGraphics graphics,
  Size pageSize,
  String reportTitle,
) async {
  double yPosition = 0;

  // 1. Logo (unchanged)
  try {
    final logoData = await rootBundle.load('assets/report_logo.png');
    final logoBytes = logoData.buffer.asUint8List();
    final logoImage = PdfBitmap(logoBytes);
    final logoWidth = 450.0;
    final logoHeight = 100.0;
    final logoX = (pageSize.width - logoWidth) / 2;
    graphics.drawImage(
      logoImage,
      Rect.fromLTWH(logoX, yPosition, logoWidth, logoHeight),
    );
  } catch (e) {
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
      bounds: Rect.fromLTWH(logoX + 20, yPosition + 15, 40, 15),
    );
  }

  yPosition += 70; // Logo spacing

  // 2. Company Header
  graphics.drawString(
    'TWINTEX INDUSTRY',
    PdfStandardFont(PdfFontFamily.helvetica, 18, style: PdfFontStyle.bold),
    format: PdfStringFormat(alignment: PdfTextAlignment.center),
    bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 20),
  );
  yPosition += 45; // Increased spacing after company name

  // 3. Client Name (if selected)
  if (_selectedClient != null) {
    graphics.drawString(
      'Client: ${_selectedClient!.name}',
      PdfStandardFont(PdfFontFamily.helvetica, 14, style: PdfFontStyle.bold),
      format: PdfStringFormat(alignment: PdfTextAlignment.left), // Center-align
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 20), // Full width
    );
    yPosition += 20;

    // Bill Month
    graphics.drawString(
      'Bill Month: $_selectedMonth',
      PdfStandardFont(PdfFontFamily.helvetica, 12),
      format: PdfStringFormat(alignment: PdfTextAlignment.left),
      bounds: Rect.fromLTWH(0, yPosition, pageSize.width, 15),
    );
    yPosition += 30;
  }

  return yPosition; // Return updated Y position
}

  Future<void> _saveFile(List<int> bytes, String fileName, String mimeType) async {
    try {
      // Use file_picker to save the file
      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Save File',
        fileName: fileName,
        type: mimeType == 'application/pdf' 
            ? FileType.custom 
            : FileType.any,
        allowedExtensions: mimeType == 'application/pdf' 
            ? ['pdf'] 
            : null,
      );

      if (outputFile != null) {

          // For mobile/desktop, write to the file
          final file = File(outputFile);
          await file.writeAsBytes(bytes);
        

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('File saved successfully: $fileName'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save file: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _exportToExcel(dynamic reportData) async {
  try {
    final excel.Workbook workbook = excel.Workbook();
    final excel.Worksheet worksheet = workbook.worksheets[0];

    // Set worksheet name (sanitize for Excel compatibility)
    final sanitizedName = '$_selectedReportType Report'.replaceAll(
      RegExp(r'[^\w\s-]'),
      '',
    );
    worksheet.name = sanitizedName.length > 31
        ? sanitizedName.substring(0, 31)
        : sanitizedName;

    int row = 1;

    // Skip header for invoices - they get their own sheets
    if (reportData is! List<Invoice> && reportData is! List<Bill>) {
      // Header
      worksheet.getRangeByIndex(row, 1).setText('TWINTEX BUSINESS MANAGEMENT');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 46;
      row += 2;

      worksheet
          .getRangeByIndex(row, 1)
          .setText('Client: ${_selectedClient!.name}');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 18;
      row++;
      worksheet.getRangeByIndex(row, 1).setText('Month: $_selectedMonth');
      row++;
      worksheet
          .getRangeByIndex(row, 1)
          .setText(
            'Generated: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
          );
      row += 2;
    }

    // Add report-specific content
    if (reportData is List<Summary>) {
      _addSummariesToExcel(worksheet, reportData, row);
    } else if (reportData is Summary) {
      _addSummaryToExcel(worksheet, reportData, row);
    } else if (reportData is Bill) {
      _addBillToExcel(worksheet, reportData, row);
    } else if (reportData is List<Bill>) {
      // Handle multiple bills in Excel
      _addBillsToExcel(worksheet, reportData, row);
    } else if (reportData is List<Invoice>) {
      // This will create individual sheets for each invoice
      _addInvoicesToExcel(worksheet, reportData, row);
    }

    // Save the document
    final List<int> bytes = workbook.saveAsStream();
    workbook.dispose();

    // Validate that bytes were generated
    if (bytes.isEmpty) {
      throw Exception('Failed to generate Excel file - empty data');
    }

    // Get client name and month for consistent naming
    final clientName = _selectedClient?.name.replaceAll(' ', '_') ?? 'Client';
    final monthYear =
        _selectedMonth ?? DateFormat('MMMM yyyy').format(DateTime.now());
    final parts = monthYear.split(' ');
    final month = parts[0].substring(0, 3); // First 3 letters of month
    final year = parts[1];

    String fileName;
    if (reportData is Summary || reportData is List<Summary>) {
      fileName = '${clientName}_Summary_${month}_$year.xlsx';
    } else if (reportData is Bill || reportData is List<Bill>) {
      fileName = '${clientName}_Bills_${month}_$year.xlsx';
    } else if (reportData is List<Invoice>) {
      fileName = '${clientName}_Invoices_${month}_$year.xlsx';
    } else {
      fileName = '${clientName}_${_selectedReportType}_${month}_$year.xlsx';
    }

    // Save file using file_picker
    await _saveFile(
      bytes,
      fileName,
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  } catch (e) {
    // Re-throw with more context
    throw Exception('Excel export failed: $e');
  }
}
  void _addBillsToExcel(
  excel.Worksheet worksheet,
  List<Bill> bills,
  int startRow,
) {
  final workbook = worksheet.workbook;
  
  // Create separate worksheets for each bill
  for (int i = 0; i < bills.length; i++) {
    final bill = bills[i];
    final billSheet = i == 0 ? worksheet : workbook.worksheets.add();
    
    // Use bill number for sheet name, fallback to index
    final sheetName = bill.billNumber.isNotEmpty 
        ? 'Bill_${bill.billNumber.replaceAll(RegExp(r'[^\w]'), '_')}'
        : 'Bill_${i + 1}';
    
    // Ensure sheet name is valid (max 31 chars, no special chars)
    String sanitizedName = sheetName.replaceAll(RegExp(r'[^\w]'), '_');
    if (sanitizedName.length > 31) {
      sanitizedName = sanitizedName.substring(0, 31);
    }
    billSheet.name = sanitizedName;
    
    _addBillToExcel(billSheet, bill, startRow);
  }
}

  void _addSummariesToPDF(
    PdfDocument document,
    PdfGraphics graphics,
    List<Summary> summaries,
    double yPosition,
  ) {
    final page = document.pages[0];
    final Size pageSize = page.getClientSize();

    // Group all items by size, color, and type across all summaries
    Map<String, List<SummaryItem>> groupedItems = {};

    for (final summary in summaries) {
      for (final item in summary.items) {
        final key = '${item.size}-${item.color}-${item.type}';
        if (!groupedItems.containsKey(key)) {
          groupedItems[key] = [];
        }
        groupedItems[key]!.add(item);
      }
    }

    // Create consolidated summary table
    for (final entry in groupedItems.entries) {
      final items = entry.value;
      final firstItem = items.first;

      // Calculate cumulative totals
      int totalReceived = items.fold(
        0,
        (sum, item) => sum + item.totalReceived,
      );
      int totalDelivered = items.fold(
        0,
        (sum, item) => sum + item.totalDelivered,
      );
      int openingBalance = items.first.openingBalance;
      int closingBalance = openingBalance + totalReceived - totalDelivered;

      // Add item header
      graphics.drawString(
        'Size: ${firstItem.size}',
        PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, yPosition + 100, pageSize.width, 20),
      );
      yPosition += 20;

      graphics.drawString(
        'Color: ${firstItem.color}    Type: ${firstItem.type}',
        PdfStandardFont(PdfFontFamily.helvetica, 10),
        bounds: Rect.fromLTWH(0, yPosition + 100, pageSize.width, 15),
      );
      yPosition += 55;

      // Create transaction table for this item
      final PdfGrid itemGrid = PdfGrid();
      itemGrid.columns.add(count: 6);
      itemGrid.headers.add(1);

      // Set headers
      final PdfGridRow header = itemGrid.headers[0];
      header.cells[0].value = 'Date';
      header.cells[1].value = 'T.Roll';
      header.cells[2].value = 'Ch.#';
      header.cells[3].value = 'Rec. Pcs';
      header.cells[4].value = 'Del. Pcs';
      header.cells[5].value = 'Balance';

      // Style header
      header.style = PdfGridRowStyle(
        backgroundBrush: PdfSolidBrush(PdfColor(200, 200, 200)),
        font: PdfStandardFont(
          PdfFontFamily.helvetica,
          8,
          style: PdfFontStyle.bold,
        ),
      );

      // Add opening balance row
      final openingRow = itemGrid.rows.add();
      openingRow.cells[0].value = '';
      openingRow.cells[1].value = '';
      openingRow.cells[2].value = '';
      openingRow.cells[3].value = '';
      openingRow.cells[4].value = 'Opening Bal';
      openingRow.cells[5].value = openingBalance.toString();

      // Add all transaction rows from all summaries
      for (final item in items) {
        for (final row in item.rows) {
          final transactionRow = itemGrid.rows.add();
          transactionRow.cells[0].value = row.date;
          transactionRow.cells[1].value = row.tRoll;
          transactionRow.cells[2].value = row.chNumber;
          transactionRow.cells[3].value = row.recPcs > 0
              ? row.recPcs.toString()
              : '-';
          transactionRow.cells[4].value = row.delPcs > 0
              ? row.delPcs.toString()
              : '-';
          transactionRow.cells[5].value = '';
        }
      }

      // Add totals row
      final totalRow = itemGrid.rows.add();
      totalRow.cells[0].value = 'G.Total';
      totalRow.cells[1].value = '';
      totalRow.cells[2].value = '';
      totalRow.cells[3].value = totalReceived.toString();
      totalRow.cells[4].value = totalDelivered.toString();
      totalRow.cells[5].value = closingBalance.toString();

      totalRow.style = PdfGridRowStyle(
        backgroundBrush: PdfSolidBrush(PdfColor(220, 255, 220)),
        font: PdfStandardFont(
          PdfFontFamily.helvetica,
          8,
          style: PdfFontStyle.bold,
        ),
      );

      // Add closing balance row
      final closingRow = itemGrid.rows.add();
      closingRow.cells[0].value = '';
      closingRow.cells[1].value = '';
      closingRow.cells[2].value = '';
      closingRow.cells[3].value = '';
      closingRow.cells[4].value = 'Clos Bal:';
      closingRow.cells[5].value = closingBalance.toString();

      closingRow.style = PdfGridRowStyle(
        backgroundBrush: PdfSolidBrush(PdfColor(255, 220, 180)),
        font: PdfStandardFont(
          PdfFontFamily.helvetica,
          8,
          style: PdfFontStyle.bold,
        ),
      );

      // Set grid style
      itemGrid.style = PdfGridStyle(
        font: PdfStandardFont(PdfFontFamily.helvetica, 8),
        cellPadding: PdfPaddings(left: 2, right: 2, top: 2, bottom: 2),
      );

      // Draw the grid
      final result = itemGrid.draw(
        page: page,
        bounds: Rect.fromLTWH(
          0,
          yPosition,
          pageSize.width,
          pageSize.height - yPosition - 50,
        ),
      );

      yPosition = result!.bounds.bottom + 20;

      // Check if we need a new page
      if (yPosition > pageSize.height - 100) {
        document.pages.add();
        yPosition = 50;
      }
    }
  }

  Future<void> _addBillToPDF(
  PdfDocument document,
  PdfGraphics graphics,
  Bill bill,
  double yPosition,
  [PdfPage? specificPage] // Add optional parameter for specific page
) async {
  final page = specificPage ?? document.pages[0]; // Use specific page if provided
  final Size pageSize = page.getClientSize();
  final currencyFormat = NumberFormat.currency(symbol: '', decimalDigits: 0);

  // Create bill table using PdfGrid
  final PdfGrid billGrid = PdfGrid();
  billGrid.columns.add(count: 5);
  billGrid.headers.add(1);

  // Set bill table headers
  final PdfGridRow billHeader = billGrid.headers[0];
  billHeader.cells[0].value = 'SIZE/QUALITY';
  billHeader.cells[1].value = 'PCS';
  billHeader.cells[2].value = 'LBS';
  billHeader.cells[3].value = 'RATE';
  billHeader.cells[4].value = 'AMOUNT';

  // Style bill header
  billHeader.style = PdfGridRowStyle(
    backgroundBrush: PdfSolidBrush(PdfColor(0, 0, 0)),
    textBrush: PdfSolidBrush(PdfColor(255, 255, 255)),
    font: PdfStandardFont(
      PdfFontFamily.helvetica,
      8,
      style: PdfFontStyle.bold,
    ),
  );

  // Add bill data rows
  for (int i = 0; i < bill.rows.length; i++) {
    final rowData = bill.rows[i];
    final row = billGrid.rows.add();
    
    // Build description combining size, color and type (handle null values)
    String description = rowData.size;
    if (rowData.color != null && rowData.color!.isNotEmpty) {
      description += ' ${rowData.color}';
    }
    if (rowData.type != null && rowData.type!.isNotEmpty) {
      description += ' (${rowData.type})';
    }
    row.cells[0].value = description;
    
    row.cells[1].value = rowData.pcs.toString();
    row.cells[2].value = rowData.lbs.toStringAsFixed(2);
    row.cells[3].value = currencyFormat.format(rowData.rate);
    row.cells[4].value = currencyFormat.format(rowData.amount);

    // Alternate row colors
    if (i % 2 == 1) {
      row.style = PdfGridRowStyle(
        backgroundBrush: PdfSolidBrush(PdfColor(245, 245, 245)),
      );
    }
  }

  // Add subtotal row
  final subtotalRow = billGrid.rows.add();
  subtotalRow.cells[0].value = '';
  subtotalRow.cells[1].value = '';
  subtotalRow.cells[2].value = '';
  subtotalRow.cells[3].value = 'SUBTOTAL';
  subtotalRow.cells[4].value = currencyFormat.format(bill.subtotal);

  subtotalRow.style = PdfGridRowStyle(
    backgroundBrush: PdfSolidBrush(PdfColor(220, 220, 220)),
    font: PdfStandardFont(
      PdfFontFamily.helvetica,
      9,
      style: PdfFontStyle.bold,
    ),
  );

  // Add GST row
  final gstRow = billGrid.rows.add();
  gstRow.cells[0].value = '';
  gstRow.cells[1].value = '';
  gstRow.cells[2].value = '';
  gstRow.cells[3].value = 'GST (18%)';
  gstRow.cells[4].value = currencyFormat.format(bill.gst);

  gstRow.style = PdfGridRowStyle(
    backgroundBrush: PdfSolidBrush(PdfColor(220, 220, 220)),
    font: PdfStandardFont(
      PdfFontFamily.helvetica,
      9,
      style: PdfFontStyle.bold,
    ),
  );

  // Add grand total row
  final grandTotalRow = billGrid.rows.add();
  grandTotalRow.cells[0].value = '';
  grandTotalRow.cells[1].value = '';
  grandTotalRow.cells[2].value = '';
  grandTotalRow.cells[3].value = 'GRAND TOTAL:';
  grandTotalRow.cells[4].value = currencyFormat.format(bill.total);

  grandTotalRow.style = PdfGridRowStyle(
    backgroundBrush: PdfSolidBrush(PdfColor(0, 0, 0)),
    textBrush: PdfSolidBrush(PdfColor(255, 255, 255)),
    font: PdfStandardFont(
      PdfFontFamily.helvetica,
      9,
      style: PdfFontStyle.bold,
    ),
  );

  // Set bill grid style
  billGrid.style = PdfGridStyle(
    font: PdfStandardFont(PdfFontFamily.helvetica, 8),
    cellPadding: PdfPaddings(left: 2, right: 2, top: 2, bottom: 2),
  );

  // Calculate available space for table
  final double availableHeight = pageSize.height - yPosition - 50;

  // Draw bill grid with proper bounds
  billGrid.draw(
    page: page,
    bounds: Rect.fromLTWH(0, yPosition, pageSize.width, availableHeight),
  );

  // Add company address at bottom
  final pageHeight = pageSize.height;
  final bottomPadding = 10;
  final addressYPosition = pageHeight - bottomPadding;

  page.graphics.drawString(
    'FACTORY: PLOT #29/A, SECTOR-19 KORANGI INDUSTRIAL AREA, KARACHI',
    PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold),
    brush: PdfSolidBrush(PdfColor(0, 0, 0)),
    format: PdfStringFormat(alignment: PdfTextAlignment.center),
    bounds: Rect.fromLTWH(0, addressYPosition, pageSize.width, 15),
  );
}

  Future<void> _addInvoicesToPDF(
    PdfDocument document,
    PdfGraphics graphics,
    List<Invoice> invoices,
    double yPosition,
  ) async {
    final currencyFormat = NumberFormat.currency(symbol: '', decimalDigits: 0);
    double totalAmount = invoices.fold(
      0,
      (sum, invoice) => sum + invoice.grandTotal,
    );

    final PdfGrid summaryGrid = PdfGrid();
    summaryGrid.columns.add(count: 5);
    summaryGrid.headers.add(1);

    final PdfGridRow summaryHeader = summaryGrid.headers[0];
    summaryHeader.cells[0].value = 'INVOICE #';
    summaryHeader.cells[1].value = 'DATE CREATED';
    summaryHeader.cells[2].value = 'SUBTOTAL';
    summaryHeader.cells[3].value = 'GST';
    summaryHeader.cells[4].value = 'GRAND TOTAL';

    summaryHeader.style = PdfGridRowStyle(
      backgroundBrush: PdfSolidBrush(PdfColor(0, 0, 0)),
      textBrush: PdfSolidBrush(PdfColor(255, 255, 255)),
      font: PdfStandardFont(
        PdfFontFamily.helvetica,
        8,
        style: PdfFontStyle.bold,
      ),
    );

    for (int i = 0; i < invoices.length; i++) {
      final invoice = invoices[i];
      final row = summaryGrid.rows.add();
      row.cells[0].value = invoice.invoiceNumber;
      row.cells[1].value = DateFormat('dd/MM/yyyy').format(invoice.date);
      row.cells[2].value = currencyFormat.format(invoice.subtotal);
      row.cells[3].value = currencyFormat.format(invoice.totalGst);
      row.cells[4].value = currencyFormat.format(invoice.grandTotal);

      if (i % 2 == 1) {
        row.style = PdfGridRowStyle(
          backgroundBrush: PdfSolidBrush(PdfColor(245, 245, 245)),
        );
      }
    }

    final totalRow = summaryGrid.rows.add();
    totalRow.cells[0].value = 'TOTAL (${invoices.length} invoices)';
    totalRow.cells[1].value = '';
    totalRow.cells[2].value = '';
    totalRow.cells[3].value = '';
    totalRow.cells[4].value = currencyFormat.format(totalAmount);

    totalRow.style = PdfGridRowStyle(
      backgroundBrush: PdfSolidBrush(PdfColor(0, 0, 0)),
      textBrush: PdfSolidBrush(PdfColor(255, 255, 255)),
      font: PdfStandardFont(
        PdfFontFamily.helvetica,
        8,
        style: PdfFontStyle.bold,
      ),
    );

    summaryGrid.style = PdfGridStyle(
      font: PdfStandardFont(PdfFontFamily.helvetica, 8),
      cellPadding: PdfPaddings(left: 2, right: 2, top: 2, bottom: 2),
    );

    // Calculate available space for summary table
    final Size pageSize = document.pages[0].getClientSize();
    final double availableHeight =
        pageSize.height - yPosition - 100; // Leave space for detailed invoices

    final summaryResult = summaryGrid.draw(
      page: document.pages[0],
      bounds: Rect.fromLTWH(
        0,
        yPosition,
        pageSize.width,
        availableHeight + 150,
      ),
    );

    yPosition = summaryResult!.bounds.bottom + 20;

    // Add detailed invoices on new pages (clean approach)
    for (int i = 0; i < invoices.length; i++) {
      final invoice = invoices[i];
      try {
        await _addDetailedInvoicePage(document, invoice, currencyFormat);
      } catch (e) {
        // If individual invoice fails, continue with others
        debugPrint('Failed to add invoice ${invoice.invoiceNumber}: $e');
        continue;
      }
    }
  }

  Future<void> _addDetailedInvoicePage(
    PdfDocument document,
    Invoice invoice,
    NumberFormat currencyFormat,
  ) async {
    final page = document.pages.add();
    final Size pageSize = page.getClientSize();
    double yOffset = 30;

    // Add professional header with logo and addresses for invoice
    try {
      yOffset = await _addInvoiceHeader(page, pageSize, invoice);
      yOffset += 20;
    } catch (e) {
      // If header fails, use a simple fallback
      debugPrint('Failed to add invoice header: $e');
      yOffset = 100; // Skip to content area
    }

    yOffset += 35; // Increased to account for all lines

    // Create invoice details table using PdfGrid
    final PdfGrid detailGrid = PdfGrid();
    detailGrid.columns.add(count: 8);

    // Set specific column widths (in points) - more compact for 12+ rows
    detailGrid.columns[0].width = 35; // KG column
    detailGrid.columns[1].width = 100; // DESCRIPTION column
    detailGrid.columns[2].width = 55; // RATE column
    detailGrid.columns[3].width = 60; // EXCL TAX column
    detailGrid.columns[4].width = 35; // GST RATE column
    detailGrid.columns[5].width = 60; // GST column
    detailGrid.columns[6].width = 60; // TOTAL column
    detailGrid.headers.add(1);
    final PdfGridRow detailHeader = detailGrid.headers[0];

    // Set detail table headers
    detailHeader.cells[0].value = 'KG';
    detailHeader.cells[1].value = 'DESCRIPTION';
    detailHeader.cells[2].value = 'UNIT PRICE';
    detailHeader.cells[3].value = 'EXCL TAX';
    detailHeader.cells[4].value = 'GST RATE';
    detailHeader.cells[5].value = 'GST';
    detailHeader.cells[6].value = 'TOTAL';

    // Style detail header
    detailHeader.style = PdfGridRowStyle(
      backgroundBrush: PdfSolidBrush(PdfColor(0, 0, 0)),
      textBrush: PdfSolidBrush(PdfColor(255, 255, 255)),
      font: PdfStandardFont(
        PdfFontFamily.helvetica,
        8,
        style: PdfFontStyle.bold,
      ),
    );

    // Add detail data rows
    for (int i = 0; i < invoice.rows.length; i++) {
      final row = invoice.rows[i];
      final detailRow = detailGrid.rows.add();
      detailRow.cells[0].value = row.kg.toStringAsFixed(4);
      detailRow.cells[1].value = row.description;
      detailRow.cells[2].value = currencyFormat.format(row.rate);
      detailRow.cells[3].value = currencyFormat.format(row.exclTax);
      detailRow.cells[4].value = '18%';
      detailRow.cells[5].value = currencyFormat.format(row.gst);
      detailRow.cells[6].value = currencyFormat.format(row.total);

      // Alternate row colors
      if (i % 2 == 1) {
        detailRow.style = PdfGridRowStyle(
          backgroundBrush: PdfSolidBrush(PdfColor(245, 245, 245)),
        );
      }
    }

    // Add subtotal row
    final subtotalRow = detailGrid.rows.add();
    subtotalRow.cells[0].value = '';
    subtotalRow.cells[1].value = '';
    subtotalRow.cells[2].value = '';
    subtotalRow.cells[3].value = '';
    subtotalRow.cells[4].value = '';
    subtotalRow.cells[5].value = '';
    subtotalRow.cells[6].value = 'SUBTOTAL';
    subtotalRow.cells[7].value = currencyFormat.format(invoice.subtotal);

    subtotalRow.style = PdfGridRowStyle(
      backgroundBrush: PdfSolidBrush(PdfColor(220, 220, 220)),
      font: PdfStandardFont(
        PdfFontFamily.helvetica,
        9,
        style: PdfFontStyle.bold,
      ),
    );

    // Add GST row
    final gstRow = detailGrid.rows.add();
    gstRow.cells[0].value = '';
    gstRow.cells[1].value = '';
    gstRow.cells[2].value = '';
    gstRow.cells[3].value = '';
    gstRow.cells[4].value = '';
    gstRow.cells[5].value = '';
    gstRow.cells[6].value = 'TOTAL GST';
    gstRow.cells[7].value = currencyFormat.format(invoice.totalGst);

    gstRow.style = PdfGridRowStyle(
      backgroundBrush: PdfSolidBrush(PdfColor(220, 220, 220)),
      font: PdfStandardFont(
        PdfFontFamily.helvetica,
        9,
        style: PdfFontStyle.bold,
      ),
    );

    // Add grand total row
    final grandTotalRow = detailGrid.rows.add();
    grandTotalRow.cells[0].value = '';
    grandTotalRow.cells[1].value = '';
    grandTotalRow.cells[2].value = '';
    grandTotalRow.cells[3].value = '';
    grandTotalRow.cells[4].value = '';
    grandTotalRow.cells[5].value = '';
    grandTotalRow.cells[6].value = 'GRAND TOTAL:';
    grandTotalRow.cells[7].value = currencyFormat.format(invoice.grandTotal);

    grandTotalRow.style = PdfGridRowStyle(
      backgroundBrush: PdfSolidBrush(PdfColor(0, 0, 0)),
      textBrush: PdfSolidBrush(PdfColor(255, 255, 255)),
      font: PdfStandardFont(
        PdfFontFamily.helvetica,
        9,
        style: PdfFontStyle.bold,
      ),
    );

    // Set detail grid style for better fit (12+ rows)
    detailGrid.style = PdfGridStyle(
      font: PdfStandardFont(PdfFontFamily.helvetica, 8),
      cellPadding: PdfPaddings(left: 2, right: 2, top: 2, bottom: 2),
    );

    // Calculate available space for detail table (ensure 12+ rows fit)
    final double availableHeight = pageSize.height - yOffset - 80;

    // Draw detail grid with proper bounds
    final PdfLayoutResult gridResult = detailGrid.draw(
      page: page,
      bounds: Rect.fromLTWH(40, yOffset, pageSize.width, availableHeight + 150),
    )!;

    // Add Terms of Sale below the table
    double termsYPosition = gridResult.bounds.bottom + 20;
    page.graphics.drawString(
      'Terms of Sale: ',
      PdfStandardFont(PdfFontFamily.helvetica, 10, style: PdfFontStyle.bold),
      bounds: Rect.fromLTWH(40, termsYPosition, pageSize.width - 80, 20),
      brush: PdfSolidBrush(PdfColor(0, 0, 0)),
    );

    // Add Authorized Signature at bottom right
    double signatureYPosition = pageSize.height - 120;
    page.graphics.drawString(
      'Authorized Signature',
      PdfStandardFont(PdfFontFamily.helvetica, 10, style: PdfFontStyle.bold),
      bounds: Rect.fromLTWH(pageSize.width - 150, signatureYPosition, 120, 20),
      brush: PdfSolidBrush(PdfColor(0, 0, 0)),
    );

    // Add Address at bottom right (below signature)
  // Add company address at bottom
final pageHeight = pageSize.height;
final pageWidth = pageSize.width;

// Format the generated time
final generatedTime = DateFormat('hh:mm a - dd/MM/yy').format(DateTime.now());

// Address position (centered)
final addressY = pageHeight - 10;
page.graphics.drawString(
  'FACTORY: PLOT #29/A, SECTOR-19 KORANGI INDUSTRIAL AREA, KARACHI',
  PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold),
  brush: PdfSolidBrush(PdfColor(0, 0, 0)),
  format: PdfStringFormat(alignment: PdfTextAlignment.center),
  bounds: Rect.fromLTWH(0, addressY, pageWidth, 15),
);

// Generated time position (left-aligned, just below the address)
final timeY = addressY + 30;
page.graphics.drawString(
  'Generated: $generatedTime',
  PdfStandardFont(PdfFontFamily.helvetica, 9),
  brush: PdfSolidBrush(PdfColor(0, 0, 0)),
  bounds: Rect.fromLTWH(0, timeY, pageWidth / 2, 15),
  format: PdfStringFormat(alignment: PdfTextAlignment.left),
);

  }

  // Excel Helper Methods
  void _addSummaryToExcel(
    excel.Worksheet worksheet,
    Summary summary,
    int startRow,
  ) {
    // Set worksheet name to month format
    final monthYear =
        _selectedMonth ?? DateFormat('MMMM yyyy').format(DateTime.now());
    worksheet.name = 'Summary';

    int row = 1;

    // Professional Summary Header (same as PDF/Invoice)

    // Company header (centered)
    worksheet.getRangeByIndex(row, 1, row, 7).merge();
    worksheet.getRangeByIndex(row, 1).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 46;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row++;

    // Document title
    worksheet.getRangeByIndex(row, 1, row, 7).merge();
    worksheet.getRangeByIndex(row, 1).setText('SUMMARY DETAILS - $monthYear');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 32;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 2;

    worksheet
        .getRangeByIndex(row, 1)
        .setText('Date: ${DateFormat('dd/MM/yyyy').format(DateTime.now())}');
    row += 2;

    // Summary overview table headers
    worksheet.getRangeByIndex(row, 1).setText('SIZE');
    worksheet.getRangeByIndex(row, 2).setText('COLOR');
    worksheet.getRangeByIndex(row, 3).setText('TYPE');
    worksheet.getRangeByIndex(row, 4).setText('OPENING');
    worksheet.getRangeByIndex(row, 5).setText('RECEIVED');
    worksheet.getRangeByIndex(row, 6).setText('DELIVERED');
    worksheet.getRangeByIndex(row, 7).setText('CLOSING');

    // Style headers with black background and white text
    for (int col = 1; col <= 7; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000';
      range.cellStyle.fontColor = '#FFFFFF';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      range.cellStyle.hAlign = excel.HAlignType.center;
    }
    row++;

    // Summary overview data rows
    for (int i = 0; i < summary.items.length; i++) {
      final item = summary.items[i];

      worksheet.getRangeByIndex(row, 1).setText(item.size);
      worksheet.getRangeByIndex(row, 2).setText(item.color);
      worksheet.getRangeByIndex(row, 3).setText(item.type);
      worksheet
          .getRangeByIndex(row, 4)
          .setNumber(item.openingBalance.toDouble());
      worksheet
          .getRangeByIndex(row, 5)
          .setNumber(item.totalReceived.toDouble());
      worksheet
          .getRangeByIndex(row, 6)
          .setNumber(item.totalDelivered.toDouble());
      worksheet
          .getRangeByIndex(row, 7)
          .setNumber(item.closingBalance.toDouble());

      // Style data rows with alternating colors
      for (int col = 1; col <= 7; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;

        // Alternate row colors
        if (i % 2 == 1) {
          range.cellStyle.backColor = '#F5F5F5';
        }
      }
      row++;
    }

    // Add detailed transaction tables for each item
    for (final item in summary.items) {
      row += 2; // Add some spacing

      // Item header
      worksheet.getRangeByIndex(row, 1, row, 7).merge();
      worksheet
          .getRangeByIndex(row, 1)
          .setText('${item.size} - ${item.color} - ${item.type}');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#000000';
      worksheet.getRangeByIndex(row, 1).cellStyle.fontColor = '#FFFFFF';
      worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
          excel.HAlignType.center;
      row++;

      // Transaction detail headers
      worksheet.getRangeByIndex(row, 1).setText('DATE');
      worksheet.getRangeByIndex(row, 2).setText('T.ROLL');
      worksheet.getRangeByIndex(row, 3).setText('CH.#');
      worksheet.getRangeByIndex(row, 4).setText('REC PCS');
      worksheet.getRangeByIndex(row, 5).setText('DEL PCS');
      worksheet.getRangeByIndex(row, 6).setText('BALANCE');

      // Style transaction headers
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#D3D3D3';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;

      // Opening balance row
      worksheet.getRangeByIndex(row, 1).setText('OPENING');
      worksheet
          .getRangeByIndex(row, 6)
          .setNumber(item.openingBalance.toDouble());
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#E6F3FF';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;

      // Transaction rows
      for (int i = 0; i < item.rows.length; i++) {
        final summaryRow = item.rows[i];

        worksheet.getRangeByIndex(row, 1).setText(summaryRow.date);
        worksheet.getRangeByIndex(row, 2).setText(summaryRow.tRoll);
        worksheet.getRangeByIndex(row, 3).setText(summaryRow.chNumber);
        worksheet
            .getRangeByIndex(row, 4)
            .setNumber(summaryRow.recPcs.toDouble());
        worksheet
            .getRangeByIndex(row, 5)
            .setNumber(summaryRow.delPcs.toDouble());
        worksheet
            .getRangeByIndex(row, 6)
            .setNumber(summaryRow.balance.toDouble());

        // Style transaction rows
        for (int col = 1; col <= 6; col++) {
          final range = worksheet.getRangeByIndex(row, col);
          range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
          range.cellStyle.borders.all.color = '#000000';
          range.cellStyle.hAlign = excel.HAlignType.center;

          // Alternate row colors
          if (i % 2 == 1) {
            range.cellStyle.backColor = '#F9F9F9';
          }
        }
        row++;
      }

      // Totals row
      worksheet.getRangeByIndex(row, 1).setText('TOTALS');
      worksheet
          .getRangeByIndex(row, 4)
          .setNumber(item.totalReceived.toDouble());
      worksheet
          .getRangeByIndex(row, 5)
          .setNumber(item.totalDelivered.toDouble());
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#E6FFE6';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;

      // Closing balance row
      worksheet.getRangeByIndex(row, 1).setText('CLOSING');
      worksheet
          .getRangeByIndex(row, 6)
          .setNumber(item.closingBalance.toDouble());
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#FFE6CC';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;
    }

    // Auto-adjust column widths for A4 size
    worksheet.setColumnWidthInPixels(1, 80); // SIZE
    worksheet.setColumnWidthInPixels(2, 80); // COLOR
    worksheet.setColumnWidthInPixels(3, 80); // TYPE
    worksheet.setColumnWidthInPixels(4, 80); // OPENING
    worksheet.setColumnWidthInPixels(5, 80); // RECEIVED
    worksheet.setColumnWidthInPixels(6, 80); // DELIVERED
    worksheet.setColumnWidthInPixels(7, 80); // CLOSING
  }

  void _addSummariesToExcel(
    excel.Worksheet worksheet,
    List<Summary> summaries,
    int startRow,
  ) {
    worksheet.name = 'Summary';
    int row = 1;

    // Professional Summary Header
    worksheet.getRangeByIndex(row, 1, row, 7).merge();
    worksheet.getRangeByIndex(row, 1).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 46;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row++;

    // Document title
    final monthYear =
        _selectedMonth ?? DateFormat('MMMM yyyy').format(DateTime.now());
    worksheet.getRangeByIndex(row, 1, row, 7).merge();
    worksheet
        .getRangeByIndex(row, 1)
        .setText('SUMMARY - $monthYear');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 22;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 3;

    worksheet
        .getRangeByIndex(row, 1)
        .setText('Date: ${DateFormat('dd/MM/yyyy').format(DateTime.now())}');
    
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 12;
    row += 3;

    // Group all items by size, color, and type across all summaries
    Map<String, List<SummaryItem>> groupedItems = {};

    for (final summary in summaries) {
      for (final item in summary.items) {
        final key = '${item.size}-${item.color}-${item.type}';
        if (!groupedItems.containsKey(key)) {
          groupedItems[key] = [];
        }
        groupedItems[key]!.add(item);
      }
    }

    // Create consolidated summary for each item group
    for (final entry in groupedItems.entries) {
      final items = entry.value;
      final firstItem = items.first;

      // Calculate cumulative totals
      int totalReceived = items.fold(
        0,
        (sum, item) => sum + item.totalReceived,
      );
      int totalDelivered = items.fold(
        0,
        (sum, item) => sum + item.totalDelivered,
      );
      int openingBalance = items.first.openingBalance;
      int closingBalance = openingBalance + totalReceived - totalDelivered;

      // Item header
      worksheet.getRangeByIndex(row, 1, row, 6).merge();
      worksheet.getRangeByIndex(row, 1).setText('Size: ${firstItem.size}');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#000000';
      worksheet.getRangeByIndex(row, 1).cellStyle.fontColor = '#FFFFFF';
      row++;

      worksheet.getRangeByIndex(row, 1, row, 6).merge();
      worksheet
          .getRangeByIndex(row, 1)
          .setText('Color: ${firstItem.color}       Type: ${firstItem.type}');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#000000';
      worksheet.getRangeByIndex(row, 1).cellStyle.fontColor = '#FFFFFF';
      row++;

      // Transaction detail headers
      worksheet.getRangeByIndex(row, 1).setText('Date');
      worksheet.getRangeByIndex(row, 2).setText('T.Roll');
      worksheet.getRangeByIndex(row, 3).setText('Ch.#');
      worksheet.getRangeByIndex(row, 4).setText('Rec. Pcs');
      worksheet.getRangeByIndex(row, 5).setText('Del. Pcs');
      worksheet.getRangeByIndex(row, 6).setText('Balance');

      // Style transaction headers
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#D3D3D3';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;

      // Opening balance row
      worksheet.getRangeByIndex(row, 5).setText('Opening Bal');
      worksheet.getRangeByIndex(row, 6).setNumber(openingBalance.toDouble());
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#FFFFFF';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;

      // Add all transaction rows from all summaries
      for (final item in items.reversed) {
        for (int i = 0; i < item.rows.length; i++) {
          final summaryRow = item.rows[i];

          worksheet.getRangeByIndex(row, 1).setText(summaryRow.date);
          worksheet.getRangeByIndex(row, 2).setText(summaryRow.tRoll);
          worksheet.getRangeByIndex(row, 3).setText(summaryRow.chNumber);
          worksheet
              .getRangeByIndex(row, 4)
              .setNumber(summaryRow.recPcs.toDouble());
          worksheet
              .getRangeByIndex(row, 5)
              .setNumber(summaryRow.delPcs.toDouble());
          worksheet
              .getRangeByIndex(row, 6)
              .setText('');

          // Style transaction rows
          for (int col = 1; col <= 6; col++) {
            final range = worksheet.getRangeByIndex(row, col);
            range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
            range.cellStyle.borders.all.color = '#000000';
            range.cellStyle.hAlign = excel.HAlignType.center;

            // Alternate row colors
            if (i % 2 == 1) {
              range.cellStyle.backColor = '#F9F9F9';
            }
          }
          row++;
        }
      }

      // Grand totals row
      worksheet.getRangeByIndex(row, 1).setText('G.Total');
      worksheet.getRangeByIndex(row, 4).setNumber(totalReceived.toDouble());
      worksheet.getRangeByIndex(row, 5).setNumber(totalDelivered.toDouble());
      worksheet.getRangeByIndex(row, 6).setText('');
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#F2F2F2';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;

      // Closing balance row
      worksheet.getRangeByIndex(row, 5).setText('Clos Bal:');
      worksheet.getRangeByIndex(row, 6).setNumber(closingBalance.toDouble());
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#D3D3D3';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row += 3; // Add spacing between items
    }

    // Auto-adjust column widths
    worksheet.setColumnWidthInPixels(1, 100); // DATE
    worksheet.setColumnWidthInPixels(2, 100); // T.ROLL
    worksheet.setColumnWidthInPixels(3, 100); // CH.#
    worksheet.setColumnWidthInPixels(4, 100); // REC PCS
    worksheet.setColumnWidthInPixels(5, 100); // DEL PCS
    worksheet.setColumnWidthInPixels(6, 100); // BALANCE
  }

  void _addBillToExcel(excel.Worksheet worksheet, Bill bill, int startRow) {
    // Set worksheet name
    worksheet.name = 'Bill';

    int row = 1;

    // Professional Bill Header (same as PDF/Invoice)
    // Company header (centered)
    worksheet.getRangeByIndex(row, 1, row, 7).merge();
    worksheet.getRangeByIndex(row, 1).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 46;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row++;
    // Document title
    worksheet.getRangeByIndex(row, 1, row, 7).merge();
    worksheet.getRangeByIndex(row, 1).setText('BILL');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 22;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 2;

    // Client information section
    // Client details
    final clientName = _selectedClient?.name ?? 'Unknown Client';
    worksheet.getRangeByIndex(row, 1).setText('Name: $clientName');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;

   worksheet.getRangeByIndex(row, 1).setText('Bill Month: ${bill.month}');

    row++;

    worksheet
        .getRangeByIndex(row, 1)
        .setText('');
 ;
    row += 2;

    // Bill table headers
    worksheet.getRangeByIndex(row, 1).setText('NO.');
    worksheet.getRangeByIndex(row, 2).setText('SIZE/QUALITY');
    worksheet.getRangeByIndex(row, 3).setText('PCS');
    worksheet.getRangeByIndex(row, 4).setText('LBS');
    worksheet.getRangeByIndex(row, 5).setText('RATE');
    worksheet.getRangeByIndex(row, 6).setText('AMOUNT');

    // Style headers with black background and white text
    for (int col = 1; col <= 6; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000';
      range.cellStyle.fontColor = '#FFFFFF';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      range.cellStyle.hAlign = excel.HAlignType.center;
    }
    row++;

    // Data rows
    for (int i = 0; i < bill.rows.length; i++) {
      final billRow = bill.rows[i];

      worksheet
          .getRangeByIndex(row, 1)
          .setNumber((i + 1).toDouble()); // Row number
      worksheet.getRangeByIndex(row, 2).setText(
      '${billRow.size} ${billRow.color ?? ''} ${billRow.type ?? ''}');
      worksheet.getRangeByIndex(row, 3).setNumber(billRow.pcs.toDouble());
      worksheet.getRangeByIndex(row, 4).setNumber(billRow.lbs);
      worksheet.getRangeByIndex(row, 5).setNumber(billRow.rate);
      worksheet.getRangeByIndex(row, 6).setNumber(billRow.amount);

      // Style data rows with borders
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
        range.cellStyle.fontName = 'Calibri';
        range.cellStyle.fontSize = 11;

        // Format currency columns
        if (col == 4 || col == 5) {
          range.cellStyle.numberFormat = '#,##0';
        }

        // Center align numeric columns
        if (col >= 2 && col <= 5) {
          range.cellStyle.hAlign = excel.HAlignType.center;
        }
      }
      row++;
    }

    // Total Amount row
    row++;
    worksheet.getRangeByIndex(row, 1, row, 5).merge();
    worksheet.getRangeByIndex(row, 1).setText('TOTAL AMOUNT');
    worksheet.getRangeByIndex(row, 6).setNumber(bill.total);

    for (int col = 1; col <= 6; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#D9E1F2';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      range.cellStyle.fontName = 'Calibri';
      range.cellStyle.fontSize = 12;
      if (col == 5) {
        range.cellStyle.numberFormat = '#,##0';
        range.cellStyle.hAlign = excel.HAlignType.center;
      } else if (col == 1) {
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
    }

final lastRow = 45; // Set to row 47 directly
worksheet.getRangeByIndex(lastRow, 1, lastRow, 6).merge();
worksheet.getRangeByIndex(lastRow, 1).setText(
  'FACTORY: PLOT #29/A, SECTOR-19 KORANGI INDUSTRIAL AREA, KARACHI');
worksheet.getRangeByIndex(lastRow, 1).cellStyle.hAlign = excel.HAlignType.center;
worksheet.getRangeByIndex(lastRow, 1).cellStyle.fontName = 'Calibri';
worksheet.getRangeByIndex(lastRow, 1).cellStyle.fontSize = 10;
worksheet.getRangeByIndex(lastRow, 1).cellStyle.bold = true;

    // Auto-adjust column widths for A4 size
    worksheet.setColumnWidthInPixels(1, 80); // NO.
    worksheet.setColumnWidthInPixels(2, 150); // SIZE
    worksheet.setColumnWidthInPixels(3, 80); // PCS
    worksheet.setColumnWidthInPixels(4, 80); // LBS
    worksheet.setColumnWidthInPixels(5, 80); // RATE
    worksheet.setColumnWidthInPixels(6, 80); // AMOUNT
  }

  void _addInvoicesToExcel(
  excel.Worksheet worksheet,
  List<Invoice> invoices,
  int startRow,
) {
  // Create separate worksheets for each invoice (like PDF format)
  final workbook = worksheet.workbook;

  // Remove the default worksheet and create individual invoice sheets
  for (int i = 0; i < invoices.length; i++) {
    final invoice = invoices[i];
    final invoiceSheet = i == 0 ? worksheet : workbook.worksheets.add();
    
    // Use invoice number for sheet name, fallback to index
    final sheetName = invoice.invoiceNumber.isNotEmpty 
        ? 'Invoice_${invoice.invoiceNumber.replaceAll(RegExp(r'[^\w]'), '_')}'
        : 'Invoice_${i + 1}';
    
    // Ensure sheet name is valid (max 31 chars, no special chars)
    String sanitizedName = sheetName.replaceAll(RegExp(r'[^\w]'), '_');
    if (sanitizedName.length > 31) {
      sanitizedName = sanitizedName.substring(0, 31);
    }
    invoiceSheet.name = sanitizedName;
    
    // ACTUALLY CREATE THE INVOICE CONTENT - THIS WAS MISSING!
    _createProfessionalInvoiceSheet(invoiceSheet, invoice);
  }
}

  void _createProfessionalInvoiceSheet(
    excel.Worksheet worksheet,
    Invoice invoice,
  ) {
    int row = 1;

    // Professional Invoice Header (same as PDF)

    // Company header (centered)
    worksheet.getRangeByIndex(row, 1, row, 8).merge();
    worksheet.getRangeByIndex(row, 1).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 46;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row++;
    worksheet.getRangeByIndex(row, 1, row, 8).merge();
    worksheet.getRangeByIndex(row, 1).setText('NTN: B254948-5');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 14;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 2;

    // Document title
    worksheet.getRangeByIndex(row, 1, row, 8).merge();
    worksheet.getRangeByIndex(row, 1).setText('SALES TAX INVOICE');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 22;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 3;

    // Client information section
    // Client details
    final clientName = _selectedClient?.name ?? 'Unknown Client';
    worksheet.getRangeByIndex(row, 1).setText('Name: $clientName');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 18;
    worksheet
        .getRangeByIndex(row, 7)
        .setText('Invoice #: ${invoice.invoiceNumber}');
    worksheet.getRangeByIndex(row, 7).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 7).cellStyle.fontSize = 12;

    row++;

    worksheet
        .getRangeByIndex(row, 1)
        .setText('Address: ${_selectedClient?.address ?? 'N/A'}');
    worksheet
        .getRangeByIndex(row, 7)
        .setText('Date: ${DateFormat('dd/MM/yyyy').format(invoice.date)}');
    row++;

    worksheet
        .getRangeByIndex(row, 1)
        .setText('NTN: ${_selectedClient?.ntn ?? 'N/A'}');
    worksheet.getRangeByIndex(row, 7).setText('Month: ${invoice.month}');
    
  row++;
  
    worksheet
        .getRangeByIndex(row, 1)
        .setText('HS Code: ${_selectedClient?.hsCode?? ' '}');
    row += 2;

    // Invoice table headers
    worksheet.getRangeByIndex(row, 1).setText('KG');
    worksheet.getRangeByIndex(row, 2).setText('DESCRIPTION');
    worksheet.getRangeByIndex(row, 3).setText('UNIT PRICE');
    worksheet.getRangeByIndex(row, 4).setText('EXCL TAX');
    worksheet.getRangeByIndex(row, 5).setText('RATE');
    worksheet.getRangeByIndex(row, 6).setText('GST');
    worksheet.getRangeByIndex(row, 7).setText('TOTAL');

    // Style headers with black background and white text
    for (int col = 1; col <= 8; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000';
      range.cellStyle.fontColor = '#FFFFFF';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      range.cellStyle.hAlign = excel.HAlignType.center;
    }
    row++;

    // Invoice data rows
    for (int i = 0; i < invoice.rows.length; i++) {
      final invoiceRow = invoice.rows[i];

      worksheet.getRangeByIndex(row, 1).setNumber(invoiceRow.kg);
      worksheet.getRangeByIndex(row, 2).setText(invoiceRow.description);
      worksheet.getRangeByIndex(row, 3).setNumber(invoiceRow.rate);
      worksheet.getRangeByIndex(row, 4).setNumber(invoiceRow.exclTax);
      worksheet.getRangeByIndex(row, 5).setText('18%');
      worksheet.getRangeByIndex(row, 6).setNumber(invoiceRow.gst);
      worksheet.getRangeByIndex(row, 7).setNumber(invoiceRow.total);

      // Style data rows with alternating colors and borders
      for (int col = 1; col <= 8; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.backColor = i % 2 == 0 ? '#FFFFFF' : '#F5F5F5';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';

        // Format currency columns
        if (col >= 4 && col <= 8) {
          range.cellStyle.numberFormat = 'Rs. #,##0';
        }
      }
      row++;
    }

    // Totals section with grey background
 

    // Subtotal
    worksheet.getRangeByIndex(row, 7).setText('SUBTOTAL');
    worksheet.getRangeByIndex(row, 8).setNumber(invoice.subtotal);
    for (int col = 1; col <= 8; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#DCDCDC';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      if (col == 8) {
        range.cellStyle.numberFormat = 'Rs. #,##0';
      }
    }
    row++;

    // GST
    worksheet.getRangeByIndex(row, 7).setText('GST (18%)');
    worksheet.getRangeByIndex(row, 8).setNumber(invoice.totalGst);
    for (int col = 1; col <= 8; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#DCDCDC';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      if (col == 8) {
        range.cellStyle.numberFormat = 'Rs. #,##0';
      }
    }
    row++;

    // Grand Total with black background
    worksheet.getRangeByIndex(row, 7).setText('GRAND TOTAL');
    worksheet.getRangeByIndex(row, 8).setNumber(invoice.grandTotal);
    for (int col = 1; col <= 8; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000';
      range.cellStyle.fontColor = '#FFFFFF';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      if (col == 8) {
        range.cellStyle.numberFormat = 'Rs. #,##0';
      }
    }

    // Footer section
    row += 3;
    worksheet.getRangeByIndex(row, 2).setText('Terms of Sale:');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.underline = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.hAlign =
        excel.HAlignType.center;
    row+=5;

    final sign_row = 36;
    worksheet.getRangeByIndex(sign_row, 7, sign_row, 8).merge();
    worksheet.getRangeByIndex(sign_row, 7).setText('Signature & Stamp');
    worksheet.getRangeByIndex(sign_row, 7).cellStyle.bold = true;
    worksheet.getRangeByIndex(sign_row, 7).cellStyle.underline = true;
    worksheet.getRangeByIndex(sign_row, 7).cellStyle.hAlign =
        excel.HAlignType.center;
    row+=5;
    
final last_row = 45; // Explicitly set to row 47

// Merge cells (columns 1 to 8) and set text
worksheet.getRangeByIndex(last_row, 1, last_row, 8).merge();
worksheet.getRangeByIndex(last_row, 1).setText(
    'FACTORY: PLOT# 29/A, SECTOR 19 KORANGI INDUSTRIAL AREA, KARACHI');
worksheet.getRangeByIndex(last_row, 1).cellStyle.bold = true;
worksheet.getRangeByIndex(last_row, 1).cellStyle.hAlign = excel.HAlignType.center;

// Increment row if needed for next operations
row++; // (Optional, if you're continuing to add more rows below)



       // Set specific column widths for better layout
    worksheet.setColumnWidthInPixels(1, 60); // KG (reduced)
    worksheet.setColumnWidthInPixels(2, 150); // Description
    worksheet.setColumnWidthInPixels(3, 70); // Rate
    worksheet.setColumnWidthInPixels(4, 60); // Excl Tax
    worksheet.setColumnWidthInPixels(5, 40); // GST
    worksheet.setColumnWidthInPixels(6, 90); // Total
    worksheet.setColumnWidthInPixels(7, 80); // Grand Total column
  }

  // ignore: unused_element
  void _createInvoiceSummarySheet(
    excel.Worksheet worksheet,
    List<Invoice> invoices,
    int startRow,
  ) {
    int row = startRow;
    double totalAmount = invoices.fold(
      0,
      (sum, invoice) => sum + invoice.grandTotal,
    );

    // Headers
    worksheet.getRangeByIndex(row, 1).setText('INVOICE #');
    worksheet.getRangeByIndex(row, 2).setText('DATE CREATED');
    worksheet.getRangeByIndex(row, 3).setText('SUBTOTAL');
    worksheet.getRangeByIndex(row, 4).setText('GST');
    worksheet.getRangeByIndex(row, 5).setText('GRAND TOTAL');

    // Style headers with colors
    for (int col = 1; col <= 5; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000'; // Black background
      range.cellStyle.fontColor = '#FFFFFF'; // White text
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
    }
    row++;

    // Data
    for (int i = 0; i < invoices.length; i++) {
      final invoice = invoices[i];
      worksheet.getRangeByIndex(row, 1).setText(invoice.invoiceNumber);
      worksheet
          .getRangeByIndex(row, 2)
          .setText(DateFormat('dd/MM/yyyy').format(invoice.date));
      worksheet.getRangeByIndex(row, 3).setNumber(invoice.subtotal);
      worksheet.getRangeByIndex(row, 4).setNumber(invoice.totalGst);
      worksheet.getRangeByIndex(row, 5).setNumber(invoice.grandTotal);

      // Style data rows with alternating colors and borders
      for (int col = 1; col <= 5; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.backColor = i % 2 == 0
            ? '#FFFFFF'
            : '#F5F5F5'; // Alternating white/light grey
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';

        // Format currency columns
        if (col >= 3 && col <= 5) {
          range.cellStyle.numberFormat = 'Rs. #,##0';
        }
      }
      row++;
    }

    // Total row
    row++;
    worksheet
        .getRangeByIndex(row, 1)
        .setText('TOTAL (${invoices.length} invoices)');
    worksheet.getRangeByIndex(row, 5).setNumber(totalAmount);

    // Style total row
    for (int col = 1; col <= 5; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000'; // Black background
      range.cellStyle.fontColor = '#FFFFFF'; // White text
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      if (col == 5) {
        range.cellStyle.numberFormat = 'Rs. #,##0';
      }
    }

    // Add individual invoice details in separate tables
    row += 3;
    for (int i = 0; i < invoices.length; i++) {
      final invoice = invoices[i];

      // Invoice header
      worksheet
          .getRangeByIndex(row, 1)
          .setText('INVOICE ${invoice.invoiceNumber} - DETAILS');
      final headerRange = worksheet.getRangeByIndex(row, 1, row, 7);
      headerRange.merge();
      headerRange.cellStyle.bold = true;
      headerRange.cellStyle.backColor = '#000000'; // Black background
      headerRange.cellStyle.fontColor = '#FFFFFF'; // White text
      headerRange.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      headerRange.cellStyle.borders.all.color = '#000000';
      row += 2;

      // Detail headers
      worksheet.getRangeByIndex(row, 1).setText('KG');
      worksheet.getRangeByIndex(row, 2).setText('Description');
      worksheet.getRangeByIndex(row, 3).setText('Rate');
      worksheet.getRangeByIndex(row, 4).setText('Excl Tax');
      worksheet.getRangeByIndex(row, 5).setText('GST');
      worksheet.getRangeByIndex(row, 6).setText('Total');

      // Style headers with colors
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#DCDCDC'; // Light grey background
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
      }
      row++;

      // Invoice rows
      for (int j = 0; j < invoice.rows.length; j++) {
        final invoiceRow = invoice.rows[j];
        worksheet.getRangeByIndex(row, 1).setNumber(invoiceRow.kg);
        worksheet.getRangeByIndex(row, 2).setText(invoiceRow.description);
        worksheet.getRangeByIndex(row, 3).setNumber(invoiceRow.rate);
        worksheet.getRangeByIndex(row, 4).setNumber(invoiceRow.exclTax);
        worksheet.getRangeByIndex(row, 5).setNumber(invoiceRow.gst);
        worksheet.getRangeByIndex(row, 6).setNumber(invoiceRow.total);

        // Style data rows with alternating colors and borders
        for (int col = 1; col <= 6; col++) {
          final range = worksheet.getRangeByIndex(row, col);
          range.cellStyle.backColor = j % 2 == 0
              ? '#FFFFFF'
              : '#F5F5F5'; // Alternating white/light grey
          range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
          range.cellStyle.borders.all.color = '#000000';
        }
        row++;
      }

      // Invoice totals
      row++;
      worksheet.getRangeByIndex(row, 6).setText('Subtotal:');
      worksheet.getRangeByIndex(row, 7).setNumber(invoice.subtotal);
      // Style subtotal row
      for (int col = 6; col <= 7; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#DCDCDC'; // Light grey background
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
      }

      row++;
      worksheet.getRangeByIndex(row, 6).setText('Total GST:');
      worksheet.getRangeByIndex(row, 7).setNumber(invoice.totalGst);
      // Style GST row
      for (int col = 6; col <= 7; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#DCDCDC'; // Light grey background
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
      }

      row++;
      worksheet.getRangeByIndex(row, 6).setText('Grand Total:');
      worksheet.getRangeByIndex(row, 7).setNumber(invoice.grandTotal);
      // Style grand total row
      for (int col = 6; col <= 7; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#000000'; // Black background
        range.cellStyle.fontColor = '#FFFFFF'; // White text
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';
      }

      // Add space between invoices
      row += 3;
    }

    // Add Terms of Sale below all invoices
    row += 2;
    worksheet.getRangeByIndex(row, 1, row, 7).merge();
    worksheet
        .getRangeByIndex(row, 1)
        .setText('Terms of Sale: Payment due within 30 days');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 12;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign = excel.HAlignType.left;

    // Add Authorized Signature at bottom right
    row += 4;
    worksheet.getRangeByIndex(row, 6, row, 7).merge();
    worksheet.getRangeByIndex(row, 6).setText('Authorized Signature');
    worksheet.getRangeByIndex(row, 6).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 6).cellStyle.hAlign =
        excel.HAlignType.center;

    // Add Address at bottom right (below signature)
    row += 2;
    worksheet.getRangeByIndex(row, 6, row + 3, 7).merge();
    worksheet
        .getRangeByIndex(row, 6)
        .setText(
          'TWINTEX INDUSTRY\nAddress Line 1\nAddress Line 2\nCity, State - PIN',
        );
    worksheet.getRangeByIndex(row, 6).cellStyle.fontSize = 10;
    worksheet.getRangeByIndex(row, 6).cellStyle.hAlign =
        excel.HAlignType.center;
    worksheet.getRangeByIndex(row, 6).cellStyle.vAlign = excel.VAlignType.top;
  }

  // ignore: unused_element
  void _createIndividualInvoiceSheet(
    excel.Worksheet worksheet,
    Invoice invoice,
  ) {
    int row = 1;

    // Company Logo placeholder (row 1-3)
    worksheet.getRangeByIndex(row, 3, row + 2, 5).merge();
    worksheet.getRangeByIndex(row, 3).setText('TWINTEX INDUSTRY LOGO');
    worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 3).cellStyle.hAlign =
        excel.HAlignType.center;
    worksheet.getRangeByIndex(row, 3).cellStyle.vAlign =
        excel.VAlignType.center;
    worksheet.getRangeByIndex(row, 3).cellStyle.borders.all.lineStyle =
        excel.LineStyle.thin;
    row += 4;

    // Company Header
    worksheet.getRangeByIndex(row, 1, row, 8).merge();
    worksheet.getRangeByIndex(row, 1).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 18;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row++;

    // Company Address
    worksheet.getRangeByIndex(row, 1, row, 8).merge();
    worksheet
        .getRangeByIndex(row, 1)
        .setText('Industrial Area, Karachi, Pakistan');
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row++;

    worksheet.getRangeByIndex(row, 1, row, 8).merge();
    worksheet
        .getRangeByIndex(row, 1)
        .setText('Phone: +92-21-1234567 | Email: info@twintex.com');
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row++;

    worksheet.getRangeByIndex(row, 1, row, 8).merge();
    worksheet.getRangeByIndex(row, 1).setText('NTN: B254948-5');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 2;

    // Sales Tax Invoice Title
    worksheet.getRangeByIndex(row, 1, row, 8).merge();
    worksheet.getRangeByIndex(row, 1).setText('SALES TAX INVOICE');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 16;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 2;

    // Client Information Section
    final clientName = _selectedClient?.name ?? 'Unknown Client';
    final clientAddress = _selectedClient?.address ?? 'Address Not Available';
    final clientNTN = _selectedClient?.ntn ?? 'NTN Not Available';
    final clienthsCode = _selectedClient?.hsCode ?? ' ';

    // Bill To Section
    for (int r = row; r <= row + 3; r++) {
      for (int c = 1; c <= 4; c++) {
        worksheet.getRangeByIndex(r, c).cellStyle.borders.all.lineStyle =
            excel.LineStyle.thin;
      }
    }
    worksheet.getRangeByIndex(row, 1).setText('BILL TO:');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    row++;
    worksheet.getRangeByIndex(row, 1).setText('Client: $clientName');
    row++;
    worksheet.getRangeByIndex(row, 1).setText('Address: $clientAddress');
    row++;
    worksheet.getRangeByIndex(row, 1).setText('NTN: $clientNTN');
    row++;
    worksheet.getRangeByIndex(row, 1).setText('HS Code: $clienthsCode');


    // Invoice Details Section (right side)
    int detailRow = row - 3;
    for (int r = detailRow; r <= detailRow + 3; r++) {
      for (int c = 6; c <= 8; c++) {
        worksheet.getRangeByIndex(r, c).cellStyle.borders.all.lineStyle =
            excel.LineStyle.thin;
      }
    }
    worksheet.getRangeByIndex(detailRow, 6).setText('INVOICE DETAILS:');
    worksheet.getRangeByIndex(detailRow, 6).cellStyle.bold = true;
    detailRow++;
    worksheet
        .getRangeByIndex(detailRow, 6)
        .setText('Invoice #: ${invoice.invoiceNumber}');
    detailRow++;
    worksheet
        .getRangeByIndex(detailRow, 6)
        .setText('Date: ${DateFormat('dd/MM/yyyy').format(invoice.createdAt)}');
    detailRow++;
    worksheet.getRangeByIndex(detailRow, 6).setText('Month: $_selectedMonth');

    row += 3;

    // Invoice Details Table
    worksheet.getRangeByIndex(row, 1).setText('KG');
    worksheet.getRangeByIndex(row, 2).setText('DESCRIPTION');
    worksheet.getRangeByIndex(row, 3).setText('RATE');
    worksheet.getRangeByIndex(row, 4).setText('EXCL TAX');
    worksheet.getRangeByIndex(row, 5).setText('GST RATE');
    worksheet.getRangeByIndex(row, 6).setText('GST');
    worksheet.getRangeByIndex(row, 7).setText('TOTAL');

    // Style headers
    for (int col = 1; col <= 7; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000';
      range.cellStyle.fontColor = '#FFFFFF';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      range.cellStyle.borders.all.color = '#000000';
      range.cellStyle.hAlign = excel.HAlignType.center;
    }
    row++;

    // Invoice line items
    for (int i = 0; i < invoice.rows.length; i++) {
      final invoiceRow = invoice.rows[i];
      worksheet.getRangeByIndex(row, 1).setNumber(invoiceRow.kg);
      worksheet.getRangeByIndex(row, 2).setText(invoiceRow.description);
      worksheet.getRangeByIndex(row, 3).setNumber(invoiceRow.rate);
      worksheet.getRangeByIndex(row, 4).setNumber(invoiceRow.exclTax);
      worksheet.getRangeByIndex(row, 5).setText('18%');
      worksheet.getRangeByIndex(row, 6).setNumber(invoiceRow.gst);
      worksheet.getRangeByIndex(row, 7).setNumber(invoiceRow.total);

      // Style data rows
      for (int col = 1; col <= 7; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.backColor = i % 2 == 0 ? '#FFFFFF' : '#F5F5F5';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.borders.all.color = '#000000';

        // Format currency columns
        if (col == 4 || col == 5 || col == 7 || col == 8) {
          range.cellStyle.numberFormat = 'Rs. #,##0';
        }
      }
      row++;
    }

    // Totals Section
    row++;
    worksheet.getRangeByIndex(row, 7).setText('SUBTOTAL:');
    worksheet.getRangeByIndex(row, 8).setNumber(invoice.subtotal);
    for (int col = 7; col <= 8; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#DCDCDC';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      if (col == 8) range.cellStyle.numberFormat = 'Rs. #,##0';
    }
    row++;

    worksheet.getRangeByIndex(row, 7).setText('TOTAL GST:');
    worksheet.getRangeByIndex(row, 8).setNumber(invoice.totalGst);
    for (int col = 7; col <= 8; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#DCDCDC';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      if (col == 8) range.cellStyle.numberFormat = 'Rs. #,##0';
    }
    row++;

    worksheet.getRangeByIndex(row, 7).setText('GRAND TOTAL:');
    worksheet.getRangeByIndex(row, 8).setNumber(invoice.grandTotal);
    for (int col = 7; col <= 8; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000';
      range.cellStyle.fontColor = '#FFFFFF';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      if (col == 8) range.cellStyle.numberFormat = 'Rs. #,##0';
    }

    // Set specific column widths for better layout
    worksheet.setColumnWidthInPixels(1, 80); // KG (
    worksheet.setColumnWidthInPixels(2, 150); // Description
    worksheet.setColumnWidthInPixels(3, 80); // Rate
    worksheet.setColumnWidthInPixels(4, 80); // Excl Tax
    worksheet.setColumnWidthInPixels(5, 60); // GST
    worksheet.setColumnWidthInPixels(6, 90); // Total
    worksheet.setColumnWidthInPixels(7, 90); // Grand Total column
  }
}

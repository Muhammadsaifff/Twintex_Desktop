import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as excel;
import '../models/invoice.dart';
import '../services/firestore_service.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';


class MonthlySalesReportScreen extends StatefulWidget {
  const MonthlySalesReportScreen({super.key});

  @override
  State<MonthlySalesReportScreen> createState() =>
      _MonthlySalesReportScreenState();
}

class _MonthlySalesReportScreenState extends State<MonthlySalesReportScreen> {
  String? _selectedMonth;
  List<MonthlySalesData> _salesData = [];
  bool _isLoading = false;
  double _totalProduction = 0.0;
  double _totalAmount = 0.0;

  @override
  void initState() {
    super.initState();
    _selectedMonth = DateFormat('MMMM yyyy').format(DateTime.now());
  }

  Future<void> _generateReport() async {
    if (_selectedMonth == null) return;

    setState(() {
      _isLoading = true;
      _salesData.clear();
      _totalProduction = 0.0;
      _totalAmount = 0.0;
    });

    try {
      print('Generating report for month: $_selectedMonth');
      final firestoreService = FirestoreService();

      // Get all clients using the proper service
      final clients = await firestoreService.getClients();

      print('Found ${clients.length} clients');

      Map<String, List<Invoice>> clientInvoicesMap = {};

      // For each client, get their invoices using the proper service
      for (var client in clients) {
        final clientId = client.id;
        final clientName = client.name;

        print('Checking client: $clientName (ID: $clientId)');

        try {
          // Get all invoices for this client using the service
          final allInvoices = await firestoreService.getAllInvoices(clientId);

          print('  Total invoices for $clientName: ${allInvoices.length}');

          // Print available months for debugging
          final availableMonths = allInvoices
              .map((inv) => inv.month)
              .toSet()
              .toList();
          print('  Available months for $clientName: $availableMonths');

          // Filter invoices by month
          final monthInvoices = allInvoices
              .where((invoice) => invoice.month == _selectedMonth)
              .toList();

          print(
            '  Found ${monthInvoices.length} invoices for $clientName in $_selectedMonth',
          );

          if (monthInvoices.isNotEmpty) {
            // Handle duplicate client names by appending client ID
            String uniqueClientName = clientName;
            if (clientInvoicesMap.containsKey(clientName)) {
              uniqueClientName = '$clientName ($clientId)';
              print(
                '  Duplicate client name detected, using: $uniqueClientName',
              );
            }

            clientInvoicesMap[uniqueClientName] = monthInvoices;

            // Print sample invoice for debugging
            final sampleInvoice = monthInvoices.first;
            print(
              '  Sample invoice: ${sampleInvoice.invoiceNumber}, Amount: ${sampleInvoice.grandTotal}',
            );
          }
        } catch (e) {
          print('  Error getting invoices for client $clientName: $e');
        }
      }

      if (clientInvoicesMap.isEmpty) {
        print('No invoices found for $_selectedMonth');
        setState(() {
          _isLoading = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('No invoices found for $_selectedMonth'),
              backgroundColor: const Color.fromARGB(255, 255, 0, 0),
            ),
          );
        }
        return;
      }

      // Convert Invoice objects to our InvoiceData and calculate totals
      for (var entry in clientInvoicesMap.entries) {
        final clientName = entry.key;
        final invoices = entry.value;

        List<InvoiceData> invoiceDataList = [];
        double clientTotalLbs = 0.0;
        double clientTotalAmount = 0.0;

        for (var invoice in invoices) {
          // Calculate total lbs from invoice rows
          double totalLbs = 0.0;
          for (var row in invoice.rows) {
            totalLbs += row.lbs;
          }

          final invoiceData = InvoiceData(
            invoiceNumber: invoice.invoiceNumber,
            date: invoice.createdAt,
            productionLbs: totalLbs,
            amount: invoice.grandTotal,
          );

          invoiceDataList.add(invoiceData);
          clientTotalLbs += totalLbs;
          clientTotalAmount += invoice.grandTotal;

          print(
            '  Invoice ${invoice.invoiceNumber}: ${totalLbs} lbs, Rs. ${invoice.grandTotal}',
          );
        }

        _salesData.add(
          MonthlySalesData(
            clientName: clientName,
            invoices: invoiceDataList,
            totalProductionLbs: clientTotalLbs,
            totalAmount: clientTotalAmount,
          ),
        );

        _totalProduction += clientTotalLbs;
        _totalAmount += clientTotalAmount;
      }

      // Sort by client name
      _salesData.sort((a, b) => a.clientName.compareTo(b.clientName));

      print(
        'Final totals: Production=$_totalProduction lbs, Amount=$_totalAmount',
      );

      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Monthly Sales Report generated successfully! Found ${_salesData.length} clients with ${clientInvoicesMap.values.fold(0, (sum, invoices) => sum + invoices.length)} invoices.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Error generating report: $e');
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }



Future<void> _exportToExcel() async {
  if (_salesData.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No data to export. Please generate report first.'),
        backgroundColor: Color.fromARGB(255, 255, 0, 0),
      ),
    );
    return;
  }

  try {
    final excel.Workbook workbook = excel.Workbook();
    final excel.Worksheet worksheet = workbook.worksheets[0];
    worksheet.name = 'Monthly Sales Report';

    int row = 1;

    // Header
    worksheet.getRangeByIndex(row, 1).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 18;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    final headerRange = worksheet.getRangeByIndex(row, 1, row, 6);
    headerRange.merge();
    row += 2;

    // Report title
    worksheet
        .getRangeByIndex(row, 1)
        .setText('MONTHLY SALES REPORT - $_selectedMonth');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 14;
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    final titleRange = worksheet.getRangeByIndex(row, 1, row, 6);
    titleRange.merge();
    row += 3;

    // Table headers
    worksheet.getRangeByIndex(row, 1).setText('Client Name');
    worksheet.getRangeByIndex(row, 2).setText('Date');
    worksheet.getRangeByIndex(row, 3).setText('Invoice Number');
    worksheet.getRangeByIndex(row, 4).setText('Product');
    worksheet.getRangeByIndex(row, 5).setText('Production (lbs)');
    worksheet.getRangeByIndex(row, 6).setText('Amount');

    // Style headers
    for (int col = 1; col <= 6; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#000000';
      range.cellStyle.fontColor = '#FFFFFF';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
    }
    row++;

    // Data rows
    for (var salesData in _salesData) {
      for (int i = 0; i < salesData.invoices.length; i++) {
        final invoice = salesData.invoices[i];

        // Client name (only for first invoice of each client)
        if (i == 0) {
          worksheet.getRangeByIndex(row, 1).setText(salesData.clientName);
        }

        worksheet
            .getRangeByIndex(row, 2)
            .setText(DateFormat('dd/MM/yyyy').format(invoice.date));
        worksheet.getRangeByIndex(row, 3).setText(invoice.invoiceNumber);
        worksheet.getRangeByIndex(row, 4).setText('Towel');
        worksheet.getRangeByIndex(row, 5).setNumber(invoice.productionLbs);
        worksheet.getRangeByIndex(row, 6).setNumber(invoice.amount);

        // Style data rows
        for (int col = 1; col <= 6; col++) {
          final range = worksheet.getRangeByIndex(row, col);
          range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
          if (col == 6) {
            range.cellStyle.numberFormat = 'Rs. #,##0';
          }
        }
        row++;
      }

      // Client subtotal
      worksheet
          .getRangeByIndex(row, 1)
          .setText('${salesData.clientName} Total');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet
          .getRangeByIndex(row, 5)
          .setNumber(salesData.totalProductionLbs);
      worksheet.getRangeByIndex(row, 5).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 6).setNumber(salesData.totalAmount);
      worksheet.getRangeByIndex(row, 6).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 6).cellStyle.numberFormat =
          'Rs. #,##0';

      // Style subtotal row
      for (int col = 1; col <= 6; col++) {
        final range = worksheet.getRangeByIndex(row, col);
        range.cellStyle.backColor = '#F0F0F0';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
      }
      row += 2;
    }

    // Grand totals
    worksheet.getRangeByIndex(row, 1).setText('GRAND TOTAL');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 5).setNumber(_totalProduction);
    worksheet.getRangeByIndex(row, 5).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 6).setNumber(_totalAmount);
    worksheet.getRangeByIndex(row, 6).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 6).cellStyle.numberFormat = 'Rs. #,##0';

    // Style grand total row
    for (int col = 1; col <= 6; col++) {
      final range = worksheet.getRangeByIndex(row, col);
      range.cellStyle.backColor = '#000000';
      range.cellStyle.fontColor = '#FFFFFF';
      range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
    }

    // Auto-fit columns
    worksheet.autoFitColumn(1);
    worksheet.autoFitColumn(2);
    worksheet.autoFitColumn(3);
    worksheet.autoFitColumn(4);
    worksheet.autoFitColumn(5);
    worksheet.autoFitColumn(6);

    // Save and download
    final List<int> bytes = workbook.saveAsStream();
    workbook.dispose();

    final fileName = 'Monthly_Sales_Report_${_selectedMonth?.replaceAll(' ', '_')}.xlsx';

  
      // Desktop version
      final String? outputPath = await FilePicker.platform.saveFile(
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );
      
      if (outputPath != null) {
        final file = File(outputPath);
        await file.writeAsBytes(bytes);
      }
    

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Excel file downloaded successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error exporting to Excel: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
  List<String> _getAvailableMonths() {
    final months = <String>[];
    final now = DateTime.now();
    for (int i = 0; i < 12; i++) {
      final date = DateTime(now.year, now.month - i, 1);
      months.add(DateFormat('MMMM yyyy').format(date));
    }
    return months;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly Sales Report'),
        backgroundColor: const Color.fromARGB(255, 0, 0, 0),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month selection and generate button
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedMonth,
                    decoration: const InputDecoration(
                      labelText: 'Select Month',
                      border: OutlineInputBorder(),
                    ),
                    items: _getAvailableMonths().map((month) {
                      return DropdownMenuItem<String>(
                        value: month,
                        child: Text(month),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedMonth = value;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _generateReport,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.analytics),
                  label: const Text('Generate Report'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade800,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: _salesData.isEmpty ? null : _exportToExcel,
                  icon: const Icon(Icons.download),
                  label: const Text('Export Excel'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Report content
            if (_salesData.isNotEmpty) ...[
              // Summary cards
              Row(
                children: [
                  Expanded(
                    child: Card(
                      color: Colors.blue.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          children: [
                            Text(
                              'Total Production',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${_totalProduction.toStringAsFixed(2)} lbs',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Card(
                      color: Colors.green.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          children: [
                            Text(
                              'Total Sales Amount',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.green.shade800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Rs. ${NumberFormat('#,##0').format(_totalAmount)}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Data table
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sales Report for $_selectedMonth',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: SingleChildScrollView(
                            child: DataTable(
                              columns: const [
                                DataColumn(label: Text('Client Name')),
                                DataColumn(label: Text('Date')),
                                DataColumn(label: Text('Invoice Number')),
                                DataColumn(label: Text('Product')),
                                DataColumn(label: Text('lbs')),
                                DataColumn(label: Text('Amount')),
                              ],
                              rows: _buildDataRows(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ] else if (!_isLoading) ...[
              const Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.analytics_outlined,
                        size: 64,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'No data available',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Select a month and click "Generate Report" to view sales data',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              const Expanded(child: Center(child: CircularProgressIndicator())),
            ],
          ],
        ),
      ),
    );
  }

  List<DataRow> _buildDataRows() {
    List<DataRow> rows = [];

    for (var salesData in _salesData) {
      for (int i = 0; i < salesData.invoices.length; i++) {
        final invoice = salesData.invoices[i];
        rows.add(
          DataRow(
            cells: [
              DataCell(Text(i == 0 ? salesData.clientName : '')),
              DataCell(Text(DateFormat('dd/MM/yyyy').format(invoice.date))),
              DataCell(Text(invoice.invoiceNumber)),
              DataCell(Text('Towel')),
              DataCell(Text(invoice.productionLbs.toStringAsFixed(0))),
              DataCell(
                Text('Rs. ${NumberFormat('#,##0').format(invoice.amount)}'),
              ),
            ],
          ),
        );
      }

      // Add subtotal row
      rows.add(
        DataRow(
          color: WidgetStateProperty.all(Colors.grey.shade100),
          cells: [
            DataCell(
              Text(
                '${salesData.clientName} Total',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const DataCell(Text('')),
            const DataCell(Text('')),
            const DataCell(Text('')),
            DataCell(
              Text(
                salesData.totalProductionLbs.toStringAsFixed(0),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataCell(
              Text(
                'Rs. ${NumberFormat('#,##0').format(salesData.totalAmount)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    // Add grand total row
    rows.add(
      DataRow(
        color: WidgetStateProperty.all(Colors.blue.shade100),
        cells: [
          const DataCell(
            Text('GRAND TOTAL', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          const DataCell(Text('')),
          const DataCell(Text('')),
          const DataCell(Text('')),
          DataCell(
            Text(
              _totalProduction.toStringAsFixed(0),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          DataCell(
            Text(
              'Rs. ${NumberFormat('#,##0').format(_totalAmount)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    return rows;
  }
}

// Data models
class MonthlySalesData {
  final String clientName;
  final List<InvoiceData> invoices;
  final double totalProductionLbs;
  final double totalAmount;

  MonthlySalesData({
    required this.clientName,
    required this.invoices,
    required this.totalProductionLbs,
    required this.totalAmount,
  });
}

class InvoiceData {
  final String invoiceNumber;
  final DateTime date;
  final double productionLbs;
  final double amount;

  InvoiceData({
    required this.invoiceNumber,
    required this.date,
    required this.productionLbs,
    required this.amount,
  });
}

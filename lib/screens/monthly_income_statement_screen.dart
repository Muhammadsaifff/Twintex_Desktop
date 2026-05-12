import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as excel;
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import '../models/income_statement.dart';
import '../models/t_account.dart';
import '../services/firestore_service.dart';

class MonthlyIncomeStatementScreen extends StatefulWidget {
  const MonthlyIncomeStatementScreen({super.key});

  @override
  State<MonthlyIncomeStatementScreen> createState() =>
      _MonthlyIncomeStatementScreenState();
}

class _MonthlyIncomeStatementScreenState
    extends State<MonthlyIncomeStatementScreen> {
  String? _selectedMonth;
  IncomeStatement? _incomeStatement;
  TAccount? _tAccount;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Set current month as default
    _selectedMonth = DateFormat('MMMM yyyy').format(DateTime.now());
    _loadIncomeStatement();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly Income Statement'),
        backgroundColor: const Color.fromARGB(255, 0, 0, 0),
        foregroundColor: Colors.white,
        actions: [
          if (_incomeStatement != null)
            IconButton(
              icon: const Icon(Icons.file_download),
              onPressed: _exportIncomeStatement,
              tooltip: 'Export to Excel',
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildMonthSelector(),
            const SizedBox(height: 20),
            if (_isLoading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_incomeStatement != null)
              Expanded(child: _buildIncomeStatementView())
            else
              const Expanded(
                child: Center(
                  child: Text(
                    'No income statement data available for selected month',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthSelector() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            const Icon(Icons.date_range, color: Color.fromARGB(255, 0, 0, 0)),
            const SizedBox(width: 16),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _selectedMonth,
                decoration: const InputDecoration(
                  labelText: 'Select Month',
                  border: OutlineInputBorder(),
                ),
                items: _getAvailableMonths().map((month) {
                  return DropdownMenuItem(
                    value: month,
                    child: Text(month),
                  );
                }).toList(),
                onChanged: (month) {
                  setState(() {
                    _selectedMonth = month;
                    _incomeStatement = null;
                  });
                  if (month != null) {
                    _loadIncomeStatement();
                  }
                },
              ),
            ),
            const SizedBox(width: 16),
            ElevatedButton.icon(
              onPressed: _loadIncomeStatement,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 0, 0, 0),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncomeStatementView() {
    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Center(
                child: Column(
                  children: [
                    const Text(
                      'TWINTEX INDUSTRY',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Income Statement for $_selectedMonth',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),

              // Revenue Section
              _buildSectionHeader('REVENUE'),
              const SizedBox(height: 8),
              ..._incomeStatement!.revenueBreakdown.entries.map(
                (entry) => _buildAmountRow(entry.key, entry.value),
              ),
              const Divider(thickness: 1, color: Colors.black54),
              _buildAmountRow(
                'Total Revenue',
                _incomeStatement!.totalRevenue,
                isTotal: true,
              ),
              const SizedBox(height: 24),

              // Expenses Section
              _buildSectionHeader('EXPENSES'),
              const SizedBox(height: 8),
              ..._incomeStatement!.expenseBreakdown.entries.map(
                (entry) => _buildAmountRow(entry.key, entry.value),
              ),
              const Divider(thickness: 1, color: Colors.black54),
              _buildAmountRow(
                'Total Expenses',
                _incomeStatement!.totalExpenses,
                isTotal: true,
              ),
              const SizedBox(height: 24),

              // Net Income Section
              const Divider(thickness: 2, color: Colors.black),
              const SizedBox(height: 8),
              _buildAmountRow(
                'NET INCOME',
                _incomeStatement!.netIncome,
                isNetIncome: true,
              ),
              const SizedBox(height: 16),

              // Export Button
              Center(
                child: ElevatedButton.icon(
                  onPressed: _exportIncomeStatement,
                  icon: const Icon(Icons.download),
                  label: const Text('Export to Excel'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildAmountRow(
    String label,
    double amount, {
    bool isTotal = false,
    bool isNetIncome = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isNetIncome ? 18 : 16,
              fontWeight: isTotal || isNetIncome
                  ? FontWeight.bold
                  : FontWeight.normal,
              color: isNetIncome ? Colors.black : Colors.black87,
            ),
          ),
          Text(
            '₨${NumberFormat('#,##0.00').format(amount)}',
            style: TextStyle(
              fontSize: isNetIncome ? 18 : 16,
              fontWeight: isTotal || isNetIncome
                  ? FontWeight.bold
                  : FontWeight.normal,
              color: isNetIncome
                  ? (amount >= 0 ? Colors.green : Colors.red)
                  : Colors.black87,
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
      months.add(DateFormat('MMMM yyyy').format(date));
    }
    return months;
  }

  Future<void> _loadIncomeStatement() async {
    if (_selectedMonth == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final firestoreService = FirestoreService();

      // Load both income statement and T-accounts
      final incomeStatement = await firestoreService.getIncomeStatementForMonth(
        _selectedMonth!,
      );

      final tAccount = await firestoreService.getTAccount(_selectedMonth!);

      setState(() {
        _incomeStatement = incomeStatement;
        _tAccount = tAccount;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading income statement: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _exportIncomeStatement() async {
    if (_incomeStatement == null) return;

    try {
      // Create Excel workbook
      final excel.Workbook workbook = excel.Workbook();

      // Remove default worksheet
      workbook.worksheets.clear();

      // Create Income Statement worksheet
      final excel.Worksheet incomeSheet = workbook.worksheets.add();
      incomeSheet.name = 'Income Statement';
      _addIncomeStatementToExcel(incomeSheet);

      // Create T-Accounts worksheet if available
      if (_tAccount != null) {
        final excel.Worksheet tAccountSheet = workbook.worksheets.add();
        tAccountSheet.name = 'T-Accounts';
        _addTAccountsToExcel(tAccountSheet);
      }

      // Save and download
      final List<int> bytes = workbook.saveAsStream();
      workbook.dispose();

      final sanitizedMonth =
          _selectedMonth?.replaceAll(RegExp(r'[^\w\s-]'), '') ?? 'Unknown';
      final fileName = 'Monthly_Income_Statement_$sanitizedMonth.xlsx';

      // Save file using file_picker
      await _saveFile(bytes, fileName);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error exporting income statement: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _saveFile(List<int> bytes, String fileName) async {
    try {
      // Use file_picker to save the file
      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Excel File',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );

      if (outputFile != null) {
        // Write the file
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

  void _addIncomeStatementToExcel(excel.Worksheet worksheet) {
    int row = 1;

    // Header
    worksheet.getRangeByIndex(row, 2, row, 5).merge();
    worksheet.getRangeByIndex(row, 2).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.fontSize = 16;
    worksheet.getRangeByIndex(row, 2).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 2).cellStyle.fontColor = '#FFFFFF';
    worksheet.getRangeByIndex(row, 2).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 2;

    worksheet.getRangeByIndex(row, 2, row, 5).merge();
    worksheet.getRangeByIndex(row, 2).setText('MONTHLY INCOME STATEMENT');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.fontSize = 14;
    worksheet.getRangeByIndex(row, 2).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 2).cellStyle.fontColor = '#FFFFFF';
    worksheet.getRangeByIndex(row, 2).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 2;

    worksheet.getRangeByIndex(row, 2).setText('Month: $_selectedMonth');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    row++;
    worksheet
        .getRangeByIndex(row, 2)
        .setText(
          'Generated: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
        );
    row += 2;

    // Revenue Section
    worksheet.getRangeByIndex(row, 2, row, 5).merge();
    worksheet.getRangeByIndex(row, 2).setText('REVENUE');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 2).cellStyle.fontColor = '#FFFFFF';
    row++;

    for (var entry in _incomeStatement!.revenueBreakdown.entries) {
      worksheet.getRangeByIndex(row, 2).setText(entry.key);
      worksheet
          .getRangeByIndex(row, 5)
          .setText('Rs. ${entry.value.toStringAsFixed(0)}');
      row++;
    }
    // Total Revenue
    worksheet.getRangeByIndex(row, 2, row, 4).merge();
    worksheet.getRangeByIndex(row, 2).setText('Total Revenue');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.backColor = '#E8F5E8';
    worksheet
        .getRangeByIndex(row, 5)
        .setText('Rs. ${_incomeStatement!.totalRevenue.toStringAsFixed(0)}');
    worksheet.getRangeByIndex(row, 5).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 5).cellStyle.backColor = '#E8F5E8';
    row += 2;

    // Expenses Section
    worksheet.getRangeByIndex(row, 2, row, 5).merge();
    worksheet.getRangeByIndex(row, 2).setText('EXPENSES');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 2).cellStyle.fontColor = '#FFFFFF';
    row++;

    for (var entry in _incomeStatement!.expenseBreakdown.entries) {
      worksheet.getRangeByIndex(row, 2).setText(entry.key);
      worksheet
          .getRangeByIndex(row, 5)
          .setText('Rs. ${entry.value.toStringAsFixed(0)}');
      row++;
    }
    worksheet.getRangeByIndex(row, 2, row, 4).merge();
    worksheet.getRangeByIndex(row, 2).setText('Total Expenses');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.backColor = '#DCDCDC';
    worksheet
        .getRangeByIndex(row, 5)
        .setText('Rs. ${_incomeStatement!.totalExpenses.toStringAsFixed(0)}');
    worksheet.getRangeByIndex(row, 5).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 5).cellStyle.backColor = '#DCDCDC';
    row += 2;

    // Net Income
    worksheet.getRangeByIndex(row, 2, row, 4).merge();
    worksheet.getRangeByIndex(row, 2).setText('NET INCOME');
    worksheet.getRangeByIndex(row, 2).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 2).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 2).cellStyle.fontColor = '#FFFFFF';
    worksheet
        .getRangeByIndex(row, 5)
        .setText('Rs. ${_incomeStatement!.netIncome.toStringAsFixed(0)}');
    worksheet.getRangeByIndex(row, 5).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 5).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 5).cellStyle.fontColor = '#FFFFFF';

    // Auto-fit columns
    worksheet.setColumnWidthInPixels(1, 80); // NO.
    worksheet.setColumnWidthInPixels(2, 120); // SIZE
    worksheet.setColumnWidthInPixels(3, 120); // PCS
    worksheet.setColumnWidthInPixels(4, 120); // PCS
    worksheet.setColumnWidthInPixels(5, 120);
  }

  void _addTAccountsToExcel(excel.Worksheet worksheet) {
    if (_tAccount == null) return;

    int row = 1;

    // Header
    worksheet.getRangeByIndex(row, 1, row, 6).merge();
    worksheet.getRangeByIndex(row, 1).setText('T-ACCOUNTS - $_selectedMonth');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 14;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 1).cellStyle.fontColor = '#FFFFFF';
    worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
        excel.HAlignType.center;
    row += 2;

    if (_tAccount!.heads.isNotEmpty) {
      for (var head in _tAccount!.heads) {
        // Account Head Header
        worksheet.getRangeByIndex(row, 1, row, 3).merge();
        worksheet
            .getRangeByIndex(row, 1)
            .setText(
              '${head.name.toUpperCase()} (${head.category.toUpperCase()})',
            );
        worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
        worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#DCDCDC';
        worksheet.getRangeByIndex(row, 1).cellStyle.hAlign =
            excel.HAlignType.center;
        row++;

        // Table Headers
        worksheet.getRangeByIndex(row, 1).setText('Description');
        worksheet.getRangeByIndex(row, 2).setText('Type');
        worksheet.getRangeByIndex(row, 3).setText('Amount');
        for (int col = 1; col <= 3; col++) {
          worksheet.getRangeByIndex(row, col).cellStyle.bold = true;
          worksheet.getRangeByIndex(row, col).cellStyle.backColor = '#F0F0F0';
          worksheet.getRangeByIndex(row, col).cellStyle.borders.all.lineStyle =
              excel.LineStyle.thin;
        }
        row++;

        // Line Items
        for (var item in head.lineItems) {
          worksheet.getRangeByIndex(row, 1).setText(item.description);
          worksheet.getRangeByIndex(row, 2).setText(item.type);
          worksheet
              .getRangeByIndex(row, 3)
              .setText('Rs. ${item.amount.toStringAsFixed(2)}');
          for (int col = 1; col <= 3; col++) {
            worksheet
                    .getRangeByIndex(row, col)
                    .cellStyle
                    .borders
                    .all
                    .lineStyle =
                excel.LineStyle.thin;
          }
          row++;
        }

        // Subtotal
        worksheet.getRangeByIndex(row, 1).setText('Subtotal');
        worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
        worksheet
            .getRangeByIndex(row, 3)
            .setText('Rs. ${head.subtotal.toStringAsFixed(2)}');
        worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
        for (int col = 1; col <= 3; col++) {
          worksheet.getRangeByIndex(row, col).cellStyle.borders.all.lineStyle =
              excel.LineStyle.thin;
          worksheet.getRangeByIndex(row, col).cellStyle.backColor = '#E0E0E0';
        }
        row += 2;
      }
    } else {
      worksheet
          .getRangeByIndex(row, 1)
          .setText('No T-Account data available for selected month.');
      row++;
    }

    // Auto-fit columns
    worksheet.autoFitColumn(1);
    worksheet.autoFitColumn(2);
    worksheet.autoFitColumn(3);
  }
}
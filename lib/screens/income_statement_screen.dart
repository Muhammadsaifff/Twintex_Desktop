import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as excel;
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import '../models/t_account.dart';
import '../models/income_statement.dart';
import '../services/firestore_service.dart';
import 'monthly_income_statement_screen.dart';
import 'yearly_income_statement_screen.dart';

class IncomeStatementScreen extends StatefulWidget {
  final List<TAccountHead> heads;
  final String? title;
  final bool showAppBar;
  final bool showExportButton;

  const IncomeStatementScreen({
    super.key,
    required this.heads,
    this.title,
    this.showAppBar = true,
    this.showExportButton = false,
  });

  @override
  State<IncomeStatementScreen> createState() => _IncomeStatementScreenState();
}

class _IncomeStatementScreenState extends State<IncomeStatementScreen> {
  String? _selectedMonth;
  TAccount? _currentTAccount;
  IncomeStatement? _currentIncomeStatement;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedMonth = DateFormat('MMMM yyyy').format(DateTime.now());
    _loadIncomeStatement();
  }

  Future<void> _loadIncomeStatement() async {
    if (_selectedMonth == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final firestoreService = FirestoreService();

      // Load T-Account using the same logic as yearly
      _currentTAccount = await firestoreService.getTAccount(_selectedMonth!);

      // Try to load existing income statement, if not found generate it
      try {
        _currentIncomeStatement = await firestoreService
            .generateIncomeStatementForMonth(_selectedMonth!);
      } catch (e) {
        // If generation fails, create empty income statement
        _currentIncomeStatement = null;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load data: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _generateIncomeStatement() async {
    if (_selectedMonth == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final firestoreService = FirestoreService();

      // Use the same T-account logic as yearly income statement
      final incomeStatement = await firestoreService
          .generateIncomeStatementForMonth(_selectedMonth!);

      setState(() {
        _currentIncomeStatement = incomeStatement;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Income Statement generated successfully!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to generate Income Statement: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  double _calculateSubtotal(TAccountHead head) {
    double totalDr = 0.0;
    double totalCr = 0.0;
    for (var item in head.lineItems) {
      if (item.type == 'Dr') {
        totalDr += item.amount;
      } else {
        totalCr += item.amount;
      }
    }

    // For expense accounts: Dr increases expense (positive), Cr decreases expense (negative)
    // For revenue accounts: Cr increases revenue (positive), Dr decreases revenue (negative)
    if (head.category == 'expense') {
      return totalDr - totalCr; // Expenses are normally debit balances
    } else {
      return totalCr - totalDr; // Revenue is normally credit balance
    }
  }

  List<TAccountHead> get _currentHeads {
    if (_currentTAccount != null) {
      return _currentTAccount!.heads;
    } else if (widget.heads.isNotEmpty) {
      return widget.heads;
    }
    return [];
  }

  double get totalRevenue {
    if (_currentIncomeStatement != null) {
      return _currentIncomeStatement!.totalRevenue;
    }

    double total = 0.0;
    for (var head in _currentHeads.where((h) => h.category == 'revenue')) {
      double subtotal = _calculateSubtotal(head);
      if (subtotal > 0) {
        total += subtotal;
      }
    }
    return total;
  }

  double get totalExpenses {
    if (_currentIncomeStatement != null) {
      return _currentIncomeStatement!.totalExpenses;
    }

    double total = 0.0;
    for (var head in _currentHeads.where((h) => h.category == 'expense')) {
      double subtotal = _calculateSubtotal(head);
      if (subtotal > 0) {
        total += subtotal;
      }
    }
    return total;
  }

  Map<String, double> get revenueBreakdown {
    if (_currentIncomeStatement != null) {
      return _currentIncomeStatement!.revenueBreakdown;
    }

    final Map<String, double> breakdown = {};
    for (var head in _currentHeads.where((h) => h.category == 'revenue')) {
      double subtotal = _calculateSubtotal(head);
      if (subtotal > 0) {
        breakdown[head.name] = subtotal;
      }
    }
    return breakdown;
  }

  Map<String, double> get expenseBreakdown {
    if (_currentIncomeStatement != null) {
      return _currentIncomeStatement!.expenseBreakdown;
    }

    final Map<String, double> breakdown = {};
    for (var head in _currentHeads.where((h) => h.category == 'expense')) {
      double subtotal = _calculateSubtotal(head);
      if (subtotal > 0) {
        breakdown[head.name] = subtotal;
      }
    }
    return breakdown;
  }

  double get netIncome => totalRevenue - totalExpenses;

  Future<void> _exportToExcel() async {
    if (_selectedMonth == null) return;

    try {
      final excel.Workbook workbook = excel.Workbook();

      // Create Income Statement worksheet
      final excel.Worksheet incomeSheet = workbook.worksheets[0];
      incomeSheet.name = 'Income Statement';
      _addIncomeStatementToExcel(incomeSheet);

      // Create T-Accounts worksheet
      final excel.Worksheet tAccountSheet = workbook.worksheets.add();
      tAccountSheet.name = 'T-Accounts';
      _addTAccountsToExcel(tAccountSheet);

      // Save and download
      final List<int> bytes = workbook.saveAsStream();
      workbook.dispose();

      // Validate that bytes were generated
      if (bytes.isEmpty) {
        throw Exception('Failed to generate Excel file - empty data');
      }

      // Sanitize filename for better compatibility
      final sanitizedMonth =
          _selectedMonth?.replaceAll(RegExp(r'[^\w\s-]'), '') ?? 'Unknown';
      
      // Save file using file_picker
      await _saveFile(
        bytes,
        'Financial_Report_$sanitizedMonth.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Financial report exported successfully!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    }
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

  void _addIncomeStatementToExcel(excel.Worksheet worksheet) {
    int row = 1;

    // Header
    worksheet.getRangeByIndex(row, 1).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 16;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 1).cellStyle.fontColor = '#FFFFFF';
    final headerRange = worksheet.getRangeByIndex(row, 1, row, 4);
    headerRange.merge();
    row += 2;

    worksheet.getRangeByIndex(row, 1).setText('INCOME STATEMENT');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 14;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 1).cellStyle.fontColor = '#FFFFFF';
    final titleRange = worksheet.getRangeByIndex(row, 1, row, 4);
    titleRange.merge();
    row += 2;

    worksheet.getRangeByIndex(row, 1).setText('Month: $_selectedMonth');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    row++;
    worksheet
        .getRangeByIndex(row, 1)
        .setText(
          'Generated: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
        );
    row += 2;

    // Revenue Section with T-Account Headers
    worksheet.getRangeByIndex(row, 1).setText('REVENUE');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#DCDCDC';
    final revenueHeaderRange = worksheet.getRangeByIndex(row, 1, row, 6);
    revenueHeaderRange.merge();
    row++;

    // Revenue T-Account Headers with Line Items
    for (var head in _currentHeads.where((h) => h.category == 'revenue')) {
      // Account Head Header
      worksheet.getRangeByIndex(row, 1).setText(head.name.toUpperCase());
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#E8F5E8';
      final headRange = worksheet.getRangeByIndex(row, 1, row, 6);
      headRange.merge();
      row++;

      // Table Headers
      worksheet.getRangeByIndex(row, 1).setText('Description');
      worksheet.getRangeByIndex(row, 2).setText('Type');
      worksheet.getRangeByIndex(row, 3).setText('Amount');
      for (int col = 1; col <= 3; col++) {
        worksheet.getRangeByIndex(row, col).cellStyle.bold = true;
        worksheet.getRangeByIndex(row, col).cellStyle.backColor = '#F0F8F0';
      }
      row++;

      // Line Items
      for (var item in head.lineItems) {
        worksheet.getRangeByIndex(row, 1).setText(item.description);
        worksheet.getRangeByIndex(row, 2).setText(item.type);
        worksheet
            .getRangeByIndex(row, 3)
            .setText('Rs. ${item.amount.toStringAsFixed(2)}');
        row++;
      }

      // Subtotal
      worksheet.getRangeByIndex(row, 1).setText('Subtotal');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet
          .getRangeByIndex(row, 3)
          .setText('Rs. ${_calculateSubtotal(head).toStringAsFixed(2)}');
      worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
      row += 2;
    }

    // Total Revenue
    worksheet.getRangeByIndex(row, 1).setText('TOTAL REVENUE');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#D4E6D4';
    worksheet
        .getRangeByIndex(row, 3)
        .setText('Rs. ${totalRevenue.toStringAsFixed(2)}');
    worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 3).cellStyle.backColor = '#D4E6D4';
    row += 3;

    // Expenses Section with T-Account Headers
    worksheet.getRangeByIndex(row, 1).setText('EXPENSES');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#DCDCDC';
    final expenseHeaderRange = worksheet.getRangeByIndex(row, 1, row, 6);
    expenseHeaderRange.merge();
    row++;

    // Expense T-Account Headers with Line Items
    for (var head in _currentHeads.where((h) => h.category == 'expense')) {
      // Account Head Header
      worksheet.getRangeByIndex(row, 1).setText(head.name.toUpperCase());
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#FFE6E6';
      final headRange = worksheet.getRangeByIndex(row, 1, row, 6);
      headRange.merge();
      row++;

      // Table Headers
      worksheet.getRangeByIndex(row, 1).setText('Description');
      worksheet.getRangeByIndex(row, 2).setText('Type');
      worksheet.getRangeByIndex(row, 3).setText('Amount');
      for (int col = 1; col <= 3; col++) {
        worksheet.getRangeByIndex(row, col).cellStyle.bold = true;
        worksheet.getRangeByIndex(row, col).cellStyle.backColor = '#FFF0F0';
      }
      row++;

      // Line Items
      for (var item in head.lineItems) {
        worksheet.getRangeByIndex(row, 1).setText(item.description);
        worksheet.getRangeByIndex(row, 2).setText(item.type);
        worksheet
            .getRangeByIndex(row, 3)
            .setText('Rs. ${item.amount.toStringAsFixed(2)}');
        row++;
      }

      // Subtotal
      worksheet.getRangeByIndex(row, 1).setText('Subtotal');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet
          .getRangeByIndex(row, 3)
          .setText('Rs. ${_calculateSubtotal(head).toStringAsFixed(2)}');
      worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
      row += 2;
    }

    // Total Expenses
    worksheet.getRangeByIndex(row, 1).setText('TOTAL EXPENSES');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#FFD4D4';
    worksheet
        .getRangeByIndex(row, 3)
        .setText('Rs. ${totalExpenses.toStringAsFixed(2)}');
    worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 3).cellStyle.backColor = '#FFD4D4';
    row += 3;

    // Net Income
    worksheet.getRangeByIndex(row, 1).setText('NET INCOME');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 1).cellStyle.fontColor = '#FFFFFF';
    worksheet
        .getRangeByIndex(row, 3)
        .setText('Rs. ${netIncome.toStringAsFixed(2)}');
    worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 3).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 3).cellStyle.fontColor = '#FFFFFF';
    row += 3;

    // Revenue Breakdown Summary Section
    worksheet.getRangeByIndex(row, 1).setText('REVENUE BREAKDOWN');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 14;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#D4E6D4';
    final revenueBreakdownHeaderRange = worksheet.getRangeByIndex(
      row,
      1,
      row,
      3,
    );
    revenueBreakdownHeaderRange.merge();
    row++;

    // Revenue breakdown items
    for (var entry in revenueBreakdown.entries) {
      worksheet.getRangeByIndex(row, 1).setText(entry.key);
      worksheet
          .getRangeByIndex(row, 3)
          .setText('Rs. ${entry.value.toStringAsFixed(2)}');
      // Style revenue breakdown items
      worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#F0F8F0';
      worksheet.getRangeByIndex(row, 3).cellStyle.backColor = '#F0F8F0';
      row++;
    }

    // Revenue breakdown total
    worksheet.getRangeByIndex(row, 1).setText('Total Revenue');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#D4E6D4';
    worksheet
        .getRangeByIndex(row, 3)
        .setText('Rs. ${totalRevenue.toStringAsFixed(2)}');
    worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 3).cellStyle.backColor = '#D4E6D4';
    row += 2;

    // Expense Breakdown Summary Section
    worksheet.getRangeByIndex(row, 1).setText('EXPENSE BREAKDOWN');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 14;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#FFD4D4';
    final expenseBreakdownHeaderRange = worksheet.getRangeByIndex(
      row,
      1,
      row,
      3,
    );
    expenseBreakdownHeaderRange.merge();
    row++;

    // Expense breakdown items
    for (var entry in expenseBreakdown.entries) {
      worksheet.getRangeByIndex(row, 1).setText(entry.key);
      worksheet
          .getRangeByIndex(row, 3)
          .setText('Rs. ${entry.value.toStringAsFixed(2)}');
      // Style expense breakdown items
      worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#FFF0F0';
      worksheet.getRangeByIndex(row, 3).cellStyle.backColor = '#FFF0F0';
      row++;
    }

    // Expense breakdown total
    worksheet.getRangeByIndex(row, 1).setText('Total Expenses');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#FFD4D4';
    worksheet
        .getRangeByIndex(row, 3)
        .setText('Rs. ${totalExpenses.toStringAsFixed(2)}');
    worksheet.getRangeByIndex(row, 3).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 3).cellStyle.backColor = '#FFD4D4';

    // Auto-fit columns for better readability
    worksheet.autoFitColumn(1);
    worksheet.autoFitColumn(2);
    worksheet.autoFitColumn(3);
  }

  void _addTAccountsToExcel(excel.Worksheet worksheet) {
    int row = 1;

    // Header
    worksheet.getRangeByIndex(row, 1).setText('TWINTEX INDUSTRY');
    worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
    worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 16;
    worksheet.getRangeByIndex(row, 1).cellStyle.backColor = '#000000';
    worksheet.getRangeByIndex(row, 1).cellStyle.fontColor = '#FFFFFF';
    final headerRange = worksheet.getRangeByIndex(row, 1, row, 6);
    headerRange.merge();
    row += 2;

    // Auto-fit columns for better readability
    worksheet.autoFitColumn(1);
    worksheet.autoFitColumn(2);
    worksheet.autoFitColumn(3);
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
      appBar: widget.showAppBar
          ? AppBar(
              title: Text(widget.title ?? 'Income Statement'),
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _isLoading ? null : _generateIncomeStatement,
                  tooltip: 'Generate Income Statement',
                ),
                if (widget.showExportButton)
                  IconButton(
                    icon: const Icon(Icons.file_download),
                    onPressed: _isLoading ? null : _exportToExcel,
                    tooltip: 'Export to Excel',
                  ),
              ],
            )
          : null,
      body: widget.showAppBar
          ? _buildMainSelectionScreen()
          : _buildIncomeStatementView(),
    );
  }

  Widget _buildMainSelectionScreen() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Income Statement Options',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Choose the type of income statement to generate',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 24),
          // Monthly Income Statement Card
Card(
  elevation: 6,
  child: InkWell(
    onTap: _showMonthlyIncomeStatement,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16), // Reduced padding from 24
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          colors: [Colors.blue.shade400, Colors.blue.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        children: [
          Icon(Icons.calendar_today, size: 32, color: Colors.white), // Reduced from 48
          const SizedBox(height: 12), // Reduced from 16
          const Text(
            'Monthly Income Statement',
            style: TextStyle(
              fontSize: 16, // Reduced from 20
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6), // Reduced from 8
          const Text(
            'Generate income statement for a specific month with T-accounts',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.white70), // Reduced font size
          ),
        ],
      ),
    ),
  ),
),

const SizedBox(height: 16), // Reduced spacing between cards

// Annual Income Statement Card
Card(
  elevation: 6,
  child: InkWell(
    onTap: _showYearlyIncomeStatement,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16), // Reduced padding
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          colors: [Colors.purple.shade400, Colors.purple.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        children: [
          Icon(Icons.bar_chart, size: 32, color: Colors.white), // Shrunk icon
          const SizedBox(height: 12),
          const Text(
            'Annual Income Statement',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Generate income statement for the full year',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.white70),
          ),
        ],
      ),
    ),
  ),
),

]),
    );
  }

  Widget _buildIncomeStatementView() {
    return Column(
      children: [
        // Month Selector
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.deepOrange.shade50,
            border: Border(
              bottom: BorderSide(color: Colors.deepOrange.shade200),
            ),
            ),
          child: Row(
            children: [
              const Text(
                'Month: ',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedMonth,
                  decoration: const InputDecoration(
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
                    if (month != null) {
                      _loadIncomeStatement();
                    }
                  },
                ),
              ),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.only(left: 16),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
            ],
          ),
        ),
        // Income Statement Content
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Container(
                    width: double.infinity,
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
                        _buildIncomeStatementHeader(),
                        _buildIncomeStatementContent(),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildIncomeStatementHeader() {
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
          const Text(
            'INCOME STATEMENT',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Month: $_selectedMonth',
            style: const TextStyle(fontSize: 12, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomeStatementContent() {
    final currencyFormat = NumberFormat.currency(
      symbol: 'Rs. ',
      decimalDigits: 2,
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Revenue Section
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(color: Colors.black),
            child: const Text(
              'REVENUE',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),

          // Revenue Breakdown
          ...revenueBreakdown.entries.map(
            (entry) => Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black, width: 1),
                color: Colors.green.shade50,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(entry.key, style: const TextStyle(fontSize: 14)),
                  Text(
                    currencyFormat.format(entry.value),
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ),
          ),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black, width: 1),
              color: Colors.green.shade200,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Revenue',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                Text(
                  currencyFormat.format(totalRevenue),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Expenses Section
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(color: Colors.black),
            child: const Text(
              'EXPENSES',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),

          // Expense Breakdown
          ...expenseBreakdown.entries.map(
            (entry) => Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black, width: 1),
                color: Colors.grey.shade50,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(entry.key, style: const TextStyle(fontSize: 14)),
                  Text(
                    currencyFormat.format(entry.value),
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ),
          ),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black, width: 1),
              color: Colors.grey.shade200,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Expenses',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                Text(
                  currencyFormat.format(totalExpenses),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Net Income
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(color: Colors.black),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'NET INCOME',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  currencyFormat.format(netIncome),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          if (_currentIncomeStatement == null && _currentHeads.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No data available. Please generate T-Accounts first or select a different month.',
                style: TextStyle(fontSize: 14, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  void _showMonthlyIncomeStatement() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const MonthlyIncomeStatementScreen(),
      ),
    );
  }

  void _showYearlyIncomeStatement() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const YearlyIncomeStatementScreen(),
      ),
    );
  }
}
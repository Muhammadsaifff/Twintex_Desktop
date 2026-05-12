import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as excel;
import 'package:file_picker/file_picker.dart';
import 'dart:io';

class BankLedgerScreen extends StatefulWidget {
  const BankLedgerScreen({super.key});

  @override
  State<BankLedgerScreen> createState() => _BankLedgerScreenState();
}

class BankTransaction {
  final String id;
  final String bankName;
  final String description;
  final String chequeNumber;
  final double amount;
  final DateTime date;
  final String transactionType; // 'debit' or 'credit'
  final double balance;
  final String monthYear; // Format: "MMMM yyyy"

  BankTransaction({
    required this.id,
    required this.bankName,
    required this.description,
    required this.chequeNumber,
    required this.amount,
    required this.date,
    required this.transactionType,
    required this.balance,
    required this.monthYear,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'bankName': bankName,
      'description': description,
      'chequeNumber': chequeNumber,
      'amount': amount,
      'date': date.toIso8601String(),
      'transactionType': transactionType,
      'balance': balance,
      'monthYear': monthYear,
    };
  }

  factory BankTransaction.fromMap(Map<String, dynamic> map) {
    return BankTransaction(
      id: map['id'] ?? '',
      bankName: map['bankName'] ?? '',
      description: map['description'] ?? '',
      chequeNumber: map['chequeNumber'] ?? '',
      amount: map['amount']?.toDouble() ?? 0.0,
      date: DateTime.parse(map['date']),
      transactionType: map['transactionType'] ?? 'debit',
      balance: map['balance']?.toDouble() ?? 0.0,
      monthYear: map['monthYear'] ?? DateFormat('MMMM yyyy').format(DateTime.parse(map['date'])),
    );
  }
}

class _BankLedgerScreenState extends State<BankLedgerScreen> {
  List<BankTransaction> _transactions = [];
  List<BankTransaction> _filteredTransactions = [];
  Map<String, Map<String, List<BankTransaction>>> _transactionsByBankAndMonth = {};

  bool _isLoading = false;
  String? _selectedBank;
  DateTime _selectedMonth = DateTime.now();

  // Form controllers
  final _bankNameController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _chequeNumberController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  String _selectedTransactionType = 'debit';

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  @override
  void dispose() {
    _bankNameController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    _chequeNumberController.dispose();
    super.dispose();
  }

  Future<void> _loadTransactions() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('bank_transactions')
          .orderBy('date', descending: true)
          .get();

      _transactions = snapshot.docs
          .map((doc) => BankTransaction.fromMap(doc.data()))
          .toList();

      // Organize transactions by bank and month
      _organizeTransactionsByBankAndMonth();

      // Recalculate balances for all transactions to ensure accuracy
      await _recalculateAllBalances();

      setState(() {
        _filterTransactions();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading transactions: $e'),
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

  void _organizeTransactionsByBankAndMonth() {
    _transactionsByBankAndMonth = {};

    for (final transaction in _transactions) {
      final bankName = transaction.bankName;
      final monthYear = transaction.monthYear;

      if (!_transactionsByBankAndMonth.containsKey(bankName)) {
        _transactionsByBankAndMonth[bankName] = {};
      }

      if (!_transactionsByBankAndMonth[bankName]!.containsKey(monthYear)) {
        _transactionsByBankAndMonth[bankName]![monthYear] = [];
      }

      _transactionsByBankAndMonth[bankName]![monthYear]!.add(transaction);
    }

    // Sort transactions within each month by date
    for (final bankName in _transactionsByBankAndMonth.keys) {
      for (final monthYear in _transactionsByBankAndMonth[bankName]!.keys) {
        _transactionsByBankAndMonth[bankName]![monthYear]!
            .sort((a, b) => a.date.compareTo(b.date));
      }
    }
  }

  Future<void> _recalculateAllBalances() async {
    try {
      for (final bankName in _transactionsByBankAndMonth.keys) {
        // Get all months for this bank and sort them chronologically
        final months = _transactionsByBankAndMonth[bankName]!.keys.toList();
        months.sort((a, b) {
          final dateA = DateFormat('MMMM yyyy').parse(a);
          final dateB = DateFormat('MMMM yyyy').parse(b);
          return dateA.compareTo(dateB);
        });

        double runningBalance = await _getOpeningBalance(bankName);

        for (final monthYear in months) {
          final transactions = _transactionsByBankAndMonth[bankName]![monthYear]!;

          for (final transaction in transactions) {
            if (transaction.transactionType == 'debit') {
              runningBalance += transaction.amount;
            } else {
              runningBalance -= transaction.amount;
            }

            // Update the transaction in memory
            final index = _transactions.indexWhere((t) => t.id == transaction.id);
            if (index != -1) {
              _transactions[index] = BankTransaction(
                id: transaction.id,
                bankName: transaction.bankName,
                description: transaction.description,
                chequeNumber: transaction.chequeNumber,
                amount: transaction.amount,
                date: transaction.date,
                transactionType: transaction.transactionType,
                balance: runningBalance,
                monthYear: monthYear,
              );

              // Update in Firestore
              await FirebaseFirestore.instance
                  .collection('bank_transactions')
                  .doc(transaction.id)
                  .update({
                    'balance': runningBalance, 
                    'monthYear': monthYear,
                    'chequeNumber': transaction.chequeNumber,
                  });
            }
          }
        }
      }
    } catch (e) {
      print('Error recalculating balances: $e');
    }
  }

  Future<void> _addTransaction() async {
    if (_bankNameController.text.isEmpty ||
        _amountController.text.isEmpty ||
        _descriptionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill all required fields'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final amount = double.parse(_amountController.text);
      final monthYear = DateFormat('MMMM yyyy').format(_selectedDate);
      
      // Get the last balance for this bank (could be from previous month)
      double lastBalance = 0;
      final bankTransactions = _transactions.where((t) => t.bankName == _bankNameController.text).toList();
      
      if (bankTransactions.isNotEmpty) {
        // Sort transactions by date to find the most recent one
        bankTransactions.sort((a, b) => b.date.compareTo(a.date));
        lastBalance = bankTransactions.first.balance;
      } else {
        // No transactions yet, get opening balance
        lastBalance = await _getOpeningBalance(_bankNameController.text);
      }

      final newBalance = _selectedTransactionType == 'debit'
          ? lastBalance + amount
          : lastBalance - amount;

      final transaction = BankTransaction(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        bankName: _bankNameController.text,
        description: _descriptionController.text,
        chequeNumber: _chequeNumberController.text,
        amount: amount,
        date: _selectedDate,
        transactionType: _selectedTransactionType,
        balance: newBalance,
        monthYear: monthYear,
      );

      await FirebaseFirestore.instance
          .collection('bank_transactions')
          .doc(transaction.id)
          .set(transaction.toMap());

      // Clear form
      _bankNameController.clear();
      _amountController.clear();
      _descriptionController.clear();
      _chequeNumberController.clear();
      _selectedDate = DateTime.now();
      _selectedTransactionType = 'debit';

      // Reload transactions
      _loadTransactions();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaction added successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding transaction: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _filterTransactions() {
    // First filter by bank
    List<BankTransaction> bankFiltered = [];
    if (_selectedBank == null || _selectedBank == 'All Banks') {
      bankFiltered = List.from(_transactions);
    } else {
      bankFiltered = _transactions
          .where((transaction) => transaction.bankName == _selectedBank)
          .toList();
    }

    // Then filter by month
    final selectedMonthYear = DateFormat('MMMM yyyy').format(_selectedMonth);
    _filteredTransactions = bankFiltered.where((transaction) {
      return transaction.monthYear == selectedMonthYear;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bank Ledger'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
            tooltip: 'Filter',
          ),
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _downloadLedger,
            tooltip: 'Download Ledger',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildTransactionForm(),
            const SizedBox(height: 20),
            Expanded(child: _buildTransactionsTable()),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionForm() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add Bank Transaction',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _bankNameController.text.isEmpty
                        ? null
                        : _bankNameController.text,
                    decoration: const InputDecoration(
                      labelText: 'Bank Name',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Bank AL Habib', child: Text('Bank AL Habib')),
                      DropdownMenuItem(value: 'Meezan Bank', child: Text('Meezan Bank')),
                      DropdownMenuItem(value: 'Other Banks', child: Text('Other Banks')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _bankNameController.text = value;
                      }
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _chequeNumberController,
                    decoration: const InputDecoration(
                      labelText: 'Cheque Number',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _amountController,
                    decoration: const InputDecoration(
                      labelText: 'Amount (PKR)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedTransactionType,
                    decoration: const InputDecoration(
                      labelText: 'Transaction Type',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'debit', child: Text('Debit')),
                      DropdownMenuItem(value: 'credit', child: Text('Credit')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedTransactionType = value;
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (date != null) {
                        setState(() {
                          _selectedDate = date;
                        });
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Date',
                        border: OutlineInputBorder(),
                      ),
                      child: Text(
                        DateFormat('dd/MM/yyyy').format(_selectedDate),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _addTransaction,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
              ),
              child: const Text('Add Transaction'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionsTable() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return FutureBuilder<double>(
      future: _selectedBank != null && _selectedBank != 'All Banks'
          ? _calculateOpeningBalanceForMonth(_selectedBank!, _selectedMonth)
          : Future.value(0.0),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final openingBalance = snapshot.data ?? 0.0;

        if (_filteredTransactions.isEmpty) {
          return const Center(
            child: Text(
              'No transactions found for selected filters.',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          );
        }

        List<BankTransaction> sortedTransactions = [..._filteredTransactions];
        sortedTransactions.sort((a, b) => a.date.compareTo(b.date));

        double totalDebit = 0;
        double totalCredit = 0;
        double currentBalance = 0;

        // Calculate totals
        for (var transaction in sortedTransactions) {
          if (transaction.transactionType == 'debit') {
            totalDebit += transaction.amount;
            currentBalance += transaction.amount;
          } else if (transaction.transactionType == 'credit') {
            totalCredit += transaction.amount;
            currentBalance -= transaction.amount;
          }
        }

        return Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Bank Transactions - ${DateFormat('MMM yyyy').format(_selectedMonth)}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    if (_selectedBank != null && _selectedBank != 'All Banks')
                      Chip(
                        label: Text('Bank: $_selectedBank'),
                        backgroundColor: Colors.blue.shade100,
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Scrollable Table
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: constraints.maxWidth),
                            child: DataTable(
                              columns: const [
                                DataColumn(label: Text('Date')),
                                DataColumn(label: Text('Description')),
                                DataColumn(label: Text('Cheque No')),
                                DataColumn(label: Text('Debit')),
                                DataColumn(label: Text('Credit')),
                                DataColumn(label: Text('Balance')),
                                DataColumn(label: Text('Actions')),
                              ],
                              rows: [
                                // Opening Balance Row
                                DataRow(
                                  color: MaterialStateProperty.all(Colors.grey.shade200),
                                  cells: [
                                    DataCell(Text(DateFormat('dd/MM/yyyy').format(
                                      DateTime(_selectedMonth.year, _selectedMonth.month, 1)))),
                                    DataCell(const Text('Opening Balance')),
                                    const DataCell(Text('')),
                                    const DataCell(Text('-')),
                                    const DataCell(Text('-')),
                                    DataCell(Text('Rs.${NumberFormat('#,##0').format(openingBalance)}')),
                                    const DataCell(Text('')),
                                  ],
                                ),

                                // Transaction Rows
                                ...sortedTransactions.map((transaction) {
                                  return DataRow(
                                    cells: [
                                      DataCell(Text(DateFormat('dd/MM/yyyy').format(transaction.date))),
                                      DataCell(
                                        Text(
                                          transaction.description,
                                          style: TextStyle(
                                            color: transaction.transactionType == 'credit' 
                                                ? Colors.red 
                                                : Colors.black,
                                          ),
                                        ),
                                      ),
                                      DataCell(Text(transaction.chequeNumber)),
                                      DataCell(
                                        Text(
                                          transaction.transactionType == 'debit'
                                              ? 'Rs.${NumberFormat('#,##0').format(transaction.amount)}'
                                              : '-',
                                          style: const TextStyle(color: Colors.green),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          transaction.transactionType == 'credit'
                                              ? 'Rs.${NumberFormat('#,##0').format(transaction.amount)}'
                                              : '-',
                                          style: const TextStyle(color: Colors.red),
                                        ),
                                      ),
                                      DataCell(Text('Rs.${NumberFormat('#,##0').format(transaction.balance)}')),
                                      DataCell(
                                        IconButton(
                                          icon: const Icon(Icons.delete, color: Colors.red),
                                          onPressed: () => _deleteTransaction(transaction.id),
                                          tooltip: 'Delete Transaction',
                                        ),
                                      ),
                                    ],
                                  );
                                }),

                                // Total Row
                                DataRow(
                                  color: MaterialStateProperty.all(Colors.grey.shade200),
                                  cells: [
                                    const DataCell(Text(
                                      'Total',
                                      style: TextStyle(fontWeight: FontWeight.bold),
                                    )),
                                    const DataCell(Text('')),
                                    const DataCell(Text('')),
                                    DataCell(Text(
                                      'Rs.${NumberFormat('#,##0').format(totalDebit)}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold, color: Colors.green),
                                    )),
                                    DataCell(Text(
                                      'Rs.${NumberFormat('#,##0').format(totalCredit)}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold, color: Colors.red),
                                    )),
                                    DataCell(Text(
                                      'Rs.${NumberFormat('#,##0').format(openingBalance + currentBalance)}',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    )),
                                    const DataCell(Text('')),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<double> _calculateOpeningBalanceForMonth(String bankName, DateTime month) async {
    // Find the last transaction before this month for this bank
    final previousTransactions = _transactions.where((t) {
      return t.bankName == bankName &&
          (t.date.year < month.year ||
          (t.date.year == month.year && t.date.month < month.month));
    }).toList();

    if (previousTransactions.isEmpty) {
      return await _getOpeningBalance(bankName);
    }

    previousTransactions.sort((a, b) => b.date.compareTo(a.date));
    return previousTransactions.first.balance;
  }

Future<void> _deleteTransaction(String transactionId) async {
  // Show confirmation dialog
  bool? shouldDelete = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Confirm Delete'),
      content: const Text('Are you sure you want to delete this bank transaction? This action cannot be undone.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
          ),
          child: const Text('Delete'),
        ),
      ],
    ),
  );

  // If user confirmed deletion, proceed with delete operation
  if (shouldDelete == true) {
    try {
      await FirebaseFirestore.instance
          .collection('bank_transactions')
          .doc(transactionId)
          .delete();

      // Reload transactions to recalculate balances
      await _loadTransactions();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaction deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting transaction: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filter Transactions'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Select bank and month to filter transactions:'),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedBank,
              decoration: const InputDecoration(
                labelText: 'Bank',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem<String>(
                  value: 'All Banks',
                  child: Text('All Banks'),
                ),
                DropdownMenuItem<String>(
                  value: 'Bank AL Habib',
                  child: Text('Bank AL Habib'),
                ),
                DropdownMenuItem<String>(
                  value: 'Meezan Bank',
                  child: Text('Meezan Bank'),
                ),
                DropdownMenuItem<String>(
                  value: 'Other Banks',
                  child: Text('Other Banks'),
                ),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedBank = value;
                });
              },
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _selectedMonth,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                  initialDatePickerMode: DatePickerMode.year,
                );
                if (date != null) {
                  setState(() {
                    _selectedMonth = DateTime(date.year, date.month);
                    _filterTransactions();
                  });
                  Navigator.pop(context);
                }
              },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Month',
                  border: OutlineInputBorder(),
                ),
                child: Text(
                  DateFormat('MMM yyyy').format(_selectedMonth),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _filterTransactions();
              });
              Navigator.pop(context);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadLedger() async {
  try {
    final excel.Workbook workbook = excel.Workbook();
    workbook.worksheets.clear();

    // Get all unique banks
    final uniqueBanks = _transactionsByBankAndMonth.keys.toList();

    if (uniqueBanks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No transactions found to download'),
          backgroundColor: Color.fromARGB(255, 255, 0, 0),
        ),
      );
      return;
    }

    for (final bankName in uniqueBanks) {
      // Get all months for this bank and sort them chronologically
      final months = _transactionsByBankAndMonth[bankName]!.keys.toList();
      months.sort((a, b) {
        final dateA = DateFormat('MMMM yyyy').parse(a);
        final dateB = DateFormat('MMMM yyyy').parse(b);
        return dateA.compareTo(dateB);
      });

      // Create a worksheet for each bank
      final worksheet = workbook.worksheets.add();
      worksheet.name = bankName.length > 31 ? bankName.substring(0, 31) : bankName;

      int row = 1;

      // Bank header
      worksheet.getRangeByIndex(row, 1, row, 6).merge();
      worksheet.getRangeByIndex(row, 1).setText('Monthly Transaction Ledger - $bankName');
      worksheet.getRangeByIndex(row, 1).cellStyle
        ..bold = true
        ..fontSize = 16
        ..hAlign = excel.HAlignType.center;
      row += 2;

      // Process each month
      double previousMonthClosingBalance = await _getOpeningBalance(bankName);

      for (final monthYear in months) {
        final transactions = _transactionsByBankAndMonth[bankName]![monthYear]!;
        
        // Month header
        worksheet.getRangeByIndex(row, 1, row, 6).merge();
        worksheet.getRangeByIndex(row, 1).setText(monthYear);
        worksheet.getRangeByIndex(row, 1).cellStyle
          ..bold = true
          ..fontSize = 14
          ..hAlign = excel.HAlignType.center;
        row += 2;

        // Table headers
        final headers = ['Date', 'Description', 'Cheque No', 'Debit', 'Credit', 'Balance'];
        for (int i = 0; i < headers.length; i++) {
          final range = worksheet.getRangeByIndex(row, i + 1);
          range.setText(headers[i]);
          range.cellStyle
            ..bold = true
            ..fontColor = '#FFFFFF'
            ..backColor = '#000000'
            ..borders.all.lineStyle = excel.LineStyle.thin
            ..fontName = 'Calibri'
            ..fontSize = 11
            ..hAlign = excel.HAlignType.center;
        }
        row++;

        // Opening Balance
        worksheet.getRangeByIndex(row, 1, row, 5).merge();
        worksheet.getRangeByIndex(row, 1).setText('Opening Balance');
        worksheet.getRangeByIndex(row, 6).setText('Rs.${NumberFormat('#,##0').format(previousMonthClosingBalance)}');

        for (int i = 1; i <= 6; i++) {
          final range = worksheet.getRangeByIndex(row, i);
          range.cellStyle
            ..bold = true
            ..backColor = '#F0F0F0'
            ..borders.all.lineStyle = excel.LineStyle.thin
            ..hAlign = excel.HAlignType.center;
        }
        row++;

        double totalDebit = 0;
        double totalCredit = 0;
        double currentBalance = previousMonthClosingBalance;

        // Transaction rows
        for (int i = 0; i < transactions.length; i++) {
          final transaction = transactions[i];
          final isEvenRow = i % 2 == 0;
          final backColor = isEvenRow ? '#FFFFFF' : '#F2F2F2';

          worksheet.getRangeByIndex(row, 1).setText(DateFormat('dd-MM-yyyy').format(transaction.date));
          worksheet.getRangeByIndex(row, 2).setText(transaction.description);
          worksheet.getRangeByIndex(row, 3).setText(transaction.chequeNumber);

          if (transaction.transactionType == 'debit') {
            worksheet.getRangeByIndex(row, 4).setText('Rs.${NumberFormat('#,##0').format(transaction.amount)}');
            worksheet.getRangeByIndex(row, 4).cellStyle.fontColor = '#00B050';
            totalDebit += transaction.amount;
            currentBalance += transaction.amount;
          } else {
            worksheet.getRangeByIndex(row, 4).setText('-');
            worksheet.getRangeByIndex(row, 5).setText('Rs.${NumberFormat('#,##0').format(transaction.amount)}');
            worksheet.getRangeByIndex(row, 5).cellStyle.fontColor = '#FF0000';
            totalCredit += transaction.amount;
            currentBalance -= transaction.amount;
          }

          worksheet.getRangeByIndex(row, 6).setText('Rs.${NumberFormat('#,##0').format(transaction.balance)}');

          for (int j = 1; j <= 6; j++) {
            final range = worksheet.getRangeByIndex(row, j);
            range.cellStyle
              ..backColor = backColor
              ..borders.all.lineStyle = excel.LineStyle.thin
              ..fontName = 'Calibri'
              ..fontSize = 10
              ..hAlign = (j == 1 || j == 2 || j == 3) ? excel.HAlignType.center : excel.HAlignType.right;
          }

          row++;
        }

        // Total row
        worksheet.getRangeByIndex(row, 1, row, 5).merge();
        worksheet.getRangeByIndex(row, 1).setText('Total');
        worksheet.getRangeByIndex(row, 6).setText('Rs.${NumberFormat('#,##0').format(currentBalance)}');

        for (int i = 1; i <= 6; i++) {
          final range = worksheet.getRangeByIndex(row, i);
          range.cellStyle
            ..bold = true
            ..backColor = '#D9D9D9'
            ..borders.all.lineStyle = excel.LineStyle.thin
            ..hAlign = (i == 6) ? excel.HAlignType.right : excel.HAlignType.center;
        }
        row += 2;

        // Save the closing balance for next month
        previousMonthClosingBalance = currentBalance;
      }

      // Set column widths
      worksheet.setColumnWidthInPixels(1, 100); // Date
      worksheet.setColumnWidthInPixels(2, 200); // Description
      worksheet.setColumnWidthInPixels(3, 100); // Cheque No
      worksheet.setColumnWidthInPixels(4, 100); // Debit
      worksheet.setColumnWidthInPixels(5, 100); // Credit
      worksheet.setColumnWidthInPixels(6, 120); // Balance
    }

    final List<int> bytes = workbook.saveAsStream();
    workbook.dispose();

    final fileName = 'Monthly_Transaction_Ledger_${DateFormat('MMMM').format(DateTime.now())}.xlsx';

    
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
          content: Text('Monthly Transaction ledger downloaded successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error downloading ledger: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
  Future<double> _getOpeningBalance(String bankName) async {
    try {
      final openingSnapshot = await FirebaseFirestore.instance
          .collection('bank_opening_balances')
          .doc(bankName)
          .get();

      if (openingSnapshot.exists) {
        return openingSnapshot.data()?['balance']?.toDouble() ?? 0.0;
      }

      return 0.0;
    } catch (e) {
      return 0.0;
    }
  }
}
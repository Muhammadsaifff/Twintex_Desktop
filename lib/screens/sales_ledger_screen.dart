import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as excel;
import 'package:provider/provider.dart';
import '../providers/data_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';

class SalesLedgerScreen extends StatefulWidget {
  const SalesLedgerScreen({super.key});

  @override
  State<SalesLedgerScreen> createState() => _SalesLedgerScreenState();
}

class SalesLedgerEntry {
  final String id;
  final String clientName;
  final String invoiceNumber;
  final double amount;
  final DateTime date;
  final String entryType; // 'debit' or 'credit'
  final double balance;

  SalesLedgerEntry({
    required this.id,
    required this.clientName,
    required this.invoiceNumber,
    required this.amount,
    required this.date,
    required this.entryType,
    required this.balance,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'clientName': clientName,
      'invoiceNumber': invoiceNumber,
      'amount': amount,
      'date': date.toIso8601String(),
      'entryType': entryType,
      'balance': balance,
    };
  }

  factory SalesLedgerEntry.fromMap(Map<String, dynamic> map) {
    return SalesLedgerEntry(
      id: map['id'] ?? '',
      clientName: map['clientName'] ?? '',
      invoiceNumber: map['invoiceNumber'] ?? '',
      amount: map['amount']?.toDouble() ?? 0.0,
      date: DateTime.parse(map['date']),
      entryType: map['entryType'] ?? 'debit',
      balance: map['balance']?.toDouble() ?? 0.0,
    );
  }
}

class _SalesLedgerScreenState extends State<SalesLedgerScreen> {
  List<SalesLedgerEntry> _salesEntries = [];
  List<SalesLedgerEntry> _filteredEntries = [];

  bool _isLoading = false;
  String? _selectedClient;

  // Form controllers
  final _clientNameController = TextEditingController();
  final _amountController = TextEditingController();
  final _invoiceNumberController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  String _selectedEntryType = 'debit';

  @override
  void initState() {
    super.initState();
    _loadSalesEntries();
  }

  @override
  void dispose() {
    _clientNameController.dispose();
    _amountController.dispose();
    _invoiceNumberController.dispose();
    super.dispose();
  }

  Future<void> _loadSalesEntries() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('sales_ledger')
          .orderBy('date', descending: true)
          .get();

      _salesEntries = snapshot.docs
          .map((doc) => SalesLedgerEntry.fromMap(doc.data()))
          .toList();

      // Recalculate balances for all entries to ensure accuracy
      await _recalculateAllBalances();

      setState(() {
        _filterEntries();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading sales entries: $e'),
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

  Future<void> _recalculateAllBalances() async {
    try {
      // Group entries by client
      final Map<String, List<SalesLedgerEntry>> entriesByClient = {};
      for (final entry in _salesEntries) {
        if (!entriesByClient.containsKey(entry.clientName)) {
          entriesByClient[entry.clientName] = [];
        }
        entriesByClient[entry.clientName]!.add(entry);
      }

      // Recalculate balances for each client
      for (final clientName in entriesByClient.keys) {
        final clientEntries = entriesByClient[clientName]!;
        clientEntries.sort((a, b) => a.date.compareTo(b.date));

        // Get opening balance
        double runningBalance = await _getOpeningBalance(clientName);

        // Update each entry with correct balance
        for (final entry in clientEntries) {
          if (entry.entryType == 'debit') {
            runningBalance += entry.amount;
          } else {
            runningBalance -= entry.amount;
          }

          // Update the entry in memory
          final index = _salesEntries.indexWhere((e) => e.id == entry.id);
          if (index != -1) {
            _salesEntries[index] = SalesLedgerEntry(
              id: entry.id,
              clientName: entry.clientName,
              amount: entry.amount,
              date: entry.date,
              invoiceNumber: entry.invoiceNumber,
              entryType: entry.entryType,
              balance: runningBalance,
            );

            // Update in Firestore
            await FirebaseFirestore.instance
                .collection('sales_ledger')
                .doc(entry.id)
                .update({'balance': runningBalance});
          }
        }
      }
    } catch (e) {
      print('Error recalculating balances: $e');
    }
  }

  Future<void> _addSalesEntry() async {
    if (_clientNameController.text.isEmpty ||
        _amountController.text.isEmpty ||
        _invoiceNumberController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill all fields'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      // Calculate new balance
      final amount = double.parse(_amountController.text);
      final lastBalance = await _getLastBalance(_clientNameController.text);
      final newBalance = _selectedEntryType == 'debit'
          ? lastBalance + amount
          : lastBalance - amount;

      final entry = SalesLedgerEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        clientName: _clientNameController.text,
        amount: amount,
        date: _selectedDate,
        invoiceNumber: _invoiceNumberController.text,
        entryType: _selectedEntryType,
        balance: newBalance,
      );

      await FirebaseFirestore.instance
          .collection('sales_ledger')
          .doc(entry.id)
          .set(entry.toMap());

      // Clear form
      _clientNameController.clear();
      _amountController.clear();
      _invoiceNumberController.clear();
      _selectedDate = DateTime.now();
      _selectedEntryType = 'debit';

      // Reload entries
      _loadSalesEntries();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sales entry added successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding sales entry: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _filterEntries() {
    if (_selectedClient == null || _selectedClient == 'All Clients') {
      _filteredEntries = List.from(_salesEntries);
    } else {
      _filteredEntries = _salesEntries
          .where((entry) => entry.clientName == _selectedClient)
          .toList();
    }
  }

  Future<double> _getLastBalance(String clientName) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('sales_ledger')
          .where('clientName', isEqualTo: clientName)
          .orderBy('date', descending: true)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        return snapshot.docs.first.data()['balance']?.toDouble() ?? 0.0;
      }

      // Check for opening balance
      final openingSnapshot = await FirebaseFirestore.instance
          .collection('client_opening_balances')
          .doc(clientName)
          .get();

      if (openingSnapshot.exists) {
        return openingSnapshot.data()?['balance']?.toDouble() ?? 0.0;
      }

      return 0.0;
    } catch (e) {
      return 0.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Ledger'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
            tooltip: 'Filter by Client',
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
            _buildEntryForm(),
            const SizedBox(height: 20),
            Expanded(child: _buildSalesTable()),
          ],
        ),
      ),
    );
  }

  Widget _buildEntryForm() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add Sales Entry',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Consumer<DataProvider>(
                    builder: (context, dataProvider, child) {
                      return DropdownButtonFormField<String>(
                        value: _clientNameController.text.isEmpty
                            ? null
                            : _clientNameController.text,
                        decoration: const InputDecoration(
                          labelText: 'Client Name',
                          border: OutlineInputBorder(),
                        ),
                        items: dataProvider.clients.map((client) {
                          return DropdownMenuItem<String>(
                            value: client.name,
                            child: Text(client.name),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            _clientNameController.text = value;
                          }
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _invoiceNumberController,
                    decoration: const InputDecoration(
                      labelText: 'Invoice / Cheque Number',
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
                    controller: _amountController,
                    decoration: const InputDecoration(
                      labelText: 'Amount (PKR)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedEntryType,
                    decoration: const InputDecoration(
                      labelText: 'Entry Type',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'debit', child: Text('Debit')),
                      DropdownMenuItem(value: 'credit', child: Text('Credit')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedEntryType = value;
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
              onPressed: _addSalesEntry,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
              ),
              child: const Text('Add Entry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSalesTable() {
  if (_isLoading) {
    return const Center(child: CircularProgressIndicator());
  }

  if (_filteredEntries.isEmpty) {
    return const Center(
      child: Text(
        'No sales entries found. Add your first entry above.',
        style: TextStyle(fontSize: 16, color: Colors.grey),
      ),
    );
  }

  List sortedEntries = [..._filteredEntries];
  sortedEntries.sort((a, b) => a.date.compareTo(b.date));

  double totalDebit = 0;
  double totalCredit = 0;
  double currentBalance = 0;

  for (var entry in sortedEntries) {
    if (entry.entryType == 'debit') {
      totalDebit += entry.amount;
      currentBalance += entry.amount;
    } else if (entry.entryType == 'credit') {
      totalCredit += entry.amount;
      currentBalance -= entry.amount;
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
              const Text(
                'Sales Records',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              if (_selectedClient != null && _selectedClient != 'All Clients')
                Chip(
                  label: Text('Client: $_selectedClient'),
                  backgroundColor: Colors.blue.shade100,
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Scrollable Table (with full-width container)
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
                          DataColumn(label: Text('Invoice / Cheque #')),
                          DataColumn(label: Text('Debit')),
                          DataColumn(label: Text('Credit')),
                          DataColumn(label: Text('Balance')),
                          DataColumn(label: Text('Actions')),
                        ],
                        rows: [
                          ...sortedEntries.map((entry) {
                            return DataRow(
                              cells: [
                                DataCell(Text(DateFormat('dd/MM/yyyy').format(entry.date))),
                                DataCell(
                                  Text(
                                    entry.invoiceNumber,
                                    style: TextStyle(
                                      color: entry.entryType == 'credit' ? Colors.red : Colors.black,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    entry.entryType == 'debit'
                                        ? 'Rs.${NumberFormat('#,##0').format(entry.amount)}'
                                        : '-',
                                    style: TextStyle(
                                      color: entry.entryType == 'debit' ? Colors.black : Colors.black,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    entry.entryType == 'credit'
                                        ? 'Rs.${NumberFormat('#,##0').format(entry.amount)}'
                                        : '-',
                                  ),
                                ),
                                DataCell(Text('Rs.${NumberFormat('#,##0').format(entry.balance)}')),
                                DataCell(
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => _deleteSalesEntry(entry.id),
                                    tooltip: 'Delete Entry',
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
                              DataCell(Text(
                                'Rs.${NumberFormat('#,##0').format(totalDebit)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, color: Colors.black),
                              )),
                              DataCell(Text(
                                'Rs.${NumberFormat('#,##0').format(totalCredit)}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              )),
                              DataCell(Text(
                                'Rs.${NumberFormat('#,##0').format(currentBalance)}',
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
}

  Future<void> _deleteSalesEntry(String entryId) async {
  // Show confirmation dialog
  bool? shouldDelete = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Confirm Delete'),
      content: const Text('Are you sure you want to delete this sales entry? This action cannot be undone.'),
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
          .collection('sales_ledger')
          .doc(entryId)
          .delete();

      // Reload entries to recalculate balances
      await _loadSalesEntries();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sales entry deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting sales entry: $e'),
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
        title: const Text('Filter by Client'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Select a client to filter sales records:'),
            const SizedBox(height: 16),
            Consumer<DataProvider>(
              builder: (context, dataProvider, child) {
                return DropdownButtonFormField<String>(
                  value: _selectedClient,
                  decoration: const InputDecoration(
                    labelText: 'Client',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: 'All Clients',
                      child: Text('All Clients'),
                    ),
                    ...dataProvider.clients.map((client) {
                      return DropdownMenuItem<String>(
                        value: client.name,
                        child: Text(client.name),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedClient = value;
                      _filterEntries();
                    });
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _downloadLedger() async {
  try {
    final uniqueClients = _salesEntries.map((e) => e.clientName).toSet().toList();

    if (uniqueClients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No sales entries found to download'),
          backgroundColor: Color.fromARGB(255, 255, 0, 0),
        ),
      );
      return;
    }

    final excel.Workbook workbook = excel.Workbook();
    workbook.worksheets.clear();

    for (int clientIndex = 0; clientIndex < uniqueClients.length; clientIndex++) {
      final clientName = uniqueClients[clientIndex];
      final clientEntries = _salesEntries
          .where((entry) => entry.clientName == clientName)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

      final worksheet = workbook.worksheets.add();
      worksheet.name = clientName.length > 31 ? clientName.substring(0, 31) : clientName;

      int row = 1;

      // Header
      worksheet.getRangeByIndex(row, 1, row, 5).merge();
      worksheet.getRangeByIndex(row, 1).setText('Sales Ledger – $clientName');
      worksheet.getRangeByIndex(row, 1).cellStyle
        ..bold = true
        ..fontSize = 16
        ..hAlign = excel.HAlignType.center;
      row += 2;

      // Table Headers
      final headers = ['Date', 'Invoice / Bill', 'Debit', 'Credit', 'Balance'];
      for (int i = 0; i < headers.length; i++) {
        final range = worksheet.getRangeByIndex(row, i + 1);
        range.setText(headers[i]);
        range.cellStyle
          ..bold = true
          ..fontColor = '#17375D'
          ..backColor = '#D9E1F2'
          ..borders.all.lineStyle = excel.LineStyle.thin
          ..fontName = 'Calibri'
          ..fontSize = 11
          ..hAlign = excel.HAlignType.center;
      }
      row++;

      // Opening Balance
      final openingBalance = await _getOpeningBalance(clientName);
      worksheet.getRangeByIndex(row, 1, row, 4).merge();
      worksheet.getRangeByIndex(row, 1).setText('Opening Balance');
      worksheet.getRangeByIndex(row, 5).setText('Rs.${NumberFormat('#,##0').format(openingBalance)}');

      for (int i = 1; i <= 5; i++) {
        final range = worksheet.getRangeByIndex(row, i);
        range.cellStyle
          ..bold = true
          ..backColor = '#F0F0F0'
          ..borders.all.lineStyle = excel.LineStyle.thin
          ..hAlign = excel.HAlignType.center;
      }
      row++;

      // Data Rows
      for (int i = 0; i < clientEntries.length; i++) {
        final entry = clientEntries[i];
        final isEvenRow = i % 2 == 0;
        final backColor = isEvenRow ? '#FFFFFF' : '#F2F2F2';

        worksheet.getRangeByIndex(row, 1).setText(DateFormat('dd-MM-yyyy').format(entry.date));

        final invoiceCell = worksheet.getRangeByIndex(row, 2);
        invoiceCell.setText(entry.invoiceNumber);
        if (entry.entryType == 'credit') {
          invoiceCell.cellStyle.fontColor = '#FF0000'; // red for credit
        }

        worksheet.getRangeByIndex(row, 3).setText(
          entry.entryType == 'debit'
              ? 'Rs.${NumberFormat('#,##0').format(entry.amount)}'
              : '-',
        );

        worksheet.getRangeByIndex(row, 4).setText(
          entry.entryType == 'credit'
              ? 'Rs.${NumberFormat('#,##0').format(entry.amount)}'
              : '-',
        );

        worksheet.getRangeByIndex(row, 5).setText(
          'Rs.${NumberFormat('#,##0').format(entry.balance)}',
        );

        for (int j = 1; j <= 5; j++) {
          final range = worksheet.getRangeByIndex(row, j);
          range.cellStyle
            ..backColor = backColor
            ..borders.all.lineStyle = excel.LineStyle.thin
            ..fontName = 'Calibri'
            ..fontSize = 10
            ..hAlign = (j == 1 || j == 2) ? excel.HAlignType.center : excel.HAlignType.right;
        }

        row++;
      }

      // Closing Balance
      final closingBalance = clientEntries.isNotEmpty
          ? clientEntries.last.balance
          : openingBalance;

      row++;
      worksheet.getRangeByIndex(row, 1, row, 4).merge();
      worksheet.getRangeByIndex(row, 1).setText('Closing Balance');
      worksheet.getRangeByIndex(row, 5).setText('Rs.${NumberFormat('#,##0').format(closingBalance)}');

      for (int i = 1; i <= 5; i++) {
        final range = worksheet.getRangeByIndex(row, i);
        range.cellStyle
          ..bold = true
          ..backColor = '#D9D9D9'
          ..borders.all.lineStyle = excel.LineStyle.thin
          ..hAlign = (i == 5) ? excel.HAlignType.right : excel.HAlignType.center;
      }
      row += 2;

      // Footer
      worksheet.getRangeByIndex(row, 1, row, 5).merge();
      worksheet.getRangeByIndex(row, 1).setText('');
      worksheet.getRangeByIndex(row, 1).cellStyle
        ..italic = true
        ..fontSize = 10
        ..hAlign = excel.HAlignType.center;

      // Set column widths
      worksheet.setColumnWidthInPixels(1, 100); // Date
      worksheet.setColumnWidthInPixels(2, 150); // Invoice
      worksheet.setColumnWidthInPixels(3, 100); // Debit
      worksheet.setColumnWidthInPixels(4, 100); // Credit
      worksheet.setColumnWidthInPixels(5, 120); // Balance
    }

    final List<int> bytes = workbook.saveAsStream();
    workbook.dispose();

    final fileName = 'Sales_Ledger_${DateFormat('MMM_yyyy').format(DateTime.now())}.xlsx';

    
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

  Future<double> _getOpeningBalance(String clientName) async {
    try {
      final openingSnapshot = await FirebaseFirestore.instance
          .collection('client_opening_balances')
          .doc(clientName)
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

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as excel;
import 'package:file_picker/file_picker.dart';
import 'dart:io';

class PurchaseLedgerScreen extends StatefulWidget {
  const PurchaseLedgerScreen({super.key});

  @override
  State<PurchaseLedgerScreen> createState() => _PurchaseLedgerScreenState();
}

class PurchaseLedgerEntry {
  final String id;
  final String supplierName;
  final String billNumber;
  final String description;
  final double totalKg;
  final double amount;
  final DateTime date;
  final String entryType; // 'debit' or 'credit'
  final double balance;

  PurchaseLedgerEntry({
    required this.id,
    required this.supplierName,
    required this.billNumber,
    required this.description,
    required this.totalKg,
    required this.amount,
    required this.date,
    required this.entryType,
    required this.balance,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'supplierName': supplierName,
      'billNumber': billNumber,
      'description': description,
      'totalKg': totalKg,
      'amount': amount,
      'date': date.toIso8601String(),
      'entryType': entryType,
      'balance': balance,
    };
  }

  factory PurchaseLedgerEntry.fromMap(Map<String, dynamic> map) {
    return PurchaseLedgerEntry(
      id: map['id'] ?? '',
      supplierName: map['supplierName'] ?? '',
      billNumber: map['billNumber'] ?? '',
      description: map['description'] ?? '',
      totalKg: map['totalKg']?.toDouble() ?? 0.0,
      amount: map['amount']?.toDouble() ?? 0.0,
      date: DateTime.parse(map['date']),
      entryType: map['entryType'] ?? 'debit',
      balance: map['balance']?.toDouble() ?? 0.0,
    );
  }
}

class Supplier {
  final String id;
  final String name;
  final String address;
  final String phone;
  final String email;

  Supplier({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.email,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'address': address,
      'phone': phone,
      'email': email,
    };
  }

  factory Supplier.fromMap(Map<String, dynamic> map) {
    return Supplier(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      address: map['address'] ?? '',
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
    );
  }
}

class _PurchaseLedgerScreenState extends State<PurchaseLedgerScreen> {
  List<PurchaseLedgerEntry> _purchaseEntries = [];
  List<PurchaseLedgerEntry> _filteredEntries = [];
  List<Supplier> _suppliers = [];
  bool _isLoading = false;
  String? _selectedSupplier;

  // Form controllers
  final _supplierNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _totalKgController = TextEditingController();
  final _amountController = TextEditingController();
  final _billNumberController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  String _selectedEntryType = 'debit';

  // Supplier form controllers
  final _newSupplierNameController = TextEditingController();
  final _newSupplierAddressController = TextEditingController();
  final _newSupplierPhoneController = TextEditingController();
  final _newSupplierEmailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadPurchaseEntries();
    _loadSuppliers();
  }

  @override
  void dispose() {
    _supplierNameController.dispose();
    _descriptionController.dispose();
    _totalKgController.dispose();
    _amountController.dispose();
    _billNumberController.dispose();
    _newSupplierNameController.dispose();
    _newSupplierAddressController.dispose();
    _newSupplierPhoneController.dispose();
    _newSupplierEmailController.dispose();
    super.dispose();
  }

  Future<void> _loadPurchaseEntries() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('purchase_ledger')
          .orderBy('date', descending: true)
          .get();

      _purchaseEntries = snapshot.docs
          .map((doc) => PurchaseLedgerEntry.fromMap(doc.data()))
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
            content: Text('Error loading purchase entries: $e'),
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
      // Group entries by supplier
      final Map<String, List<PurchaseLedgerEntry>> entriesBySupplier = {};
      for (final entry in _purchaseEntries) {
        if (!entriesBySupplier.containsKey(entry.supplierName)) {
          entriesBySupplier[entry.supplierName] = [];
        }
        entriesBySupplier[entry.supplierName]!.add(entry);
      }

      // Recalculate balances for each supplier
      for (final supplierName in entriesBySupplier.keys) {
        final supplierEntries = entriesBySupplier[supplierName]!;
        supplierEntries.sort((a, b) => a.date.compareTo(b.date));

        // Get opening balance
        double runningBalance = await _getOpeningBalance(supplierName);

        // Update each entry with correct balance
        for (final entry in supplierEntries) {
          if (entry.entryType == 'debit') {
            runningBalance += entry.amount;
          } else {
            runningBalance -= entry.amount;
          }

          // Update the entry in memory
          final index = _purchaseEntries.indexWhere((e) => e.id == entry.id);
          if (index != -1) {
            _purchaseEntries[index] = PurchaseLedgerEntry(
              id: entry.id,
              supplierName: entry.supplierName,
              billNumber: entry.billNumber,
              description: entry.description,
              totalKg: entry.totalKg,
              amount: entry.amount,
              date: entry.date,
              entryType: entry.entryType,
              balance: runningBalance,
            );

            // Update in Firestore
            await FirebaseFirestore.instance
                .collection('purchase_ledger')
                .doc(entry.id)
                .update({'balance': runningBalance});
          }
        }
      }
    } catch (e) {
      print('Error recalculating balances: $e');
    }
  }

  Future<void> _loadSuppliers() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('suppliers')
          .orderBy('name')
          .get();

      setState(() {
        _suppliers = snapshot.docs
            .map((doc) => Supplier.fromMap(doc.data()))
            .toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading suppliers: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _addPurchaseEntry() async {
    if (_supplierNameController.text.isEmpty ||
        _descriptionController.text.isEmpty ||
        _totalKgController.text.isEmpty ||
        _amountController.text.isEmpty ||
        _billNumberController.text.isEmpty) {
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
      final lastBalance = await _getLastBalance(_supplierNameController.text);
      final newBalance = _selectedEntryType == 'debit'
          ? lastBalance + amount
          : lastBalance - amount;

      final entry = PurchaseLedgerEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        supplierName: _supplierNameController.text,
        billNumber: _billNumberController.text,
        description: _descriptionController.text,
        totalKg: double.parse(_totalKgController.text),
        amount: amount,
        date: _selectedDate,
        entryType: _selectedEntryType,
        balance: newBalance,
      );

      await FirebaseFirestore.instance
          .collection('purchase_ledger')
          .doc(entry.id)
          .set(entry.toMap());

      // Clear form
      _supplierNameController.clear();
      _descriptionController.clear();
      _totalKgController.clear();
      _amountController.clear();
      _billNumberController.clear();
      _selectedDate = DateTime.now();
      _selectedEntryType = 'debit';

      // Reload entries
      _loadPurchaseEntries();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Purchase entry added successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding purchase entry: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchase Ledger'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
            tooltip: 'Filter by Supplier',
          ),
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _downloadLedger,
            tooltip: 'Download Ledger',
          ),
          IconButton(
            icon: const Icon(Icons.add_business),
            onPressed: _showAddSupplierDialog,
            tooltip: 'Add Supplier',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildEntryForm(),
            const SizedBox(height: 20),
            Expanded(child: _buildPurchaseTable()),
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
              'Add Purchase Entry',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _supplierNameController.text.isEmpty
                        ? null
                        : _supplierNameController.text,
                    decoration: const InputDecoration(
                      labelText: 'Supplier Name',
                      border: OutlineInputBorder(),
                    ),
                    items: _suppliers.map((supplier) {
                      return DropdownMenuItem<String>(
                        value: supplier.name,
                        child: Text(supplier.name),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        _supplierNameController.text = value;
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
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _totalKgController,
                    decoration: const InputDecoration(
                      labelText: 'Total Kg',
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
                  child: TextFormField(
                    controller: _billNumberController,
                    decoration: const InputDecoration(
                      labelText: 'Invoice/Bill/Cheque Number',
                      border: OutlineInputBorder(),
                    ),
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
              onPressed: _addPurchaseEntry,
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

Widget _buildPurchaseTable() {
  if (_isLoading) {
    return const Center(child: CircularProgressIndicator());
  }

  if (_filteredEntries.isEmpty) {
    return const Center(
      child: Text(
        'No purchase entries found. Add your first entry above.',
        style: TextStyle(fontSize: 16, color: Colors.grey),
      ),
    );
  }

  final sortedEntries = [..._filteredEntries]..sort((a, b) => a.date.compareTo(b.date));
  double totalDebit = 0;
  double totalCredit = 0;
  double finalBalance = 0;

  for (var entry in sortedEntries) {
    if (entry.entryType == 'debit') {
      totalDebit += entry.amount;
    } else {
      totalCredit += entry.amount;
    }
    finalBalance = totalDebit - totalCredit;
  }

  return Card(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    elevation: 4,
    child: Padding(
      padding: const EdgeInsets.all(16.0),
      child: LayoutBuilder(builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              columnSpacing: 28,
              headingRowColor: MaterialStateColor.resolveWith((_) => Colors.grey.shade200),
              columns: const [
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Invoice / Cheque #')),
                DataColumn(label: Text('Description')),
                DataColumn(label: Text('Total Kg')),
                DataColumn(label: Text('Debit')),
                DataColumn(label: Text('Credit')),
                DataColumn(label: Text('Balance')),
                DataColumn(label: Text('Actions')),
              ],
              rows: [
                ...sortedEntries.map((entry) {
                  final isDebit = entry.entryType == 'debit';
                  return DataRow(
                    cells: [
                      DataCell(Text(DateFormat('dd/MM/yyyy').format(entry.date))),
                      DataCell(Text(
                        entry.billNumber,
                        style: TextStyle(color: !isDebit ? Colors.red : Colors.black),
                      )),
                      DataCell(Text(entry.description)),
                      DataCell(Text('${NumberFormat('#,##0.00').format(entry.totalKg)} kg')),
                      DataCell(Text(
                        isDebit ? '₨${NumberFormat('#,##0').format(entry.amount)}' : '-',
                        style: TextStyle(color: isDebit ? Colors.black : Colors.black),
                      )),
                      DataCell(Text(
                        !isDebit ? '₨${NumberFormat('#,##0').format(entry.amount)}' : '-',
                      )),
                      DataCell(Text('₨${NumberFormat('#,##0').format(entry.balance)}')),
                      DataCell(
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deletePurchaseEntry(entry.id),
                          tooltip: 'Delete Entry',
                        ),
                      ),
                    ],
                  );
                }),
                DataRow(
                  color: MaterialStateProperty.all(Colors.grey.shade300),
                  cells: [
                    const DataCell(Text('Total')),
                    const DataCell(Text('')),
                    const DataCell(Text('')),
                    const DataCell(Text('')),
                    DataCell(
                      Text('₨${NumberFormat('#,##0').format(totalDebit)}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    DataCell(
                      Text('₨${NumberFormat('#,##0').format(totalCredit)}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    DataCell(Text(
                            '₨${NumberFormat('#,##0').format(finalBalance)}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    const DataCell(Text('')),
                  ],
                ),
              ],
            ),
          ),
        );
      }),
    ),
  );
}



  Future<void> _deletePurchaseEntry(String entryId) async {
  // Show confirmation dialog
  bool? shouldDelete = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Confirm Delete'),
      content: const Text('Are you sure you want to delete this purchase entry? This action cannot be undone.'),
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
          .collection('purchase_ledger')
          .doc(entryId)
          .delete();

      // Recalculate balances after deletion
      await _loadPurchaseEntries();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Purchase entry deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting purchase entry: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
  void _showAddSupplierDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Supplier'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _newSupplierNameController,
                decoration: const InputDecoration(
                  labelText: 'Supplier Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _newSupplierAddressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _newSupplierPhoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _newSupplierEmailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _addSupplier,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
            ),
            child: const Text('Add Supplier'),
          ),
        ],
      ),
    );
  }

  Future<void> _addSupplier() async {
    if (_newSupplierNameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter supplier name'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final supplier = Supplier(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: _newSupplierNameController.text,
        address: _newSupplierAddressController.text,
        phone: _newSupplierPhoneController.text,
        email: _newSupplierEmailController.text,
      );

      await FirebaseFirestore.instance
          .collection('suppliers')
          .doc(supplier.id)
          .set(supplier.toMap());

      // Clear form
      _newSupplierNameController.clear();
      _newSupplierAddressController.clear();
      _newSupplierPhoneController.clear();
      _newSupplierEmailController.clear();

      // Reload suppliers
      _loadSuppliers();

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Supplier added successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding supplier: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _filterEntries() {
    if (_selectedSupplier == null || _selectedSupplier == 'All Suppliers') {
      _filteredEntries = List.from(_purchaseEntries);
    } else {
      _filteredEntries = _purchaseEntries
          .where((entry) => entry.supplierName == _selectedSupplier)
          .toList();
    }
  }

  Future<double> _getLastBalance(String supplierName) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('purchase_ledger')
          .where('supplierName', isEqualTo: supplierName)
          .orderBy('date', descending: true)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        return snapshot.docs.first.data()['balance']?.toDouble() ?? 0.0;
      }

      // Check for opening balance
      final openingSnapshot = await FirebaseFirestore.instance
          .collection('supplier_opening_balances')
          .doc(supplierName)
          .get();

      if (openingSnapshot.exists) {
        return openingSnapshot.data()?['balance']?.toDouble() ?? 0.0;
      }

      return 0.0;
    } catch (e) {
      return 0.0;
    }
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filter by Supplier'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Select a supplier to filter purchase records:'),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedSupplier,
              decoration: const InputDecoration(
                labelText: 'Supplier',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String>(
                  value: 'All Suppliers',
                  child: Text('All Suppliers'),
                ),
                ..._suppliers.map((supplier) {
                  return DropdownMenuItem<String>(
                    value: supplier.name,
                    child: Text(supplier.name),
                  );
                }),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedSupplier = value;
                  _filterEntries();
                });
                Navigator.pop(context);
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
    final uniqueSuppliers = _purchaseEntries.map((e) => e.supplierName).toSet().toList();

    if (uniqueSuppliers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No purchase entries found to download'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final excel.Workbook workbook = excel.Workbook();
    workbook.worksheets.clear();

    for (int supplierIndex = 0; supplierIndex < uniqueSuppliers.length; supplierIndex++) {
      final supplierName = uniqueSuppliers[supplierIndex];
      final supplierEntries = _purchaseEntries
          .where((entry) => entry.supplierName == supplierName)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

      final worksheet = workbook.worksheets.add();
      worksheet.name = supplierName.length > 31 ? supplierName.substring(0, 31) : supplierName;

      int row = 1;

      worksheet.getRangeByIndex(row, 1, row, 7).merge();
      worksheet.getRangeByIndex(row, 1).setText('Purchase Ledger – $supplierName');
      worksheet.getRangeByIndex(row, 1).cellStyle.bold = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 16;
      worksheet.getRangeByIndex(row, 1).cellStyle.hAlign = excel.HAlignType.center;
      row += 2;

      final headers = [
        'Date',
        'Invoice / Cheque No.',
        'Description',
        'Total Kg',
        'Debit',
        'Credit',
        'Balance',
      ];

      for (int i = 0; i < headers.length; i++) {
        final range = worksheet.getRangeByIndex(row, i + 1);
        range.setText(headers[i]);
        range.cellStyle.bold = true;
        range.cellStyle.fontColor = '#17375D';
        range.cellStyle.backColor = '#D9E1F2';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.fontName = 'Calibri';
        range.cellStyle.fontSize = 11;
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;

      final openingBalance = await _getOpeningBalance(supplierName);
      worksheet.getRangeByIndex(row, 1, row, 6).merge();
      worksheet.getRangeByIndex(row, 1).setText('Opening Balance');
      worksheet.getRangeByIndex(row, 7).setText('Rs.${NumberFormat('#,##0').format(openingBalance)}');

      for (int i = 1; i <= 7; i++) {
        final range = worksheet.getRangeByIndex(row, i);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#F0F0F0';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        range.cellStyle.hAlign = excel.HAlignType.center;
      }
      row++;

      for (int i = 0; i < supplierEntries.length; i++) {
        final entry = supplierEntries[i];
        final isEvenRow = i % 2 == 0;
        final backColor = isEvenRow ? '#FFFFFF' : '#F2F2F2';

        worksheet.getRangeByIndex(row, 1).setText(DateFormat('dd-MM-yyyy').format(entry.date));

        final invoiceCell = worksheet.getRangeByIndex(row, 2);
        invoiceCell.setText(entry.billNumber);
        invoiceCell.cellStyle.fontColor =
            entry.entryType == 'credit' ? '#FF0000' : '#000000';

        worksheet.getRangeByIndex(row, 3).setText(entry.description);
        worksheet.getRangeByIndex(row, 4).setText('${NumberFormat('#,##0').format(entry.totalKg)} kg');

        worksheet.getRangeByIndex(row, 5).setText(
          entry.entryType == 'debit'
              ? 'Rs.${NumberFormat('#,##0').format(entry.amount)}'
              : '-',
        );
        worksheet.getRangeByIndex(row, 6).setText(
          entry.entryType == 'credit'
              ? 'Rs.${NumberFormat('#,##0').format(entry.amount)}'
              : '-',
        );
        worksheet.getRangeByIndex(row, 7).setText('Rs.${NumberFormat('#,##0').format(entry.balance)}');

        for (int j = 1; j <= 7; j++) {
          final range = worksheet.getRangeByIndex(row, j);
          range.cellStyle.backColor = backColor;
          range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
          range.cellStyle.fontName = 'Calibri';
          range.cellStyle.fontSize = 10;

          if (j == 1 || j == 2) {
            range.cellStyle.hAlign = excel.HAlignType.center;
          } else if (j >= 5) {
            range.cellStyle.hAlign = excel.HAlignType.right;
          } else {
            range.cellStyle.hAlign = excel.HAlignType.left;
          }
        }
        row++;
      }

      final closingBalance = supplierEntries.isNotEmpty
          ? supplierEntries.last.balance
          : openingBalance;

      row++;
      worksheet.getRangeByIndex(row, 1, row, 6).merge();
      worksheet.getRangeByIndex(row, 1).setText('Closing Balance');
      worksheet.getRangeByIndex(row, 7).setText('Rs.${NumberFormat('#,##0').format(closingBalance)}');

      for (int i = 1; i <= 7; i++) {
        final range = worksheet.getRangeByIndex(row, i);
        range.cellStyle.bold = true;
        range.cellStyle.backColor = '#D9D9D9';
        range.cellStyle.borders.all.lineStyle = excel.LineStyle.thin;
        if (i == 1) {
          range.cellStyle.hAlign = excel.HAlignType.center;
        } else if (i == 7) {
          range.cellStyle.hAlign = excel.HAlignType.right;
        }
      }
      row += 2;

      worksheet.getRangeByIndex(row, 1, row, 7).merge();
      worksheet.getRangeByIndex(row, 1).setText('');
      worksheet.getRangeByIndex(row, 1).cellStyle.italic = true;
      worksheet.getRangeByIndex(row, 1).cellStyle.fontSize = 10;
      worksheet.getRangeByIndex(row, 1).cellStyle.hAlign = excel.HAlignType.center;

      worksheet.setColumnWidthInPixels(1, 100);
      worksheet.setColumnWidthInPixels(2, 150);
      worksheet.setColumnWidthInPixels(3, 150);
      worksheet.setColumnWidthInPixels(4, 100);
      worksheet.setColumnWidthInPixels(5, 100);
      worksheet.setColumnWidthInPixels(6, 100);
      worksheet.setColumnWidthInPixels(7, 120);
    }

    final List<int> bytes = workbook.saveAsStream();
    workbook.dispose();

    final fileName = 'Purchase_Ledger_${DateFormat('MMM_yyyy').format(DateTime.now())}.xlsx';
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


  Future<double> _getOpeningBalance(String supplierName) async {
    try {
      final openingSnapshot = await FirebaseFirestore.instance
          .collection('supplier_opening_balances')
          .doc(supplierName)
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

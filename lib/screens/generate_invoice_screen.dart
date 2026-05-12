import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import '../models/client.dart';
import '../models/invoice.dart';
import '../providers/data_provider.dart';

class GenerateInvoiceScreen extends StatefulWidget {
  final Client? preSelectedClient;

  const GenerateInvoiceScreen({
    super.key,
    this.preSelectedClient,
  });

  @override
  State<GenerateInvoiceScreen> createState() => _GenerateInvoiceScreenState();
}

class _GenerateInvoiceScreenState extends State<GenerateInvoiceScreen> {
  final _formKey = GlobalKey<FormState>();

  Client? _selectedClient;
  String _selectedMonth = DateFormat('MMMM yyyy').format(DateTime.now());
  DateTime _selectedDate = DateTime.now(); // New date field
  String _invoiceNumber = '';
  List<InvoiceRowData> _rows = [];

  double _subtotal = 0.0;
  double _totalGst = 0.0;
  double _grandTotal = 0.0;
  final double _gstRate = 0.18; // 18% GST

  @override
  void initState() {
    super.initState();
    _selectedClient = widget.preSelectedClient;
    _addNewRow();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DataProvider>(context, listen: false).loadClients();
      if (_selectedClient != null) {
        _generateInvoiceNumber();
      }
    });
  }

  @override
  void dispose() {
    for (var row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _generateInvoiceNumber() async {
    if (_selectedClient != null) {
      final dataProvider = Provider.of<DataProvider>(context, listen: false);
      final nextNumber = await dataProvider.getNextInvoiceNumber(_selectedClient!.id);
      _invoiceNumber = 'INV-${nextNumber.toString().padLeft(3, '0')}';
    } else {
      _invoiceNumber = 'INV-001';
    }
    setState(() {});
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Generate Invoice'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveInvoice,
          ),
        ]
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            // Header section
            Container(
              padding: const EdgeInsets.all(16.0),
              color: Colors.grey.shade50,
              child: Column(
                children: [
                  // Client selection
                  Consumer<DataProvider>(
                    builder: (context, dataProvider, child) {
                      // Ensure selected client exists in the current list
                      Client? validSelectedClient;
                      if (_selectedClient != null) {
                        validSelectedClient = dataProvider.clients
                            .where((client) => client.id == _selectedClient!.id)
                            .firstOrNull;
                      }

                      return DropdownButtonFormField<Client>(
                        value: validSelectedClient,
                        decoration: const InputDecoration(
                          labelText: 'Select Client ',
                          prefixIcon: Icon(Icons.person),
                        ),
                        items: dataProvider.clients.map((client) {
                          return DropdownMenuItem(
                            value: client,
                            child: Text(client.name),
                          );
                        }).toList(),
                        onChanged: widget.preSelectedClient == null
                            ? (client) async {
                                setState(() {
                                  _selectedClient = client;
                                });
                                await _generateInvoiceNumber();
                              }
                            : null,
                        validator: (value) {
                          if (value == null) {
                            return 'Please select a client';
                          }
                          return null;
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      // Month selection
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedMonth,
                          decoration: const InputDecoration(
                            labelText: 'Select Month ',
                            prefixIcon: Icon(Icons.calendar_month),
                          ),
                          items: _generateMonthOptions(),
                          onChanged: (month) async {
                            setState(() {
                              _selectedMonth = month!;
                            });
                            await _generateInvoiceNumber();
                          },
                        ),
                      ),
                      const SizedBox(width: 16),

                      // Invoice number display
                      Expanded(
                        child: TextFormField(
                          initialValue: _invoiceNumber,
                          decoration: const InputDecoration(
                            labelText: 'Invoice Number',
                            hintText: 'Auto-generated',
                            prefixIcon: Icon(Icons.receipt_long),
                          ),
                          readOnly: true,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Date selection field
                  TextFormField(
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Invoice Date',
                      prefixIcon: const Icon(Icons.calendar_today),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.calendar_month),
                        onPressed: _selectDate,
                      ),
                    ),
                    controller: TextEditingController(
                      text: DateFormat('dd/MM/yyyy').format(_selectedDate),
                    ),
                    onTap: _selectDate,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please select a date';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),

            // Table section
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Invoice Items',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: _addNewRow,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Item'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Table
                    _buildTable(),

                    const SizedBox(height: 24),

                    // Totals section
                    _buildTotalsSection(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<DropdownMenuItem<String>> _generateMonthOptions() {
    final List<DropdownMenuItem<String>> items = [];
    final now = DateTime.now();

    for (int i = 0; i < 12; i++) {
      final date = DateTime(now.year, now.month - i, 1);
      final monthString = DateFormat('MMMM yyyy').format(date);
      items.add(DropdownMenuItem(
        value: monthString,
        child: Text(monthString),
      ));
    }

    return items;
  }

  void _addNewRow() {
    setState(() {
      _rows.add(InvoiceRowData(onChanged: _calculateTotals));
    });
  }

  void _removeRow(int index) {
    if (_rows.length > 1) {
      setState(() {
        _rows[index].dispose();
        _rows.removeAt(index);
        _calculateTotals();
      });
    }
  }

  void _calculateTotals() {
    double subtotal = 0.0;
    double totalGst = 0.0;

    for (var row in _rows) {
      final lbs = double.tryParse(row.lbsController.text) ?? 0.0;
      final kg = lbs / 2.2046;
      final rate = double.tryParse(row.rateController.text) ?? 0.0000;
      final exclTax = kg * rate; // Price = KG × Rate
      final gst = exclTax * _gstRate;
      final total = exclTax + gst;

      row.exclTaxController.text = exclTax.toStringAsFixed(2);
      row.gstController.text = gst.toStringAsFixed(2);
      row.totalController.text = total.toStringAsFixed(2);

      subtotal += exclTax;
      totalGst += gst;
    }

    setState(() {
      _subtotal = subtotal;
      _totalGst = totalGst;
      _grandTotal = _subtotal + _totalGst;
    });
  }

  Widget _buildTable() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Table header
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Expanded(flex: 2, child: Text('LBS', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('KG', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 3, child: Text('Description', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('Excl Tax', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('GST', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('Total', style: TextStyle(fontWeight: FontWeight.bold))),
                  SizedBox(width: 48), // For delete button
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Table rows
            ..._rows.asMap().entries.map((entry) {
              final index = entry.key;
              final row = entry.value;
              return _buildTableRow(row, index);
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildTableRow(InvoiceRowData row, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: row.lbsController,
              decoration: const InputDecoration(
                hintText: '0.00',
                isDense: true,
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              onChanged: (value) {
                // Auto-calculate KG (1 LBS = 0.453592 KG)
                final lbs = double.tryParse(value) ?? 0.0;
                final kg = lbs / 2.2046;
                row.kgController.text = kg.toStringAsFixed(4);
                _calculateTotals();
              },
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Required';
                }
                if (double.tryParse(value) == null) {
                  return 'Invalid';
                }
                return null;
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: row.kgController,
              decoration: const InputDecoration(
                hintText: '0.00',
                isDense: true,
              ),
              readOnly: true,
              style: TextStyle(
                color: Colors.grey.shade600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: row.descriptionController,
              decoration: const InputDecoration(
                hintText: 'Item description',
                isDense: true,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Required';
                }
                return null;
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: row.rateController,
              decoration: const InputDecoration(
                hintText: '0.0000',
                isDense: true,
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,4}')),
              ],
              onChanged: (value) => _calculateTotals(),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Required';
                }
                if (double.tryParse(value) == null) {
                  return 'Invalid';
                }
                return null;
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: row.exclTaxController,
              decoration: const InputDecoration(
                hintText: '0.00',
                isDense: true,
              ),
              readOnly: true,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: row.gstController,
              decoration: const InputDecoration(
                hintText: '0.00',
                isDense: true,
              ),
              readOnly: true,
              style: TextStyle(
                color: Colors.orange.shade700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: row.totalController,
              decoration: const InputDecoration(
                hintText: '0.00',
                isDense: true,
              ),
              readOnly: true,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.green.shade700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 40,
            child: IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: _rows.length > 1 ? () => _removeRow(index) : null,
              tooltip: 'Remove item',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalsSection() {
    final currencyFormat = NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Invoice Summary',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Subtotal (Excl. Tax):'),
                Text(
                  currencyFormat.format(_subtotal),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total GST (18%):'),
                Text(
                  currencyFormat.format(_totalGst),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Grand Total:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  currencyFormat.format(_grandTotal),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.black,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveInvoice() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedClient == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select a client'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final dataProvider = Provider.of<DataProvider>(context, listen: false);

      // Generate fresh invoice number right before saving
      await _generateInvoiceNumber();

      // Create invoice rows
      final invoiceRows = _rows.map((row) {
        return InvoiceRow(
          kg: double.tryParse(row.kgController.text) ?? 0.0000,
          lbs: double.tryParse(row.lbsController.text) ?? 0.0,
          description: row.descriptionController.text.trim(),
          rate: double.tryParse(row.rateController.text) ?? 0.0000,
          exclTax: double.tryParse(row.exclTaxController.text) ?? 0.0,
          gst: double.tryParse(row.gstController.text) ?? 0.0,
          total: double.tryParse(row.totalController.text) ?? 0.0,
        );
      }).toList();

      // Create invoice
      final invoice = Invoice(
        id: const Uuid().v4(),
        clientId: _selectedClient!.id,
        month: _selectedMonth,
        date: _selectedDate, // Add the selected date
        invoiceNumber: _invoiceNumber,
        rows: invoiceRows,
        subtotal: _subtotal,
        totalGst: _totalGst,
        grandTotal: _grandTotal,
        createdAt: DateTime.now(),
      );

      final success = await dataProvider.addInvoice(invoice);

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text('Invoice $_invoiceNumber saved successfully!'),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );

        Navigator.of(context).pop();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(dataProvider.errorMessage ?? 'Failed to save invoice'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

class InvoiceRowData {
  final TextEditingController lbsController = TextEditingController(); // User enters LBS
  final TextEditingController kgController = TextEditingController(text: '0.0000'); // Auto-calculated
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController rateController = TextEditingController();
  final TextEditingController exclTaxController = TextEditingController(text: '0.00');
  final TextEditingController gstController = TextEditingController(text: '0.00');
  final TextEditingController totalController = TextEditingController(text: '0.00');
  final VoidCallback onChanged;

  InvoiceRowData({required this.onChanged});

  void dispose() {
    lbsController.dispose();
    kgController.dispose();
    descriptionController.dispose();
    rateController.dispose();
    exclTaxController.dispose();
    gstController.dispose();
    totalController.dispose();
  }
}
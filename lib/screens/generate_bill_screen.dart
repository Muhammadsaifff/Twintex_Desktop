import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import '../models/client.dart';
import '../models/bill.dart';
import '../providers/data_provider.dart';

class GenerateBillScreen extends StatefulWidget {
  final Client? preSelectedClient;

  const GenerateBillScreen({
    super.key,
    this.preSelectedClient,
  });

  @override
  State<GenerateBillScreen> createState() => _GenerateBillScreenState();
}

class _GenerateBillScreenState extends State<GenerateBillScreen> {
  final _formKey = GlobalKey<FormState>();

  Client? _selectedClient;
  String _selectedMonth = DateFormat('MMMM yyyy').format(DateTime.now());
  List<BillRowData> _rows = [];

  double _subtotal = 0.0;
  double _gst = 0.0;
  double _total = 0.0;
  final double _gstRate = 0.18; // 18% GST

  @override
  void initState() {
    super.initState();
    _selectedClient = widget.preSelectedClient;
    _addNewRow();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DataProvider>(context, listen: false).loadClients();
    });
  }

  @override
  void dispose() {
    for (var row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Generate Bill'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveBill,
          ),
        ],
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
                          labelText: 'Select Client',
                          prefixIcon: Icon(Icons.person),
                        ),
                        items: dataProvider.clients.map((client) {
                          return DropdownMenuItem(
                            value: client,
                            child: Text(client.name),
                          );
                        }).toList(),
                        onChanged: widget.preSelectedClient == null
                            ? (client) {
                                setState(() {
                                  _selectedClient = client;
                                });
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

                  // Month selection
                  DropdownButtonFormField<String>(
                    value: _selectedMonth,
                    decoration: const InputDecoration(
                      labelText: 'Select Month ',
                      prefixIcon: Icon(Icons.calendar_month),
                    ),
                    items: _generateMonthOptions(),
                    onChanged: (month) {
                      setState(() {
                        _selectedMonth = month!;
                      });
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
                          'Bill Items',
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
      _rows.add(BillRowData(onChanged: _calculateTotals));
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

    for (var row in _rows) {
      final lbs = double.tryParse(row.lbsController.text) ?? 0.0;
      final rate = double.tryParse(row.rateController.text) ?? 0.0;
      final amount = lbs * rate;
      row.amountController.text = amount.toStringAsFixed(2);
      subtotal += amount;
    }

    setState(() {
      _subtotal = subtotal;
      _gst = _subtotal * _gstRate;
      _total = _subtotal + _gst;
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
                  Expanded(flex: 2, child: Text('Size', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('Color', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('Type', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('PCS', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('LBS', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('Rate', style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('Amount', style: TextStyle(fontWeight: FontWeight.bold))),
                  SizedBox(width: 25), // For delete button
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

  Widget _buildTableRow(BillRowData row, int index) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          flex: 2,
          child: Consumer<DataProvider>(
            builder: (context, dataProvider, _) {
              return DropdownSearch<String>(
                selectedItem: row.sizeController.text.isEmpty
                    ? null
                    : row.sizeController.text,
                items: dataProvider.sizes.map((s) => s.name).toList(),
                dropdownDecoratorProps: const DropDownDecoratorProps(
                  dropdownSearchDecoration: InputDecoration(
                    hintText: 'Size',
                    isDense: true,
                  ),
                ),
                onChanged: (value) {
                  if (value != null) {
                    row.sizeController.text = value;
                  }
                },
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
                popupProps: const PopupProps.menu(
                  showSearchBox: true,
                  searchFieldProps: TextFieldProps(
                    decoration: InputDecoration(
                      hintText: 'Search size...',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
  flex: 2,
  child: Consumer<DataProvider>(
    builder: (context, dataProvider, _) {
      return DropdownButtonFormField<String>(
        value: row.colorController.text.isEmpty 
            ? null 
            : row.colorController.text,
        decoration: const InputDecoration(
          hintText: 'Color',
          isDense: true,
        ),
        items: dataProvider.colors.map((color) {
          return DropdownMenuItem<String>(
            value: color.name,
            child: Text(color.name),
          );
        }).toList(),
        onChanged: (value) {
          if (value != null) {
            row.colorController.text = value;
          }
        },
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'Required';
          }
          return null;
        },
      );
    },
  ),
),
const SizedBox(width: 8),
Expanded(
  flex: 2,
  child: Consumer<DataProvider>(
    builder: (context, dataProvider, _) {
      return DropdownButtonFormField<String>(
        value: row.typeController.text.isEmpty 
            ? null 
            : row.typeController.text,
        decoration: const InputDecoration(
          hintText: 'Type',
          isDense: true,
        ),
        items: dataProvider.types.map((type) {
          return DropdownMenuItem<String>(
            value: type.name,
            child: Text(type.name),
          );
        }).toList(),
        onChanged: (value) {
          if (value != null) {
            row.typeController.text = value;
          }
        },
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'Required';
          }
          return null;
        },
      );
    },
  ),
),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: TextFormField(
            controller: row.pcsController,
            decoration: const InputDecoration(
              hintText: '0',
              isDense: true,
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
            controller: row.lbsController,
            decoration: const InputDecoration(
              hintText: '0.00',
              isDense: true,
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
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
            controller: row.rateController,
            decoration: const InputDecoration(
              hintText: '0.00',
              isDense: true,
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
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
            controller: row.amountController,
            decoration: const InputDecoration(
              hintText: '0.00',
              isDense: true,
            ),
            readOnly: true,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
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
              'Bill Summary',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Subtotal:'),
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
                const Text('GST (18%):'),
                Text(
                  currencyFormat.format(_gst),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  currencyFormat.format(_total),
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

  // Add this method to generate bill numbers
  Future<String> _generateBillNumber() async {
    final dataProvider = Provider.of<DataProvider>(context, listen: false);
    final bills = await dataProvider.getBillsByMonth(_selectedClient!.id, _selectedMonth);
    
    // Format: MONTH-YEAR-SEQUENCE (e.g., "January-2024-01")
    final monthYear = _selectedMonth.replaceAll(' ', '-');
    final sequence = (bills.length + 1).toString().padLeft(2, '0');
    
    return '$monthYear-$sequence';
  }

  Future<void> _saveBill() async {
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

      // Generate bill number
      final billNumber = await _generateBillNumber();

      // Create bill rows
      final billRows = _rows.map((row) {
        return BillRow(
          size: row.sizeController.text.trim(),
          color: row.colorController.text.trim(),
          type: row.typeController.text.trim(),
          pcs: int.tryParse(row.pcsController.text) ?? 0,
          lbs: double.tryParse(row.lbsController.text) ?? 0.0,
          rate: double.tryParse(row.rateController.text) ?? 0.0,
          amount: double.tryParse(row.amountController.text) ?? 0.0,
        );
      }).toList();

      // Create bill
      final bill = Bill(
        id: const Uuid().v4(),
        clientId: _selectedClient!.id,
        month: _selectedMonth,
        billNumber: billNumber, // Add the generated bill number
        rows: billRows,
        subtotal: _subtotal,
        gst: _gst,
        total: _total,
        createdAt: DateTime.now(),
      );

      final success = await dataProvider.addBill(bill);

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text('Bill $billNumber for ${_selectedClient!.name} saved successfully!'),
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
            content: Text(dataProvider.errorMessage ?? 'Failed to save bill'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

class BillRowData {
  final TextEditingController sizeController = TextEditingController();
  final TextEditingController colorController = TextEditingController();
  final TextEditingController typeController = TextEditingController();
  final TextEditingController pcsController = TextEditingController();
  final TextEditingController lbsController = TextEditingController();
  final TextEditingController rateController = TextEditingController();
  final TextEditingController amountController = TextEditingController();
  final VoidCallback onChanged;

  BillRowData({required this.onChanged});

  void dispose() {
    sizeController.dispose();
    colorController.dispose();
    typeController.dispose();
    pcsController.dispose();
    lbsController.dispose();
    rateController.dispose();
    amountController.dispose();
  }
}
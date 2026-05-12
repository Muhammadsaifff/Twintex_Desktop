import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import '../models/client.dart';
import '../models/summary.dart';
import '../providers/data_provider.dart';

class GenerateSummaryScreen extends StatefulWidget {
  final Client? preSelectedClient;

  const GenerateSummaryScreen({super.key, this.preSelectedClient});

  @override
  State<GenerateSummaryScreen> createState() => _GenerateSummaryScreenState();
}

class _GenerateSummaryScreenState extends State<GenerateSummaryScreen> {
  final _formKey = GlobalKey<FormState>();

  Client? _selectedClient;
  String _selectedMonth = DateFormat('MMMM yyyy').format(DateTime.now());
  List<SummaryItemData> _items = [];
  DateTime _createdAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _selectedClient = widget.preSelectedClient;
    _addNewItem();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final dataProvider = Provider.of<DataProvider>(context, listen: false);
      dataProvider.loadClients();
      dataProvider.loadProductAttributes();
    });
  }

  @override
  void dispose() {
    for (var item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Generate Summary'),
        actions: [
          IconButton(icon: const Icon(Icons.save), onPressed: _saveSummary),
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
                      labelText: 'Select Month',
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

            // Items section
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
                          'Summary Items',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        ElevatedButton.icon(
                          onPressed: _addNewItem,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Item'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Items
                    ..._items.asMap().entries.map((entry) {
                      final index = entry.key;
                      final item = entry.value;
                      return _buildItemCard(item, index);
                    }),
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
      items.add(DropdownMenuItem(value: monthString, child: Text(monthString)));
    }

    return items;
  }

  void _addNewItem() {
    setState(() {
      _items.add(
        SummaryItemData(
          onChanged: () => setState(() {}),
          onGetPreviousBalance: (size, color, type) =>
              _getPreviousBalance(size, color, type, _createdAt),
        ),
      );
    });
  }

  void _removeItem(int index) {
    if (_items.length > 1) {
      setState(() {
        _items[index].dispose();
        _items.removeAt(index);
      });
    }
  }

  Future<int> _getPreviousBalance(
    String size,
    String color,
    String type,
    DateTime createdAt,
  ) async {
    if (_selectedClient == null) return 0;

    final dataProvider = Provider.of<DataProvider>(context, listen: false);

    return await dataProvider.getPreviousMonthClosingBalance(
      _selectedClient!.id,
      _selectedMonth,
      size,
      color,
      type,
      createdAt,
    );
  }

  Widget _buildItemCard(SummaryItemData item, int index) {
  return Shortcuts(
    shortcuts: <LogicalKeySet, Intent>{
      LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyR): const AddRowIntent(),
    },
    child: Actions(
      actions: <Type, Action<Intent>>{
        AddRowIntent: AddRowAction(() => item.addNewRow()),
      },
      child: Focus(
        autofocus: true,
        child: Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Item header
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Item ${index + 1}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: _items.length > 1 ? () => _removeItem(index) : null,
                      tooltip: 'Remove item',
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Item details
                Consumer<DataProvider>(
                  builder: (context, dataProvider, child) {
                    return Row(
                      children: [
                        Expanded(
                          child: DropdownSearch<String>(
                            selectedItem: item.sizeController.text.isEmpty
                                ? null
                                : item.sizeController.text,
                            items: dataProvider.sizes.map((s) => s.name).toList(),
                            dropdownDecoratorProps: const DropDownDecoratorProps(
                              dropdownSearchDecoration: InputDecoration(
                                labelText: 'Size',
                              ),
                            ),
                            onChanged: (value) {
                              if (value != null) {
                                item.sizeController.text = value;
                                item.updatePreviousBalance();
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
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: item.colorController.text.isEmpty ? null : item.colorController.text,
                            decoration: const InputDecoration(labelText: 'Color'),
                            items: dataProvider.colors.map((color) {
                              return DropdownMenuItem<String>(
                                value: color.name,
                                child: Text(color.name),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                item.colorController.text = value;
                                item.updatePreviousBalance();
                              }
                            },
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: item.typeController.text.isEmpty ? null : item.typeController.text,
                            decoration: const InputDecoration(labelText: 'Type'),
                            items: dataProvider.types.map((type) {
                              return DropdownMenuItem<String>(
                                value: type.name,
                                child: Text(type.name),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                item.typeController.text = value;
                                item.updatePreviousBalance();
                              }
                            },
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),

                // Opening balance
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => item.addNewRow(),
                      label: const Text('Add Row (Ctrl + R)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Transactions table
                _buildItemTable(item),

                const SizedBox(height: 16),

                // Totals
                _buildItemTotals(item),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}


  Widget _buildItemTable(SummaryItemData item) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          // Table header
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
                topRight: Radius.circular(8),
              ),
            ),
            child: const Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    'Day of Month',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'T.Roll',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Ch.#',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Rec Pcs',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Del Pcs',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Balance',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(width: 48), // For delete button
              ],
            ),
          ),

          // Table rows
          ...item.rows.asMap().entries.map((entry) {
            final index = entry.key;
            final row = entry.value;
            return _buildTableRow(item, row, index);
          }),
        ],
      ),
    );
  }

  Widget _buildItemTotals(SummaryItemData item) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Received:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                item.totalReceived.toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Delivered:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                item.totalDelivered.toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Closing Balance:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              Text(
                item.closingBalance.toString(),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.black,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTableRow(SummaryItemData item, SummaryRowData row, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: row.dateController,
              decoration: const InputDecoration(hintText: 'Day of Month', isDense: true),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Required';
                }
                final day = int.tryParse(value);
                if (day == null || day < 1 || day > 31) {
                  return 'Invalid day';
                }
                return null;
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: row.tRollController,
              decoration: const InputDecoration(
                hintText: 'T.Roll',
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
              controller: row.chNumberController,
              decoration: const InputDecoration(
                hintText: 'Ch.#',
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
              controller: row.recPcsController,
              decoration: const InputDecoration(hintText: '0', isDense: true),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (value) => item.updateBalance(row),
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
              controller: row.delPcsController,
              decoration: const InputDecoration(hintText: '0', isDense: true),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (value) => item.updateBalance(row),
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
              controller: row.balanceController,
              decoration: const InputDecoration(hintText: '0', isDense: true),
              readOnly: true,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.blue.shade700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 40,
            child: IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: item.rows.length > 1
                  ? () => item.removeRow(index)
                  : null,
              tooltip: 'Remove row',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveSummary() async {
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

      // Create summary items
      final summaryItems = <SummaryItem>[];

      for (final itemData in _items) {
        // Create summary rows for this item
        final summaryRows = itemData.rows.map((row) {
          // Format date as DD/MM/YYYY using selected month
          final day = row.dateController.text.trim().padLeft(2, '0');
          final selectedDate = DateFormat('MMMM yyyy').parse(_selectedMonth);
          final formattedDate =
              '$day/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}';

          return SummaryRow(
            date: formattedDate,
            tRoll: row.tRollController.text.trim(),
            chNumber: row.chNumberController.text.trim(),
            recPcs: int.tryParse(row.recPcsController.text) ?? 0,
            delPcs: int.tryParse(row.delPcsController.text) ?? 0,
            balance: int.tryParse(row.balanceController.text) ?? 0,
          );
        }).toList();

        // Create summary item
        final summaryItem = SummaryItem(
          id: const Uuid().v4(),
          size: itemData.sizeController.text.trim(),
          color: itemData.colorController.text.trim(),
          type: itemData.typeController.text.trim(),
          rows: summaryRows,
          openingBalance: itemData.openingBalance,
          totalReceived: itemData.totalReceived,
          totalDelivered: itemData.totalDelivered,
          closingBalance: itemData.closingBalance,
        );

        summaryItems.add(summaryItem);
      }

      // Create summary
      final summary = Summary(
        id: const Uuid().v4(),
        clientId: _selectedClient!.id,
        month: _selectedMonth,
        items: summaryItems,
        createdAt: DateTime.now(),
      );

      final success = await dataProvider.addSummary(summary);

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text(
                  'Summary for ${_selectedClient!.name} saved successfully!',
                ),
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
            content: Text(
              dataProvider.errorMessage ?? 'Failed to save summary',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

class SummaryItemData {
  final TextEditingController sizeController = TextEditingController();
  final TextEditingController colorController = TextEditingController();
  final TextEditingController typeController = TextEditingController();
  final TextEditingController openingBalanceController = TextEditingController(
    text: '0',
  );

  final VoidCallback onChanged;
  final Future<int> Function(String size, String color, String type)
  onGetPreviousBalance;

  List<SummaryRowData> rows = [];

  int get openingBalance => int.tryParse(openingBalanceController.text) ?? 0;
  int get totalReceived => rows.fold(
    0,
    (sum, row) => sum + (int.tryParse(row.recPcsController.text) ?? 0),
  );
  int get totalDelivered => rows.fold(
    0,
    (sum, row) => sum + (int.tryParse(row.delPcsController.text) ?? 0),
  );
  int get closingBalance {
    // Closing balance = opening balance + total received - total delivered
    return openingBalance + totalReceived - totalDelivered;
  }

  SummaryItemData({
    required this.onChanged,
    required this.onGetPreviousBalance,
  }) {
    addNewRow();
    // Initialize with opening balance calculation
    _calculateRunningBalances();
  }

  void addNewRow() {
    rows.add(SummaryRowData());
    _calculateRunningBalances();
    onChanged();
  }

  void removeRow(int index) {
    if (rows.length > 1) {
      rows[index].dispose();
      rows.removeAt(index);
      _calculateRunningBalances();
      onChanged();
    }
  }

  void updateBalance(SummaryRowData row) {
    _calculateRunningBalances();
    onChanged();
  }

  void _calculateRunningBalances() {
    int runningBalance = openingBalance;

    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      final recPcs = int.tryParse(row.recPcsController.text) ?? 0;
      final delPcs = int.tryParse(row.delPcsController.text) ?? 0;

      // Calculate running balance: previous balance + received - delivered
      runningBalance = runningBalance + recPcs - delPcs;
      row.balanceController.text = runningBalance.toString();
    }
  }

  Future<void> updatePreviousBalance() async {
    if (sizeController.text.isNotEmpty &&
        colorController.text.isNotEmpty &&
        typeController.text.isNotEmpty) {
      final previousBalance = await onGetPreviousBalance(
        sizeController.text.trim(),
        colorController.text.trim(),
        typeController.text.trim(),
      );
      openingBalanceController.text = previousBalance.toString();
      _calculateRunningBalances();
      onChanged();
    }
  }

  void dispose() {
    sizeController.dispose();
    colorController.dispose();
    typeController.dispose();
    openingBalanceController.dispose();
    for (var row in rows) {
      row.dispose();
    }
  }
}

class SummaryRowData {
  final TextEditingController dateController = TextEditingController();
  final TextEditingController tRollController = TextEditingController();
  final TextEditingController chNumberController = TextEditingController();
  final TextEditingController recPcsController = TextEditingController();
  final TextEditingController delPcsController = TextEditingController();
  final TextEditingController balanceController = TextEditingController(
    text: '0',
  );

  void dispose() {
    dateController.dispose();
    tRollController.dispose();
    chNumberController.dispose();
    recPcsController.dispose();
    delPcsController.dispose();
    balanceController.dispose();
  }
}
class AddRowIntent extends Intent {
  const AddRowIntent();
}

class AddRowAction extends Action<AddRowIntent> {
  final VoidCallback onAdd;

  AddRowAction(this.onAdd);

  @override
  void invoke(AddRowIntent intent) => onAdd();
}

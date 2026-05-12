import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/t_account.dart';
import '../providers/data_provider.dart';
import 'income_statement_screen.dart';
import '../services/firestore_service.dart';

class TAccountsScreen extends StatefulWidget {
  const TAccountsScreen({super.key});

  @override
  State<TAccountsScreen> createState() => _TAccountsScreenState();
}

class _TAccountsScreenState extends State<TAccountsScreen> {
  List<TAccountHead> _heads = [];
  String? _selectedMonth;
  bool _isLoading = false;
  
  // Predefined account heads with their common line items
  final Map<String, List<TAccountLineItem>> _predefinedAccountItems = {
    'Rent': [
      TAccountLineItem(description: 'Factory Rent', type: 'Dr', amount: 0.0),
    ],
    'Utilities': [
      TAccountLineItem(description: 'K Electric Bill', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Gas Bill', type: 'Dr', amount: 0.0),
    ],
    'Labour': [
      TAccountLineItem(description: 'Contractor', type: 'Dr', amount: 0.0),
    ],
    'Travel': [
      TAccountLineItem(description: 'Diesel Bill', type: 'Dr', amount: 0.0),
    ],
    'Telecommunication': [
      TAccountLineItem(description: 'Mobile Bills', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Internet', type: 'Dr', amount: 0.0),
    ],
    'Income Tax': [
      TAccountLineItem(description: 'Fbr Challan', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Wakeel Salary', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Umair Bhai Extra Inv', type: 'Dr', amount: 0.0),
    ],
    'Salaries & Wages': [
      TAccountLineItem(description: 'Driver Loader Salary', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Munshis Salary', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Chokidar/Cleaner', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Shahid Bhai', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Shehroze', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Arif Boiler', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Khaliq Commision', type: 'Dr', amount: 0.0),
    ],
    'Company Expenses': [
      TAccountLineItem(description: 'Ashfaq Bhai', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Shehroze', type: 'Dr', amount: 0.0),
    ],
    'Reimbursement': [
      TAccountLineItem(description: 'Employee Reimbursement', type: 'Dr', amount: 0.0),
    ],
    'Other Exp 2': [
      TAccountLineItem(description: 'Miscellaneous Expenses', type: 'Dr', amount: 0.0),
    ],
    'COGS': [
      TAccountLineItem(description: 'Hydrogen', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Caustic', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Softner Anwer', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Silicon Anwer', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Leco Pc', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Bleech', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Acid', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Leco Powder', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Neel', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Softner Ba', type: 'Dr', amount: 0.0),
    ],
    'Maintenance': [
      TAccountLineItem(description: 'Boring Qadir', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Naveed', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Murtaza Electrician', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Aman/Taha Dhaga', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Arif Boiler', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Shafiq', type: 'Dr', amount: 0.0),
    ],
    'Other Revenue': [
      TAccountLineItem(description: 'Non GST', type: 'Cr', amount: 0.0),
    ],
    'Transport Maintenance': [
      TAccountLineItem(description: 'Vehicle Maintenance', type: 'Dr', amount: 0.0),
      TAccountLineItem(description: 'Tire Replacement', type: 'Dr', amount: 0.0),
    ],
    'Reimburstment': [
      TAccountLineItem(description: 'Travel Reimbursement', type: 'Dr', amount: 0.0),
    ],
  };

  final List<String> _predefinedAccountHeads = [
    'Rent',
    'Utilities',
    'Labour',
    'Travel',
    'Telecommunication',
    'Income Tax',
    'Salaries & Wages',
    'Company Expenses',
    'Reimbursement',
    'Other Exp 2',
    'COGS',
    'Maintenance',
    'Other Revenue',
    'Transport Maintenance',
    'Reimburstment',
  ];

  @override
  void initState() {
    super.initState();
    _selectedMonth = DateFormat('MMMM yyyy').format(DateTime.now());
    _loadTAccount();
  }

  bool _hasEmptyHead() {
    return _heads.any((head) => head.name.trim().isEmpty);
  }

  Future<void> _loadTAccount() async {
    if (_selectedMonth == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final dataProvider = Provider.of<DataProvider>(context, listen: false);
      await dataProvider.loadTAccount(_selectedMonth!);

      if (dataProvider.currentTAccount != null) {
        setState(() {
          _heads = List.from(dataProvider.currentTAccount!.heads);
        });
      } else {
        setState(() {
          _heads = [];
        });
      }

      await _loadRevenueData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load T-Account: $e')));
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadRevenueData() async {
    if (_selectedMonth == null) return;

    try {
      final firestoreService = FirestoreService();
      final clients = await firestoreService.getClients();
      double totalRevenue = 0.0;

      for (var client in clients) {
        final allInvoices = await firestoreService.getAllInvoices(client.id);
        final monthInvoices = allInvoices
            .where((invoice) => invoice.month == _selectedMonth)
            .toList();

        for (var invoice in monthInvoices) {
          totalRevenue += invoice.grandTotal;
        }
      }

      setState(() {
        _heads.removeWhere((h) => h.name == 'Generated Revenue');
        _heads.add(
          TAccountHead(
            name: 'Generated Revenue',
            category: 'revenue',
            lineItems: [
              TAccountLineItem(
                description: 'Monthly Sales Revenue',
                type: 'Cr',
                amount: totalRevenue,
              ),
            ],
            subtotal: totalRevenue,
          ),
        );
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load revenue data: $e')),
        );
      }
    }
  }

  Future<void> _saveTAccount() async {
    if (_selectedMonth == null) return;

    if (_hasEmptyHead()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot save: One or more account heads are empty.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final updatedHeads = _heads.map((head) {
        return TAccountHead(
          name: head.name,
          category: head.category,
          lineItems: head.lineItems,
          subtotal: _calculateSubtotal(head),
        );
      }).toList();

      final tAccount = TAccount(
        id: 'taccount_$_selectedMonth',
        month: _selectedMonth!,
        heads: updatedHeads,
        totalExpenses: totalExpenses,
        totalRevenue: totalRevenue,
        createdAt: DateTime.now(),
      );

      final dataProvider = Provider.of<DataProvider>(context, listen: false);
      final success = await dataProvider.saveTAccount(tAccount);

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('T-Account saved successfully!')),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to save T-Account: ${dataProvider.errorMessage}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save T-Account: $e')));
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _generateIncomeStatement() async {
    if (_selectedMonth == null) return;

    if (_hasEmptyHead()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot generate: One or more account heads are empty.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    await _saveTAccount();

    try {
      final dataProvider = Provider.of<DataProvider>(context, listen: false);
      final success = await dataProvider.generateIncomeStatement(_selectedMonth!);

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Income Statement generated successfully!'),
          ),
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => IncomeStatementScreen(heads: _heads),
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to generate Income Statement: ${dataProvider.errorMessage}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to generate Income Statement: $e')),
        );
      }
    }
  }

  void _addHead() {
    setState(() {
      _heads.add(
        TAccountHead(
          name: '',
          category: 'expense',
          lineItems: [],
          subtotal: 0.0,
        ),
      );
    });
  }

  void _removeHead(int index) {
    if (_heads[index].name == 'Generated Revenue') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot remove auto-generated Revenue account'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }
    
    setState(() {
      _heads.removeAt(index);
    });
  }

  void _addLineItem(int headIndex) {
    setState(() {
      _heads[headIndex].lineItems.add(
        TAccountLineItem(description: '', type: 'Dr', amount: 0.0),
      );
    });
  }

  void _removeLineItem(int headIndex, int itemIndex) {
    setState(() {
      _heads[headIndex].lineItems.removeAt(itemIndex);
    });
  }

  void _updateHeadName(int index, String value) {
    if (value == 'Generated Revenue') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Generated Revenue is auto-populated and cannot be manually selected'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }
    
    setState(() {
      final previousHead = _heads[index];
      final newLineItems = _predefinedAccountItems[value] ?? [];
      
      final shouldAutoPopulate = previousHead.name.isEmpty || 
                                previousHead.lineItems.isEmpty ||
                                previousHead.lineItems.every((item) => item.description.isEmpty);
      
      _heads[index] = TAccountHead(
        name: value,
        category: previousHead.category,
        lineItems: shouldAutoPopulate ? List.from(newLineItems) : previousHead.lineItems,
        subtotal: previousHead.subtotal,
      );
    });
  }

  void _updateHeadCategory(int index, String? value) {
    if (value == null) return;
    setState(() {
      _heads[index] = TAccountHead(
        name: _heads[index].name,
        category: value,
        lineItems: _heads[index].lineItems,
        subtotal: _heads[index].subtotal,
      );
    });
  }

  void _updateLineItemDescription(int headIndex, int itemIndex, String value) {
    final item = _heads[headIndex].lineItems[itemIndex];
    setState(() {
      _heads[headIndex].lineItems[itemIndex] = TAccountLineItem(
        description: value,
        type: item.type,
        amount: item.amount,
      );
    });
  }

  void _updateLineItemType(int headIndex, int itemIndex, String? value) {
    if (value == null) return;
    final item = _heads[headIndex].lineItems[itemIndex];
    setState(() {
      _heads[headIndex].lineItems[itemIndex] = TAccountLineItem(
        description: item.description,
        type: value,
        amount: item.amount,
      );
    });
  }

  void _updateLineItemAmount(int headIndex, int itemIndex, String value) {
    final item = _heads[headIndex].lineItems[itemIndex];
    double amount = double.tryParse(value) ?? 0.0;
    setState(() {
      _heads[headIndex].lineItems[itemIndex] = TAccountLineItem(
        description: item.description,
        type: item.type,
        amount: amount,
      );
    });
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

    if (head.category == 'expense') {
      return totalDr - totalCr;
    } else {
      return totalCr - totalDr;
    }
  }

  double get totalExpenses {
    double total = 0.0;
    for (var head in _heads.where((h) => h.category == 'expense')) {
      double subtotal = _calculateSubtotal(head);
      if (subtotal > 0) {
        total += subtotal;
      }
    }
    return total;
  }

  double get totalRevenue {
    double total = 0.0;
    for (var head in _heads.where((h) => h.category == 'revenue')) {
      double subtotal = _calculateSubtotal(head);
      if (subtotal > 0) {
        total += subtotal;
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('T-Accounts'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _addHead,
            tooltip: 'Add Account Head',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _loadRevenueData,
            tooltip: 'Refresh Revenue Data',
          ),
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _isLoading ? null : _saveTAccount,
            tooltip: 'Save T-Account',
          ),
          IconButton(
            icon: const Icon(Icons.assessment),
            onPressed: _isLoading ? null : _generateIncomeStatement,
            tooltip: 'Generate Income Statement',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.brown.shade50,
              border: Border(bottom: BorderSide(color: Colors.brown.shade200)),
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
                        _loadTAccount();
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
          Expanded(
            child: _heads.isEmpty
                ? const Center(child: Text('No T-Account Heads. Tap + to add.'))
                : ListView.builder(
                    itemCount: _heads.length,
                    itemBuilder: (context, headIndex) {
                      final head = _heads[headIndex];
                      final subtotal = _calculateSubtotal(head);
                      return Card(
                        margin: const EdgeInsets.all(8),
                        child: ExpansionTile(
                          title: Row(
                            children: [
                              Expanded(
                                child: head.name == 'Generated Revenue'
                                    ? Text(
                                        'Generated Revenue (Auto)',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green.shade700,
                                        ),
                                      )
                                    : DropdownButtonFormField<String>(
                                        value: head.name.isEmpty ? null : head.name,
                                        decoration: const InputDecoration(
                                          labelText: 'Account Head Name',
                                        ),
                                        items: _predefinedAccountHeads.map((String value) {
                                          return DropdownMenuItem<String>(
                                            value: value,
                                            child: Text(value),
                                          );
                                        }).toList(),
                                        onChanged: (value) => _updateHeadName(headIndex, value ?? ''),
                                        validator: (value) => value == null ? 'Please select an account' : null,
                                      ),
                              ),
                              const SizedBox(width: 12),
                              head.name == 'Generated Revenue'
                                  ? const Chip(
                                      label: Text('Revenue'),
                                      backgroundColor: Colors.green,
                                      labelStyle: TextStyle(color: Colors.white),
                                    )
                                  : DropdownButton<String>(
                                      value: head.category,
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'expense',
                                          child: Text('Expense'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'revenue',
                                          child: Text('Revenue'),
                                        ),
                                      ],
                                      onChanged: (value) =>
                                          _updateHeadCategory(headIndex, value),
                                    ),
                              if (head.name != 'Generated Revenue')
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed: () => _removeHead(headIndex),
                                ),
                            ],
                          ),
                          children: [
                            if (head.name != 'Generated Revenue')
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                child: Text(
                                  'Pre-filled items for ${head.name}. You can modify amounts and add more items.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: head.lineItems.length,
                              itemBuilder: (context, itemIndex) {
                                final item = head.lineItems[itemIndex];
                                return ListTile(
                                  title: Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: TextFormField(
                                          initialValue: item.description,
                                          decoration: const InputDecoration(
                                            labelText: 'Description',
                                          ),
                                          onChanged: (value) =>
                                              _updateLineItemDescription(
                                                headIndex,
                                                itemIndex,
                                                value,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 1,
                                        child: DropdownButton<String>(
                                          value: item.type,
                                          items: const [
                                            DropdownMenuItem(
                                              value: 'Dr',
                                              child: Text('Dr'),
                                            ),
                                            DropdownMenuItem(
                                              value: 'Cr',
                                              child: Text('Cr'),
                                            ),
                                          ],
                                          onChanged: (value) =>
                                              _updateLineItemType(
                                                headIndex,
                                                itemIndex,
                                                value,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 2,
                                        child: TextFormField(
                                          initialValue: item.amount.toString(),
                                          decoration: const InputDecoration(
                                            labelText: 'Amount',
                                          ),
                                          keyboardType:
                                              const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                          onChanged: (value) =>
                                              _updateLineItemAmount(
                                                headIndex,
                                                itemIndex,
                                                value,
                                              ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete,
                                          color: Colors.red,
                                        ),
                                        onPressed: () => _removeLineItem(
                                          headIndex,
                                          itemIndex,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            if (head.name != 'Generated Revenue')
                              TextButton.icon(
                                onPressed: () => _addLineItem(headIndex),
                                icon: const Icon(Icons.add),
                                label: const Text('Add Additional Line Item'),
                              ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Text(
                                'Subtotal: \Rs.${subtotal.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: head.category == 'expense' 
                                      ? Colors.red 
                                      : Colors.green,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        color: Colors.brown.shade100,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Total Expenses: \Rs.${totalExpenses.toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
            ),
            Text(
              'Total Revenue: \Rs.${totalRevenue.toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
            ),
          ],
        ),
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
}
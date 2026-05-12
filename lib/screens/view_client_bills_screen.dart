import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/client.dart';
import '../models/bill.dart';
import '../services/firestore_service.dart';

class ViewClientBillsScreen extends StatefulWidget {
  final Client client;

  const ViewClientBillsScreen({super.key, required this.client});

  @override
  State<ViewClientBillsScreen> createState() => _ViewClientBillsScreenState();
}

class _ViewClientBillsScreenState extends State<ViewClientBillsScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  String? _selectedMonth;
  Bill? _selectedBill;
  List<Bill> _allBills = [];
  List<Bill> _currentMonthBills = [];

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAllBills();
    });
  }

  Future<void> _loadAllBills() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final bills = await _firestoreService.getBills(widget.client.id);
      setState(() {
        _allBills = bills;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load bills: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadBillData() async {
    if (_selectedMonth == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentMonthBills = [];
      _selectedBill = null;
    });

    try {
      // UPDATED: Get all bills for the selected month
      final bills = await _firestoreService.getBillsByMonth(
        widget.client.id,
        _selectedMonth!,
      );
      
      setState(() {
        _currentMonthBills = bills;
        // Select the first bill by default if available
        if (bills.isNotEmpty) {
          _selectedBill = bills.first;
        }
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load bills: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<String> _getAvailableMonths() {
    final months = _allBills.map((bill) => bill.month).toSet().toList();
    months.sort((a, b) {
      // Sort by date (newest first)
      final dateA = DateFormat('MMMM yyyy').parse(a);
      final dateB = DateFormat('MMMM yyyy').parse(b);
      return dateB.compareTo(dateA);
    });
    return months;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.client.name} - Bills'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildSelectionPanel(),
          Expanded(child: _buildBillContent()),
        ],
      ),
    );
  }

  Widget _buildSelectionPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Client Info
          Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.black,
                child: Text(
                  widget.client.name.isNotEmpty
                      ? widget.client.name[0].toUpperCase()
                      : 'C',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.client.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Client Bills',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Month Selection
          Row(
            children: [
              const Text(
                'Select Month:',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedMonth,
                      hint: const Text('Select a month to view bills'),
                      isExpanded: true,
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
                          _loadBillData();
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Bill Selection (only show if multiple bills exist for the month)
          if (_currentMonthBills.length > 1) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  'Select Bill:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Bill>(
                        value: _selectedBill,
                        hint: const Text('Select a bill to view'),
                        isExpanded: true,
                        items: _currentMonthBills.map((bill) {
                          return DropdownMenuItem<Bill>(
                            value: bill,
                            child: Text(
                              '${bill.billNumber} - Rs. ${bill.total.toStringAsFixed(2)}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          );
                        }).toList(),
                        onChanged: (bill) {
                          setState(() {
                            _selectedBill = bill;
                          });
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBillContent() {
    if (_selectedMonth == null) {
      return _buildEmptyState();
    }

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.black),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error, size: 48, color: Colors.red.shade600),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: TextStyle(fontSize: 14, color: Colors.red.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadBillData,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }

    if (_currentMonthBills.isEmpty) {
      return _buildNoDataState('No bills found for $_selectedMonth');
    }

    return _selectedBill != null
        ? _buildBillReport(_selectedBill!)
        : _buildNoDataState('Please select a bill to view');
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Select a month to view bills',
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          if (_getAvailableMonths().isNotEmpty)
            Text(
              'Available months: ${_getAvailableMonths().join(", ")}',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }

  Widget _buildNoDataState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.info_outline, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBillReport(Bill bill) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.black, width: 2),
        ),
        child: Column(
          children: [
            _buildReportHeader('BILL', billCount: _currentMonthBills.length),
            _buildClientInfo(bill.clientId, bill.month, bill.billNumber),
            _buildBillTable(bill),
          ],
        ),
      ),
    );
  }

  Widget _buildReportHeader(String title, {int? billCount}) {
    String countText = billCount != null && billCount > 1 
        ? ' ($billCount bills)' 
        : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(color: Colors.black),
      child: Column(
        children: [
          const Text(
            'TWINTEX INDUSTRY',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$title$countText',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          if (_selectedBill != null && _currentMonthBills.length > 1) ...[
            const SizedBox(height: 4),
            Text(
              'Bill: ${_selectedBill!.billNumber}',
              style: const TextStyle(
                fontSize: 14,
                color: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClientInfo(String clientId, String month, String billNumber) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        border: const Border(bottom: BorderSide(color: Colors.black)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CLIENT:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      widget.client.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'MONTH:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    month,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'BILL NUMBER:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      billNumber,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBillTable(Bill bill) {
    final currencyFormat = NumberFormat.currency(
      symbol: '',
      decimalDigits: 2,
    );

    return Table(
      border: TableBorder.all(color: Colors.black, width: 1),
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(1),
        2: FlexColumnWidth(1),
        3: FlexColumnWidth(2),
        4: FlexColumnWidth(2),
      },
      children: [
        // Table Header
        TableRow(
          decoration: const BoxDecoration(color: Colors.black),
          children: [
            _buildTableCell('SIZE/QUALITY', isHeader: true),
            _buildTableCell('PCS', isHeader: true),
            _buildTableCell('LBS', isHeader: true),
            _buildTableCell('RATE', isHeader: true),
            _buildTableCell('AMOUNT', isHeader: true),
          ],
        ),
        // Table Rows
        ...bill.rows.asMap().entries.map((entry) {
          final index = entry.key;
          final row = entry.value;
          
          // Build description combining size, color and type
          String description = row.size;
          if (row.color != null && row.color!.isNotEmpty) {
            description += ' ${row.color}';
          }
          if (row.type != null && row.type!.isNotEmpty) {
            description += ' (${row.type})';
          }
          
          return TableRow(
            decoration: BoxDecoration(
              color: index % 2 == 0 ? Colors.white : Colors.grey.shade100,
            ),
            children: [
              _buildTableCell(description),
              _buildTableCell(row.pcs.toString()),
              _buildTableCell(row.lbs.toStringAsFixed(2)),
              _buildTableCell(currencyFormat.format(row.rate)),
              _buildTableCell(currencyFormat.format(row.amount)),
            ],
          );
        }),
        // Subtotal Row
        TableRow(
          decoration: BoxDecoration(color: Colors.grey.shade200),
          children: [
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('SUBTOTAL', isHeader: true, isBlack: false),
            _buildTableCell(
              currencyFormat.format(bill.subtotal),
              isHeader: true,
              isBlack: false,
            ),
          ],
        ),
        // GST Row
        TableRow(
          decoration: BoxDecoration(color: Colors.grey.shade200),
          children: [
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('GST (18%)', isHeader: true, isBlack: false),
            _buildTableCell(currencyFormat.format(bill.gst), isHeader: true, isBlack: false),
          ],
        ),
        // Total Row
        TableRow(
          decoration: const BoxDecoration(color: Colors.black),
          children: [
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('TOTAL', isHeader: true),
            _buildTableCell(currencyFormat.format(bill.total), isHeader: true),
          ],
        ),
      ],
    );
  }

  Widget _buildTableCell(
    String text, {
    bool isHeader = false,
    bool isBlack = true,
    bool isBold = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        style: TextStyle(
          color: isHeader
              ? (isBlack ? Colors.white : Colors.black)
              : Colors.black,
          fontWeight: isHeader || isBold ? FontWeight.bold : FontWeight.normal,
          fontSize: isHeader ? 12 : 11,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
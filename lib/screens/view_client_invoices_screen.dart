import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/client.dart';
import '../models/invoice.dart';
import '../services/firestore_service.dart';

class ViewClientInvoicesScreen extends StatefulWidget {
  final Client client;

  const ViewClientInvoicesScreen({super.key, required this.client});

  @override
  State<ViewClientInvoicesScreen> createState() =>
      _ViewClientInvoicesScreenState();
}

class _ViewClientInvoicesScreenState extends State<ViewClientInvoicesScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  String? _selectedMonth;
  List<Invoice> _currentMonthInvoices = [];
  List<Invoice> _allInvoices = [];

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAllInvoices();
    });
  }

  Future<void> _loadAllInvoices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final invoices = await _firestoreService.getAllInvoices(widget.client.id);
      setState(() {
        _allInvoices = invoices;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load invoices: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadInvoiceData() async {
    if (_selectedMonth == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentMonthInvoices = [];
    });

    try {
      final allInvoices = await _firestoreService.getAllInvoices(
        widget.client.id,
      );
      final monthInvoices = allInvoices
          .where((invoice) => invoice.month == _selectedMonth)
          .toList();
      setState(() {
        _currentMonthInvoices = monthInvoices;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load invoices: $e';
        _isLoading = false;
      });
    }
  }

  List<String> _getAvailableMonths() {
    final months = _allInvoices
        .map((invoice) => invoice.month)
        .toSet()
        .toList();
    months.sort();
    return months;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.client.name} - Invoices'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildSelectionPanel(),
          Expanded(child: _buildInvoiceContent()),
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
                      'Client Invoices',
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
                      hint: const Text('Select a month to view invoices'),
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
                          _loadInvoiceData();
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceContent() {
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
              onPressed: _loadInvoiceData,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }

    return _currentMonthInvoices.isNotEmpty
        ? _buildInvoicesReport(_currentMonthInvoices)
        : _buildNoDataState('No invoices found for this month');
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.description, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Select a month to view invoices',
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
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

  Widget _buildInvoicesReport(List<Invoice> invoices) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.black, width: 2),
        ),
        child: Column(
          children: [
            _buildReportHeader('INVOICES'),
            _buildClientInfo(invoices.first.clientId, invoices.first.month),
            _buildInvoicesSummaryTable(invoices),
          ],
        ),
      ),
    );
  }

  Widget _buildReportHeader(String title) {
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
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClientInfo(String clientId, String month) {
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
        ],
      ),
    );
  }

  Widget _buildInvoicesSummaryTable(List<Invoice> invoices) {
    final currencyFormat = NumberFormat.currency(
      symbol: 'Rs. ',
      decimalDigits: 2,
    );
    double totalAmount = invoices.fold(
      0,
      (sum, invoice) => sum + invoice.grandTotal,
    );

    return Table(
      border: TableBorder.all(color: Colors.black, width: 1),
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(2),
        3: FlexColumnWidth(2),
        4: FlexColumnWidth(2),
      },
      children: [
        // Table Header
        TableRow(
          decoration: const BoxDecoration(color: Colors.black),
          children: [
            _buildTableCell('INVOICE NO.', isHeader: true),
            _buildTableCell('DATE', isHeader: true),
            _buildTableCell('SUBTOTAL', isHeader: true),
            _buildTableCell('GST', isHeader: true),
            _buildTableCell('GRAND TOTAL', isHeader: true),
          ],
        ),
        // Table Rows
        ...invoices.asMap().entries.map((entry) {
          final index = entry.key;
          final invoice = entry.value;
          return TableRow(
            decoration: BoxDecoration(
              color: index % 2 == 0 ? Colors.white : Colors.grey.shade100,
            ),
            children: [
              _buildClickableInvoiceCell(invoice),
              _buildTableCell(
                DateFormat('dd/MM/yyyy').format(invoice.date)
              ),
              _buildTableCell(currencyFormat.format(invoice.subtotal)),
              _buildTableCell(currencyFormat.format(invoice.totalGst)),
              _buildTableCell(currencyFormat.format(invoice.grandTotal)),
            ],
          );
        }),
        // Total Row
        TableRow(
          decoration: const BoxDecoration(color: Colors.black),
          children: [
            _buildTableCell('TOTAL', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell(currencyFormat.format(totalAmount), isHeader: true),
          ],
        ),
      ],
    );
  }

  Widget _buildClickableInvoiceCell(Invoice invoice) {
    return Container(
      padding: const EdgeInsets.all(8),
      child: GestureDetector(
        onTap: () => _showInvoiceDetailDialog(invoice),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color.fromARGB(255, 255, 255, 255),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                invoice.invoiceNumber,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade700,
                  fontSize: 14,
                  decoration: TextDecoration.underline,
                ),
              ),
            ],
          ),
        ),
      ),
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

  void _showInvoiceDetailDialog(Invoice invoice) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: MediaQuery.of(context).size.height * 0.8,
            child: Column(
              children: [
                // Header with close button
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(6),
                      topRight: Radius.circular(6),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'INVOICE DETAILS',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                // Invoice content
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: _buildDetailedInvoiceView(invoice),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailedInvoiceView(Invoice invoice) {
    final currencyFormat = NumberFormat.currency(
      symbol: 'Rs. ',
      decimalDigits: 2,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Invoice Header
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            border: Border.all(color: Colors.black),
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
                          'INVOICE NUMBER:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          invoice.invoiceNumber,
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
                        'DATE:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        DateFormat('dd/MM/yyyy').format(invoice.date),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Invoice Items Table
        Table(
          border: TableBorder.all(color: Colors.black, width: 1),
          columnWidths: const {
            0: FlexColumnWidth(1),
            1: FlexColumnWidth(1),
            2: FlexColumnWidth(3),
            3: FlexColumnWidth(1),
            4: FlexColumnWidth(1),
            5: FlexColumnWidth(1),
            6: FlexColumnWidth(1),
          },
          children: [
            // Table Header
            TableRow(
              decoration: const BoxDecoration(color: Colors.black),
              children: [
                _buildTableCell('KG', isHeader: true),
                _buildTableCell('LBS', isHeader: true),
                _buildTableCell('DESCRIPTION', isHeader: true),
                _buildTableCell('RATE', isHeader: true),
                _buildTableCell('EXCL TAX', isHeader: true),
                _buildTableCell('GST', isHeader: true),
                _buildTableCell('TOTAL', isHeader: true),
              ],
            ),
            // Table Rows
            ...invoice.rows.asMap().entries.map((entry) {
              final index = entry.key;
              final row = entry.value;
              return TableRow(
                decoration: BoxDecoration(
                  color: index % 2 == 0 ? Colors.white : Colors.grey.shade100,
                ),
                children: [
                  _buildTableCell(row.kg.toStringAsFixed(2)),
                  _buildTableCell(row.lbs.toStringAsFixed(2)),
                  _buildTableCell(row.description),
                  _buildTableCell(currencyFormat.format(row.rate)),
                  _buildTableCell(currencyFormat.format(row.exclTax)),
                  _buildTableCell(currencyFormat.format(row.gst)),
                  _buildTableCell(currencyFormat.format(row.total)),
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
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('SUBTOTAL', isHeader: true, isBlack: false),
                _buildTableCell(
                  currencyFormat.format(invoice.subtotal),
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
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('TOTAL GST', isHeader: true, isBlack: false),
                _buildTableCell(
                  currencyFormat.format(invoice.totalGst),
                  isHeader: true,
                  isBlack: false,
                ),
              ],
            ),
            // Grand Total Row
            TableRow(
              decoration: const BoxDecoration(color: Colors.black),
              children: [
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('GRAND TOTAL', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell(
                  currencyFormat.format(invoice.grandTotal),
                  isHeader: true,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

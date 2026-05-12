import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/client.dart';
import '../models/summary.dart';
import '../models/bill.dart';
import '../models/invoice.dart';
import '../providers/data_provider.dart';
import '../services/firestore_service.dart';

class ViewReportsScreen extends StatefulWidget {
  const ViewReportsScreen({super.key});

  @override
  State<ViewReportsScreen> createState() => _ViewReportsScreenState();
}

class _ViewReportsScreenState extends State<ViewReportsScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  Client? _selectedClient;
  String _selectedReportType = 'Summary';
  String? _selectedMonth;

  Summary? _currentSummary;
  List<Bill> _currentMonthBills = [];
  Bill? _selectedBill;
  List<Invoice> _currentMonthInvoices = [];

  bool _isLoading = false;
  String? _errorMessage;
  bool _showItemWiseView = true;

  List<Summary> _allSummaries = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DataProvider>(context, listen: false).loadClients();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('View Reports')),
      body: Column(
        children: [
          _buildSelectionPanel(),
          Expanded(child: _buildReportContent()),
        ],
      ),
    );
  }

  Widget _buildSelectionPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.black, width: 2)),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(color: Colors.black),
            child: const Text(
              'REPORT SELECTION',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Consumer<DataProvider>(
                  builder: (context, dataProvider, child) {
                    return DropdownButtonFormField<Client>(
                      value: _selectedClient,
                      decoration: const InputDecoration(
                        labelText: 'Select Client',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: dataProvider.clients.map((client) {
                        return DropdownMenuItem<Client>(
                          value: client,
                          child: Text(client.name),
                        );
                      }).toList(),
                      onChanged: (client) {
                        setState(() {
                          _selectedClient = client;
                          _clearCurrentData();
                        });
                        _loadReportData();
                      },
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedReportType,
                  decoration: const InputDecoration(
                    labelText: 'Report Type',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Summary', child: Text('Summary')),
                    DropdownMenuItem(value: 'Bill', child: Text('Bill')),
                    DropdownMenuItem(value: 'Invoice', child: Text('Invoice')),
                  ],
                  onChanged: (type) {
                    setState(() {
                      _selectedReportType = type!;
                      _clearCurrentData();
                    });
                    _loadReportData();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedMonth,
                  decoration: const InputDecoration(
                    labelText: 'Month',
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
                      _clearCurrentData();
                    });
                    _loadReportData();
                  },
                ),
              ),
              const SizedBox(width: 12),
              if (_selectedReportType == 'Summary')
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        const Text(
                          'View:',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ToggleButtons(
                            isSelected: [_showItemWiseView, !_showItemWiseView],
                            onPressed: (index) {
                              setState(() {
                                _showItemWiseView = index == 0;
                              });
                            },
                            borderRadius: BorderRadius.circular(4),
                            selectedColor: Colors.white,
                            fillColor: Colors.black,
                            color: Colors.black,
                            constraints: const BoxConstraints(
                              minHeight: 36,
                              minWidth: 80,
                            ),
                            children: const [
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8),
                                child: Text('Item-wise'),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8),
                                child: Text('Summary-wise'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReportContent() {
    if (_selectedClient == null || _selectedMonth == null) {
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
              onPressed: _loadReportData,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }

    switch (_selectedReportType) {
      case 'Summary':
        return _currentSummary != null
            ? _buildSummaryReport(_currentSummary!)
            : _buildNoDataState('No summary found for this month');
      case 'Bill':
        return _currentMonthBills.isNotEmpty
            ? _buildBillsReport(_currentMonthBills)
            : _buildNoDataState('No bills found for this month');
      case 'Invoice':
        return _currentMonthInvoices.isNotEmpty
            ? _buildInvoicesReport(_currentMonthInvoices)
            : _buildNoDataState('No invoices found for this month');
      default:
        return _buildEmptyState();
    }
  }

  // DELETE HANDLERS
  Future<void> _confirmDeleteBill(Bill bill) async {
  final confirmed = await _showConfirmDialog("Delete this bill?");
  if (confirmed && mounted) {
    final success = await Provider.of<DataProvider>(context, listen: false)
        .deleteBill(bill.clientId, bill.id);  // Use bill.id instead of bill.month
    if (success) {
      setState(() {
        _currentMonthBills.removeWhere((b) => b.id == bill.id);
        // Update selected bill if we deleted the currently selected one
        if (_selectedBill?.id == bill.id) {
          _selectedBill = _currentMonthBills.isNotEmpty ? _currentMonthBills.first : null;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bill deleted successfully')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete bill')),
      );
    }
  }
}

  Future<void> _confirmDeleteInvoice(Invoice invoice) async {
    final confirmed = await _showConfirmDialog("Delete this invoice?");
    if (confirmed && mounted) {
      final success = await Provider.of<DataProvider>(context, listen: false)
          .deleteInvoice(invoice.clientId, invoice.id);
      if (success) {
        setState(() {
          _currentMonthInvoices.removeWhere((i) => i.id == invoice.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invoice deleted successfully')),
        );
      }
    }
  }

  Future<void> _confirmDeleteSummary(Summary summary) async {
    final confirmed = await _showConfirmDialog("Delete this summary?");
    if (confirmed && mounted) {
      final success = await Provider.of<DataProvider>(context, listen: false)
          .deleteSummary(summary.clientId, summary.id);
      if (success) {
        setState(() {
          _allSummaries.removeWhere((s) => s.id == summary.id);
          _currentSummary = _consolidateSummaries(_allSummaries);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Summary deleted successfully')),
        );
      }
    }
  }

  Future<bool> _showConfirmDialog(String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text("Confirm"),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(context, true),
                child: const Text("Delete", style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ) ??
        false;
  }

  // BILLS REPORT - UPDATED FOR MULTIPLE BILLS
  Widget _buildBillsReport(List<Bill> bills) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildReportHeader(
            'BILLS',
            billCount: bills.length,
            onBillSelected: _selectedBill != null ? _selectedBill! : null,
            onDelete: _selectedBill != null ? () => _confirmDeleteBill(_selectedBill!) : null,
          ),
          _buildClientInfo(_selectedClient!.id, _selectedMonth!),
          
          // Bill Selection Dropdown
          if (bills.length > 1)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: DropdownButtonFormField<Bill>(
                value: _selectedBill,
                decoration: const InputDecoration(
                  labelText: 'Select Bill to View',
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: bills.map((bill) {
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
          
          // Show selected bill or first bill
          if (_selectedBill != null || bills.isNotEmpty)
            _buildBillTable(_selectedBill ?? bills.first),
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
        3: FlexColumnWidth(1),
        4: FlexColumnWidth(2),
      },
      children: [
        // Table Header
        TableRow(
          decoration: const BoxDecoration(color: Colors.black),
          children: [
            _buildTableCell('SIZE', isHeader: true),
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
          return TableRow(
            decoration: BoxDecoration(
              color: index % 2 == 0 ? Colors.white : Colors.grey.shade100,
            ),
            children: [
              _buildTableCell(row.size),
              _buildTableCell(row.pcs.toString()),
              _buildTableCell(row.lbs.toStringAsFixed(2)),
              _buildTableCell(currencyFormat.format(row.rate)),
              _buildTableCell(currencyFormat.format(row.amount)),
            ],
          );
        }),
        // Subtotal Row
        TableRow(
          decoration: BoxDecoration(color: Colors.grey.shade300),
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
          decoration: BoxDecoration(color: Colors.grey.shade300),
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

  // UPDATED REPORT HEADER FOR BILLS
  Widget _buildReportHeader(
    String title, {
    VoidCallback? onDelete,
    int? summaryCount,
    int? billCount,
    Bill? onBillSelected,
    bool? showItemWise,
  }) {
    String viewMode = showItemWise != null 
        ? (showItemWise ? ' - Item-wise' : ' - Summary-wise')
        : '';
    
    String countText = '';
    if (summaryCount != null) {
      countText = ' ($summaryCount summaries)$viewMode';
    } else if (billCount != null) {
      countText = ' ($billCount bills)';
      if (onBillSelected != null) {
        countText += ' - ${onBillSelected.billNumber}';
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(color: Colors.black),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                const Text(
                  'TWINTEX INDUSTRY',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$title$countText',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          if (onDelete != null && title == "BILLS" && _selectedBill != null)
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }

  // REST OF THE METHODS REMAIN THE SAME (with minor adjustments)
  Widget _buildSummaryReport(Summary summary) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildReportHeader(
            'SUMMARY',
            summaryCount: _allSummaries.length,
            showItemWise: _showItemWiseView,
          ),
          _buildClientInfo(summary.clientId, summary.month),
          _showItemWiseView
              ? _buildItemWiseView(summary)
              : _buildSummaryWiseView(),
        ],
      ),
    );
  }

  Widget _buildInvoicesReport(List<Invoice> invoices) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildReportHeader('INVOICES'),
          _buildClientInfo(invoices.first.clientId, invoices.first.month),
          _buildInvoicesSummaryTable(invoices),
        ],
      ),
    );
  }

  // UPDATED LOAD REPORT DATA METHOD
  Future<void> _loadReportData() async {
    if (_selectedClient == null || _selectedMonth == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      switch (_selectedReportType) {
        case 'Summary':
          final rawSummaries = await _firestoreService.getSummariesByMonth(
            _selectedClient!.id,
            _selectedMonth!,
          );

          final enrichedSummaries = await Future.wait(
            rawSummaries.map(
              (summary) => enrichSummaryWithOpeningBalances(
                summary,
                _firestoreService.getPreviousMonthClosingBalance,
              ),
            ),
          );

          _allSummaries = enrichedSummaries;
          _currentSummary = _consolidateSummaries(enrichedSummaries);
          break;

        case 'Bill':
          // UPDATED: Get all bills for the month
          final bills = await _firestoreService.getBillsByMonth(
            _selectedClient!.id,
            _selectedMonth!,
          );
          _currentMonthBills = bills;
          // Select the first bill by default
          if (bills.isNotEmpty) {
            _selectedBill = bills.first;
          }
          break;

        case 'Invoice':
          final allInvoices = await _firestoreService.getAllInvoices(
            _selectedClient!.id,
          );
          final monthInvoices = allInvoices
              .where((invoice) => invoice.month == _selectedMonth)
              .toList();
          _currentMonthInvoices = monthInvoices;
          break;
      }
    } catch (e) {
      _errorMessage = 'Failed to load report: $e';
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _clearCurrentData() {
    _currentSummary = null;
    _currentMonthBills = [];
    _selectedBill = null;
    _currentMonthInvoices = [];
    _errorMessage = null;
    _allSummaries = [];
  }

  // REST OF THE METHODS REMAIN UNCHANGED...
  // _buildEmptyState, _buildNoDataState, _getAvailableMonths, 
  // _buildClientInfo, _buildSummaryOverviewTable, _buildItemDetailTable,
  // _buildSummaryWiseView, _buildIndividualSummaryCard, _buildIndividualSummaryTable,
  // _buildInvoicesSummaryTable, _buildClickableInvoiceCell, _showInvoiceDetailDialog,
  // _buildDetailedInvoiceView, _buildTableCell, _getClientName, _consolidateSummaries

  // ... (Include all the remaining methods from your original code here)
  // They don't need changes for the bill functionality

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.description, size: 48, color: Colors.grey.shade600),
          const SizedBox(height: 12),
          Text(
            'Select client, report type, and month to view report',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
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
          Icon(Icons.inbox, size: 48, color: Colors.grey.shade600),
          const SizedBox(height: 12),
          Text(
            message,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
        ],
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

  Widget _buildClientInfo(String clientId, String month) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        border: const Border(bottom: BorderSide(color: Colors.black, width: 1)),
      ),
      child: Row(
        children: [
          const Text(
            'CLIENT: ',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 14,
            ),
          ),
          Text(
            _getClientName(clientId),
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.bold,
              fontSize: 16,
              decoration: TextDecoration.underline,
            ),
          ),
          const SizedBox(width: 20),
          const Text(
            'MONTH: ',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 14,
            ),
          ),
          Text(
            month,
            style: const TextStyle(color: Colors.black, fontSize: 14),
          ),
        ],
      ),
    );
  }

  String _getClientName(String clientId) {
    final dataProvider = Provider.of<DataProvider>(context, listen: false);
    final client = dataProvider.clients
        .where((c) => c.id == clientId)
        .firstOrNull;
    return client?.name ?? 'Unknown Client';
  }

  // ... (Include all other remaining methods)

  Widget _buildSummaryOverviewTable(Summary summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            color: Colors.black,
            border: Border(bottom: BorderSide(color: Colors.black)),
          ),
          child: const Text(
            'SUMMARY OVERVIEW',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        Table(
          border: TableBorder.all(color: Colors.black, width: 1),
          columnWidths: const {
            0: FlexColumnWidth(2),
            1: FlexColumnWidth(2),
            2: FlexColumnWidth(2),
            3: FlexColumnWidth(1.5),
            4: FlexColumnWidth(1.5),
            5: FlexColumnWidth(1.5),
            6: FlexColumnWidth(1.5),
          },
          children: [
            TableRow(
              decoration: BoxDecoration(color: Colors.grey.shade300),
              children: [
                _buildTableCell('SIZE', isHeader: true, isBlack: false),
                _buildTableCell('COLOR', isHeader: true, isBlack: false),
                _buildTableCell('TYPE', isHeader: true, isBlack: false),
                _buildTableCell('OPENING', isHeader: true, isBlack: false),
                _buildTableCell('RECEIVED', isHeader: true, isBlack: false),
                _buildTableCell('DELIVERED', isHeader: true, isBlack: false),
                _buildTableCell('CLOSING', isHeader: true, isBlack: false),
              ],
            ),
            ...summary.items.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;
              return TableRow(
                decoration: BoxDecoration(
                  color: index % 2 == 0 ? Colors.white : Colors.grey.shade100,
                ),
                children: [
                  _buildTableCell(item.size),
                  _buildTableCell(item.color),
                  _buildTableCell(item.type),
                  _buildTableCell('${item.openingBalance}', isBold: true),
                  _buildTableCell('${item.totalReceived}', isBold: true),
                  _buildTableCell('${item.totalDelivered}', isBold: true),
                  _buildTableCell('${item.closingBalance}', isBold: true),
                ],
              );
            }),
            TableRow(
              decoration: const BoxDecoration(color: Colors.black),
              children: [
                _buildTableCell('TOTAL', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell(
                  '${summary.items.fold(0, (sum, item) => sum + item.openingBalance)}',
                  isHeader: true,
                ),
                _buildTableCell(
                  '${summary.items.fold(0, (sum, item) => sum + item.totalReceived)}',
                  isHeader: true,
                ),
                _buildTableCell(
                  '${summary.items.fold(0, (sum, item) => sum + item.totalDelivered)}',
                  isHeader: true,
                ),
                _buildTableCell(
                  '${summary.items.fold(0, (sum, item) => sum + item.closingBalance)}',
                  isHeader: true,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildItemWiseView(Summary summary) {
    return Column(
      children: [
        _buildSummaryOverviewTable(summary),
        const SizedBox(height: 20),
        ...summary.items.map((item) => 
            _buildItemDetailTable(item, parentSummary: summary)),
      ],
    );
  }

  Widget _buildSummaryWiseView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        ..._allSummaries.asMap().entries.map((entry) {
          final index = entry.key;
          final individualSummary = entry.value;
          return _buildIndividualSummaryCard(individualSummary, index);
        }),
      ],
    );
  }

  Widget _buildIndividualSummaryCard(Summary summary, int index) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Summary ${index + 1}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      DateFormat('dd/MM/yyyy').format(summary.createdAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                      onPressed: () => _confirmDeleteSummary(summary),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildIndividualSummaryTable(summary),
          ],
        ),
      ),
    );
  }

  Widget _buildIndividualSummaryTable(Summary summary) {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade300, width: 1),
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(2),
        3: FlexColumnWidth(1.5),
        4: FlexColumnWidth(1.5),
        5: FlexColumnWidth(1.5),
        6: FlexColumnWidth(1.5),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(color: Colors.grey.shade200),
          children: [
            _buildTableCell('SIZE', isHeader: true, isBlack: false),
            _buildTableCell('COLOR', isHeader: true, isBlack: false),
            _buildTableCell('TYPE', isHeader: true, isBlack: false),
            _buildTableCell('OPENING', isHeader: true, isBlack: false),
            _buildTableCell('RECEIVED', isHeader: true, isBlack: false),
            _buildTableCell('DELIVERED', isHeader: true, isBlack: false),
            _buildTableCell('CLOSING', isHeader: true, isBlack: false),
          ],
        ),
        ...summary.items.map((item) {
          return TableRow(
            decoration: const BoxDecoration(color: Colors.white),
            children: [
              _buildTableCell(item.size),
              _buildTableCell(item.color),
              _buildTableCell(item.type),
              _buildTableCell('${item.openingBalance}'),
              _buildTableCell('${item.totalReceived}'),
              _buildTableCell('${item.totalDelivered}'),
              _buildTableCell('${item.closingBalance}'),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildItemDetailTable(SummaryItem item, {Summary? parentSummary}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const BoxDecoration(
            color: Colors.black,
            border: Border(bottom: BorderSide(color: Colors.black)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Size: ${item.size}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Color: ${item.color}  Type: ${item.type}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Table(
          border: TableBorder.all(color: Colors.black, width: 1),
          columnWidths: const {
            0: FlexColumnWidth(1.5),
            1: FlexColumnWidth(2),
            2: FlexColumnWidth(2),
            3: FlexColumnWidth(1.5),
            4: FlexColumnWidth(1.5),
            5: FlexColumnWidth(1.5),
          },
          children: [
            TableRow(
              decoration: BoxDecoration(color: Colors.grey.shade300),
              children: [
                _buildTableCell('Date', isHeader: true, isBlack: false),
                _buildTableCell('T.Roll', isHeader: true, isBlack: false),
                _buildTableCell('Ch.#', isHeader: true, isBlack: false),
                _buildTableCell('Rec. Pcs', isHeader: true, isBlack: false),
                _buildTableCell('Del. Pcs', isHeader: true, isBlack: false),
                _buildTableCell('Balance', isHeader: true, isBlack: false),
              ],
            ),
            TableRow(
              decoration: BoxDecoration(color: Colors.blue.shade50),
              children: [
                _buildTableCell('Opening Bal', isBold: true),
                _buildTableCell(''),
                _buildTableCell(''),
                _buildTableCell(''),
                _buildTableCell(''),
                _buildTableCell('${item.openingBalance}', isBold: true),
              ],
            ),
            ...item.rows.asMap().entries.map((entry) {
              final index = entry.key;
              final row = entry.value;
              return TableRow(
                decoration: BoxDecoration(
                  color: index % 2 == 0 ? Colors.white : Colors.grey.shade100,
                ),
                children: [
                  _buildTableCell(row.date),
                  _buildTableCell(row.tRoll),
                  _buildTableCell(row.chNumber),
                  _buildTableCell(row.recPcs > 0 ? '${row.recPcs}' : '-'),
                  _buildTableCell(row.delPcs > 0 ? '${row.delPcs}' : '-'),
                  _buildTableCell('${row.balance}'),
                ],
              );
            }),
            TableRow(
              decoration: BoxDecoration(color: Colors.green.shade50),
              children: [
                _buildTableCell('G.Total', isBold: true),
                _buildTableCell(''),
                _buildTableCell(''),
                _buildTableCell('${item.totalReceived}', isBold: true),
                _buildTableCell('${item.totalDelivered}', isBold: true),
                _buildTableCell('${item.closingBalance}', isBold: true),
              ],
            ),
            TableRow(
              decoration: BoxDecoration(color: Colors.orange.shade50),
              children: [
                _buildTableCell('Clos Bal:', isBold: true),
                _buildTableCell(''),
                _buildTableCell(''),
                _buildTableCell(''),
                _buildTableCell(''),
                _buildTableCell('${item.closingBalance}', isBold: true),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInvoicesSummaryTable(List<Invoice> invoices) {
    final currencyFormat = NumberFormat.currency(symbol: '', decimalDigits: 2);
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
        5: FlexColumnWidth(1),
      },
      children: [
        TableRow(
          decoration: const BoxDecoration(color: Colors.black),
          children: [
            _buildTableCell('INVOICE #', isHeader: true),
            _buildTableCell('DATE CREATED', isHeader: true),
            _buildTableCell('SUBTOTAL', isHeader: true),
            _buildTableCell('GST', isHeader: true),
            _buildTableCell('GRAND TOTAL', isHeader: true),
            _buildTableCell('ACTION', isHeader: true),
          ],
        ),
        ...invoices.map((invoice) {
          return TableRow(
            children: [
              _buildClickableInvoiceCell(invoice),
              _buildTableCell(DateFormat('dd/MM/yyyy').format(invoice.date)),
              _buildTableCell(currencyFormat.format(invoice.subtotal)),
              _buildTableCell(currencyFormat.format(invoice.totalGst)),
              _buildTableCell(currencyFormat.format(invoice.grandTotal)),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () => _confirmDeleteInvoice(invoice),
              ),
            ],
          );
        }),
        TableRow(
          decoration: const BoxDecoration(color: Colors.black),
          children: [
            _buildTableCell('TOTAL (${invoices.length} invoices)', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell('', isHeader: true),
            _buildTableCell(currencyFormat.format(totalAmount), isHeader: true),
            _buildTableCell('', isHeader: true),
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

  void _showInvoiceDetailDialog(Invoice invoice) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: MediaQuery.of(context).size.height * 0.9,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.black, width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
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
      symbol: '',
      decimalDigits: 2,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Colors.black,
            border: Border(bottom: BorderSide(color: Colors.black, width: 1)),
          ),
          child: const Column(
            children: [
              Text(
                'TWINTEX INDUSTRY',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'INVOICE DETAILS',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            border: const Border(
              bottom: BorderSide(color: Colors.black, width: 1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'CLIENT: ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    _getClientName(invoice.clientId),
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text(
                    'INVOICE NUMBER: ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    invoice.invoiceNumber,
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text(
                    'DATE: ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    DateFormat('dd/MM/yyyy').format(invoice.date),
                    style: const TextStyle(color: Colors.black, fontSize: 16),
                  ),
                  const SizedBox(width: 20),
                  const Text(
                    'MONTH: ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    invoice.month,
                    style: const TextStyle(color: Colors.black, fontSize: 16),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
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
            TableRow(
              decoration: const BoxDecoration(color: Colors.black),
              children: [
                _buildTableCell('KG', isHeader: true),
                _buildTableCell('LBS', isHeader: true),
                _buildTableCell('DESCRIPTION', isHeader: true),
                _buildTableCell('RATE', isHeader: true),
                _buildTableCell('EXCL TAX', isHeader: true),
                _buildTableCell('GST (18%)', isHeader: true),
                _buildTableCell('TOTAL', isHeader: true),
              ],
            ),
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
            TableRow(
              decoration: BoxDecoration(color: Colors.grey.shade300),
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
            TableRow(
              decoration: BoxDecoration(color: Colors.grey.shade300),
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
            TableRow(
              decoration: const BoxDecoration(color: Colors.black),
              children: [
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('', isHeader: true),
                _buildTableCell('GRAND TOTAL', isHeader: true),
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

  Summary? _consolidateSummaries(List<Summary> summaries) {
    if (summaries.isEmpty) return null;

    Map<String, List<SummaryItem>> groupedItems = {};

    for (final summary in summaries) {
      for (final item in summary.items) {
        final key = '${item.size}-${item.color}-${item.type}';
        if (!groupedItems.containsKey(key)) {
          groupedItems[key] = [];
        }
        groupedItems[key]!.add(item);
      }
    }

    List<SummaryItem> consolidatedItems = [];

    for (final entry in groupedItems.entries) {
      final items = entry.value;
      final firstItem = items.first;

      List<SummaryRow> allRows = [];
      for (final item in items) {
        allRows.addAll(item.rows);
      }

      allRows.sort((a, b) => a.date.compareTo(b.date));

      int openingBalance = items.first.openingBalance;
      int runningBalance = openingBalance;

      List<SummaryRow> correctedRows = [];
      for (final row in allRows) {
        runningBalance = runningBalance + row.recPcs - row.delPcs;
        correctedRows.add(
          SummaryRow(
            date: row.date,
            tRoll: row.tRoll,
            chNumber: row.chNumber,
            recPcs: row.recPcs,
            delPcs: row.delPcs,
            balance: runningBalance,
          ),
        );
      }

      int totalReceived = items.fold(
        0,
        (sum, item) => sum + item.totalReceived,
      );
      int totalDelivered = items.fold(
        0,
        (sum, item) => sum + item.totalDelivered,
      );
      int closingBalance = runningBalance;

      consolidatedItems.add(
        SummaryItem(
          id: firstItem.id,
          size: firstItem.size,
          color: firstItem.color,
          type: firstItem.type,
          openingBalance: openingBalance,
          totalReceived: totalReceived,
          totalDelivered: totalDelivered,
          closingBalance: closingBalance,
          rows: correctedRows,
        ),
      );
    }

    final firstSummary = summaries.first;
    return Summary(
      id: 'consolidated-${firstSummary.id}',
      clientId: firstSummary.clientId,
      month: firstSummary.month,
      createdAt: firstSummary.createdAt,
      items: consolidatedItems,
    );
  }
}
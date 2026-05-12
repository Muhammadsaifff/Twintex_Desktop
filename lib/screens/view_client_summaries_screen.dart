import 'package:flutter/material.dart';
import '../models/client.dart';
import '../models/summary.dart';
import '../services/firestore_service.dart';

class ViewClientSummariesScreen extends StatefulWidget {
  final Client client;

  const ViewClientSummariesScreen({super.key, required this.client});

  @override
  State<ViewClientSummariesScreen> createState() =>
      _ViewClientSummariesScreenState();
}

class _ViewClientSummariesScreenState extends State<ViewClientSummariesScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  String? _selectedMonth;
  List<Summary> _currentSummaries = [];
  List<Summary> _allSummaries = [];

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAllSummaries();
    });
  }

  Future<void> _loadAllSummaries() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final summaries = await _firestoreService.getSummaries(widget.client.id);
      setState(() {
        _allSummaries = summaries;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load summaries: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadSummaryData() async {
    if (_selectedMonth == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentSummaries = [];
    });

    try {
      final rawSummaries = await _firestoreService.getSummariesByMonth(
        widget.client.id,
        _selectedMonth!,
      );

      // Enrich summaries with correct opening balances
      final enrichedSummaries = await Future.wait(
        rawSummaries.map(
          (summary) => enrichSummaryWithOpeningBalances(
            summary,
            _firestoreService.getPreviousMonthClosingBalance,
          ),
        ),
      );

      // Consolidate all summaries into one unified view
      final consolidatedSummary = _consolidateSummaries(enrichedSummaries);
      _currentSummaries = consolidatedSummary != null
          ? [consolidatedSummary]
          : [];
    } catch (e) {
      _errorMessage = 'Failed to load summary: $e';
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<String> _getAvailableMonths() {
    final months = _allSummaries
        .map((summary) => summary.month)
        .toSet()
        .toList();
    months.sort();
    return months;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.client.name} - Summaries'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildSelectionPanel(),
          Expanded(child: _buildSummaryContent()),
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
                      'Client Summaries',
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
                      hint: const Text('Select a month to view summary'),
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
                          _loadSummaryData();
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

  Widget _buildSummaryContent() {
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
              onPressed: _loadSummaryData,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }

    return _currentSummaries.isNotEmpty
        ? _buildAllSummariesReport(_currentSummaries)
        : _buildNoDataState('No summaries found for this month');
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.summarize, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Select a month to view summary',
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

  Widget _buildAllSummariesReport(List<Summary> summaries) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Text(
              'ALL SUMMARIES - $_selectedMonth',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          // Show consolidated summary
          if (_currentSummaries.isNotEmpty)
            _buildSummaryTable(_currentSummaries.first),
        ],
      ),
    );
  }

  Summary? _consolidateSummaries(List<Summary> summaries) {
    if (summaries.isEmpty) return null;

    // Group all items by size, color, and type across all summaries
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

    // Create consolidated summary items
    List<SummaryItem> consolidatedItems = [];

    for (final entry in groupedItems.entries) {
      final items = entry.value;
      final firstItem = items.first;

      // Collect all rows from all summaries for this item
      List<SummaryRow> allRows = [];
      for (final item in items) {
        allRows.addAll(item.rows);
      }

      // Sort rows by date
      allRows.sort((a, b) => a.date.compareTo(b.date));

      // Recalculate running balance for all transactions
      int openingBalance = items.first.openingBalance;
      int runningBalance = openingBalance;

      // Create new rows with correct running balance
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

      // Calculate cumulative totals
      int totalReceived = items.fold(
        0,
        (sum, item) => sum + item.totalReceived,
      );
      int totalDelivered = items.fold(
        0,
        (sum, item) => sum + item.totalDelivered,
      );
      int closingBalance = runningBalance; // Use the final running balance

      // Create consolidated item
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

    // Return consolidated summary
    final firstSummary = summaries.first;
    return Summary(
      id: 'consolidated-${firstSummary.id}',
      clientId: firstSummary.clientId,
      month: firstSummary.month,
      createdAt: firstSummary.createdAt,
      items: consolidatedItems,
    );
  }

  Widget _buildSummaryTable(Summary summary) {
    return Column(
      children: [
        // Summary Overview Table
        _buildSummaryOverviewTable(summary),
        const SizedBox(height: 20),
        // Detailed Transaction Tables for each item
        ...summary.items.map((item) => _buildItemDetailTable(item)),
      ],
    );
  }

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
            // Table Header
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
            // Table Rows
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
            // Total Row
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

  Widget _buildItemDetailTable(SummaryItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        // Item Header with Opening Balance
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            color: Colors.black,
            border: Border(bottom: BorderSide(color: Colors.black)),
          ),
          child: Column(
            children: [
              Text(
                'Size: ${item.size}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              Text(
                'Color: ${item.color}  Type: ${item.type}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        // Transaction Details Table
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
            // Table Header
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
            // Opening Balance Row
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
            // Transaction Rows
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
            // Grand Total Row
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
            // Closing Balance Row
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

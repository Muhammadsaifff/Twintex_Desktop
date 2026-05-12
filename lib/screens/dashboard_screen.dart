import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'add_client_screen.dart';
import 'add_supplier_screen.dart';
import 'generate_summary_screen.dart';
import 'generate_bill_screen.dart';
import 'generate_invoice_screen.dart';
import 'see_clients_screen.dart';
import 'see_suppliers_screen.dart';
import 'view_reports_screen.dart';
import 'export_reports_screen.dart';
import 'monthly_sales_report_screen.dart';
import 't_accounts_screen.dart';
import 'income_statement_screen.dart';
import 'manage_attributes_screen.dart';
import 'sales_ledger_screen.dart';
import 'purchase_ledger_screen.dart';
import 'bank_ledger_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Twintex Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _handleLogout(context),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: GridView.count(
          crossAxisCount: 4,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.3, // Increased from 1.2 for better spacing
          shrinkWrap: true,
          physics: const ScrollPhysics(),
          children: [
            _buildDashboardButton(
              context,
              icon: Icons.person_add,
              title: 'Add Client/Supplier',
              subtitle: 'Add new client or supplier',
              color: Colors.green,
              onTap: () => _showAddOptionsDialog(context),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.summarize,
              title: 'Generate Summary',
              subtitle: 'Create client summary reports',
              color: Colors.blue,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const GenerateSummaryScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.receipt,
              title: 'Generate Bill',
              subtitle: 'Create client bills',
              color: Colors.orange,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const GenerateBillScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.description,
              title: 'Generate Invoice',
              subtitle: 'Create client invoices',
              color: Colors.purple,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const GenerateInvoiceScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.people,
              title: 'View Clients/Suppliers',
              subtitle: 'View all clients and suppliers',
              color: Colors.teal,
              onTap: () => _showViewOptionsDialog(context),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.calendar_month,
              title: 'View Reports',
              subtitle: 'Month-wise reports',
              color: Colors.indigo,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ViewReportsScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.file_download,
              title: 'Export Reports',
              subtitle: 'Export to PDF/Excel',
              color: Colors.red,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ExportReportsScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.analytics,
              title: 'Monthly Sales Report',
              subtitle: 'Production & sales summary',
              color: Colors.teal,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const MonthlySalesReportScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.account_balance,
              title: 'T-Accounts',
              subtitle: 'Company-wide T-Accounts',
              color: Colors.brown,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TAccountsScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.trending_up,
              title: 'Income Statement',
              subtitle: 'Auto-generated from T-Accounts',
              color: Colors.deepOrange,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const IncomeStatementScreen(heads: []),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.account_balance_wallet,
              title: 'Sales Ledger',
              subtitle: 'Client sales transactions',
              color: Colors.cyan,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SalesLedgerScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.shopping_cart,
              title: 'Purchase Ledger',
              subtitle: 'Purchase transactions',
              color: Colors.amber,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const PurchaseLedgerScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.list_alt,
              title: 'Monthly Transactions',
              subtitle: 'Monthly transaction ledger',
              color: const Color.fromARGB(255, 41, 227, 168),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const BankLedgerScreen(),
                ),
              ),
            ),
            _buildDashboardButton(
              context,
              icon: Icons.settings,
              title: 'Manage Attributes',
              subtitle: 'Sizes, Colors, Types',
              color: Colors.grey,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ManageAttributesScreen(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardButton(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 6),
              Flexible(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    await authProvider.signOut();

    if (context.mounted) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  void _showAddOptionsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New'),
        content: const Text('What would you like to add?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddClientScreen(),
                ),
              );
            },
            child: const Text('Add Client'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddSupplierScreen(),
                ),
              );
            },
            child: const Text('Add Supplier'),
          ),
        ],
      ),
    );
  }

  void _showViewOptionsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('View Records'),
        content: const Text('What would you like to view?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SeeClientsScreen(),
                ),
              );
            },
            child: const Text('View Clients'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SeeSuppliersScreen(),
                ),
              );
            },
            child: const Text('View Suppliers'),
          ),
        ],
      ),
    );
  }
}
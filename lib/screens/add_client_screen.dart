import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/client.dart';
import '../providers/data_provider.dart';

class AddClientScreen extends StatefulWidget {
  const AddClientScreen({super.key});

  @override
  State<AddClientScreen> createState() => _AddClientScreenState();
}

class _AddClientScreenState extends State<AddClientScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _ntnController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _contactPersonController = TextEditingController();
  final _hsCodeController = TextEditingController(); // <-- NEW

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _ntnController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _contactPersonController.dispose();
    _hsCodeController.dispose(); // <-- NEW
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Client')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Client Information',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                      ),
                      const SizedBox(height: 24),

                      // Name
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Client Name',
                          prefixIcon: Icon(Icons.person),
                          hintText: 'Enter client name',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) return 'Please enter client name';
                          if (value.trim().length < 2) return 'Name must be at least 2 characters';
                          return null;
                        },
                        textCapitalization: TextCapitalization.words,
                      ),
                      const SizedBox(height: 16),

                      // Address
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Address',
                          prefixIcon: Icon(Icons.location_on),
                          hintText: 'Enter client address',
                        ),
                        maxLines: 3,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) return 'Please enter client address';
                          if (value.trim().length < 5) return 'Address must be at least 5 characters';
                          return null;
                        },
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const SizedBox(height: 16),

                      // NTN
                      TextFormField(
                        controller: _ntnController,
                        decoration: const InputDecoration(
                          labelText: 'NTN (National Tax Number)',
                          prefixIcon: Icon(Icons.numbers),
                          hintText: 'Enter NTN number',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) return 'Please enter NTN number';
                          if (value.trim().length < 7) return 'NTN must be at least 7 characters';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Phone
                      TextFormField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone),
                          hintText: 'Enter phone number',
                        ),
                        keyboardType: TextInputType.phone,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) return 'Please enter phone number';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Email
                      TextFormField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email),
                          hintText: 'Enter email address (optional)',
                        ),
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),

                      // Contact Person
                      TextFormField(
                        controller: _contactPersonController,
                        decoration: const InputDecoration(
                          labelText: 'Contact Person',
                          prefixIcon: Icon(Icons.person_outline),
                          hintText: 'Enter contact person (optional)',
                        ),
                      ),
                      const SizedBox(height: 16),

                      // HS Code (optional)
                      TextFormField(
                        controller: _hsCodeController,
                        decoration: const InputDecoration(
                          labelText: 'HS Code',
                          prefixIcon: Icon(Icons.code),
                          hintText: 'Enter HS Code (optional)',
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Save button
                      Consumer<DataProvider>(
                        builder: (context, dataProvider, child) {
                          return SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: dataProvider.isLoading ? null : _saveClient,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.black,
                                foregroundColor: Colors.white,
                              ),
                              child: dataProvider.isLoading
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : const Text(
                                      'Save Client',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                            ),
                          );
                        },
                      ),

                      // Error message
                      Consumer<DataProvider>(
                        builder: (context, dataProvider, child) {
                          if (dataProvider.errorMessage != null) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  border: Border.all(color: Colors.red.shade200),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.error, color: Colors.red.shade600),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        dataProvider.errorMessage!,
                                        style: TextStyle(
                                          color: Colors.red.shade600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveClient() async {
    if (_formKey.currentState!.validate()) {
      final dataProvider = Provider.of<DataProvider>(context, listen: false);
      dataProvider.clearError();

      final client = Client(
        id: const Uuid().v4(),
        name: _nameController.text.trim(),
        address: _addressController.text.trim(),
        ntn: _ntnController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        contactPerson: _contactPersonController.text.trim(),
        createdAt: DateTime.now(),
        hsCode: _hsCodeController.text.trim().isEmpty ? null : _hsCodeController.text.trim(),
      );

      final success = await dataProvider.addClient(client);

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text('Client "${client.name}" added successfully!'),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );

        // Clear form
        _nameController.clear();
        _addressController.clear();
        _ntnController.clear();
        _phoneController.clear();
        _emailController.clear();
        _contactPersonController.clear();
        _hsCodeController.clear();

        Navigator.of(context).pop();
      }
    }
  }
}

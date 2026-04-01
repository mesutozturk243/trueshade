import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/supplier.dart';
import '../services/database_service.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({Key? key}) : super(key: key);

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  List<Supplier> _suppliers = [];

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    final suppliers = await DatabaseService().getSuppliers();
    if (!mounted) return;
    setState(() {
      _suppliers = suppliers;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tedarikçiler'),
      ),
      body: _suppliers.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.store, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  const Text('Henüz tedarikçi eklenmemiş'),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _suppliers.length,
              itemBuilder: (context, index) {
                final supplier = _suppliers[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(supplier.name[0].toUpperCase()),
                    ),
                    title: Text(
                      supplier.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (supplier.contactPerson != null)
                          Text('Yetkili: ${supplier.contactPerson}'),
                        if (supplier.phone != null) Text('Tel: ${supplier.phone}'),
                      ],
                    ),
                    trailing: PopupMenuButton(
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit),
                              SizedBox(width: 8),
                              Text('Düzenle'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Sil'),
                            ],
                          ),
                        ),
                      ],
                      onSelected: (value) {
                        if (value == 'edit') {
                          _editSupplier(supplier);
                        } else if (value == 'delete') {
                          _deleteSupplier(supplier);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addSupplier,
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _addSupplier() async {
    final result = await showDialog<Map<String, String?>>(
      context: context,
      builder: (context) => const _SupplierFormDialog(),
    );

    if (result == null) return;

    final supplier = Supplier(
      id: const Uuid().v4(),
      name: result['name']!,
      contactPerson: result['contactPerson'],
      phone: result['phone'],
      email: result['email'],
      address: result['address'],
      createdAt: DateTime.now(),
    );

    await DatabaseService().insertSupplier(supplier);
    await _loadSuppliers();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tedarikçi eklendi'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _editSupplier(Supplier supplier) async {
    final result = await showDialog<Map<String, String?>>(
      context: context,
      builder: (context) => _SupplierFormDialog(supplier: supplier),
    );

    if (result == null) return;

    final updatedSupplier = Supplier(
      id: supplier.id,
      name: result['name']!,
      contactPerson: result['contactPerson'],
      phone: result['phone'],
      email: result['email'],
      address: result['address'],
      createdAt: supplier.createdAt,
    );

    await DatabaseService().updateSupplier(updatedSupplier);
    await _loadSuppliers();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tedarikçi güncellendi'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _deleteSupplier(Supplier supplier) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tedarikçiyi Sil?'),
        content: Text('${supplier.name} silinecek. Devam edilsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await DatabaseService().deleteSupplier(supplier.id);
    await _loadSuppliers();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tedarikçi silindi'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }
}

class _SupplierFormDialog extends StatefulWidget {
  final Supplier? supplier;

  const _SupplierFormDialog({this.supplier});

  @override
  State<_SupplierFormDialog> createState() => _SupplierFormDialogState();
}

class _SupplierFormDialogState extends State<_SupplierFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _contactPersonController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.supplier?.name);
    _contactPersonController =
        TextEditingController(text: widget.supplier?.contactPerson);
    _phoneController = TextEditingController(text: widget.supplier?.phone);
    _emailController = TextEditingController(text: widget.supplier?.email);
    _addressController = TextEditingController(text: widget.supplier?.address);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactPersonController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.supplier == null ? 'Tedarikçi Ekle' : 'Tedarikçi Düzenle',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Firma Adı *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contactPersonController,
              decoration: const InputDecoration(
                labelText: 'Yetkili Kişi',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Telefon',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Adres',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_nameController.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Firma adı zorunludur')),
              );
              return;
            }

            Navigator.pop(context, {
              'name': _nameController.text.trim(),
              'contactPerson': _contactPersonController.text.trim().isEmpty
                  ? null
                  : _contactPersonController.text.trim(),
              'phone': _phoneController.text.trim().isEmpty
                  ? null
                  : _phoneController.text.trim(),
              'email': _emailController.text.trim().isEmpty
                  ? null
                  : _emailController.text.trim(),
              'address': _addressController.text.trim().isEmpty
                  ? null
                  : _addressController.text.trim(),
            });
          },
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

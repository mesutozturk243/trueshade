import 'dart:typed_data';

import 'package:barcode_widget/barcode_widget.dart' as bw;
import 'package:excel/excel.dart' as excel;
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart' as ms;
import 'package:uuid/uuid.dart';

import '../models/composite_material.dart';
import '../models/inventory_item.dart';
import '../services/composite_database.dart';
import '../services/database_service.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({Key? key}) : super(key: key);

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<InventoryItem> _inventoryItems = [];
  bool _isLoading = true;
  String _filterBrand = 'Tümü';
  bool _filterExpiringSoon = false;
  bool _filterExpired = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  Future<void> _loadInventory() async {
    setState(() => _isLoading = true);
    try {
      final items = await DatabaseService().getInventoryItems();
      if (mounted) {
        setState(() {
          _inventoryItems = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Envanter yüklenemedi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kompozit Envanterim'),
        actions: [
          IconButton(
            icon: const Icon(Icons.attach_money),
            onPressed: _showCostReport,
            tooltip: 'Maliyet Raporu',
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () async {
              final query = await showSearch<String>(
                context: context,
                delegate: _InventorySearchDelegate(_inventoryItems),
              );
              if (query != null) {
                setState(() {
                  _searchQuery = query;
                });
              }
            },
          ),
          if (_inventoryItems.any((i) => i.isExpiringSoon || i.isExpired))
            IconButton(
              icon: Badge(
                label: Text(
                  '${_inventoryItems.where((i) => i.isExpiringSoon || i.isExpired).length}',
                ),
                child: const Icon(Icons.notifications_active),
              ),
              onPressed: _showExpiryWarnings,
              tooltip: 'SKT Uyarıları',
            ),
          IconButton(
            icon: const Icon(Icons.analytics_outlined),
            onPressed: _showInventoryReport,
            tooltip: 'Envanter Raporu',
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: _showInfo,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _inventoryItems.isEmpty
              ? _buildEmptyState()
              : _buildInventoryList(),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: const Text('Tekli Ekle'),
                    onTap: () {
                      Navigator.pop(context);
                      _addComposite();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.file_upload),
                    title: const Text('Excel\'den Aktar'),
                    onTap: () {
                      Navigator.pop(context);
                      _importFromExcel();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.qr_code_scanner),
                    title: const Text('Barkod ile Ekle'),
                    onTap: () {
                      Navigator.pop(context);
                      _scanBarcode();
                    },
                  ),
                ],
              ),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 20),
            const Text(
              'Henüz envanter yok',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Kliniğinizdeki kompozitleri ekleyerek başlayın',
              style: TextStyle(color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _addComposite,
              icon: const Icon(Icons.add),
              label: const Text('İlk Kompoziti Ekle'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInventoryList() {
    var filteredItems = _inventoryItems;

    if (_filterExpired) {
      filteredItems = filteredItems.where((i) => i.isExpired).toList();
    }

    if (_filterExpiringSoon) {
      filteredItems = filteredItems.where((i) => i.isExpiringSoon).toList();
    }

    if (_filterBrand != 'Tümü') {
      filteredItems = filteredItems.where((i) {
        final composite =
            CompositeDatabase.materials.firstWhere((m) => m.id == i.compositeId);
        return composite.brand == _filterBrand;
      }).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filteredItems = filteredItems.where((i) {
        final composite =
            CompositeDatabase.materials.firstWhere((m) => m.id == i.compositeId);
        return composite.brand.toLowerCase().contains(query) ||
            composite.name.toLowerCase().contains(query) ||
            composite.shade.toLowerCase().contains(query) ||
            (i.lotNumber?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    if (filteredItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              const Text('Filtre sonucu bulunamadı'),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  setState(() {
                    _filterBrand = 'Tümü';
                    _filterExpiringSoon = false;
                    _filterExpired = false;
                    _searchQuery = '';
                  });
                },
                child: const Text('Filtreyi Temizle'),
              ),
            ],
          ),
        ),
      );
    }

    final compositeGroups = <String, List<InventoryItem>>{};
    for (final item in filteredItems) {
      compositeGroups.putIfAbsent(item.compositeId, () => []).add(item);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummaryCard(),
        const SizedBox(height: 16),
        _buildFilterChips(),
        const SizedBox(height: 12),
        ...compositeGroups.entries.map((entry) {
          final composite =
              CompositeDatabase.materials.firstWhere((m) => m.id == entry.key);
          final items = entry.value;
          return _buildCompositeCard(composite, items);
        }),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildFilterChips() {
    final brands = ['Tümü', ...CompositeDatabase.getBrands()];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.filter_list, size: 18),
                const SizedBox(width: 8),
                const Text(
                  'Filtrele:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const Spacer(),
                if (_filterBrand != 'Tümü' ||
                    _filterExpiringSoon ||
                    _filterExpired ||
                    _searchQuery.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _filterBrand = 'Tümü';
                        _filterExpiringSoon = false;
                        _filterExpired = false;
                        _searchQuery = '';
                      });
                    },
                    child: const Text('Temizle'),
                  ),
              ],
            ),
            if (_searchQuery.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Arama: $_searchQuery',
                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ...brands.map(
                  (brand) => FilterChip(
                    label: Text(brand),
                    selected: _filterBrand == brand,
                    onSelected: (selected) {
                      setState(() {
                        _filterBrand = brand;
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.warning_amber, size: 14, color: Colors.orange),
                      SizedBox(width: 4),
                      Text('SKT Yaklaşan'),
                    ],
                  ),
                  selected: _filterExpiringSoon,
                  onSelected: (selected) {
                    setState(() {
                      _filterExpiringSoon = selected;
                    });
                  },
                ),
                FilterChip(
                  label: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error, size: 14, color: Colors.red),
                      SizedBox(width: 4),
                      Text('Süresi Geçmiş'),
                    ],
                  ),
                  selected: _filterExpired,
                  onSelected: (selected) {
                    setState(() {
                      _filterExpired = selected;
                    });
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    final totalItems = _inventoryItems.length;
    final uniqueComposites =
        _inventoryItems.map((i) => i.compositeId).toSet().length;
    final expiringSoon = _inventoryItems.where((i) => i.isExpiringSoon).length;
    final expired = _inventoryItems.where((i) => i.isExpired).length;

    return Card(
      color: Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Envanter Özeti',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildSummaryItem(
                    Icons.inventory_2,
                    '$totalItems',
                    'Toplam',
                    Colors.blue,
                  ),
                ),
                Expanded(
                  child: _buildSummaryItem(
                    Icons.category,
                    '$uniqueComposites',
                    'Çeşit',
                    Colors.green,
                  ),
                ),
                Expanded(
                  child: _buildSummaryItem(
                    Icons.warning_amber,
                    '$expiringSoon',
                    'Yakın SKT',
                    Colors.orange,
                  ),
                ),
                Expanded(
                  child: _buildSummaryItem(
                    Icons.error,
                    '$expired',
                    'Süresi Geçmiş',
                    Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(
      IconData icon, String value, String label, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.grey),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildReportItem(
      String label, String value, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 14)),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompositeCard(
      CompositeMaterial composite, List<InventoryItem> items) {
    final totalQuantity = items.fold<int>(0, (sum, item) => sum + item.quantity);
    final hasExpired = items.any((i) => i.isExpired);
    final hasExpiringSoon = items.any((i) => i.isExpiringSoon);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Colors.blue[100],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              composite.shade,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
        title: Text(
          '${composite.brand} ${composite.name}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (items.first.barcode != null) ...[
              Row(
                children: [
                  const Icon(Icons.qr_code, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    items.first.barcode!,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
            Row(
              children: [
                Text('Shade: ${composite.shade}'),
                const SizedBox(width: 12),
                Text('Adet: $totalQuantity'),
                if (hasExpired || hasExpiringSoon) ...[
                  const SizedBox(width: 8),
                  Icon(
                    hasExpired ? Icons.error : Icons.warning_amber,
                    size: 16,
                    color: hasExpired ? Colors.red : Colors.orange,
                  ),
                ],
              ],
            ),
          ],
        ),
        trailing: PopupMenuButton(
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'barcode',
              child: Row(
                children: [
                  Icon(Icons.qr_code),
                  SizedBox(width: 8),
                  Text('Barkod Göster'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit),
                  SizedBox(width: 8),
                  Text('Düzenle'),
                ],
              ),
            ),
            const PopupMenuItem(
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
            if (value == 'barcode' && items.first.barcode != null) {
              _showBarcodeLabel(composite, items.first);
            } else if (value == 'edit') {
              _editInventoryItem(items.first, composite);
            } else if (value == 'delete') {
              _deleteInventoryItem(items.first, composite);
            }
          },
        ),
        children:
            items.map((item) => _buildInventoryItemTile(item, composite)).toList(),
      ),
    );
  }

  Widget _buildInventoryItemTile(
      InventoryItem item, CompositeMaterial composite) {
    return ListTile(
      dense: true,
      leading: Icon(
        Icons.circle,
        size: 12,
        color: item.isExpired
            ? Colors.red
            : item.isExpiringSoon
                ? Colors.orange
                : Colors.green,
      ),
      title: Row(
        children: [
          if (item.lotNumber != null) ...[
            Text(
              'Lot: ${item.lotNumber}',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(width: 12),
          ],
          Text(
            'Adet: ${item.quantity}',
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ),
      subtitle: item.expirationDate != null
          ? Text(
              'SKT: ${item.expirationDate!.day}/${item.expirationDate!.month}/${item.expirationDate!.year}',
              style: TextStyle(
                fontSize: 11,
                color: item.isExpired ? Colors.red : Colors.grey[600],
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit, size: 18),
            onPressed: () => _editInventoryItem(item, composite),
          ),
          IconButton(
            icon: const Icon(Icons.delete, size: 18),
            color: Colors.red,
            onPressed: () => _deleteInventoryItem(item, composite),
          ),
        ],
      ),
    );
  }

  Future<void> _addComposite() async {
    final composite = await showDialog<CompositeMaterial>(
      context: context,
      builder: (context) => _CompositeSelectionDialog(),
    );

    if (composite == null) return;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _AddInventoryDialog(composite: composite),
    );

    if (result != null) {
      final item = InventoryItem(
        id: const Uuid().v4(),
        compositeId: composite.id,
        quantity: result['quantity'] as int,
        lotNumber: result['lotNumber'] as String?,
        expirationDate: result['expirationDate'] as DateTime?,
        addedAt: DateTime.now(),
        notes: result['notes'] as String?,
      );

      try {
        await DatabaseService().insertInventoryItem(item);
        await _loadInventory();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${composite.brand} ${composite.shade} eklendi'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hata: $e')),
          );
        }
      }
    }
  }

  Future<void> _scanBarcode() async {
    try {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const _BarcodeScannerScreen(),
        ),
      );

      if (result != null && result is String) {
        InventoryItem? existingItem;
        for (final item in _inventoryItems) {
          if (item.barcode == result) {
            existingItem = item;
            break;
          }
        }

        if (existingItem != null) {
          final shouldUpdate = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Ürün Bulundu'),
              content: const Text(
                'Bu barkod zaten kayıtlı. Miktarı güncellemek ister misiniz?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('İptal'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Güncelle'),
                ),
              ],
            ),
          );

          if (shouldUpdate == true) {
            await _updateQuantity(existingItem);
          }
        } else {
          await _addCompositeWithBarcode(result);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Barkod okuma hatası: $e')),
        );
      }
    }
  }

  Future<void> _addCompositeWithBarcode(String barcode) async {
    final composite = await showDialog<CompositeMaterial>(
      context: context,
      builder: (context) => _CompositeSelectionDialog(),
    );

    if (composite == null) return;

    final quantity = await showDialog<int>(
      context: context,
      builder: (context) => const _QuantityInputDialog(),
    );

    if (quantity == null || quantity <= 0) return;

    final item = InventoryItem(
      id: const Uuid().v4(),
      compositeId: composite.id,
      quantity: quantity,
      barcode: barcode,
      addedAt: DateTime.now(),
    );

    await DatabaseService().insertInventoryItem(item);
    await _loadInventory();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ürün barkodla eklendi'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _updateQuantity(InventoryItem item) async {
    final quantity = await showDialog<int>(
      context: context,
      builder: (context) => _QuantityInputDialog(initialQuantity: item.quantity),
    );

    if (quantity == null || quantity < 0) return;

    final updatedItem = InventoryItem(
      id: item.id,
      compositeId: item.compositeId,
      quantity: quantity,
      lotNumber: item.lotNumber,
      expirationDate: item.expirationDate,
      barcode: item.barcode,
      supplierId: item.supplierId,
      unitCost: item.unitCost,
      currency: item.currency,
      addedAt: item.addedAt,
      notes: item.notes,
    );

    await DatabaseService().updateInventoryItem(updatedItem);
    await _loadInventory();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Miktar güncellendi'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _showBarcodeLabel(
    CompositeMaterial composite,
    InventoryItem item,
  ) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Barkod Etiketi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            bw.BarcodeWidget(
              barcode: bw.Barcode.code128(),
              data: item.barcode!,
              width: 200,
              height: 80,
            ),
            const SizedBox(height: 12),
            Text(
              '${composite.brand} ${composite.shade}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(composite.name),
            if (item.lotNumber != null)
              Text(
                'Lot: ${item.lotNumber}',
                style: const TextStyle(fontSize: 12),
              ),
            if (item.expirationDate != null)
              Text(
                'SKT: ${item.expirationDate!.day}/${item.expirationDate!.month}/${item.expirationDate!.year}',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Future<void> _showInventoryReport() async {
    final totalItems = _inventoryItems.length;
    final uniqueComposites =
        _inventoryItems.map((i) => i.compositeId).toSet().length;
    final totalQuantity =
        _inventoryItems.fold<int>(0, (sum, item) => sum + item.quantity);
    final expiringSoon = _inventoryItems.where((i) => i.isExpiringSoon).length;
    final expired = _inventoryItems.where((i) => i.isExpired).length;

    final brandStats = <String, int>{};
    for (final item in _inventoryItems) {
      final composite =
          CompositeDatabase.materials.firstWhere((m) => m.id == item.compositeId);
      brandStats[composite.brand] = (brandStats[composite.brand] ?? 0) + item.quantity;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Envanter Raporu'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildReportItem(
                  'Toplam Kayıt', '$totalItems', Icons.inventory_2, Colors.blue),
              _buildReportItem(
                  'Toplam Adet', '$totalQuantity', Icons.numbers, Colors.green),
              _buildReportItem('Farklı Kompozit', '$uniqueComposites',
                  Icons.category, Colors.purple),
              _buildReportItem('SKT Yaklaşan', '$expiringSoon',
                  Icons.warning_amber, Colors.orange),
              _buildReportItem(
                  'SKT Geçmiş', '$expired', Icons.error, Colors.red),
              const Divider(height: 24),
              const Text(
                'Marka Dağılımı:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...brandStats.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(e.key),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.blue[100],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${e.value} adet',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _exportToExcel();
            },
            icon: const Icon(Icons.file_download),
            label: const Text('Excel\'e Aktar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCostReport() async {
    double totalCost = 0;
    int itemsWithCost = 0;
    final Map<String, double> costByBrand = {};

    for (final item in _inventoryItems) {
      if (item.unitCost != null) {
        totalCost += item.totalCost;
        itemsWithCost++;

        final composite = CompositeDatabase.materials.firstWhere(
          (m) => m.id == item.compositeId,
        );
        costByBrand[composite.brand] =
            (costByBrand[composite.brand] ?? 0) + item.totalCost;
      }
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.account_balance_wallet, color: Colors.green[700]),
            const SizedBox(width: 8),
            const Text('Maliyet Raporu'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCostItem(
                'Toplam Envanter Değeri',
                '${totalCost.toStringAsFixed(2)} TRY',
                Icons.inventory,
                Colors.blue,
              ),
              const SizedBox(height: 8),
              _buildCostItem(
                'Maliyet Bilgisi Olan Ürün',
                '$itemsWithCost / ${_inventoryItems.length}',
                Icons.info,
                Colors.orange,
              ),
              if (costByBrand.isNotEmpty) ...[
                const Divider(height: 24),
                const Text(
                  'Markaya Göre Maliyet:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...costByBrand.entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(entry.key),
                        Text(
                          '${entry.value.toStringAsFixed(2)} TRY',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Widget _buildCostItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showExpiryWarnings() async {
    final expiringSoon = _inventoryItems.where((i) => i.isExpiringSoon).toList();
    final expired = _inventoryItems.where((i) => i.isExpired).toList();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.warning_amber, color: Colors.orange),
            const SizedBox(width: 8),
            const Text('SKT Uyarıları'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (expired.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red[200]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.error, color: Colors.red[700], size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Süresi Geçmiş (${expired.length})',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.red[900],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...expired.map((item) {
                        final composite = CompositeDatabase.materials
                            .firstWhere((m) => m.id == item.compositeId);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• ${composite.brand} ${composite.shade} - ${item.expirationDate!.day}/${item.expirationDate!.month}/${item.expirationDate!.year}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (expiringSoon.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange[200]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.warning, color: Colors.orange[700], size: 20),
                          const SizedBox(width: 8),
                          Text(
                            '30 Gün İçinde Dolacak (${expiringSoon.length})',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange[900],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...expiringSoon.map((item) {
                        final composite = CompositeDatabase.materials
                            .firstWhere((m) => m.id == item.compositeId);
                        final daysLeft =
                            item.expirationDate!.difference(DateTime.now()).inDays;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• ${composite.brand} ${composite.shade} - $daysLeft gün kaldı',
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportToExcel() async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Excel dosyası oluşturuluyor...'),
                ],
              ),
            ),
          ),
        ),
      );

      final workbook = excel.Excel.createExcel();
      final sheet = workbook['Envanter'];

      sheet.appendRow([
        excel.TextCellValue('Marka'),
        excel.TextCellValue('İsim'),
        excel.TextCellValue('Shade'),
        excel.TextCellValue('Adet'),
        excel.TextCellValue('Lot No'),
        excel.TextCellValue('SKT'),
        excel.TextCellValue('Durum'),
        excel.TextCellValue('Notlar'),
      ]);

      for (final item in _inventoryItems) {
        final composite = CompositeDatabase.materials
            .firstWhere((m) => m.id == item.compositeId);

        String status = 'Normal';
        if (item.isExpired) {
          status = 'Süresi Geçmiş';
        } else if (item.isExpiringSoon) {
          status = 'SKT Yaklaşıyor';
        }

        sheet.appendRow([
          excel.TextCellValue(composite.brand),
          excel.TextCellValue(composite.name),
          excel.TextCellValue(composite.shade),
          excel.IntCellValue(item.quantity),
          excel.TextCellValue(item.lotNumber ?? '-'),
          excel.TextCellValue(item.expirationDate != null
              ? '${item.expirationDate!.day}/${item.expirationDate!.month}/${item.expirationDate!.year}'
              : '-'),
          excel.TextCellValue(status),
          excel.TextCellValue(item.notes ?? '-'),
        ]);
      }

      final bytes = workbook.encode();
      if (bytes == null) throw Exception('Excel oluşturulamadı');

      if (mounted) {
        Navigator.pop(context);

        await FileSaver.instance.saveFile(
          name: 'envanter_${DateTime.now().millisecondsSinceEpoch}',
          bytes: Uint8List.fromList(bytes),
          ext: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Excel dosyası indirildi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    }
  }

  Future<void> _importFromExcel() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
        withData: true,
      );

      if (result == null) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Excel dosyası okunuyor...'),
                ],
              ),
            ),
          ),
        ),
      );

      final bytes = result.files.first.bytes;
      if (bytes == null) throw Exception('Dosya okunamadı');

      final workbook = excel.Excel.decodeBytes(bytes);
      final sheet = workbook.tables[workbook.tables.keys.first];

      if (sheet == null) throw Exception('Tablo bulunamadı');

      int imported = 0;
      int skipped = 0;

      for (var i = 1; i < sheet.rows.length; i++) {
        final row = sheet.rows[i];

        try {
          final brand = row[0]?.value?.toString();
          final name = row[1]?.value?.toString();
          final shade = row[2]?.value?.toString();
          final quantity = int.tryParse(row[3]?.value?.toString() ?? '0') ?? 0;
          final lotNumber = row[4]?.value?.toString();
          final sktStr = row[5]?.value?.toString();
          final notes = row[7]?.value?.toString();

          if (brand == null || shade == null || quantity <= 0) {
            skipped++;
            continue;
          }

          final composite = CompositeDatabase.materials.firstWhere(
            (m) =>
                m.brand == brand &&
                m.shade == shade &&
                (name == null || m.name == name),
            orElse: () => throw Exception('Kompozit bulunamadı: $brand $shade'),
          );

          DateTime? expirationDate;
          if (sktStr != null && sktStr != '-') {
            final parts = sktStr.split('/');
            if (parts.length == 3) {
              expirationDate = DateTime(
                int.parse(parts[2]),
                int.parse(parts[1]),
                int.parse(parts[0]),
              );
            }
          }

          final item = InventoryItem(
            id: const Uuid().v4(),
            compositeId: composite.id,
            quantity: quantity,
            lotNumber: lotNumber != '-' ? lotNumber : null,
            expirationDate: expirationDate,
            addedAt: DateTime.now(),
            notes: notes != '-' ? notes : null,
          );

          await DatabaseService().insertInventoryItem(item);
          imported++;
        } catch (e) {
          skipped++;
        }
      }

      if (mounted) {
        Navigator.pop(context);
        await _loadInventory();

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('İçe Aktarma Tamamlandı'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('✅ $imported kayıt eklendi'),
                if (skipped > 0) Text('⚠️ $skipped kayıt atlandı'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Tamam'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    }
  }

  Future<void> _editInventoryItem(
      InventoryItem item, CompositeMaterial composite) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _AddInventoryDialog(
        composite: composite,
        existingItem: item,
      ),
    );

    if (result != null) {
      final updatedItem = item.copyWith(
        quantity: result['quantity'] as int,
        lotNumber: result['lotNumber'] as String?,
        expirationDate: result['expirationDate'] as DateTime?,
        notes: result['notes'] as String?,
      );

      try {
        await DatabaseService().updateInventoryItem(updatedItem);
        await _loadInventory();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Güncellendi'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hata: $e')),
          );
        }
      }
    }
  }

  Future<void> _deleteInventoryItem(
      InventoryItem item, CompositeMaterial composite) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sil'),
        content: Text('${composite.brand} ${composite.shade} silinsin mi?'),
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

    if (confirm == true) {
      try {
        await DatabaseService().deleteInventoryItem(item.id);
        await _loadInventory();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Silindi'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hata: $e')),
          );
        }
      }
    }
  }

  void _showInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Envanter Hakkında'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Kompozit envanterinizi buradan yönetebilirsiniz.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),
              Text('• Kompozit ekleyin/çıkarın'),
              Text('• Lot numarası ve SKT takibi yapın'),
              Text('• Önerilerde sadece envanterinizdekiler gösterilir'),
              SizedBox(height: 12),
              Text(
                'Renkler:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.circle, size: 12, color: Colors.green),
                  SizedBox(width: 4),
                  Text('Normal'),
                ],
              ),
              Row(
                children: [
                  Icon(Icons.circle, size: 12, color: Colors.orange),
                  SizedBox(width: 4),
                  Text('30 gün içinde SKT dolacak'),
                ],
              ),
              Row(
                children: [
                  Icon(Icons.circle, size: 12, color: Colors.red),
                  SizedBox(width: 4),
                  Text('SKT geçmiş'),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Anladım'),
          ),
        ],
      ),
    );
  }
}

class _CompositeSelectionDialog extends StatefulWidget {
  @override
  State<_CompositeSelectionDialog> createState() =>
      _CompositeSelectionDialogState();
}

class _CompositeSelectionDialogState extends State<_CompositeSelectionDialog> {
  String _searchQuery = '';
  String? _selectedBrand;

  @override
  Widget build(BuildContext context) {
    final brands = CompositeDatabase.getBrands();
    List<CompositeMaterial> materials = CompositeDatabase.materials;

    if (_selectedBrand != null) {
      materials = materials.where((m) => m.brand == _selectedBrand).toList();
    }

    if (_searchQuery.isNotEmpty) {
      materials = materials.where((m) {
        final query = _searchQuery.toLowerCase();
        return m.brand.toLowerCase().contains(query) ||
            m.name.toLowerCase().contains(query) ||
            m.shade.toLowerCase().contains(query);
      }).toList();
    }

    return AlertDialog(
      title: const Text('Kompozit Seç'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(
                labelText: 'Ara',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('Tümü'),
                  selected: _selectedBrand == null,
                  onSelected: (selected) {
                    setState(() {
                      _selectedBrand = null;
                    });
                  },
                ),
                ...brands.map(
                  (brand) => FilterChip(
                    label: Text(brand),
                    selected: _selectedBrand == brand,
                    onSelected: (selected) {
                      setState(() {
                        _selectedBrand = selected ? brand : null;
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: materials.isEmpty
                  ? const Center(child: Text('Sonuç bulunamadı'))
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: materials.length,
                      itemBuilder: (context, index) {
                        final material = materials[index];
                        return ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.blue[100],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                material.shade,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          title: Text('${material.brand} ${material.name}'),
                          subtitle: Text('Shade: ${material.shade}'),
                          onTap: () => Navigator.pop(context, material),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
      ],
    );
  }
}

class _AddInventoryDialog extends StatefulWidget {
  final CompositeMaterial composite;
  final InventoryItem? existingItem;

  const _AddInventoryDialog({
    required this.composite,
    this.existingItem,
  });

  @override
  State<_AddInventoryDialog> createState() => _AddInventoryDialogState();
}

class _AddInventoryDialogState extends State<_AddInventoryDialog> {
  late final TextEditingController _quantityController;
  late final TextEditingController _lotController;
  late final TextEditingController _notesController;
  DateTime? _expirationDate;

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(
      text: widget.existingItem?.quantity.toString() ?? '1',
    );
    _lotController = TextEditingController(
      text: widget.existingItem?.lotNumber ?? '',
    );
    _notesController = TextEditingController(
      text: widget.existingItem?.notes ?? '',
    );
    _expirationDate = widget.existingItem?.expirationDate;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _lotController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existingItem == null ? 'Envantere Ekle' : 'Düzenle'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.blue[200],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        widget.composite.shade,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.composite.brand,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '${widget.composite.name} - ${widget.composite.shade}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _quantityController,
              decoration: const InputDecoration(
                labelText: 'Adet',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.numbers),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _lotController,
              decoration: const InputDecoration(
                labelText: 'Lot Numarası (opsiyonel)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.tag),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: const Text('Son Kullanma Tarihi'),
              subtitle: Text(
                _expirationDate == null
                    ? 'Seçilmedi'
                    : '${_expirationDate!.day}/${_expirationDate!.month}/${_expirationDate!.year}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.edit_calendar),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate:
                        _expirationDate ?? DateTime.now().add(const Duration(days: 365)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                  );
                  if (date != null) {
                    setState(() {
                      _expirationDate = date;
                    });
                  }
                },
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: 'Notlar (opsiyonel)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.note),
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
            final quantity = int.tryParse(_quantityController.text);
            if (quantity == null || quantity <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Geçerli bir adet girin')),
              );
              return;
            }

            Navigator.pop(context, {
              'quantity': quantity,
              'lotNumber':
                  _lotController.text.isEmpty ? null : _lotController.text,
              'expirationDate': _expirationDate,
              'notes': _notesController.text.isEmpty ? null : _notesController.text,
            });
          },
          child: Text(widget.existingItem == null ? 'Ekle' : 'Güncelle'),
        ),
      ],
    );
  }
}

class _InventorySearchDelegate extends SearchDelegate<String> {
  final List<InventoryItem> items;

  _InventorySearchDelegate(this.items);

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, '');
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildSearchResults(context);
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return _buildSearchResults(context);
  }

  Widget _buildSearchResults(BuildContext context) {
    final results = items.where((item) {
      final composite =
          CompositeDatabase.materials.firstWhere((m) => m.id == item.compositeId);
      final searchLower = query.toLowerCase();
      return composite.brand.toLowerCase().contains(searchLower) ||
          composite.name.toLowerCase().contains(searchLower) ||
          composite.shade.toLowerCase().contains(searchLower) ||
          (item.lotNumber?.toLowerCase().contains(searchLower) ?? false);
    }).toList();

    if (results.isEmpty) {
      return const Center(
        child: Text('Sonuç bulunamadı'),
      );
    }

    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final item = results[index];
        final composite =
            CompositeDatabase.materials.firstWhere((m) => m.id == item.compositeId);

        return ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: item.isExpired
                  ? Colors.red[100]
                  : item.isExpiringSoon
                      ? Colors.orange[100]
                      : Colors.blue[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                composite.shade,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          title: Text('${composite.brand} ${composite.name}'),
          subtitle: Text(
            'Adet: ${item.quantity}${item.lotNumber != null ? " • Lot: ${item.lotNumber}" : ""}',
          ),
          trailing: item.isExpired || item.isExpiringSoon
              ? Icon(
                  item.isExpired ? Icons.error : Icons.warning_amber,
                  color: item.isExpired ? Colors.red : Colors.orange,
                )
              : null,
          onTap: () {
            close(context, query);
          },
        );
      },
    );
  }
}

class _BarcodeScannerScreen extends StatefulWidget {
  const _BarcodeScannerScreen();

  @override
  State<_BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<_BarcodeScannerScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Barkod Okut'),
        backgroundColor: Colors.black,
      ),
      body: ms.MobileScanner(
        onDetect: (capture) {
          final List<ms.Barcode> barcodes = capture.barcodes;
          if (barcodes.isNotEmpty) {
            final barcode = barcodes.first.rawValue;
            if (barcode != null) {
              Navigator.pop(context, barcode);
            }
          }
        },
      ),
    );
  }
}

class _QuantityInputDialog extends StatefulWidget {
  final int? initialQuantity;

  const _QuantityInputDialog({this.initialQuantity});

  @override
  State<_QuantityInputDialog> createState() => _QuantityInputDialogState();
}

class _QuantityInputDialogState extends State<_QuantityInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialQuantity?.toString() ?? '1',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Miktar Girin'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Adet',
          border: OutlineInputBorder(),
        ),
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: () {
            final quantity = int.tryParse(_controller.text);
            if (quantity != null && quantity > 0) {
              Navigator.pop(context, quantity);
            }
          },
          child: const Text('Tamam'),
        ),
      ],
    );
  }
}

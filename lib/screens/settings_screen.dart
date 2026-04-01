import 'package:flutter/material.dart';

import 'batch_photo_screen.dart';
import 'calibration_screen.dart';
import 'inventory_screen.dart';
import 'suppliers_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayarlar'),
      ),
      body: ListView(
        children: [
          _buildSection('Genel'),
          _buildSettingTile(
            'Dil',
            'Türkçe',
            Icons.language,
            () {},
          ),
          _buildSettingTile(
            'Tema',
            'Açık',
            Icons.brightness_6,
            () {},
          ),
          const Divider(),
          _buildSection('Veri'),
          _buildSettingTile(
            'Verileri Dışa Aktar',
            '',
            Icons.upload,
            () {},
          ),
          _buildSettingTile(
            'Verileri İçe Aktar',
            '',
            Icons.download,
            () {},
          ),
          _buildSettingTile(
            'Kompozit Envanterim',
            'Kliniğimdeki kompozitleri yönet',
            Icons.inventory_2,
            () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const InventoryScreen(),
                ),
              );
            },
          ),
          _buildSettingTile(
            'Kalibrasyon',
            'Renk doğruluğu için kalibrasyon yap',
            Icons.camera_enhance,
            () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CalibrationScreen(),
                ),
              );
            },
          ),
          _buildSettingTile(
            'Tedarikçiler',
            'Tedarikçi firmaları yönetin',
            Icons.store,
            () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SuppliersScreen(),
                ),
              );
            },
          ),
          _buildSettingTile(
            'Toplu Fotoğraf İşleme',
            'Birden fazla fotoğrafı aynı anda düzenle',
            Icons.photo_library,
            () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const BatchPhotoScreen(),
                ),
              );
            },
          ),
          const Divider(),
          _buildSection('Hakkında'),
          _buildSettingTile(
            'Versiyon',
            '1.0.0',
            Icons.info,
            null,
          ),
          _buildSettingTile(
            'Gizlilik Politikası',
            '',
            Icons.privacy_tip,
            () {},
          ),
          _buildSettingTile(
            'Kullanım Koşulları',
            '',
            Icons.description,
            () {},
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget _buildSettingTile(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback? onTap,
  ) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(title),
      subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
      trailing: onTap != null ? const Icon(Icons.chevron_right) : null,
      onTap: onTap,
    );
  }
}


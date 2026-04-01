import 'package:flutter/material.dart';

import '../models/detected_button.dart';

class ButtonInfoCard extends StatelessWidget {
  final DetectedButton button;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const ButtonInfoCard({
    Key? key,
    required this.button,
    this.onTap,
    this.onDelete,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: button.isLabeled ? Colors.green : Colors.orange,
          child: Text(
            '${button.buttonNumber}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          button.shadeLabel ?? 'Etiketlenmemiş',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: button.hasLabValues
            ? Text(
                'L*: ${button.lStar!.toStringAsFixed(1)}, '
                'a*: ${button.aStar!.toStringAsFixed(1)}, '
                'b*: ${button.bStar!.toStringAsFixed(1)}',
                style: const TextStyle(fontSize: 11),
              )
            : const Text('Analiz edilmedi'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete, size: 18, color: Colors.red),
                tooltip: 'Sil',
                onPressed: onDelete,
              ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}


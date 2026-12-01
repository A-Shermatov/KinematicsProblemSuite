import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n.dart';
import '../theme.dart';

/// Выбор фото с камеры или из галереи. Возвращает путь к файлу.
Future<String?> pickPhoto(BuildContext context) async {
  final s = S.of(context);
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(s['camera']),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(s['gallery']),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  final file = await ImagePicker().pickImage(source: source, maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
  return file?.path;
}

/// Поле «фото решения»: кнопка выбора или превью с кнопкой удаления.
class PhotoPicker extends StatelessWidget {
  const PhotoPicker({super.key, required this.path, required this.onChanged, this.required = false});

  final String? path;
  final ValueChanged<String?> onChanged;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = context.palette;
    final current = path;
    if (current == null) {
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final picked = await pickPhoto(context);
          if (picked != null) onChanged(picked);
        },
        child: Container(
          height: 96,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border, width: 1.5),
            color: p.surface,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_a_photo_outlined, color: p.primary),
              const SizedBox(height: 6),
              Text(required ? s['photo_required_label'] : s['photo'], style: TextStyle(color: p.muted)),
            ],
          ),
        ),
      );
    }
    return Stack(
      alignment: Alignment.topRight,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.file(File(current), height: 200, width: double.infinity, fit: BoxFit.cover),
        ),
        Padding(
          padding: const EdgeInsets.all(6),
          child: IconButton.filledTonal(tooltip: s['remove'], icon: const Icon(Icons.close), onPressed: () => onChanged(null)),
        ),
      ],
    );
  }
}

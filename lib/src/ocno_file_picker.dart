import 'package:file_selector/file_selector.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ocno_connector/src/ocno_appearance.dart';

enum OcnoFileSource { camera, gallery, files }

class OcnoFileRequest {
  const OcnoFileRequest({
    required this.acceptTypes,
    required this.allowMultiple,
    required this.captureOnly,
  });

  final List<String> acceptTypes;
  final bool allowMultiple;
  final bool captureOnly;

  static const _imageExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.heic',
    '.heif',
    '.bmp',
  };

  List<String> get _types => [
    for (final type in acceptTypes)
      for (final part in type.split(','))
        if (part.trim().isNotEmpty) part.trim().toLowerCase(),
  ];

  bool get acceptsImages {
    final types = _types;
    if (types.isEmpty) return true;
    return types.any(
      (type) =>
          type == '*/*' ||
          type.startsWith('image/') ||
          _imageExtensions.contains(type),
    );
  }

  List<OcnoFileSource> get sources {
    if (captureOnly && acceptsImages) return const [OcnoFileSource.camera];
    return [
      if (acceptsImages) ...[OcnoFileSource.camera, OcnoFileSource.gallery],
      OcnoFileSource.files,
    ];
  }

  XTypeGroup get typeGroup {
    final types = _types.where((type) => type != '*/*');
    return XTypeGroup(
      label: 'files',
      mimeTypes: [
        for (final type in types)
          if (type.contains('/')) type,
      ],
      extensions: [
        for (final type in types)
          if (type.startsWith('.')) type.substring(1),
      ],
    );
  }
}

abstract final class OcnoFilePicker {
  static Future<List<XFile>> pick(
    BuildContext context,
    OcnoFileRequest request,
    OcnoAppearance appearance,
  ) async {
    final sources = request.sources;
    final source = sources.length == 1
        ? sources.single
        : await _askSource(context, sources, appearance);
    return switch (source) {
      null => const [],
      OcnoFileSource.camera => _fromCamera(),
      OcnoFileSource.gallery => _fromGallery(request.allowMultiple),
      OcnoFileSource.files => _fromFiles(request),
    };
  }

  static Future<List<XFile>> _fromCamera() async {
    final photo = await ImagePicker().pickImage(source: ImageSource.camera);
    return [?photo];
  }

  static Future<List<XFile>> _fromGallery(bool allowMultiple) async {
    final picker = ImagePicker();
    if (allowMultiple) return picker.pickMultiImage();
    final image = await picker.pickImage(source: ImageSource.gallery);
    return [?image];
  }

  static Future<List<XFile>> _fromFiles(OcnoFileRequest request) async {
    final groups = [request.typeGroup];
    if (request.allowMultiple) {
      return openFiles(acceptedTypeGroups: groups);
    }
    final file = await openFile(acceptedTypeGroups: groups);
    return [?file];
  }

  static Future<OcnoFileSource?> _askSource(
    BuildContext context,
    List<OcnoFileSource> sources,
    OcnoAppearance appearance,
  ) => showModalBottomSheet<OcnoFileSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final source in sources)
            ListTile(
              leading: Icon(switch (source) {
                OcnoFileSource.camera => Icons.photo_camera_outlined,
                OcnoFileSource.gallery => Icons.photo_library_outlined,
                OcnoFileSource.files => Icons.insert_drive_file_outlined,
              }),
              title: Text(switch (source) {
                OcnoFileSource.camera => appearance.cameraLabel,
                OcnoFileSource.gallery => appearance.galleryLabel,
                OcnoFileSource.files => appearance.filesLabel,
              }),
              onTap: () => Navigator.of(context).pop(source),
            ),
        ],
      ),
    ),
  );
}

import 'package:flutter_test/flutter_test.dart';
import 'package:ocno_connector/src/ocno_file_picker.dart';

void main() {
  OcnoFileRequest request(
    List<String> acceptTypes, {
    bool allowMultiple = false,
    bool captureOnly = false,
  }) => OcnoFileRequest(
    acceptTypes: acceptTypes,
    allowMultiple: allowMultiple,
    captureOnly: captureOnly,
  );

  test('no accept types allow photos and files', () {
    expect(request(const []).sources, [
      OcnoFileSource.camera,
      OcnoFileSource.gallery,
      OcnoFileSource.files,
    ]);
    expect(request(const ['']).acceptsImages, isTrue);
  });

  test('images and pdf allow photos and files', () {
    final types = request(const ['image/*,application/pdf']);

    expect(types.acceptsImages, isTrue);
    expect(types.typeGroup.mimeTypes, ['image/*', 'application/pdf']);
  });

  test('pdf only goes straight to files', () {
    final pdf = request(const ['application/pdf', '.pdf']);

    expect(pdf.sources, [OcnoFileSource.files]);
    expect(pdf.typeGroup.mimeTypes, ['application/pdf']);
    expect(pdf.typeGroup.extensions, ['pdf']);
  });

  test('image extensions count as images', () {
    expect(request(const ['.JPG']).acceptsImages, isTrue);
  });

  test('capture goes straight to the camera', () {
    expect(request(const ['image/*'], captureOnly: true).sources, [
      OcnoFileSource.camera,
    ]);
  });

  test('capture of a non-image falls back to files', () {
    expect(request(const ['application/pdf'], captureOnly: true).sources, [
      OcnoFileSource.files,
    ]);
  });

  test('any type leaves the file picker open to everything', () {
    final group = request(const ['*/*']).typeGroup;

    expect(group.mimeTypes, isEmpty);
    expect(group.extensions, isEmpty);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:okno_connector/src/okno_file_picker.dart';

void main() {
  OknoFileRequest request(
    List<String> acceptTypes, {
    bool allowMultiple = false,
    bool captureOnly = false,
  }) => OknoFileRequest(
    acceptTypes: acceptTypes,
    allowMultiple: allowMultiple,
    captureOnly: captureOnly,
  );

  test('no accept types allow photos and files', () {
    expect(request(const []).sources, [
      OknoFileSource.camera,
      OknoFileSource.gallery,
      OknoFileSource.files,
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

    expect(pdf.sources, [OknoFileSource.files]);
    expect(pdf.typeGroup.mimeTypes, ['application/pdf']);
    expect(pdf.typeGroup.extensions, ['pdf']);
  });

  test('image extensions count as images', () {
    expect(request(const ['.JPG']).acceptsImages, isTrue);
  });

  test('capture goes straight to the camera', () {
    expect(request(const ['image/*'], captureOnly: true).sources, [
      OknoFileSource.camera,
    ]);
  });

  test('capture of a non-image falls back to files', () {
    expect(request(const ['application/pdf'], captureOnly: true).sources, [
      OknoFileSource.files,
    ]);
  });

  test('any type leaves the file picker open to everything', () {
    final group = request(const ['*/*']).typeGroup;

    expect(group.mimeTypes, isEmpty);
    expect(group.extensions, isEmpty);
  });
}

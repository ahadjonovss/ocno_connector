import 'package:flutter/widgets.dart';

class OknoAppearance {
  const OknoAppearance({
    this.title = 'Support',
    this.backgroundColor,
    this.foregroundColor,
    this.errorMessage =
        'Could not open the chat. Check your connection and try again.',
    this.retryLabel = 'Try again',
    this.cameraLabel = 'Camera',
    this.galleryLabel = 'Photo library',
    this.filesLabel = 'Files',
  });

  final String title;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final String errorMessage;
  final String retryLabel;
  final String cameraLabel;
  final String galleryLabel;
  final String filesLabel;
}

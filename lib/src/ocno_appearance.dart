import 'package:flutter/widgets.dart';

/// The colours and texts of the chat screen.
///
/// Every text the package shows is here, so the app can pass its own
/// translations. Give `OcnoChat.setAppearance` a new one when the app's
/// language changes.
class OcnoAppearance {
  /// Creates the look of the chat screen; every field has an English default.
  const OcnoAppearance({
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

  /// The title in the header.
  final String title;

  /// The colour of the header and behind the page; the theme's by default.
  final Color? backgroundColor;

  /// The colour of the title and the back button; the theme's by default.
  final Color? foregroundColor;

  /// Shown when the chat link or the page fails to load.
  final String errorMessage;

  /// The button under [errorMessage] that loads the chat again.
  final String retryLabel;

  /// The choice that takes a photo, when the chat's attach button is tapped.
  final String cameraLabel;

  /// The choice that picks photos from the library.
  final String galleryLabel;

  /// The choice that picks files, such as PDFs.
  final String filesLabel;
}

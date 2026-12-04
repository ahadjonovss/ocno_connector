## 0.1.1

* Declares Android and iOS support; pub.dev listed Android only.
* API docs for `OknoChat`, `OknoAppearance` and `OknoChatPage`.
* Keeps `package:flutter/material.dart` while it is deprecated on newer
  Flutter, so the package still works from Flutter 3.38.

## 0.1.0

* First release: `OknoChat.setup` / `open` / `logout`, the `hasUnread` flag fed
  by your own pushes, and `OknoChatPage` for apps that build their own route.
* The chat page loads a fresh link on every open, shows a retry screen when
  the link or the page fails, and opens links to other hosts outside the app.
* Photo and file uploads on Android (camera, photo library, files); iOS uses
  WKWebView's own picker.

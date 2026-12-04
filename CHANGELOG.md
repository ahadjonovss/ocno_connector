## 0.2.0

* **Breaking:** `OknoChat.handlePush` returns `Future<bool>`. It now draws the
  reply as a notification on Android (and on iOS with
  `OknoNotificationAppearance.showInForegroundOnIOS`) besides setting the
  unread flag, and does nothing while the chat is open.
* **Breaking:** `OknoChatPage` takes no required arguments: by default it uses
  what `OknoChat.setup` got, including the link cache.
* Reply notifications through `flutter_local_notifications`, set with the new
  `OknoNotificationAppearance` (channel, icon, colour, title).
  `OknoChat.handleBackgroundPush` for the app's background message handler.
* Taps: the package's own tap callback, `handleNotificationResponse` for apps
  that keep theirs, `openIfLaunchedFromChat` for cold start and
  `handleOpenedPush` for pushes the system drew.
* The unread flag is kept on disk, survives a restart, picks up background
  replies on resume and can follow an optional `unreadProvider`.
* The chat link is cached for `linkTtl` (23 hours by default), refetched once
  if a cached link fails, and fetched ahead with `prefetchLink`. `logout`
  drops it.
* Hosts the first load redirects to and subdomains of the chat host stay in
  the WebView; before, a redirect opened the chat in the browser.
* `open` opens the chat once on a double tap.
* Late page signals from a load that was retried no longer change the
  screen's state.
* `logout(clearWebViewData: false)` keeps the app's other WebView sessions.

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

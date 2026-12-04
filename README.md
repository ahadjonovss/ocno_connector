# okno_connector

okno space in-app support chat for Flutter apps. okno space has no mobile SDK:
the chat is a web page your app opens in a WebView. This package is that
WebView screen, plus the parts every app would otherwise write again: a fresh
chat link on each open, photo and PDF uploads on Android, links opened outside
the app, a retry screen, and an unread flag.

## How it fits together

1. The customer taps Support. The app calls `OknoChat.open()`.
2. The package asks your `linkProvider` for a chat link. It calls **your**
   backend, which calls `POST https://ocno.space/api/v1/app-chat/sessions` with
   the okno space API key and returns the `url`.
3. The package opens that url in a full-screen WebView.

The okno space API key stays on your backend. Never call okno space from the
app: anyone with the key can open any customer's chat by their `externalId`.

## Installation

```bash
flutter pub add okno_connector
```

### iOS

Add to `ios/Runner/Info.plist`, for the photo button in the chat:

```xml
<key>NSCameraUsageDescription</key>
<string>Take a photo to send to support.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Choose a photo to send to support.</string>
```

### Android

Nothing to add. Camera, photo library and file picking go through
`image_picker` and `file_selector`, which need no permissions in the manifest.
If your app declares `android.permission.CAMERA`, `image_picker` asks for it
before taking a photo.

## Usage

```dart
OknoChat.setup(
  linkProvider: () async {
    final response = await api.post('/support/chat-session');
    return Uri.parse(response.data['url'] as String);
  },
  navigatorKey: rootNavigatorKey,
  appearance: const OknoAppearance(title: 'Support'),
  onError: (error, stackTrace) => Sentry.captureException(error, stackTrace: stackTrace),
);

await OknoChat.open();
```

`open` also takes a `context` instead of the `navigatorKey`. With go_router or
your own routes, put `OknoChatPage(linkProvider: ...)` on a route instead.

`OknoAppearance` holds the header colours and every text the package shows:
the title, the error and retry texts, and the camera / photo library / files
choices. Pass a new one with `OknoChat.setAppearance` when the app's language
changes.

On logout:

```dart
await OknoChat.logout();
```

It clears the unread flag and the WebView's cookies and local storage, so the
next customer on the device does not open the previous one's chat.

## Unread flag and pushes

okno space can POST every agent reply to a webhook on your backend (okno space:
Integrations → Mobile App Chat → Outgoing webhook URL). Your backend verifies
`x-onedesk-signature` and sends its usual FCM push. Put `source: okno_chat` in
the push data, or pass your own `isChatPush` to `setup`.

```dart
FirebaseMessaging.onMessage.listen((message) {
  if (OknoChat.handlePush(message.data)) {
    if (!OknoChat.isOpen.value) showLocalNotification(message);
    return;
  }
  handleOtherPush(message);
});

FirebaseMessaging.onMessageOpenedApp.listen((message) {
  if (OknoChat.isChatPush(message.data)) OknoChat.open();
});
```

- `handlePush` answers whether the push was the chat's and, unless the chat
  is open, sets `hasUnread`.
- `hasUnread` is a `ValueListenable<bool>` for the dot on the Support button.
  Opening the chat clears it; so does `markRead`.
- `isOpen` tells whether the chat is on screen, so the app need not show a
  notification for a reply the customer already sees.

## What the chat page does

- Asks `linkProvider` for a new link on every open: a link lives 24 hours.
- Shows a loader until the page is in, and a retry screen when the link
  request or the page itself fails.
- Keeps pages of the chat's own host in the WebView and opens everything else
  (`https` links to other sites, `tel:`, `mailto:`, `whatsapp:`) outside the
  app.
- On Android, answers the chat's attach button with a choice of camera, photo
  library or files, following what the button accepts. On iOS, WKWebView shows
  its own picker.

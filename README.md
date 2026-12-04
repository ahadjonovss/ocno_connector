# okno_connector

[okno space](https://ocno.space) in-app support chat for Flutter apps. okno
space (its site lives at `ocno.space`) has no mobile SDK: the chat is a web page
your app opens in a WebView. This package is that screen, plus everything
around it an app would otherwise write again:

- the chat screen, with photo and PDF uploads on Android, links opened outside
  the app and a retry screen;
- a chat link cached for 23 hours, so the chat opens without a round trip to
  your backend;
- reply notifications drawn by the package, in the foreground and from the
  background message handler, that open the chat when tapped, cold start
  included;
- an unread flag kept on disk, so it survives a restart and picks up replies
  that came while the app was closed.

The app keeps only the wiring: `setup`, forwarding pushes, and a button.

## How it fits together

1. The customer taps Support. The app calls `OknoChat.open()`.
2. The package takes the cached chat link, or asks your `linkProvider` for
   one. That calls **your** backend, which calls
   `POST https://ocno.space/api/v1/app-chat/sessions` with the okno space API
   key and returns the `url`.
3. The package opens that url in a full-screen WebView.
4. An agent replies. okno space posts it to your backend's webhook, your
   backend sends an FCM push, the package draws it and sets the unread flag.

The okno space API key stays on your backend. Never call okno space from the
app: anyone with the key can open any customer's chat by their `externalId`.
The customer's name, phone and ids go into that backend request too, not into
the app.

## Installation

```bash
flutter pub add okno_connector
```

### Android

`flutter_local_notifications` needs core library desugaring in
`android/app/build.gradle.kts`:

```kotlin
android {
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

and, for Android 13 and later, the notification permission in
`AndroidManifest.xml`; ask for it at runtime as the app already does for its
other pushes:

```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
```

Camera, photo library and file picking go through `image_picker` and
`file_selector` and need no permissions. If the app declares
`android.permission.CAMERA`, `image_picker` asks for it before taking a photo.

### iOS

Add to `ios/Runner/Info.plist`, for the photo button in the chat:

```xml
<key>NSCameraUsageDescription</key>
<string>Take a photo to send to support.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Choose a photo to send to support.</string>
```

## Backend push contract

okno space posts every agent reply to a webhook on your backend (okno space:
Integrations → Mobile App Chat → Outgoing webhook URL). Your backend verifies
`x-onedesk-signature` (`sha256=` + HMAC-SHA256 of the raw body with the
channel's signing secret), answers `200` within 10 seconds, and sends one FCM
v1 message to the customer's devices:

```json
{
  "message": {
    "token": "<fcm token>",
    "data": {
      "source": "okno_chat",
      "title": "Support",
      "body": "Your order is on its way"
    },
    "android": {
      "priority": "high"
    },
    "apns": {
      "payload": {
        "aps": {
          "alert": { "title": "Support", "body": "Your order is on its way" },
          "sound": "default"
        }
      }
    }
  }
}
```

- **Android: data only.** No top-level `notification` block, so the push
  reaches the app's handlers in every state and the package draws it with the
  app's channel and icon.
- **iOS: an APNs alert** through the `apns` override. The system draws it in
  the background; `data.source` tells the app it is the chat's.
- `source: okno_chat` is the default marker. Pass `isChatPush` to `setup` and
  `handleBackgroundPush` to use your own.

## Wiring it into an app

### Setup

Call `setup` after `WidgetsFlutterBinding.ensureInitialized()` and after the
app's own `FlutterLocalNotificationsPlugin.initialize`, if it has one:

```dart
const chatNotification = OknoNotificationAppearance(
  channelId: 'alif_business_default',
  channelName: 'Notifications',
  icon: 'ic_notification',
  color: Color(0xFF39B980),
);

OknoChat.setup(
  linkProvider: () async {
    final response = await api.post('/support/chat-session');
    return Uri.parse(response.data['url'] as String);
  },
  navigatorKey: rootNavigatorKey,
  appearance: const OknoAppearance(title: 'Support'),
  notification: chatNotification,
  onError: (error, stackTrace) =>
      Sentry.captureException(error, stackTrace: stackTrace),
);
```

`OknoAppearance` holds the header colours and every text the package shows.
Pass a new one with `OknoChat.setAppearance` when the app's language changes.

### Opening the chat

```dart
ValueListenableBuilder(
  valueListenable: OknoChat.hasUnread,
  builder: (context, hasUnread, _) => IconButton(
    onPressed: OknoChat.open,
    icon: Badge(isLabelVisible: hasUnread, child: const Icon(Icons.chat)),
  ),
);
```

`open` also takes a `context` instead of the `navigatorKey`, and opens the
chat once however fast it is tapped. With go_router, put
`const OknoChatPage()` on a route; it uses the setup and its link cache.

After login, `OknoChat.prefetchLink()` fetches the link ahead of time, so the
first opening is fast too.

### Foreground pushes

```dart
FirebaseMessaging.onMessage.listen((message) async {
  if (await OknoChat.handlePush(message.data)) return;
  handleOtherPush(message);
});
```

`handlePush` answers whether the push was the chat's. While the chat is open
it does nothing more. Otherwise it sets `hasUnread` and, on Android, draws the
notification. On iOS it does not draw by default: that needs
`flutter_local_notifications` to be the `UNUserNotificationCenter` delegate,
which `firebase_messaging` also wants to be. Pass
`showInForegroundOnIOS: true` in `OknoNotificationAppearance` if your app has
sorted that out.

### Background pushes

The background handler runs in an isolate of its own, where `setup` was never
called, so pass it the same notification settings:

```dart
@pragma('vm:entry-point')
Future<void> onBackgroundMessage(RemoteMessage message) async {
  if (await OknoChat.handleBackgroundPush(
    message.data,
    notification: chatNotification,
  )) {
    return;
  }
  // the app's own background pushes
}

FirebaseMessaging.onBackgroundMessage(onBackgroundMessage);
```

It saves the unread flag to disk and, on Android, draws the notification. The
app picks the flag up on resume by itself; `OknoChat.refreshUnread()` does it
on demand.

### Taps and cold start

- **Notifications the package drew** (Android, and iOS in the foreground with
  `showInForegroundOnIOS`) open the chat when tapped. When the tap launched
  the app, call once the navigator is built:

  ```dart
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => OknoChat.openIfLaunchedFromChat(),
  );
  ```

- **Pushes the system drew** (iOS APNs alerts): forward the opened push.

  ```dart
  FirebaseMessaging.onMessageOpenedApp.listen(
    (message) => OknoChat.handleOpenedPush(message.data),
  );
  final initial = await FirebaseMessaging.instance.getInitialMessage();
  if (initial != null) OknoChat.handleOpenedPush(initial.data);
  ```

> **One tap callback per app.** `FlutterLocalNotificationsPlugin.initialize`
> is global and the last call's callback wins. `setup` initializes the plugin
> with the package's callback, so call it after the app's own `initialize`.
> If the app needs a tap callback of its own, pass
> `initializeNotifications: false` to `setup` and forward taps:
>
> ```dart
> await plugin.initialize(
>   settings: settings,
>   onDidReceiveNotificationResponse: (response) {
>     if (OknoChat.handleNotificationResponse(response)) return;
>     handleOtherTap(response);
>   },
> );
> ```

### Logout

```dart
await OknoChat.logout();
```

It clears the unread flag, the cached link and the chat notification, and the
cookies and local storage of **every** WebView in the app: neither platform
can clear them for one site. If the app has other WebViews whose sign-in must
survive, pass `clearWebViewData: false`; the next customer on the device then
gets their own chat as soon as the app asks for a new link, since the cached
one is gone.

## Unread flag

`OknoChat.hasUnread` is a `ValueListenable<bool>` for the dot on the Support
button. It is kept on disk, set by chat pushes, cleared when the chat opens,
by `markRead` and by `logout`, and read again on every resume.

If your backend can tell whether the customer has unread replies, pass
`unreadProvider` to `setup`: the package asks it on setup and on every resume,
and its answer overrides the local flag.

## What the chat page does

- Reuses the cached link for `linkTtl` (23 hours by default; okno space links
  live 24) and asks `linkProvider` for a new one after that. If a cached link
  fails to load, it gets a fresh one and tries once more by itself.
- Shows a loader until the page is in, and a retry screen when the link
  request or the page fails.
- Keeps the chat's host, its subdomains and any host the first load redirects
  to inside the WebView, and opens everything else (`https` links to other
  sites, `tel:`, `mailto:`, `whatsapp:`) outside the app.
- On Android, answers the chat's attach button with a choice of camera, photo
  library or files, following what the button accepts. On iOS, WKWebView shows
  its own picker.

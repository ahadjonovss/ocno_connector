/// Returns a fresh chat link for the signed-in customer.
///
/// Calls your backend, which calls okno space's
/// `POST /api/v1/app-chat/sessions` with the API key and hands back its `url`.
/// Never call okno space from the app itself.
typedef OknoLinkProvider = Future<Uri> Function();

/// Tells whether a push's data is a chat reply.
typedef OknoPushMatcher = bool Function(Map<String, dynamic> data);

/// Answers whether the customer has unread chat replies, as your backend
/// knows it.
typedef OknoUnreadProvider = Future<bool> Function();

/// Gets an error the chat recovered from, for crash reporting.
typedef OknoErrorHandler = void Function(Object error, StackTrace stackTrace);

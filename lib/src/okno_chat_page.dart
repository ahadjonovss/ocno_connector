import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:okno_connector/src/okno_appearance.dart';
import 'package:okno_connector/src/okno_chat.dart';
import 'package:okno_connector/src/okno_chat_state.dart';
import 'package:okno_connector/src/okno_file_picker.dart';
import 'package:okno_connector/src/okno_navigation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// The chat screen: a header and the okno space chat page in a WebView.
///
/// [OknoChat.open] pushes it for you. Put it on a route yourself when the app
/// builds its routes, as with go_router:
///
/// ```dart
/// GoRoute(
///   path: '/support',
///   builder: (_, _) => OknoChatPage(linkProvider: fetchChatLink),
/// )
/// ```
///
/// Asks [linkProvider] for a new link each time it is built, shows a loader
/// until the page is in and a retry screen if the link or the page fails.
class OknoChatPage extends StatefulWidget {
  /// Creates the chat screen for the link [linkProvider] returns.
  const OknoChatPage({
    required this.linkProvider,
    this.appearance = const OknoAppearance(),
    this.onError,
    super.key,
  });

  /// Returns a fresh chat link from your backend.
  final OknoLinkProvider linkProvider;

  /// The header colours and texts of the screen.
  final OknoAppearance appearance;

  /// Gets every error the screen recovers from, for crash reporting.
  final OknoErrorHandler? onError;

  @override
  State<OknoChatPage> createState() => _OknoChatPageState();
}

enum _Status { loading, ready, failed }

class _OknoChatPageState extends State<OknoChatPage> {
  late final WebViewController _controller;
  var _status = _Status.loading;
  Uri? _chatUri;
  var _loadId = 0;

  @override
  void initState() {
    super.initState();
    OknoChatState.opened();
    _controller = _createController();
    unawaited(_load());
  }

  @override
  void dispose() {
    _loadId++;
    OknoChatState.closed();
    super.dispose();
  }

  WebViewController _createController() {
    final controller = WebViewController();
    unawaited(controller.setJavaScriptMode(JavaScriptMode.unrestricted));
    unawaited(
      controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _onNavigationRequest,
          onPageFinished: (_) => _onPageFinished(),
          onWebResourceError: _onWebResourceError,
        ),
      ),
    );
    final backgroundColor = widget.appearance.backgroundColor;
    if (backgroundColor != null) {
      unawaited(controller.setBackgroundColor(backgroundColor));
    }
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      unawaited(platform.setOnShowFileSelector(_pickFiles));
    }
    return controller;
  }

  Future<void> _load() async {
    final loadId = ++_loadId;
    _setStatus(_Status.loading);
    try {
      final uri = await widget.linkProvider();
      if (loadId != _loadId) return;
      _chatUri = uri;
      await _controller.loadRequest(uri);
    } catch (error, stackTrace) {
      widget.onError?.call(error, stackTrace);
      if (loadId == _loadId) _setStatus(_Status.failed);
    }
  }

  void _onPageFinished() {
    if (_status == _Status.loading && _chatUri != null) {
      _setStatus(_Status.ready);
    }
  }

  void _onWebResourceError(WebResourceError error) {
    if (error.isForMainFrame == false) return;
    widget.onError?.call(
      StateError('okno space chat failed to load: ${error.description}'),
      StackTrace.current,
    );
    _setStatus(_Status.failed);
  }

  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    final target = Uri.tryParse(request.url);
    if (target == null || !request.isMainFrame) {
      return NavigationDecision.navigate;
    }
    if (OknoNavigation.staysInChat(chat: _chatUri, target: target)) {
      return NavigationDecision.navigate;
    }
    unawaited(_openExternally(target));
    return NavigationDecision.prevent;
  }

  Future<void> _openExternally(Uri target) async {
    try {
      await launchUrl(target, mode: LaunchMode.externalApplication);
    } catch (error, stackTrace) {
      widget.onError?.call(error, stackTrace);
    }
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    if (!mounted) return const [];
    try {
      final files = await OknoFilePicker.pick(
        context,
        OknoFileRequest(
          acceptTypes: params.acceptTypes,
          allowMultiple: params.mode == FileSelectorMode.openMultiple,
          captureOnly: params.isCaptureEnabled,
        ),
        widget.appearance,
      );
      return [for (final file in files) Uri.file(file.path).toString()];
    } catch (error, stackTrace) {
      widget.onError?.call(error, stackTrace);
      return const [];
    }
  }

  void _setStatus(_Status status) {
    if (!mounted || _status == status) return;
    setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final appearance = widget.appearance;
    return Scaffold(
      backgroundColor: appearance.backgroundColor,
      appBar: AppBar(
        title: Text(appearance.title),
        backgroundColor: appearance.backgroundColor,
        foregroundColor: appearance.foregroundColor,
      ),
      body: SafeArea(
        top: false,
        child: switch (_status) {
          _Status.failed => _ErrorView(appearance: appearance, onRetry: _load),
          _Status.loading || _Status.ready => Stack(
            children: [
              WebViewWidget(controller: _controller),
              if (_status == _Status.loading)
                const Center(child: CircularProgressIndicator()),
            ],
          ),
        },
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.appearance, required this.onRetry});

  final OknoAppearance appearance;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(appearance.errorMessage, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: Text(appearance.retryLabel),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:ocno_connector/src/ocno_appearance.dart';
import 'package:ocno_connector/src/ocno_chat.dart';
import 'package:ocno_connector/src/ocno_chat_state.dart';
import 'package:ocno_connector/src/ocno_file_picker.dart';
import 'package:ocno_connector/src/ocno_link_cache.dart';
import 'package:ocno_connector/src/ocno_navigation.dart';
import 'package:ocno_connector/src/ocno_types.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// The chat screen: a header and the okno space chat page in a WebView.
///
/// [OcnoChat.open] pushes it for you. Put it on a route yourself when the app
/// builds its routes, as with go_router:
///
/// ```dart
/// GoRoute(path: '/support', builder: (_, _) => const OcnoChatPage())
/// ```
///
/// Without arguments it uses what [OcnoChat.setup] got, including its link
/// cache. Shows a loader until the page is in and a retry screen if the link
/// or the page fails. A cached link that fails to load is replaced with a
/// fresh one once, by itself.
class OcnoChatPage extends StatefulWidget {
  /// Creates the chat screen.
  const OcnoChatPage({
    this.linkProvider,
    this.appearance,
    this.onError,
    super.key,
  });

  /// Returns a fresh chat link on every opening, bypassing the cache of
  /// [OcnoChat.setup]; that cache is used when `null`.
  final OcnoLinkProvider? linkProvider;

  /// The header colours and texts; [OcnoChat.appearance] when `null`.
  final OcnoAppearance? appearance;

  /// Gets every error the screen recovers from; the `onError` of
  /// [OcnoChat.setup] when `null`.
  final OcnoErrorHandler? onError;

  @override
  State<OcnoChatPage> createState() => _OcnoChatPageState();
}

enum _Status { loading, ready, failed }

class _OcnoChatPageState extends State<OcnoChatPage> {
  late final WebViewController _controller;
  var _status = _Status.loading;
  var _chatHosts = <String>{};
  var _loadId = 0;
  int? _pageLoadId;
  var _usedCachedLink = false;

  OcnoAppearance get _appearance => widget.appearance ?? OcnoChat.appearance;

  bool get _isLoadingPage => _pageLoadId != null && _pageLoadId == _loadId;

  @override
  void initState() {
    super.initState();
    OcnoChatState.opened();
    _controller = _createController();
    unawaited(_load());
  }

  @override
  void dispose() {
    _loadId++;
    OcnoChatState.closed();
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
    final backgroundColor = _appearance.backgroundColor;
    if (backgroundColor != null) {
      unawaited(controller.setBackgroundColor(backgroundColor));
    }
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      unawaited(platform.setOnShowFileSelector(_pickFiles));
    }
    return controller;
  }

  Future<OcnoLink> _link({required bool refresh}) async {
    final provider = widget.linkProvider;
    if (provider != null) return (uri: await provider(), fromCache: false);
    return OcnoChatState.requireLinkCache().get(refresh: refresh);
  }

  Future<void> _load({bool refresh = false}) async {
    final loadId = ++_loadId;
    _pageLoadId = null;
    _usedCachedLink = false;
    _setStatus(_Status.loading);
    try {
      final link = await _link(refresh: refresh);
      if (loadId != _loadId) return;
      _usedCachedLink = link.fromCache;
      _chatHosts = {link.uri.host.toLowerCase()};
      _pageLoadId = loadId;
      await _controller.loadRequest(link.uri);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      if (loadId == _loadId) _fail();
    }
  }

  void _fail() {
    if (_usedCachedLink) {
      unawaited(_load(refresh: true));
      return;
    }
    _setStatus(_Status.failed);
  }

  void _onPageFinished() {
    if (_isLoadingPage && _status == _Status.loading) {
      _setStatus(_Status.ready);
    }
  }

  void _onWebResourceError(WebResourceError error) {
    if (!_isLoadingPage || error.isForMainFrame == false) return;
    _report(
      StateError('okno space chat failed to load: ${error.description}'),
      StackTrace.current,
    );
    _fail();
  }

  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    final target = Uri.tryParse(request.url);
    if (target == null || !request.isMainFrame) {
      return NavigationDecision.navigate;
    }
    if (_isLoadingPage &&
        _status == _Status.loading &&
        OcnoNavigation.isWeb(target)) {
      _chatHosts = {..._chatHosts, target.host.toLowerCase()};
      return NavigationDecision.navigate;
    }
    if (OcnoNavigation.staysInChat(chatHosts: _chatHosts, target: target)) {
      return NavigationDecision.navigate;
    }
    unawaited(_openExternally(target));
    return NavigationDecision.prevent;
  }

  Future<void> _openExternally(Uri target) async {
    try {
      await launchUrl(target, mode: LaunchMode.externalApplication);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    if (!mounted) return const [];
    try {
      final files = await OcnoFilePicker.pick(
        context,
        OcnoFileRequest(
          acceptTypes: params.acceptTypes,
          allowMultiple: params.mode == FileSelectorMode.openMultiple,
          captureOnly: params.isCaptureEnabled,
        ),
        _appearance,
      );
      return [for (final file in files) Uri.file(file.path).toString()];
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return const [];
    }
  }

  void _report(Object error, StackTrace stackTrace) =>
      (widget.onError ?? OcnoChatState.onError)?.call(error, stackTrace);

  void _setStatus(_Status status) {
    if (!mounted || _status == status) return;
    setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final appearance = _appearance;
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

  final OcnoAppearance appearance;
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

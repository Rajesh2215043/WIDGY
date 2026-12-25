import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../models/catalog.dart';
import '../models/widget_content.dart';
import '../models/widget_style.dart';

/// One render the preview asked for. [content] travels with the request so
/// the preview never waits for the debounced content write; [refreshKey]
/// changes when live data or the minute ticks and forces a fresh bitmap.
class PreviewRequest {
  PreviewRequest(
    this.design,
    this.style,
    this.size,
    this.content, {
    this.refreshKey = '',
  }) : contentJson = jsonEncode(content.toJson());

  final String design;
  final WidgetStyle style;
  final SizeInfo size;
  final WidgetContent content;
  final String contentJson;
  final String refreshKey;

  @override
  bool operator ==(Object other) =>
      other is PreviewRequest &&
      other.design == design &&
      other.style == style &&
      other.size.id == size.id &&
      other.contentJson == contentJson &&
      other.refreshKey == refreshKey;

  @override
  int get hashCode =>
      Object.hash(design, style, size.id, contentJson, refreshKey);
}

typedef PreviewRenderer =
    Future<Uint8List> Function(PreviewRequest request, int requestId);

/// Coalesces preview requests: one render is in flight at a time and only the
/// latest pending request runs when it finishes. Rapid edits (a slider drag,
/// typing) merge into a single follow-up render, while a stale in-flight reply
/// is simply the frame before the latest one.
class PreviewScheduler {
  PreviewScheduler({
    required this.render,
    this.onFrame,
    this.debounce = const Duration(milliseconds: 48),
  });

  final PreviewRenderer render;
  final void Function(Uint8List frame)? onFrame;
  final Duration debounce;

  PreviewRequest? _pending;
  PreviewRequest? _lastRequested;
  bool _inFlight = false;
  bool _hasRendered = false;
  bool _disposed = false;
  Timer? _timer;
  int _nextRequestId = 0;

  void request(PreviewRequest request) {
    if (_disposed || request == _lastRequested) return;
    _lastRequested = request;
    _pending = request;
    // While a render is in flight the completion handler schedules the
    // latest pending request; scheduling here would only add timers.
    if (_inFlight) return;
    _timer?.cancel();
    _timer = Timer(_hasRendered ? debounce : Duration.zero, _pump);
  }

  void _pump() {
    _timer = null;
    if (_disposed || _inFlight || _pending == null) return;
    final request = _pending!;
    _pending = null;
    final requestId = ++_nextRequestId;
    _inFlight = true;
    Future<Uint8List>.sync(() => render(request, requestId))
        .then(
          (bytes) {
            if (_disposed) return;
            _hasRendered = true;
            if (bytes.isNotEmpty) onFrame?.call(bytes);
          },
          onError: (Object _) {
            // Keep the previous frame; the next edit tries again.
          },
        )
        .whenComplete(() {
          _inFlight = false;
          if (_disposed || _pending == null) return;
          _timer?.cancel();
          _timer = Timer(debounce, _pump);
        });
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _pending = null;
  }
}

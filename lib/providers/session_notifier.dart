import 'dart:async';
import 'package:flutter/foundation.dart';

/// Owns stream subscriptions and ignores completions from a closed user session.
class SessionNotifier extends ChangeNotifier {
  final Map<String, StreamSubscription<dynamic>> _subscriptions = {};
  bool _disposed = false;

  void watch(String key, StreamSubscription<dynamic> subscription) {
    _subscriptions.remove(key)?.cancel();
    if (_disposed) {
      subscription.cancel();
    } else {
      _subscriptions[key] = subscription;
    }
  }

  /// Cancels one subscription; a no-op once disposed or if [key] is unknown.
  void unwatch(String key) {
    _subscriptions.remove(key)?.cancel();
  }

  bool _loadFailed = false;

  /// True when the last attempt to load this provider's list failed, so
  /// screens can show an error with Retry instead of an empty list that
  /// reads as "nothing here". Separate from action errors (a failed save
  /// must not hide data that loaded fine).
  bool get loadFailed => _loadFailed;

  @protected
  void markLoaded() => _loadFailed = false;

  @protected
  void markLoadFailed(Object error) {
    debugPrint('$runtimeType load failed: $error');
    _loadFailed = true;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
    super.dispose();
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Signs the user out after three minutes without touch, pointer, or keyboard
/// activity. Time spent outside the app also counts as inactivity.
class IdleTimeoutGuard extends StatefulWidget {
  const IdleTimeoutGuard({
    super.key,
    required this.child,
    required this.onTimeout,
  });

  final Widget child;
  final Future<void> Function() onTimeout;

  @override
  State<IdleTimeoutGuard> createState() => _IdleTimeoutGuardState();
}

class _IdleTimeoutGuardState extends State<IdleTimeoutGuard>
    with WidgetsBindingObserver {
  static const _timeout = Duration(minutes: 3);

  Timer? _timer;
  DateTime? _backgroundedAt;
  late DateTime _lastActivityAt;
  bool _isTimingOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastActivityAt = DateTime.now();
    _scheduleTimeout();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        final backgroundedAt = _backgroundedAt;
        _backgroundedAt = null;
        if (backgroundedAt != null &&
            DateTime.now().difference(backgroundedAt) >= _timeout) {
          _triggerTimeout();
        } else {
          _checkForTimeout();
        }
        return;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _backgroundedAt ??= DateTime.now();
        _timer?.cancel();
        return;
      case AppLifecycleState.detached:
        _timer?.cancel();
        return;
    }
  }

  void _recordActivity() {
    if (_isTimingOut) return;
    _lastActivityAt = DateTime.now();
    _scheduleTimeout();
  }

  void _scheduleTimeout() {
    _timer?.cancel();
    final elapsed = DateTime.now().difference(_lastActivityAt);
    final remaining = _timeout - elapsed;
    _timer = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      _checkForTimeout,
    );
  }

  void _checkForTimeout() {
    if (_isTimingOut) return;
    if (DateTime.now().difference(_lastActivityAt) < _timeout) {
      _scheduleTimeout();
      return;
    }

    _triggerTimeout();
  }

  void _triggerTimeout() {
    if (_isTimingOut) return;
    _isTimingOut = true;
    widget.onTimeout();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          _recordActivity();
        }
        return KeyEventResult.ignored;
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _recordActivity(),
        onPointerMove: (_) => _recordActivity(),
        onPointerSignal: (_) => _recordActivity(),
        child: widget.child,
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import 'session_cubit.dart';

class AutoLock extends StatefulWidget {
  const AutoLock({super.key, required this.session, required this.child});

  final SessionCubit session;
  final Widget child;

  @override
  State<AutoLock> createState() => _AutoLockState();
}

class _AutoLockState extends State<AutoLock> with WidgetsBindingObserver {
  late DateTime _lastInput = widget.session.now();
  DateTime? _leftAt;
  late final Timer _idleCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _idleCheck = Timer.periodic(const Duration(seconds: 10), (_) => _onTick());
  }

  @override
  void dispose() {
    _idleCheck.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = widget.session.now();
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _leftAt ??= now;
      case AppLifecycleState.resumed:
        final leftAt = _leftAt;
        _leftAt = null;
        _lastInput = now;
        if (leftAt != null &&
            widget.session.policy.lockOnResume(leftAt: leftAt, now: now)) {
          widget.session.lock();
        }
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  void _onTick() {
    final idle = widget.session.policy.lockOnIdle(
      lastInput: _lastInput,
      now: widget.session.now(),
    );
    if (idle) widget.session.lock();
  }

  void _touched(PointerEvent _) => _lastInput = widget.session.now();

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _touched,
    onPointerMove: _touched,
    child: widget.child,
  );
}

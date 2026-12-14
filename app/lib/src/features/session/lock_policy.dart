class LockPolicy {
  const LockPolicy({
    this.backgroundLimit = const Duration(seconds: 30),
    this.idleLimit = const Duration(minutes: 5),
    this.passwordEvery = const Duration(days: 14),
  });

  final Duration backgroundLimit;
  final Duration idleLimit;
  final Duration passwordEvery;

  bool lockOnResume({required DateTime leftAt, required DateTime now}) =>
      _expired(leftAt, now, backgroundLimit);

  bool lockOnIdle({required DateTime lastInput, required DateTime now}) =>
      _expired(lastInput, now, idleLimit);

  bool needsPassword({required DateTime? lastPassword, required DateTime now}) {
    if (lastPassword == null) return true;
    final elapsed = now.difference(lastPassword);
    return elapsed.isNegative || elapsed >= passwordEvery;
  }

  // A negative gap means the clock was set back, which must not extend a session.
  bool _expired(DateTime since, DateTime now, Duration limit) {
    final elapsed = now.difference(since);
    return elapsed.isNegative || elapsed > limit;
  }
}

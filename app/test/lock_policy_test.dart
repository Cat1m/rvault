import 'package:app/src/features/session/lock_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = LockPolicy();
  final start = DateTime.utc(2026, 1, 1, 10);
  DateTime after(Duration d) => start.add(d);

  test('a quick app switch keeps the vault open', () {
    final now = after(const Duration(seconds: 30));
    expect(policy.lockOnResume(leftAt: start, now: now), isFalse);
  });

  test('more than 30 s in the background locks', () {
    final now = after(const Duration(seconds: 31));
    expect(policy.lockOnResume(leftAt: start, now: now), isTrue);
  });

  test('turning the clock back while away still locks', () {
    final now = after(const Duration(hours: -1));
    expect(policy.lockOnResume(leftAt: start, now: now), isTrue);
  });

  test('five minutes without a touch locks', () {
    bool idle(Duration d) => policy.lockOnIdle(lastInput: start, now: after(d));
    expect(idle(const Duration(minutes: 5)), isFalse);
    expect(idle(const Duration(minutes: 5, seconds: 1)), isTrue);
  });

  test('biometrics are enough for 14 days after the master password', () {
    final now = after(const Duration(days: 13, hours: 23));
    expect(policy.needsPassword(lastPassword: start, now: now), isFalse);
  });

  test('on day 14 the master password is asked again', () {
    final now = after(const Duration(days: 14));
    expect(policy.needsPassword(lastPassword: start, now: now), isTrue);
  });

  test('no record or a clock set back asks for the master password', () {
    final earlier = after(const Duration(days: -1));
    expect(policy.needsPassword(lastPassword: null, now: start), isTrue);
    expect(policy.needsPassword(lastPassword: start, now: earlier), isTrue);
  });
}

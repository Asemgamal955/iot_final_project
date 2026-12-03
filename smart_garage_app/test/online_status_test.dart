import 'package:flutter_test/flutter_test.dart';
import 'package:smart_garage_app/screens/dashboard_screen.dart';

void main() {
  test('uses server time when the local clock is wrong', () {
    const serverNow = 1700000000000;
    const localNow = serverNow - 18 * 60 * 60 * 1000;
    expect(isOnline(serverNow - 10000, nowMs: localNow, serverOffsetMs: serverNow - localNow), isTrue);
    expect(isOnline(serverNow - 60000, nowMs: localNow, serverOffsetMs: serverNow - localNow), isFalse);
    expect(isOnline(serverNow + 60000, nowMs: localNow, serverOffsetMs: serverNow - localNow), isFalse);
  });
}

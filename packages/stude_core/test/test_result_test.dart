import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

void main() {
  test('percent and json round trip', () {
    final t = TestResult(
        id: 'a', name: 'Unit test 1', date: DateTime(2026, 12, 20), got: 27, total: 40, weakChapters: ['Electricity']);
    expect(t.percent, 67.5);
    final back = TestResult.fromJson(t.toJson());
    expect(back.name, 'Unit test 1');
    expect(back.weakChapters, ['Electricity']);
    expect(back.total, 40);
  });

  test('an empty paper scores zero, not NaN', () {
    expect(TestResult(id: 'b', name: 'x', date: DateTime(2026), got: 0, total: 0).percent, 0);
  });
}

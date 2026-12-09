import 'package:flutter_test/flutter_test.dart';
import 'package:go_work_mobile/models/shift_models.dart';

ScheduledShift _makeShift(String id, String workDate) {
  return ScheduledShift(
    id: id,
    workDate: workDate,
    startsAt: DateTime.parse('${workDate}T08:00:00Z'),
    endsAt: DateTime.parse('${workDate}T17:00:00Z'),
    status: 'scheduled',
    shiftName: 'Regular',
    startTime: '08:00:00',
    endTime: '17:00:00',
    isOvernight: false,
  );
}

void main() {
  group('findTodayShift', () {
    test('returns shift matching today date', () {
      final shifts = [
        _makeShift('s1', '2026-12-09'),
        _makeShift('s2', '2026-12-10'),
      ];
      final result = findTodayShift(shifts, DateTime(2026, 12, 9));
      expect(result?.id, 's1');
    });

    test('returns null when today has no shift even if tomorrow has one', () {
      final shifts = [_makeShift('s2', '2026-12-10')];
      final result = findTodayShift(shifts, DateTime(2026, 12, 9));
      expect(result, isNull);
    });

    test('returns null for empty list', () {
      expect(findTodayShift([], DateTime(2026, 12, 9)), isNull);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/utils/pedometer_math.dart';

void main() {
  group('computeStepUpdate', () {
    test('menambah langkah saat hari sama dan sensor naik', () {
      final update = computeStepUpdate(
        currentSensorValue: 1500,
        lastSensorValue: 1200,
        currentDateKey: '2026-12-07',
        lastDateKey: '2026-12-07',
        currentTodaySteps: 300,
      );
      expect(update.todaySteps, 600);
      expect(update.lastSensorValue, 1500);
      expect(update.newDay, isFalse);
      expect(update.rebooted, isFalse);
    });

    test('reset ke nol saat berganti hari', () {
      final update = computeStepUpdate(
        currentSensorValue: 9000,
        lastSensorValue: 8500,
        currentDateKey: '2026-12-08',
        lastDateKey: '2026-12-07',
        currentTodaySteps: 7500,
      );
      expect(update.todaySteps, 0);
      expect(update.lastSensorValue, 9000);
      expect(update.newDay, isTrue);
    });

    test('pertahankan langkah dan reset baseline saat HP reboot', () {
      final update = computeStepUpdate(
        currentSensorValue: 40,
        lastSensorValue: 9000,
        currentDateKey: '2026-12-07',
        lastDateKey: '2026-12-07',
        currentTodaySteps: 2100,
      );
      expect(update.todaySteps, 2100);
      expect(update.lastSensorValue, 40);
      expect(update.rebooted, isTrue);
    });

    test('tidak berubah saat sensor sama', () {
      final update = computeStepUpdate(
        currentSensorValue: 500,
        lastSensorValue: 500,
        currentDateKey: '2026-12-07',
        lastDateKey: '2026-12-07',
        currentTodaySteps: 123,
      );
      expect(update.todaySteps, 123);
    });
  });
}

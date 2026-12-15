import 'dart:async';

import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/formatters.dart';
import '../utils/pedometer_math.dart';

enum PedometerStatus {
  disabled,
  unavailable,
  permissionDenied,
  permissionPermanentlyDenied,
  running,
}

/// Membaca sensor langkah (`TYPE_STEP_COUNTER`) lalu menghitung total
/// langkah hari ini. Baseline disimpan di `shared_preferences` supaya
/// tahan saat aplikasi ditutup.
class PedometerService {
  PedometerService(this._prefs);

  final SharedPreferences _prefs;
  StreamSubscription<StepCount>? _subscription;

  static const _sensorKey = 'pedometer_last_sensor';
  static const _dateKey = 'pedometer_last_date';
  static const _todayKey = 'pedometer_today_steps';

  /// Minta izin ACTIVITY_RECOGNITION (Android 10+). Platform tanpa izin
  /// runtime dianggap granted.
  Future<PermissionStatus> requestPermission() async {
    try {
      var status = await Permission.activityRecognition.status;
      if (status.isDenied) {
        status = await Permission.activityRecognition.request();
      }
      return status;
    } catch (_) {
      return PermissionStatus.granted;
    }
  }

  Future<bool> openAppSettingsPage() => openAppSettings();

  int get cachedTodaySteps => _prefs.getInt(_todayKey) ?? 0;

  /// Mulai mendengarkan sensor langkah.
  Future<void> start({
    required void Function(int todaySteps) onSteps,
    required void Function(String message) onError,
  }) async {
    await stop();
    try {
      _subscription = Pedometer.stepCountStream.listen(
        (event) => _handleStepCount(event, onSteps),
        onError: (Object _) =>
            onError('Sensor langkah tidak tersedia di perangkat ini.'),
        cancelOnError: true,
      );
    } catch (_) {
      onError('Sensor langkah tidak tersedia di perangkat ini.');
    }
  }

  void _handleStepCount(StepCount event, void Function(int) onSteps) {
    final currentDate = localDateString(DateTime.now());
    final lastSensor = _prefs.getInt(_sensorKey);
    final lastDate = _prefs.getString(_dateKey) ?? currentDate;
    final todaySteps = _prefs.getInt(_todayKey) ?? 0;

    if (lastSensor == null) {
      // Event pertama: jadikan baseline, langkah hari ini mulai dari 0.
      _persist(event.steps, currentDate, 0);
      onSteps(0);
      return;
    }

    final update = computeStepUpdate(
      currentSensorValue: event.steps,
      lastSensorValue: lastSensor,
      currentDateKey: currentDate,
      lastDateKey: lastDate,
      currentTodaySteps: todaySteps,
    );
    _persist(update.lastSensorValue, update.dateKey, update.todaySteps);
    onSteps(update.todaySteps);
  }

  void _persist(int sensorValue, String dateKey, int todaySteps) {
    _prefs.setInt(_sensorKey, sensorValue);
    _prefs.setString(_dateKey, dateKey);
    _prefs.setInt(_todayKey, todaySteps);
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}

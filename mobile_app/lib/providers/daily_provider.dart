import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/local/app_database.dart';
import '../data/remote/api_service.dart';
import '../data/repositories/daily_repository.dart';
import '../services/pedometer_service.dart';
import '../utils/formatters.dart';

class DailyProvider extends ChangeNotifier {
  DailyProvider(this._repository, this._pedometer);

  final DailyRepository _repository;
  final PedometerService _pedometer;

  TargetEntry? _target;
  DailyLogEntry? _todayLog;
  List<DailyLogEntry> _history = [];
  bool _loading = false;
  String? _errorMessage;

  PedometerStatus _pedometerStatus = PedometerStatus.disabled;
  int? _pedometerSteps;
  String? _pedometerError;
  DateTime? _lastStepSync;

  TargetEntry? get target => _target;
  DailyLogEntry? get todayLog => _todayLog;
  List<DailyLogEntry> get history => _history;
  bool get loading => _loading;
  String? get errorMessage => _errorMessage;

  PedometerStatus get pedometerStatus => _pedometerStatus;
  int? get pedometerSteps => _pedometerSteps;
  String? get pedometerError => _pedometerError;
  bool get pedometerActive => _pedometerStatus == PedometerStatus.running;

  Future<void> loadAll() async {
    if (_loading) return;
    _loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.pushPending();
      await _repository.pullTarget();
      await _repository.pullToday();
      await _repository.pullHistory();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    }

    await _refreshFromCache();
    _loading = false;
    notifyListeners();
  }

  Future<void> refresh() => loadAll();

  Future<void> _refreshFromCache() async {
    final now = DateTime.now();
    _target = await _repository.readTarget();
    _history = await _repository.readLogsSince(
      localDateString(now.subtract(const Duration(days: 29))),
    );

    final todayKey = localDateString(now);
    DailyLogEntry? today;
    for (final row in _history) {
      if (row.logDate == todayKey) {
        today = row;
        break;
      }
    }
    // Kalau tanggal server berbeda dari tanggal HP, pakai baris terbaru.
    if (today == null && _history.isNotEmpty) today = _history.last;
    _todayLog = today;
  }

  Future<bool> saveToday({
    int? steps,
    double? waterLiters,
    double? weightKg,
  }) async {
    _errorMessage = null;
    try {
      await _repository.saveToday(
        date: DateTime.now(),
        steps: steps,
        waterLiters: waterLiters,
        weightKg: weightKg,
      );
    } on ApiException catch (e) {
      _errorMessage = e.message;
    }

    await _refreshFromCache();
    notifyListeners();
    return _errorMessage == null;
  }

  // ===================== Pedometer (sensor langkah) =====================

  /// Minta izin, lalu mulai mendengarkan sensor langkah.
  /// Mengembalikan true bila sensor berhasil aktif.
  Future<bool> enablePedometer() async {
    final status = await _pedometer.requestPermission();

    if (status.isPermanentlyDenied) {
      _pedometerStatus = PedometerStatus.permissionPermanentlyDenied;
      _pedometerError =
          'Izin langkah ditolak permanen. Aktifkan lewat Pengaturan.';
      notifyListeners();
      return false;
    }
    if (!status.isGranted && !status.isLimited) {
      _pedometerStatus = PedometerStatus.permissionDenied;
      _pedometerError = 'Izin aktivitas fisik ditolak.';
      notifyListeners();
      return false;
    }

    _pedometerError = null;
    _pedometerStatus = PedometerStatus.running;
    _pedometerSteps = _pedometer.cachedTodaySteps;
    notifyListeners();

    await _pedometer.start(
      onSteps: _onPedometerSteps,
      onError: (message) {
        _pedometerStatus = PedometerStatus.unavailable;
        _pedometerError = message;
        notifyListeners();
      },
    );
    return _pedometerStatus == PedometerStatus.running;
  }

  Future<void> disablePedometer() async {
    await _pedometer.stop();
    _pedometerStatus = PedometerStatus.disabled;
    _pedometerSteps = null;
    _pedometerError = null;
    notifyListeners();
  }

  Future<bool> openPedometerSettings() => _pedometer.openAppSettingsPage();

  Future<void> _onPedometerSteps(int steps) async {
    _pedometerSteps = steps;
    await _repository.saveStepsLocal(date: DateTime.now(), steps: steps);
    await _refreshFromCache();
    notifyListeners();
    await _pushStepsThrottled();
  }

  /// Kirim langkah lokal ke server sesekali saja (bukan tiap event sensor).
  Future<void> _pushStepsThrottled() async {
    final now = DateTime.now();
    if (_lastStepSync != null &&
        now.difference(_lastStepSync!) < const Duration(seconds: 20)) {
      return;
    }
    _lastStepSync = now;
    try {
      await _repository.pushPending();
    } on ApiException {
      // Offline: langkah tetap tersimpan lokal, sinkron saat online.
    }
  }

  /// Data untuk grafik: hanya baris yang punya nilai.
  List<DailyLogEntry> get weightPoints =>
      _history.where((e) => e.weightKg != null).toList();

  List<DailyLogEntry> get stepPoints =>
      _history.where((e) => e.steps != null).toList();

  void reset() {
    _target = null;
    _todayLog = null;
    _history = [];
    _loading = false;
    _errorMessage = null;
    _pedometerStatus = PedometerStatus.disabled;
    _pedometerSteps = null;
    _pedometerError = null;
    _pedometer.stop();
    notifyListeners();
  }
}

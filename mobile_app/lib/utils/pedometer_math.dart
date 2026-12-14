/// Logika murni untuk mengubah pembacaan sensor pedometer menjadi
/// jumlah langkah hari ini. Dipisah agar mudah diuji tanpa plugin.
///
/// Catatan: sensor `TYPE_STEP_COUNTER` mengembalikan jumlah langkah
/// sejak HP terakhir menyala (bukan sejak aplikasi dibuka).
class PedometerStepUpdate {
  const PedometerStepUpdate({
    required this.todaySteps,
    required this.lastSensorValue,
    required this.dateKey,
    required this.rebooted,
    required this.newDay,
  });

  /// Total langkah untuk hari ini.
  final int todaySteps;

  /// Nilai sensor terakhir yang disimpan sebagai baseline.
  final int lastSensorValue;

  /// Tanggal (yyyy-MM-dd) pembacaan terakhir.
  final String dateKey;

  /// True bila terdeteksi HP baru saja reboot (nilai sensor turun).
  final bool rebooted;

  /// True bila berganti hari.
  final bool newDay;
}

/// Hitung pembaruan langkah dari satu event sensor.
///
/// - [currentSensorValue] : pembacaan sensor terbaru (kumulatif sejak boot).
/// - [lastSensorValue]    : pembacaan sensor yang tersimpan sebelumnya.
/// - [currentDateKey]     : tanggal hari ini (yyyy-MM-dd).
/// - [lastDateKey]        : tanggal pembacaan terakhir (yyyy-MM-dd).
/// - [currentTodaySteps]  : langkah hari ini yang sudah terkumpul.
PedometerStepUpdate computeStepUpdate({
  required int currentSensorValue,
  required int lastSensorValue,
  required String currentDateKey,
  required String lastDateKey,
  required int currentTodaySteps,
}) {
  final newDay = currentDateKey != lastDateKey;

  if (newDay) {
    // Hari baru: mulai dari nol, baseline = pembacaan sekarang.
    return PedometerStepUpdate(
      todaySteps: 0,
      lastSensorValue: currentSensorValue,
      dateKey: currentDateKey,
      rebooted: false,
      newDay: true,
    );
  }

  if (currentSensorValue < lastSensorValue) {
    // Nilai turun => HP reboot di tengah hari. Langkah yang sudah
    // tercatat tetap dipertahankan, baseline di-set ulang.
    return PedometerStepUpdate(
      todaySteps: currentTodaySteps,
      lastSensorValue: currentSensorValue,
      dateKey: currentDateKey,
      rebooted: true,
      newDay: false,
    );
  }

  final delta = currentSensorValue - lastSensorValue;
  return PedometerStepUpdate(
    todaySteps: currentTodaySteps + delta,
    lastSensorValue: currentSensorValue,
    dateKey: currentDateKey,
    rebooted: false,
    newDay: false,
  );
}

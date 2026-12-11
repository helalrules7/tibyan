import '../../prayer/services/prayer_native.dart';
import '../domain/signals.dart';

/// «الأذان»: the one system page that fixes [p].
Future<void> fixAdhanProblem(PrayerNative native, AdhanProblem p) =>
    switch (p) {
      AdhanProblem.notifications => native.openNotificationSettings(),
      AdhanProblem.exact => native.requestExact(),
      AdhanProblem.channel => native.openChannelSettings(),
      AdhanProblem.fullScreen => native.requestFullScreen(),
      AdhanProblem.battery => native.openBatterySettings(),
    };

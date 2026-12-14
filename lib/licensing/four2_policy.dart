// Four 2.0.1 time rules (pure Dart, unit tested in test/four2_policy_test.dart).
//
//  * Smart-Switched / cloned copies (Policy B legacy tier): keep working for [cloneGraceDays] days after this
//    update first runs on the phone, then the whole app locks ("Call 07162947 to unlock") until a Bee Seller code
//    is entered for THIS phone.
//  * Honest buyers (full tier): the whole app stays open for good. Awet's SOLVER is a [trialDays]-day free trial
//    (shown as a trial from day 1, countdown from day [countdownFromDay]); after it, only the solver locks. The
//    notes tutor (explains, never solves the posed problem) always keeps working.
//  * Version-3 promo: from the fixed date [v3PromoStart] (local), once every day, for everyone.
//
// Clock-rollback hardening: the phone is usually without network and the student can change the clock. Every
// decision uses an EFFECTIVE time that never goes backwards: max(wall clock, newest time seen, newest time seen +
// elapsedRealtime since then on the same boot). A backward jump of the wall clock (or a lower boot counter) is
// counted; on a legacy copy it ends the grace at once.
class Four2Policy {
  static const phone = '07162947';
  static const cloneGraceDays = 28;
  static const trialDays = 25;
  static const countdownFromDay = 20;
  static const dayMs = 24 * 60 * 60 * 1000;

  /// backward jumps smaller than this are ignored (time-zone / network time corrections)
  static const rollbackSlackMs = 60 * 60 * 1000;

  /// first day of the daily "4 Version 3" promo (local midnight; fixed for every student)
  static final v3PromoStart = DateTime(2027, 3, 15);

  static const premiumFeatures = <String>[
    'Audio chapters (listen to every chapter, like 4 Plus)',
    'Ask Awet: an AI tutor you can chat with',
    'Snap a question: take a photo, get the steps',
    'Mock matric exams',
    'Your predicted matric grade',
  ];
}

/// Result of one clock reading.
class ClockStep {
  const ClockStep({required this.effective, required this.rolledBack, required this.wall, required this.boot, required this.elapsed});

  /// time (ms) every rule uses; never lower than any earlier effective time
  final int effective;

  /// the wall clock was wound back (or the boot counter went down) since the last reading
  final bool rolledBack;
  final int wall, boot, elapsed;
}

/// [prevHi]: newest effective time seen; [prevWall]/[prevBoot]/[prevElapsed]: raw readings at that moment
/// (0 / -1 when unknown). [boot] is Settings.Global.BOOT_COUNT (-1 unknown), [elapsed] is elapsedRealtime (ms).
ClockStep advanceClock({
  required int wall,
  required int boot,
  required int elapsed,
  required int prevHi,
  required int prevWall,
  required int prevBoot,
  required int prevElapsed,
}) {
  const slack = Four2Policy.rollbackSlackMs;
  var eff = wall;
  var back = false;
  final sameBoot = boot >= 0 && prevBoot >= 0 && boot == prevBoot && prevElapsed > 0 && elapsed >= prevElapsed;
  if (prevWall > 0 && wall < prevWall - slack) back = true;
  if (boot >= 0 && prevBoot >= 0 && boot < prevBoot) back = true;
  if (sameBoot && prevWall > 0 && wall < prevWall + (elapsed - prevElapsed) - slack) back = true;
  if (prevHi > eff) eff = prevHi;
  if (sameBoot && prevHi > 0 && prevHi + (elapsed - prevElapsed) > eff) eff = prevHi + (elapsed - prevElapsed);
  return ClockStep(effective: eff, rolledBack: back, wall: wall, boot: boot, elapsed: elapsed);
}

/// Whole days since [start] (0 on the first day).
int daysSince(int start, int now) => start <= 0 || now <= start ? 0 : (now - start) ~/ Four2Policy.dayMs;

/// Awet trial status at [now] for a trial that started at [start] (0 = not started yet: day 1).
class TrialStatus {
  TrialStatus(int start, int now) : day = daysSince(start, now) + 1;

  /// 1-based trial day (day 26 and later = ended)
  final int day;
  bool get active => day <= Four2Policy.trialDays;
  bool get ended => !active;
  int get daysLeft => active ? Four2Policy.trialDays - day + 1 : 0;
  bool get countdown => active && day >= Four2Policy.countdownFromDay;
}

/// Days of grace a legacy copy has left at [now] (0 = over).
int cloneDaysLeftAt(int graceStart, int now) {
  final left = Four2Policy.cloneGraceDays - daysSince(graceStart, now);
  return left < 0 ? 0 : left;
}

bool cloneGraceOver(int graceStart, int now) => graceStart > 0 && daysSince(graceStart, now) >= Four2Policy.cloneGraceDays;

bool v3PromoDue(int now) => now >= Four2Policy.v3PromoStart.millisecondsSinceEpoch;

/// yyyymmdd of [ms] in local time (once-a-day promos)
int dayKey(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return d.year * 10000 + d.month * 100 + d.day;
}

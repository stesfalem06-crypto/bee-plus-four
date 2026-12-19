// Four 2.0.1 rules: 28-day clone grace, 25-day Awet trial, Awet unlock paths, v3 promo date, clock rollback.
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:high/licensing/device_guard.dart';
import 'package:high/licensing/four2_policy.dart';
import 'package:high/licensing/unlock_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'anti_clone_test.dart' as ac;

const day = Four2Policy.dayMs;
final t0 = DateTime(2026, 12, 20, 9).millisecondsSinceEpoch;

class Phone {
  Phone(this.guard);
  final ac.FakeGuard guard;
  int wall = t0, boot = 5, elapsed = 1000000;
  bool fourAi = false;
  void pass(int ms) {
    wall += ms;
    elapsed += ms;
  }

  void reboot() {
    boot++;
    elapsed = 30000;
  }

  Future<UnlockStore> launch(Map<String, Object> prefs, {String? proof}) async {
    SharedPreferences.setMockInitialValues(prefs);
    FlutterSecureStorage.setMockInitialValues({UnlockStore.legacyProofKey: ?proof});
    final s = UnlockStore(
      guard: guard,
      readLegacyProof: () async => proof,
      enforceIntegrity: true,
      clock: () async => (boot: boot, elapsed: elapsed),
      fourAi: () async => fourAi,
      now: () => wall,
    );
    await s.init();
    await s.finishStartup(); // 2.0.2: the 4 AI app check runs right after the first frame
    return s;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('policy (pure)', () {
    test('trial: day 1..25 active, countdown from day 20, ended on day 26', () {
      expect(TrialStatus(t0, t0).day, 1);
      expect(TrialStatus(t0, t0).daysLeft, 25);
      expect(TrialStatus(t0, t0 + 18 * day).countdown, isFalse);
      expect(TrialStatus(t0, t0 + 19 * day).countdown, isTrue);
      expect(TrialStatus(t0, t0 + 24 * day + day - 1).active, isTrue);
      expect(TrialStatus(t0, t0 + 25 * day).ended, isTrue);
    });
    test('clone grace: 28 days', () {
      expect(cloneGraceOver(t0, t0 + 27 * day), isFalse);
      expect(cloneGraceOver(t0, t0 + 28 * day), isTrue);
      expect(cloneDaysLeftAt(t0, t0 + 3 * day), 25);
    });
    test('v3 promo from 2027-03-15 local, fixed for everyone', () {
      expect(v3PromoDue(DateTime(2027, 3, 14, 23, 59).millisecondsSinceEpoch), isFalse);
      expect(v3PromoDue(DateTime(2027, 3, 15).millisecondsSinceEpoch), isTrue);
      expect(v3PromoDue(DateTime(2027, 9, 1).millisecondsSinceEpoch), isTrue);
    });
    test('clock: effective time never goes back; backward jump is flagged', () {
      var s = advanceClock(wall: t0, boot: 3, elapsed: 5000, prevHi: 0, prevWall: 0, prevBoot: -1, prevElapsed: 0);
      expect(s.rolledBack, isFalse);
      expect(s.effective, t0);
      // wound back 10 days after a reboot
      s = advanceClock(wall: t0 - 10 * day, boot: 4, elapsed: 3000, prevHi: t0, prevWall: t0, prevBoot: 3, prevElapsed: 5000);
      expect(s.rolledBack, isTrue);
      expect(s.effective, t0);
      // same boot: elapsedRealtime moved 2 days, clock moved back 1 day -> effective = t0 + 2 days
      s = advanceClock(wall: t0 - day, boot: 3, elapsed: 5000 + 2 * day, prevHi: t0, prevWall: t0, prevBoot: 3, prevElapsed: 5000);
      expect(s.rolledBack, isTrue);
      expect(s.effective, t0 + 2 * day);
      // small corrections are not rollbacks
      s = advanceClock(wall: t0 - 60000, boot: 4, elapsed: 3000, prevHi: t0, prevWall: t0, prevBoot: 3, prevElapsed: 5000);
      expect(s.rolledBack, isFalse);
    });
  });

  group('store', () {
    Future<(Phone, UnlockStore, String)> honest() async {
      final p = Phone(ac.FakeGuard('a1a1a1a1a1a1a1a1'));
      final s = await p.launch({});
      final id = await s.deviceId();
      expect((await s.applyPayload(ac.sellerCode(id, nonce: 'aaaa1111'))).isOk, isTrue);
      return (p, s, id);
    }

    test('honest buyer: full app forever, Awet trial 25 days, then only the solver locks', () async {
      final (p, s, _) = await honest();
      expect(s.hasFullAccess, isTrue);
      expect(s.awetUnlocked, isFalse);
      expect(s.awetAllowed, isTrue);
      expect(s.trial.day, 1);
      p.pass(19 * day);
      var again = await p.launch(await ac.snapshot());
      expect(again.trial.countdown, isTrue);
      expect(again.awetAllowed, isTrue);
      p.pass(6 * day);
      again = await p.launch(await ac.snapshot());
      expect(again.trial.ended, isTrue);
      expect(again.awetAllowed, isFalse, reason: 'solver locked after 25 days');
      expect(again.isUnlocked, isTrue, reason: 'the app itself stays open');
      expect(again.hasFullAccess, isTrue);
      expect(again.awetTrialOver, isTrue);
    });

    test('winding the clock back does not restart or extend the trial', () async {
      final (p, _, _) = await honest();
      p.pass(26 * day);
      var s = await p.launch(await ac.snapshot());
      expect(s.awetAllowed, isFalse);
      p.wall -= 20 * day;
      p.reboot();
      s = await p.launch(await ac.snapshot());
      expect(s.awetAllowed, isFalse, reason: 'effective time never goes back');
    });

    test('Bee Seller code entered in Awet unlock screen: permanent', () async {
      final (p, s, id) = await honest();
      p.pass(30 * day);
      var again = await p.launch(await ac.snapshot());
      expect(again.awetAllowed, isFalse);
      final r = await again.applyPayload(ac.sellerCode(id, nonce: 'bbbb2222'), forAwet: true);
      expect(r.isOk, isTrue);
      expect(r.value, contains('Awet'));
      expect(again.awetAllowed, isTrue);
      p.pass(400 * day);
      again = await p.launch(await ac.snapshot());
      expect(again.awetUnlocked, isTrue);
      expect(again.awetUnlockedBy, 'code');
      expect(again.awetAllowed, isTrue);
      // the same code twice is refused
      expect((await again.applyPayload(ac.sellerCode(id, nonce: 'bbbb2222'), forAwet: true)).reason, UnlockFail.alreadyUsed);
    });

    test('4 AI app present (verified natively) unlocks Awet for good', () async {
      final (p, _, _) = await honest();
      p.pass(30 * day);
      p.fourAi = true;
      var s = await p.launch(await ac.snapshot());
      expect(s.awetUnlocked, isTrue);
      expect(s.awetUnlockedBy, '4ai');
      p.fourAi = false; // uninstalled later: stays unlocked
      s = await p.launch(await ac.snapshot());
      expect(s.awetAllowed, isTrue);
    });

    test('Smart-Switched copy: works 28 days, then whole app locks with Call 07162947; a code for this phone reopens', () async {
      final p = Phone(ac.FakeGuard('b2b2b2b2b2b2b2b2', probe: const LegacyProbe(proofDataPresent: true, wrappedKeyPresent: true, pluginAliasPresent: false)));
      var s = await p.launch(ac.unlocked102());
      expect(s.isUnlocked, isTrue);
      expect(s.isLegacyOnly, isTrue);
      expect(s.awetAllowed, isFalse);
      expect(s.cloneDaysLeft, 28);
      p.pass(27 * day);
      s = await p.launch(await ac.snapshot());
      expect(s.isUnlocked, isTrue);
      expect(s.legacyNotice, contains('07162947'));
      p.pass(day);
      s = await p.launch(await ac.snapshot());
      expect(s.isUnlocked, isFalse);
      expect(s.cloneLocked, isTrue);
      expect(s.notice, contains('Call 07162947'));
      // winding the clock back does not reopen it
      p.wall -= 10 * day;
      s = await p.launch(await ac.snapshot());
      expect(s.isUnlocked, isFalse);
      final id = await s.deviceId();
      expect((await s.applyPayload(ac.sellerCode(id, nonce: 'cccc3333'))).isOk, isTrue);
      expect(s.isUnlocked, isTrue);
      expect(s.hasFullAccess, isTrue);
      expect(s.awetAllowed, isTrue, reason: 'paid copy starts its own trial');
      s = await p.launch(await ac.snapshot());
      expect(s.isUnlocked, isTrue);
      expect(s.cloneLocked, isFalse);
    });

    test('Smart-Switched copy with the clock wound back: grace ends at once', () async {
      final p = Phone(ac.FakeGuard('c3c3c3c3c3c3c3c3', probe: const LegacyProbe(proofDataPresent: true, wrappedKeyPresent: true, pluginAliasPresent: false)));
      var s = await p.launch(ac.unlocked102());
      expect(s.isUnlocked, isTrue);
      p.pass(2 * day);
      s = await p.launch(await ac.snapshot());
      p.wall -= 5 * day;
      s = await p.launch(await ac.snapshot());
      expect(s.cloneLocked, isTrue);
    });
  });
}

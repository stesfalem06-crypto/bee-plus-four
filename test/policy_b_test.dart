// Four 2.0 "Policy B" access tiers (lib/licensing/device_binding.dart).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:high/licensing/device_binding.dart';

void main() {
  group('Policy B tiers', () {
    test('honest buyers are full: code entered, or 1.0.x unlock verified on this phone', () {
      for (final o in ['code', 'verified', 'fresh']) {
        expect(BindState.tierFor(o), BindState.tierFull, reason: o);
      }
    });
    test('benefit-of-the-doubt and moved 1.0.x unlocks are legacy (old content only)', () {
      expect(BindState.tierFor('unverified'), BindState.tierLegacy);
      expect(BindState.tierFor('legacy-moved'), BindState.tierLegacy);
    });
    test('a 1.0.3–1.0.11 record (no tier stored) gets its tier from its origin', () {
      final verified = BindState.fromJson(jsonDecode('{"v":2,"hw":"K7QM2X9ATB4R","ids":[],"u":true,"n":[],"o":"verified","at":1}'))!;
      final unverified = BindState.fromJson(jsonDecode('{"v":2,"hw":"K7QM2X9ATB4R","ids":[],"u":true,"n":[],"o":"unverified","at":1}'))!;
      expect(verified.fullAccess, isTrue);
      expect(unverified.unlocked, isTrue);
      expect(unverified.fullAccess, isFalse);
    });
    test('a stored tier wins and survives a round trip', () {
      final s = BindState(hw: 'K7QM2X9ATB4R', ids: const [], unlocked: true, origin: 'unverified', tier: BindState.tierFull);
      final back = BindState.fromJson(jsonDecode(jsonEncode(s.toJson())))!;
      expect(back.tier, BindState.tierFull);
      expect(back.fullAccess, isTrue);
    });
    test('a fresh code upgrades a legacy copy to full', () {
      final legacy = BindState(hw: 'K7QM2X9ATB4R', ids: const [], unlocked: true, origin: 'legacy-moved');
      expect(legacy.fullAccess, isFalse);
      final paid = legacy.copyWith(origin: 'code', tier: BindState.tierFull);
      expect(paid.fullAccess, isTrue);
    });
    test('locked is never full', () {
      expect(BindState(hw: 'K7QM2X9ATB4R', ids: const [], unlocked: false, origin: 'code').fullAccess, isFalse);
    });
  });
}

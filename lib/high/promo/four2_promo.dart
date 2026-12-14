// Four 2.0.1 promos (see lib/licensing/four2_policy.dart):
//  * Awet trial end: an Android notification (scheduled for the trial-end moment, and posted once when the app finds
//    the trial over) + an in-app card, shown when the trial ends and again at most once a week until Awet is unlocked.
//  * Version 3: from 2027-03-15 (fixed date, the same for every student, independent of the trial), an in-app card
//    once a day + a daily notification.
// Everything runs on the phone; the "now" used is the rollback-hardened effective time of UnlockStore.
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../licensing/four2_native.dart';
import '../../licensing/four2_policy.dart';
import '../../licensing/unlock_store.dart';

const _kTrialLast = 'four_promo_trial_last_v1';
const _kTrialNotified = 'four_promo_trial_notified_v1';
const _kV3Day = 'four_promo_v3_day_v1';
const _kAsked = 'four_notify_asked_v1';
const _idTrial = 4101, _idV3 = 4103;

const _trialTitle = 'Awet\u2019s free trial has ended';
const _trialBody = 'Unlock Awet for good and ask for 4 Premium: audio chapters, Ask Awet, snap a question, mock matric '
    'and your predicted grade. Ask your Bee seller or call ${Four2Policy.phone}.';
const _v3Title = '4 Version 3';
const _v3Body = 'Audio chapters, Ask Awet AI tutor, snap a question, mock matric and your predicted grade. '
    'Ask your Bee seller or call ${Four2Policy.phone}.';

enum _Card { trial, v3 }

class Four2PromoLayer extends StatefulWidget {
  const Four2PromoLayer({super.key, required this.unlock, required this.child});
  final UnlockStore unlock;
  final Widget child;
  @override
  State<Four2PromoLayer> createState() => _Four2PromoLayerState();
}

class _Four2PromoLayerState extends State<Four2PromoLayer> {
  _Card? _card;
  bool _busy = false;
  late final _life = AppLifecycleListener(onResume: () => Future<void>.delayed(const Duration(seconds: 2), _check));

  @override
  void initState() {
    super.initState();
    _life;
    // after the first screens have painted: never in the way of a fast start
    Future<void>.delayed(const Duration(seconds: 3), _check);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy || !mounted || _card != null) return;
    _busy = true;
    try {
      final u = widget.unlock;
      if (!u.isUnlocked) return;
      final prefs = await SharedPreferences.getInstance();
      final now = u.effectiveNow;
      final tr = u.trial;
      // notification permission (Android 13+): asked once, when the countdown starts or the version-3 date is near
      final v3Start = Four2Policy.v3PromoStart.millisecondsSinceEpoch;
      if (!(prefs.getBool(_kAsked) ?? false) &&
          ((u.hasFullAccess && !u.awetUnlocked && (tr.countdown || tr.ended)) || now >= v3Start - 2 * Four2Policy.dayMs)) {
        await prefs.setBool(_kAsked, true);
        await Four2Native.askNotifyPermission();
      }
      await _schedule(u, now);
      _Card? show;
      if (u.awetTrialOver) {
        if (!(prefs.getBool(_kTrialNotified) ?? false)) {
          await prefs.setBool(_kTrialNotified, true);
          await Four2Native.notify(_idTrial, _trialTitle, _trialBody);
        }
        final last = prefs.getInt(_kTrialLast) ?? 0;
        if (last == 0 || now - last >= 7 * Four2Policy.dayMs) {
          await prefs.setInt(_kTrialLast, now);
          show = _Card.trial;
        }
      }
      if (show == null && v3PromoDue(now)) {
        final key = dayKey(now);
        if ((prefs.getInt(_kV3Day) ?? 0) != key) {
          await prefs.setInt(_kV3Day, key);
          show = _Card.v3;
        }
      }
      if (show != null && mounted) setState(() => _card = show);
    } catch (_) {
      // a promo never breaks the app
    } finally {
      _busy = false;
    }
  }

  Future<void> _schedule(UnlockStore u, int now) async {
    final wall = DateTime.now().millisecondsSinceEpoch;
    final tr = u.trial;
    final end = u.trialEndsAt;
    if (u.hasFullAccess && !u.awetUnlocked && tr.active && end > now) {
      await Four2Native.schedule(_idTrial, wall + (end - now), _trialTitle, _trialBody);
    } else if (u.awetUnlocked) {
      await Four2Native.cancel(_idTrial);
    }
    // daily version-3 notice at 10:00 from the fixed start date
    final start = DateTime(Four2Policy.v3PromoStart.year, Four2Policy.v3PromoStart.month, Four2Policy.v3PromoStart.day, 10);
    var at = start;
    final today10 = DateTime.now().copyWith(hour: 10, minute: 0, second: 0, millisecond: 0, microsecond: 0);
    if (today10.isAfter(at)) at = today10.isAfter(DateTime.now()) ? today10 : today10.add(const Duration(days: 1));
    await Four2Native.schedule(_idV3, at.millisecondsSinceEpoch, _v3Title, _v3Body, daily: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = _card;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (c != null) _PromoCard(card: c, onClose: () => setState(() => _card = null)),
      ],
    );
  }
}

class _PromoCard extends StatelessWidget {
  const _PromoCard({required this.card, required this.onClose});
  final _Card card;
  final VoidCallback onClose;

  static const _ink = Color(0xFF3E3129), _cream = Color(0xFFFFF6EC), _coral = Color(0xFFC24E32), _gold = Color(0xFFE0A63A);
  static TextStyle _ts(double s, FontWeight w, Color c, {double h = 1.3}) =>
      TextStyle(fontFamily: 'HighNunito', fontSize: s, fontWeight: w, color: c, height: h, decoration: TextDecoration.none);

  @override
  Widget build(BuildContext context) {
    final trial = card == _Card.trial;
    final title = trial ? _trialTitle : _v3Title;
    final lead = trial ? 'Unlock Awet for good, and ask your Bee seller about 4 Premium:' : 'New in 4 Version 3:';
    final cta = trial
        ? 'Ask your Bee seller for an Awet code, or call ${Four2Policy.phone}. The notes tutor keeps working.'
        : 'Ask your Bee seller for 4 Version 3, or call ${Four2Policy.phone}.';
    return GestureDetector(
      onTap: () {},
      child: ColoredBox(
        color: const Color(0xB3000000),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: DecoratedBox(
                decoration: BoxDecoration(color: _cream, borderRadius: BorderRadius.circular(24), border: Border.all(color: _gold, width: 2)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(title, textAlign: TextAlign.center, style: _ts(21, FontWeight.w900, _coral)),
                      const SizedBox(height: 10),
                      Text(lead, style: _ts(14.5, FontWeight.w800, _ink)),
                      const SizedBox(height: 8),
                      for (final f in Four2Policy.premiumFeatures)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6, right: 8),
                                child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle)),
                              ),
                              Expanded(child: Text(f, style: _ts(14, FontWeight.w700, _ink))),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(cta, style: _ts(13.5, FontWeight.w800, _ink)),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: onClose,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: _coral, borderRadius: BorderRadius.circular(999)),
                          child: Text('OK', style: _ts(16, FontWeight.w900, const Color(0xFFFFFFFF))),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

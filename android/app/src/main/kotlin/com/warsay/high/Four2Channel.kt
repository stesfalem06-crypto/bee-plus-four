package com.warsay.high

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Four 2.0.1 helpers. Channel com.four.student/four2, used by lib/licensing/four2_native.dart.
 *  - clock     {boot: Settings.Global.BOOT_COUNT (-1 unknown), elapsed: SystemClock.elapsedRealtime()} for the
 *              clock-rollback guard (four2_policy.dart)
 *  - fourAi    true only when the 4 AI app is installed AND signed with the expected certificate (FourAiLink)
 *  - notify / schedule / cancel   local notifications (Awet trial end, version-3 promo); no network, ever
 *  - askNotify Android 13+: one runtime request for POST_NOTIFICATIONS
 */
class Four2Channel(private val activity: Activity) {
    companion object {
        const val CHANNEL = "com.four.student/four2"
        const val NOTIFY_CHANNEL = "four_news"
        private const val ASK_CODE = 4207

        fun ensureChannel(ctx: Context) {
            if (Build.VERSION.SDK_INT < 26) return
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(NOTIFY_CHANNEL) == null) {
                nm.createNotificationChannel(NotificationChannel(NOTIFY_CHANNEL, "4 news", NotificationManager.IMPORTANCE_DEFAULT))
            }
        }

        @Suppress("DEPRECATION")
        fun post(ctx: Context, id: Int, title: String, body: String) {
            try {
                if (Build.VERSION.SDK_INT >= 33 &&
                    ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
                ensureChannel(ctx)
                val open = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
                    ?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                val pi = open?.let { PendingIntent.getActivity(ctx, id, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT) }
                val b = if (Build.VERSION.SDK_INT >= 26) android.app.Notification.Builder(ctx, NOTIFY_CHANNEL)
                        else android.app.Notification.Builder(ctx)
                b.setSmallIcon(R.mipmap.ic_launcher)
                    .setContentTitle(title)
                    .setContentText(body)
                    .setStyle(android.app.Notification.BigTextStyle().bigText(body))
                    .setAutoCancel(true)
                if (pi != null) b.setContentIntent(pi)
                (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(id, b.build())
            } catch (e: Throwable) {
                HighLog.w("four2 notify failed: ${e.javaClass.simpleName}")
            }
        }

        private fun alarmIntent(ctx: Context, id: Int, title: String?, body: String?, daily: Boolean): PendingIntent {
            val i = Intent(ctx, FourPromoReceiver::class.java).apply {
                action = "com.four.student.PROMO_$id"
                putExtra("id", id)
                if (title != null) putExtra("title", title)
                if (body != null) putExtra("body", body)
                putExtra("daily", daily)
            }
            return PendingIntent.getBroadcast(ctx, id, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }

        fun schedule(ctx: Context, id: Int, at: Long, title: String, body: String, daily: Boolean) {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = alarmIntent(ctx, id, title, body, daily)
            // inexact on purpose: no exact-alarm permission needed, battery friendly
            if (daily) am.setInexactRepeating(AlarmManager.RTC, at, AlarmManager.INTERVAL_DAY, pi)
            else am.set(AlarmManager.RTC, at, pi)
        }

        fun cancel(ctx: Context, id: Int) {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(alarmIntent(ctx, id, null, null, false))
        }
    }

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "clock" -> result.success(mapOf(
                        "boot" to (try { Settings.Global.getInt(activity.contentResolver, Settings.Global.BOOT_COUNT) } catch (_: Throwable) { -1 }),
                        "elapsed" to SystemClock.elapsedRealtime(),
                    ))
                    "fourAi" -> result.success(FourAiLink.verified(activity))
                    "notify" -> {
                        post(activity, call.argument<Int>("id") ?: 1, call.argument<String>("title") ?: "4", call.argument<String>("body") ?: "")
                        result.success(null)
                    }
                    "schedule" -> {
                        schedule(activity, call.argument<Int>("id") ?: 1, (call.argument<Number>("at") ?: 0).toLong(),
                            call.argument<String>("title") ?: "4", call.argument<String>("body") ?: "", call.argument<Boolean>("daily") ?: false)
                        result.success(null)
                    }
                    "cancel" -> {
                        cancel(activity, call.argument<Int>("id") ?: 1)
                        result.success(null)
                    }
                    "askNotify" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK_CODE)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Throwable) {
                HighLog.w("four2 ${call.method} failed: ${e.javaClass.simpleName}")
                result.success(null)
            }
        }
    }
}

/** Alarm target: posts the stored notification (trial end / daily version-3 promo). */
class FourPromoReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 1)
        val title = intent.getStringExtra("title") ?: return
        val body = intent.getStringExtra("body") ?: return
        Four2Channel.post(ctx, id, title, body)
    }
}

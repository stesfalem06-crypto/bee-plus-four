package com.warsay.high

import android.content.Context
import io.flutter.FlutterInjector
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.ByteArrayInputStream
import java.util.zip.GZIPInputStream
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * Bundled study content (4 1.0.4+). Channel `com.four.student/content`, used by lib/content/content_vault.dart.
 * Reads one encrypted blob from the APK (assets/c/<name>, made by tool/encrypt_assets.py), checks + decrypts it with
 * AES-256-GCM (AAD = header + asset path, so blobs cannot be swapped), gunzips it and hands the plain bytes back.
 * Runs on a background task queue (several at once), never on the Android main thread. Nothing is written to disk.
 *
 *  - init  {s: Dart key share}   -> true when the key is complete (Dart share xor GuardChannel share B)
 *  - open  {n: blob asset, p: asset path} -> plain bytes; error "content" when the blob is missing or does not verify
 */
class ContentChannel(private val context: Context) {
    companion object {
        const val CHANNEL = "com.four.student/content"
        private val MAGIC = byteArrayOf('4'.code.toByte(), 'C'.code.toByte(), 'F'.code.toByte())
        private const val HDR = 21

        /** per process (survives an activity re-creation; the Dart side also re-sends it when told "no key") */
        @Volatile private var key: SecretKeySpec? = null

        /** 2.0.1: key of format-v2 blobs (2.0-only content). Set only for a full-tier licence sealed by THIS install. */
        @Volatile private var key2: SecretKeySpec? = null
    }

    fun attach(messenger: BinaryMessenger) {
        val queue = messenger.makeBackgroundTaskQueue(BinaryMessenger.TaskQueueOptions().setIsSerial(false))
        MethodChannel(messenger, CHANNEL, StandardMethodCodec.INSTANCE, queue).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "init" -> {
                        // 2.0: libfourguard must confirm the APK is signed with the Four key, else no key (re-signed copies stay sealed)
                        val k = if (FourGuard.signatureOk(context)) GuardChannel.contentKey(call.argument<ByteArray>("s") ?: ByteArray(0)) else null
                        if (k != null) {
                            key = SecretKeySpec(k, "AES")
                            // 2.0-only content: derived key, released only when the Keystore-sealed licence is full tier
                            val rec = call.argument<String>("r")
                            key2 = if (rec != null && GuardChannel.fullTierRecord(rec)) {
                                val d = javax.crypto.Mac.getInstance("HmacSHA256").apply { init(SecretKeySpec(k, "HmacSHA256")) }
                                    .doFinal("four-content-v2".toByteArray(Charsets.UTF_8))
                                SecretKeySpec(d, "AES").also { d.fill(0) }
                            } else null
                        }
                        k?.fill(0)
                        result.success(key != null)
                    }
                    "open" -> result.success(open(call.argument<String>("n")!!, call.argument<String>("p")!!))
                    else -> result.notImplemented()
                }
            } catch (e: Throwable) {
                result.error("content", e.javaClass.simpleName, null)
            }
        }
    }

    private fun open(name: String, path: String): ByteArray {
        val k = key ?: throw IllegalStateException("no key")
        val lookup = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(name)
        val blob = context.assets.open(lookup).use { it.readBytes() }
        if (blob.size < HDR + 16 || blob[0] != MAGIC[0] || blob[1] != MAGIC[1] || blob[2] != MAGIC[2] || (blob[3].toInt() != 1 && blob[3].toInt() != 2)) {
            throw IllegalStateException("bad blob")
        }
        // v2 = 2.0-only content: a cloned / legacy / unverified install has no key2 and cannot open it
        val useKey = if (blob[3].toInt() == 2) (key2 ?: throw SecurityException("v2")) else k
        val flags = blob[4].toInt()
        val n = ((blob[5].toInt() and 0xff) shl 24) or ((blob[6].toInt() and 0xff) shl 16) or
            ((blob[7].toInt() and 0xff) shl 8) or (blob[8].toInt() and 0xff)
        val c = Cipher.getInstance("AES/GCM/NoPadding")
        c.init(Cipher.DECRYPT_MODE, useKey, GCMParameterSpec(128, blob, 9, 12))
        c.updateAAD(blob, 0, 9)
        c.updateAAD(path.toByteArray(Charsets.UTF_8))
        val body = c.doFinal(blob, HDR, blob.size - HDR)
        if (flags and 1 == 0) return body
        val out = ByteArray(n)
        GZIPInputStream(ByteArrayInputStream(body), 64 * 1024).use { z ->
            var off = 0
            while (off < n) {
                val r = z.read(out, off, n - off)
                if (r < 0) break
                off += r
            }
            if (off != n) throw IllegalStateException("short blob")
        }
        return out
    }
}

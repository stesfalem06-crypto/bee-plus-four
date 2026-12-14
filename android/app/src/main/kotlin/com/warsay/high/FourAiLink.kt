package com.warsay.high

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import java.security.MessageDigest

/**
 * Four 2.0.1: Awet's solver unlocks for good when the separate "4 AI" app is on the phone.
 *
 * The package name alone proves nothing (anyone can sideload a fake APK with the same name), so the check is a
 * signing-CERTIFICATE handshake: Android verified the installed 4 AI APK's signature at install time, and we
 * compare the SHA-256 of its signing certificate (all current signers, incl. key rotation lineage on API 28+) with
 * the one fingerprint we expect.
 *
 * ── CONFIG (fill when 4 AI ships) ─────────────────────────────────────────────────────────────────────────────
 *  PACKAGE      the 4 AI applicationId. Must also be listed in AndroidManifest.xml <queries> (Android 11+).
 *  CERT_SHA256  lowercase hex SHA-256 of the 4 AI signing certificate
 *               (apksigner verify --print-certs 4ai.apk  ->  "Signer #1 certificate SHA-256 digest").
 *               EMPTY = this path is OFF: nothing can match, so nothing unlocks by accident.
 *               If 4 AI is signed with the same release key as 4, this is the same fingerprint as 4's.
 */
object FourAiLink {
    const val PACKAGE = "com.four.ai"
    const val CERT_SHA256 = ""

    @Suppress("DEPRECATION")
    fun verified(ctx: Context): Boolean {
        val want = CERT_SHA256.lowercase().replace(":", "").trim()
        if (want.length != 64) return false
        return try {
            val pm = ctx.packageManager
            if (Build.VERSION.SDK_INT >= 28) {
                val bytes = want.chunked(2).map { it.toInt(16).toByte() }.toByteArray()
                // system-verified: true only if PACKAGE is installed and has this certificate (current signer or lineage)
                if (pm.hasSigningCertificate(PACKAGE, bytes, PackageManager.CERT_INPUT_SHA256)) {
                    val info = pm.getPackageInfo(PACKAGE, PackageManager.GET_SIGNING_CERTIFICATES)
                    val si = info.signingInfo ?: return false
                    // a multi-signer APK must be signed ONLY by the expected cert
                    if (si.hasMultipleSigners()) {
                        val md = MessageDigest.getInstance("SHA-256")
                        si.apkContentsSigners.all { hex(md.digest(it.toByteArray())) == want }
                    } else true
                } else false
            } else {
                val info = pm.getPackageInfo(PACKAGE, PackageManager.GET_SIGNATURES)
                val sigs = info.signatures ?: return false
                val md = MessageDigest.getInstance("SHA-256")
                sigs.isNotEmpty() && sigs.all { hex(md.digest(it.toByteArray())) == want }
            }
        } catch (_: PackageManager.NameNotFoundException) {
            false
        } catch (e: Throwable) {
            HighLog.w("4ai check failed: ${e.javaClass.simpleName}")
            false
        }
    }

    private fun hex(b: ByteArray): String = b.joinToString("") { "%02x".format(it) }
}

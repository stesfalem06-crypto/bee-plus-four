package com.warsay.high

import android.content.Context

/**
 * Four 2.0: thin Kotlin face of libfourguard.so (android/app/src/main/cpp/fourguard.cpp).
 *  - certState: 1 = APK signed with the Four release key, 0 = re-signed copy, -1 = unknown.
 *  - hookState: 1 = Frida / Gum / Gadget mapped into this process.
 * A missing library (someone stripped it from the APK) counts as a re-signed copy: the real APK always has it.
 */
object FourGuard {
    private val loaded: Boolean = try {
        System.loadLibrary("fourguard"); true
    } catch (_: Throwable) {
        false
    }

    @JvmStatic private external fun certState(ctx: Context): Int
    @JvmStatic private external fun hookState(): Int

    @Volatile private var cached: Int? = null

    /** false only on positive evidence that this APK is not signed with the Four key (or the guard lib was removed). */
    fun signatureOk(ctx: Context): Boolean {
        val c = cached ?: (if (!loaded) 0 else try { certState(ctx.applicationContext) } catch (_: Throwable) { -1 }).also { cached = it }
        return c != 0
    }

    fun hooked(): Boolean = loaded && try { hookState() == 1 } catch (_: Throwable) { false }

    fun libLoaded(): Boolean = loaded
}

package com.warsay.high

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri

/**
 * 1.0.7: read-only locked/unlocked boolean for the 4 Updater. Guarded by a signature permission, so only
 * apps signed with the 4 key can query it. Exposes nothing but `unlocked` (0/1), as last published by
 * UnlockStore.publishStatus() on launch / after unlocking. No ids, codes or proofs.
 */
class UnlockStatusProvider : ContentProvider() {
    override fun onCreate() = true

    override fun query(uri: Uri, projection: Array<out String>?, selection: String?,
                       selectionArgs: Array<out String>?, sortOrder: String?): Cursor {
        val prefs = context!!.getSharedPreferences("FlutterSharedPreferences", android.content.Context.MODE_PRIVATE)
        val unlocked = try { prefs.getBoolean("flutter.four_status_unlocked", false) } catch (_: Exception) { false }
        return MatrixCursor(arrayOf("unlocked")).apply { addRow(arrayOf(if (unlocked) 1 else 0)) }
    }

    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = throw UnsupportedOperationException()
    override fun delete(uri: Uri, s: String?, a: Array<out String>?): Int = throw UnsupportedOperationException()
    override fun update(uri: Uri, v: ContentValues?, s: String?, a: Array<out String>?): Int = throw UnsupportedOperationException()
}

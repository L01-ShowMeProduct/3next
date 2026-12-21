package com.showmeproduct.mobile

import android.app.AlarmManager
import android.app.Application
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.util.AtomicFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.security.SecureRandom

/** Private bearer capability shared only by the app and widget on this installation. */
class Installation : Application() {
    override fun onCreate() {
        super.onCreate()
        val file = AtomicFile(File(noBackupFilesDir, "installation-v2"))
        val saved = runCatching { file.readFully().decodeToString() }.getOrNull()
        if (saved != null && saved.matches(Regex("[a-f0-9]{64}"))) {
            token = saved
            return
        }
        // A widget or boot receiver may start this process before the first Flutter frame.
        clearLegacyState()
        val bytes = ByteArray(32).also { SecureRandom().nextBytes(it) }
        val value = bytes.joinToString("") { "%02x".format(it.toInt() and 255) }
        val output = file.startWrite()
        try {
            output.write(value.encodeToByteArray())
            file.finishWrite(output)
        } catch (error: Exception) {
            file.failWrite(output)
            throw error
        }
        token = value
    }

    private fun clearLegacyState() {
        getSharedPreferences("next_widget", MODE_PRIVATE).edit().clear().commit()
        val flutter = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
        // Preserve unsent notes, but never replay RC2 changes against a new installation.
        val editor = flutter.edit().remove("flutter.tasks.cache.v1").remove("flutter.tasks.cache.v2")
        val notes = runCatching {
            JSONObject(flutter.getString("flutter.queue.v1", "{}") ?: "{}").optJSONArray("notes")
        }.getOrNull()
        editor.remove("flutter.queue.v1").remove("flutter.queue.v2")
        if (notes != null && notes.length() > 0) {
            editor.putString("flutter.queue.v2", JSONObject().put("notes", notes).toString())
        }
        editor.commit()
        // Match flutter_local_notifications' alarm identity before boot rescheduling.
        val prefs = getSharedPreferences("scheduled_notifications", MODE_PRIVATE)
        val scheduled = runCatching { JSONArray(prefs.getString("scheduled_notifications", "[]") ?: "[]") }.getOrNull()
        val receiver = Intent().setClassName(this,
            "com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver")
        val alarms = getSystemService(AlarmManager::class.java)
        for (i in 0 until (scheduled?.length() ?: 0)) {
            val id = scheduled?.optJSONObject(i)?.optInt("id") ?: continue
            PendingIntent.getBroadcast(this, id, receiver,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)?.let { alarms.cancel(it) }
        }
        prefs.edit().clear().commit()
        getSystemService(NotificationManager::class.java).cancelAll()
    }

    companion object {
        lateinit var token: String
            private set
    }
}

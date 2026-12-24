package com.openlyapply.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.concurrent.TimeUnit

/**
 * A few times a day looks for openings added since the last look, also while the app is closed, and
 * tells about the ones on the person's interests. It reads only the public list.
 */
class NewOpenings(context: Context, params: WorkerParameters) : Worker(context, params) {
    companion object {
        const val OPENING = "opening"
        private const val NAME = "new_openings"

        private fun settings(context: Context) = context.getSharedPreferences(NAME, Context.MODE_PRIVATE)

        /** Starts looking with these settings, or stops when there are none. */
        fun watch(context: Context, with: Map<*, *>?) {
            val work = WorkManager.getInstance(context)
            if (with == null) {
                work.cancelUniqueWork(NAME)
                settings(context).edit().clear().apply()
                return
            }
            settings(context).edit()
                .putString("url", with["url"] as String)
                .putString("key", with["key"] as String)
                .putString("since", with["since"] as String)
                .putStringSet("interests", (with["interests"] as List<*>).filterIsInstance<String>().toSet())
                .apply()
            val request = PeriodicWorkRequestBuilder<NewOpenings>(6, TimeUnit.HOURS)
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build()
            work.enqueueUniquePeriodicWork(NAME, ExistingPeriodicWorkPolicy.KEEP, request)
        }
    }

    override fun doWork(): Result {
        val settings = settings(applicationContext)
        val since = settings.getString("since", null) ?: return Result.success()
        // Nobody is woken up at night: the next look tells the same.
        if (Calendar.getInstance().get(Calendar.HOUR_OF_DAY) !in 9..21) return Result.success()
        val rows = try {
            load(settings.getString("url", "")!!, settings.getString("key", "")!!, since)
        } catch (e: IOException) {
            return Result.retry()
        } ?: return Result.success()
        if (rows.isEmpty()) return Result.success()
        val interests = settings.getStringSet("interests", emptySet())!!
        val fits = rows.filter { row ->
            val topics = row.optJSONArray("interests") ?: JSONArray()
            interests.isEmpty() || (0 until topics.length()).any { topics.optString(it) in interests }
        }
        if (fits.isNotEmpty()) tell(fits)
        // Only if nothing newer came from the app meanwhile.
        if (settings.getString("since", null) == since) {
            settings.edit().putString("since", rows.maxOf { it.getString("created_at") }).apply()
        }
        return Result.success()
    }

    /** Null when the server answers with something else, which another try won't change. */
    private fun load(url: String, key: String, since: String): List<JSONObject>? {
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val address = "$url/rest/v1/opportunities?select=id,title,country,city,is_online,interests,created_at" +
            "&published=eq.true&deadline=gte.$today&created_at=gt.${Uri.encode(since)}&order=created_at.desc&limit=50"
        val connection = URL(address).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 20_000
            connection.readTimeout = 20_000
            connection.setRequestProperty("apikey", key)
            if (connection.responseCode >= 500) throw IOException("The server answered ${connection.responseCode}")
            if (connection.responseCode != 200) return null
            val rows = JSONArray(connection.inputStream.bufferedReader().readText())
            return (0 until rows.length()).map { rows.getJSONObject(it) }
        } catch (e: org.json.JSONException) {
            return null
        } finally {
            connection.disconnect()
        }
    }

    private fun tell(rows: List<JSONObject>) {
        val manager = applicationContext.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(NAME, "Yeni fürsətlər", NotificationManager.IMPORTANCE_DEFAULT)
                    .apply { description = "Maraqlarına uyğun yeni elan çıxanda" },
            )
        }
        val first = rows.first()
        val open = Intent(applicationContext, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        // One opens itself, several open the list.
        open.putExtra(OPENING, if (rows.size == 1) first.getString("id") else "new")
        val place = if (first.optBoolean("is_online")) "Onlayn" else listOf(first.optString("city"), first.optString("country")).filter { it.isNotBlank() && it != "null" }.joinToString(", ")
        val text = if (rows.size == 1) listOf(first.getString("title"), place).filter { it.isNotBlank() }.joinToString("\n") else rows.take(4).joinToString("\n") { it.getString("title") }
        val notification = NotificationCompat.Builder(applicationContext, NAME)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(0xFF003B95.toInt())
            .setContentTitle(if (rows.size == 1) "Yeni fürsət" else "${rows.size} yeni fürsət")
            .setContentText(first.getString("title"))
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setContentIntent(PendingIntent.getActivity(applicationContext, 7001, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            .build()
        // Without the permission Android drops it silently.
        manager.notify(7001, notification)
    }
}

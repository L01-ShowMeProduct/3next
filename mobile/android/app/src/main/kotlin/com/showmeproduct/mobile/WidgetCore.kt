package com.showmeproduct.mobile

import android.content.Context
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.concurrent.TimeUnit

/** Một việc trong Top 3 hiển thị trên widget. */
data class TopTask(
    val id: String,
    val title: String,
    /** Hạn chót ISO 8601 (UTC), null nếu chưa có. */
    val deadline: String?,
    val priority: String,
    /** false nếu hạn chỉ có ngày, không có giờ cụ thể. */
    val hasTime: Boolean = true,
    val reason: String = "",
)

object TopTaskParser {
    /** Đọc `GET /tasks?status=open&ranked=true`. Server đã xếp hạng sẵn nên lấy các việc đầu. */
    fun parse(json: String, limit: Int): List<TopTask> {
        val tasks = JSONObject(json).getJSONArray("tasks")
        return (0 until minOf(tasks.length(), limit)).map { i ->
            val t = tasks.getJSONObject(i)
            TopTask(
                id = t.getString("id"),
                reason = t.optString("reason", ""),
                title = t.getString("title"),
                deadline = if (t.isNull("due")) null else t.getString("due"),
                priority = t.optString("priority", "medium"),
                hasTime = t.optBoolean("hasTime", false),
            )
        }
    }

    fun toJson(tasks: List<TopTask>): String = JSONArray().also { array ->
        tasks.forEach { t ->
            array.put(
                JSONObject()
                    .put("id", t.id)
                    .put("reason", t.reason)
                    .put("title", t.title)
                    .put("deadline", t.deadline ?: JSONObject.NULL)
                    .put("priority", t.priority)
                    .put("hasTime", t.hasTime),
            )
        }
    }.toString()

    fun parseCache(json: String): List<TopTask> {
        val array = JSONArray(json)
        return (0 until array.length()).map { i ->
            val t = array.getJSONObject(i)
            TopTask(
                id = t.getString("id"),
                reason = t.optString("reason", ""),
                title = t.getString("title"),
                deadline = if (t.isNull("deadline")) null else t.getString("deadline"),
                priority = t.optString("priority", "medium"),
                hasTime = t.optBoolean("hasTime", true),
            )
        }
    }

    fun errorMessage(body: String): String? = try {
        when (val message = JSONObject(body).opt("message")) {
            is JSONArray -> (0 until message.length()).joinToString("; ") { message.getString(it) }
            null -> null
            else -> message.toString()
        }
    } catch (_: Exception) {
        null
    }
}

class ApiException(val code: Int, message: String) : IOException(message)

/** Gọi HTTP từ luồng nền. Dùng OkHttp vì HttpURLConnection của Android không có PATCH. */
object WidgetApi {
    private val JSON = "application/json; charset=utf-8".toMediaType()

    // Máy chủ có thể mất vài chục giây để thức dậy lần đầu.
    private val client: OkHttpClient = OkHttpClient.Builder()
        .followRedirects(false)
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(70, TimeUnit.SECONDS)
        .writeTimeout(30, TimeUnit.SECONDS)
        .callTimeout(90, TimeUnit.SECONDS)
        .build()

    private fun request(method: String, url: String, body: String? = null): String {
        val requestBody = when {
            body != null -> body.toRequestBody(JSON)
            method == "POST" || method == "PATCH" -> "".toRequestBody(JSON)
            else -> null
        }
        val request = Request.Builder().url(url)
            .header("Authorization", "Bearer ${Installation.token}")
            .header("Accept", "application/json")
            .method(method, requestBody).build()
        client.newCall(request).execute().use { response ->
            val text = response.body?.string().orEmpty()
            if (!response.isSuccessful) {
                throw ApiException(response.code, TopTaskParser.errorMessage(text) ?: "Lỗi ${response.code} từ máy chủ")
            }
            return text
        }
    }

    fun top(baseUrl: String, limit: Int): List<TopTask> =
        TopTaskParser.parse(request("GET", "$baseUrl/v2/tasks?status=open&ranked=true"), limit)

    fun complete(baseUrl: String, taskId: String) {
        request("PATCH", "$baseUrl/v2/tasks/$taskId/status", """{"status":"done"}""")
    }
}

/** Địa chỉ API (do app Flutter ghi vào) và bản Top 3 gần nhất, để widget vẫn hiện khi mất mạng. */
class WidgetPrefs(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences("next_widget", Context.MODE_PRIVATE)

    var baseUrl: String?
        get() = prefs.getString(KEY_BASE_URL, null)?.takeIf { it.isNotBlank() }
        set(value) {
            val clean = value?.trim()?.trimEnd('/').orEmpty()
            if (clean != baseUrl.orEmpty()) prefs.edit().remove(KEY_CACHE).putLong(KEY_CACHED_AT, 0L).apply()
            prefs.edit().putString(KEY_BASE_URL, clean).apply()
        }

    var cachedTop: String?
        get() = prefs.getString(KEY_CACHE, null)
        set(value) = prefs.edit().putString(KEY_CACHE, value).apply()

    var cachedAt: Long
        get() = prefs.getLong(KEY_CACHED_AT, 0L)
        set(value) = prefs.edit().putLong(KEY_CACHED_AT, value).apply()

    private companion object {
        const val KEY_BASE_URL = "base_url"
        const val KEY_CACHE = "cached_top"
        const val KEY_CACHED_AT = "cached_at"
    }
}

/** Biến hạn chót thành chữ ngắn tiếng Việt: "Hôm nay 17:00", "Ngày mai", "Thứ Sáu". */
object DeadlineFormatter {
    private val DAY_NAMES = listOf("Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy", "Chủ nhật")
    private val TIME = DateTimeFormatter.ofPattern("HH:mm")
    private val DATE = DateTimeFormatter.ofPattern("dd/MM")

    fun format(iso: String?, now: ZonedDateTime = ZonedDateTime.now(), hasTime: Boolean = true): String {
        if (iso.isNullOrEmpty()) return "Chưa có hạn"
        val deadline: LocalDateTime = try {
            Instant.parse(iso).atZone(now.zone).toLocalDateTime()
        } catch (_: Exception) {
            return "Chưa có hạn"
        }
        val nowLocal = now.toLocalDateTime()
        val overdue = if (hasTime) deadline.isBefore(nowLocal) else deadline.toLocalDate().isBefore(nowLocal.toLocalDate())
        if (overdue) return "Quá hạn ${deadline.format(DATE)}"
        val suffix = if (hasTime) " ${deadline.format(TIME)}" else ""
        val days = ChronoUnit.DAYS.between(nowLocal.toLocalDate(), deadline.toLocalDate())
        return when {
            days == 0L -> "Hôm nay$suffix"
            days == 1L -> "Ngày mai$suffix"
            days in 2..6 -> "${DAY_NAMES[deadline.dayOfWeek.value - 1]}$suffix"
            else -> "${deadline.format(DATE)}$suffix"
        }
    }
}

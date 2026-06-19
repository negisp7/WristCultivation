package com.tenm.cultivation.network

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.provider.Settings
import android.util.Log
import com.tenm.cultivation.BuildConfig
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import org.json.JSONObject

object NetworkManager {
    private const val TAG = "NetworkManager"
    private const val ACTIVATION_API_BASE_URL_PROD = "https://serverpro.10m.com.cn"
    private const val ACTIVATION_API_BASE_URL_DEBUG = "https://servertest.10m.com.cn/"
    private const val REPORT_PATH = "/watch/analyze/report"
    private const val PREFS_NAME = "network_manager_prefs"
    private const val FALLBACK_USER_ID_KEY = "network.manager.fallback.user.id"
    private const val FALLBACK_DEVICE_ID_KEY = "network.manager.fallback.device.id"
    private const val UNKNOWN_ANDROID_ID = "9774d56d682e549c"

    private val ioScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val activationReportingInFlight = AtomicBoolean(false)

    fun reportAppActivation(context: Context) {
        if (!activationReportingInFlight.compareAndSet(false, true)) {
            Log.d(TAG, "Activation report skipped: previous request still running")
            return
        }
        val appContext = context.applicationContext
        val reportUrl = "${resolveActivationBaseUrl().trimEnd('/')}$REPORT_PATH"
        ioScope.launch {
            try {
                runCatching {
                    val payload = createActivationPayload(appContext)
                    postJson(reportUrl, payload)
                }.onSuccess {
                    Log.d(TAG, "App activation reported to $reportUrl")
                }.onFailure {
                    Log.w(TAG, "App activation report failed: ${it.message}")
                }
            } finally {
                activationReportingInFlight.set(false)
            }
        }
    }

    private fun resolveActivationBaseUrl(): String {
        return if (BuildConfig.DEBUG) ACTIVATION_API_BASE_URL_DEBUG else ACTIVATION_API_BASE_URL_PROD
    }

    private fun createActivationPayload(context: Context): JSONObject {
        val appVersion = runCatching {
            context.packageManager.getPackageInfo(context.packageName, 0).versionName
        }.getOrNull().orEmpty().ifBlank { "Unknown" }
        val appName = context.applicationInfo.loadLabel(context.packageManager).toString()
            .ifBlank { "腕上修仙" }

        return JSONObject().apply {
            put("userId", getUserId(context))
            put("deviceId", getDeviceId(context))
            put("event", "app_launch")
            put("eventTime", nowString())
            put("appVersion", appVersion)
            put("channel", "GooglePlay")
            put("os", "Android")
            put("osVersion", Build.VERSION.RELEASE ?: "Unknown")
            put("language", Locale.getDefault().toLanguageTag())
            put("deviceMode", Build.MODEL ?: Build.DEVICE ?: "Unknown")
            put("appName", "${appName}_android}")
            put("network", getCurrentNetworkType(context))
        }
    }

    private fun getUserId(context: Context): String {
        val androidId = runCatching {
            Settings.Secure.getString(context.contentResolver, Settings.Secure.ANDROID_ID)
        }.getOrNull()
        if (!androidId.isNullOrBlank() && androidId != UNKNOWN_ANDROID_ID) return androidId
        return getOrCreateFallbackId(context, FALLBACK_USER_ID_KEY)
    }

    private fun getDeviceId(context: Context): String {
        return getOrCreateFallbackId(context, FALLBACK_DEVICE_ID_KEY)
    }

    private fun getOrCreateFallbackId(context: Context, key: String): String {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val cached = prefs.getString(key, null)
        if (!cached.isNullOrBlank()) return cached
        val created = UUID.randomUUID().toString()
        prefs.edit().putString(key, created).apply()
        return created
    }

    private fun getCurrentNetworkType(context: Context): String {
        val manager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return "None"
        val network = manager.activeNetwork ?: return "None"
        val caps = manager.getNetworkCapabilities(network) ?: return "None"
        return when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "WiFi"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "Cellular"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "Other"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_BLUETOOTH) -> "Other"
            else -> "Other"
        }
    }

    private fun postJson(url: String, json: JSONObject) {
        val conn = (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 10_000
            readTimeout = 10_000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
        }
        try {
            conn.outputStream.use { output ->
                output.write(json.toString().toByteArray(Charsets.UTF_8))
            }
            val code = conn.responseCode
            val responseText = readResponseText(conn, code in 200..299)
            Log.d(TAG, "Activation report response: code=$code body=$responseText")
            if (code !in 200..299) {
                throw IllegalStateException("Server error: $code, body=$responseText")
            }
        } finally {
            conn.disconnect()
        }
    }

    private fun readResponseText(conn: HttpURLConnection, success: Boolean): String {
        val stream = if (success) conn.inputStream else conn.errorStream
        if (stream == null) return "<empty>"
        return runCatching {
            stream.bufferedReader(Charsets.UTF_8).use { it.readText() }.ifBlank { "<empty>" }
        }.getOrElse { "<unreadable:${it.message}>" }
    }

    private fun nowString(): String {
        val formatter = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US)
        return formatter.format(Date())
    }
}

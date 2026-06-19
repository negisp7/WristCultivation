package com.tenm.cultivation.health

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.feature.ExperimentalMindfulnessSessionApi
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.MindfulnessSessionRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.ZoneId

data class HealthSnapshot(
    val steps: Int,
    val mindfulMinutes: Double?,
    val activeCalories: Double,
    val sleepHours: Double,
)

@OptIn(ExperimentalMindfulnessSessionApi::class)
class HealthConnectRepository(context: Context) {
    private val appContext = context.applicationContext
    private val client by lazy { HealthConnectClient.getOrCreate(appContext) }

    private val requiredPermissions = setOf(
        HealthPermission.getReadPermission(StepsRecord::class),
        HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class),
        HealthPermission.getReadPermission(SleepSessionRecord::class),
    )
    private val mindfulnessPermission = HealthPermission.getReadPermission(MindfulnessSessionRecord::class)
    // Keep initial permission request minimal for better compatibility on older providers.
    // Mindfulness is optional and should not block core data authorization.
    val permissions = requiredPermissions

    fun sdkStatus(): Int {
        val rawStatus = HealthConnectClient.getSdkStatus(appContext, PROVIDER_PACKAGE_NAME)
        var resolvedStatus = rawStatus
        var fallbackAvailable: Boolean? = null
        val canUseFallback = Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE
        if (rawStatus == HealthConnectClient.SDK_UNAVAILABLE && canUseFallback) {
            // Some Android 14+ devices may report UNAVAILABLE conservatively.
            fallbackAvailable = runCatching { HealthConnectClient.getOrCreate(appContext) }.isSuccess
            if (fallbackAvailable) {
                resolvedStatus = HealthConnectClient.SDK_AVAILABLE
            }
        }
        Log.d(
            TAG,
            "sdkStatus raw=${statusName(rawStatus)} resolved=${statusName(resolvedStatus)} " +
                "sdk=${Build.VERSION.SDK_INT} fallbackChecked=$canUseFallback fallbackAvailable=$fallbackAvailable",
        )
        return resolvedStatus
    }

    fun isAvailable(): Boolean {
        return sdkStatus() == HealthConnectClient.SDK_AVAILABLE
    }

    fun openHealthConnectEntry() {
        val status = sdkStatus()
        Log.d(TAG, "openHealthConnectEntry status=${statusName(status)}")
        when (status) {
            HealthConnectClient.SDK_AVAILABLE -> {
                val intent = Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                runCatching { appContext.startActivity(intent) }
                    .onSuccess {
                        Log.d(TAG, "open settings success: ${HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS}")
                    }
                    .onFailure {
                        Log.w(TAG, "open settings failed: ${it.message}")
                    }
            }
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED,
            HealthConnectClient.SDK_UNAVAILABLE -> {
                val marketIntent = Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse("market://details?id=$PROVIDER_PACKAGE_NAME&url=healthconnect%3A%2F%2Fonboarding"),
                ).apply {
                    setPackage("com.android.vending")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                val webIntent = Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse("https://play.google.com/store/apps/details?id=$PROVIDER_PACKAGE_NAME"),
                ).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                runCatching { appContext.startActivity(marketIntent) }
                    .onSuccess { Log.d(TAG, "open market success") }
                    .onFailure {
                        Log.w(TAG, "open market failed: ${it.message}, fallback to web")
                        runCatching { appContext.startActivity(webIntent) }
                            .onSuccess { Log.d(TAG, "open web store success") }
                            .onFailure { error ->
                                Log.w(TAG, "open web store failed: ${error.message}")
                            }
                    }
            }
        }
    }

    fun providerDebugInfo(): String {
        val pm = appContext.packageManager
        val packageInfo = runCatching { pm.getPackageInfo(PROVIDER_PACKAGE_NAME, 0) }.getOrNull()
        val versionName = packageInfo?.versionName ?: "<not-installed>"
        val versionCode = packageInfo?.longVersionCode?.toString() ?: "<n/a>"
        val settingsResolvable = Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)
            .resolveActivity(pm) != null
        return "provider=$PROVIDER_PACKAGE_NAME versionName=$versionName " +
            "versionCode=$versionCode settingsResolvable=$settingsResolvable sdk=${Build.VERSION.SDK_INT}"
    }

    suspend fun hasAllPermissions(): Boolean {
        val granted = client.permissionController.getGrantedPermissions()
        val hasAll = granted.containsAll(requiredPermissions)
        Log.d(TAG, "hasAllPermissions=$hasAll grantedCount=${granted.size}")
        return hasAll
    }

    fun areRequiredPermissionsGranted(granted: Set<String>): Boolean {
        val ok = granted.containsAll(requiredPermissions)
        if (!ok) {
            Log.d(TAG, "required permissions missing=${requiredPermissions - granted}")
        }
        return ok
    }

    suspend fun readTodaySnapshot(): HealthSnapshot {
        val zone = ZoneId.systemDefault()
        val now = Instant.now()
        val startOfDay = LocalDate.now().atStartOfDay(zone).toInstant()
        val startOfSleep = LocalDateTime.of(LocalDate.now().minusDays(1), LocalTime.of(20, 0))
            .atZone(zone)
            .toInstant()
        val endOfSleep = minOf(
            now,
            LocalDateTime.of(LocalDate.now(), LocalTime.of(20, 0)).atZone(zone).toInstant(),
        )

        val steps = client.readRecords(
            ReadRecordsRequest(
                StepsRecord::class,
                timeRangeFilter = TimeRangeFilter.between(startOfDay, now),
            ),
        ).records.sumOf { it.count.toInt() }

        val activeRecords = client.readRecords(
            ReadRecordsRequest(
                ActiveCaloriesBurnedRecord::class,
                timeRangeFilter = TimeRangeFilter.between(startOfDay, now),
            ),
        ).records

        val granted = client.permissionController.getGrantedPermissions()
        val mindfulMinutes =
            if (granted.contains(mindfulnessPermission)) {
                runCatching {
                    client.readRecords(
                        ReadRecordsRequest(
                            MindfulnessSessionRecord::class,
                            timeRangeFilter = TimeRangeFilter.between(startOfDay, now),
                        ),
                    ).records.sumOf {
                        (it.endTime.toEpochMilli() - it.startTime.toEpochMilli()).toDouble() / 60_000.0
                    }
                }.getOrNull()
            } else {
                null
            }

        val activeCalories = activeRecords.sumOf { it.energy.inKilocalories }

        val sleepHours = client.readRecords(
            ReadRecordsRequest(
                SleepSessionRecord::class,
                timeRangeFilter = TimeRangeFilter.between(startOfSleep, endOfSleep),
            ),
        ).records.sumOf {
            (it.endTime.toEpochMilli() - it.startTime.toEpochMilli()).toDouble() / 3_600_000.0
        }

        return HealthSnapshot(
            steps = steps,
            mindfulMinutes = mindfulMinutes,
            activeCalories = activeCalories,
            sleepHours = sleepHours,
        )
    }

    companion object {
        private const val PROVIDER_PACKAGE_NAME = "com.google.android.apps.healthdata"
        private const val TAG = "HealthConnectDebug"
    }
}

private fun statusName(status: Int): String {
    return when (status) {
        HealthConnectClient.SDK_AVAILABLE -> "SDK_AVAILABLE"
        HealthConnectClient.SDK_UNAVAILABLE -> "SDK_UNAVAILABLE"
        HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED"
        else -> "UNKNOWN($status)"
    }
}

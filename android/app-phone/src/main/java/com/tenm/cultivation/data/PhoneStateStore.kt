package com.tenm.cultivation.data

import android.content.Context
import com.tenm.cultivation.shared.CultivationProgress
import com.tenm.cultivation.shared.CultivationRules
import com.tenm.cultivation.shared.CultivationSyncDto
import com.tenm.cultivation.shared.PhaseIdentifier
import com.tenm.cultivation.shared.SyncJson

class PhoneStateStore(context: Context) {
    private val sp = context.getSharedPreferences("cultivation_phone_state", Context.MODE_PRIVATE)

    fun save(progress: CultivationProgress) {
        val dto = CultivationRules.toDto(progress, lastSavedDate = null)
        sp.edit().putString(KEY_STATE_JSON, SyncJson.toJson(dto)).apply()
    }

    fun load(): CultivationProgress {
        val raw = sp.getString(KEY_STATE_JSON, null) ?: return CultivationProgress()
        return runCatching {
            val dto = SyncJson.fromJson(raw)
            CultivationProgress(
                spiritRootID = dto.spiritRootID,
                realmID = dto.realmID,
                qi = dto.qi,
                ascensionCount = dto.ascensionCount,
                tribulationSuccessCount = dto.tribulationSuccessCount,
                tribulationFailureCount = dto.tribulationFailureCount,
                baseTasksRemaining = dto.baseTasksRemaining,
                extraRefreshes = dto.extraRefreshes,
                taskCounter = dto.taskCounter,
                currentTask = null,
                phaseIdentifier = PhaseIdentifier.fromWire(dto.phaseIdentifier),
            )
        }.getOrElse { CultivationProgress() }
    }

    fun saveNickname(nickname: String) {
        sp.edit().putString(KEY_NICKNAME, nickname).apply()
    }

    fun loadNickname(): String {
        return sp.getString(KEY_NICKNAME, "无名散人") ?: "无名散人"
    }

    fun saveAvatarUri(uri: String?) {
        sp.edit().putString(KEY_AVATAR_URI, uri).apply()
    }

    fun loadAvatarUri(): String? {
        return sp.getString(KEY_AVATAR_URI, null)
    }

    companion object {
        private const val KEY_STATE_JSON = "state_json"
        private const val KEY_NICKNAME = "profile_nickname"
        private const val KEY_AVATAR_URI = "profile_avatar_uri"
    }
}

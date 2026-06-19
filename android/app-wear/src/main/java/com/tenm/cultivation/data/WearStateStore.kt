package com.tenm.cultivation.data

import android.content.Context
import com.tenm.cultivation.shared.CultivationProgress
import com.tenm.cultivation.shared.CultivationRules
import com.tenm.cultivation.shared.PhaseIdentifier
import com.tenm.cultivation.shared.SyncJson

class WearStateStore(context: Context) {
    private val sp = context.getSharedPreferences("cultivation_wear_state", Context.MODE_PRIVATE)

    fun save(progress: CultivationProgress) {
        val dto = CultivationRules.toDto(progress, null)
        sp.edit().putString(KEY_JSON, SyncJson.toJson(dto)).apply()
    }

    fun load(): CultivationProgress {
        val json = sp.getString(KEY_JSON, null) ?: return CultivationProgress()
        return runCatching {
            val dto = SyncJson.fromJson(json)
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

    companion object {
        private const val KEY_JSON = "wear_state"
    }
}

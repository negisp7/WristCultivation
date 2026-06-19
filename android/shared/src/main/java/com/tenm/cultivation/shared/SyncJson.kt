package com.tenm.cultivation.shared

import org.json.JSONObject

object SyncJson {
    fun toJson(dto: CultivationSyncDto): String {
        return JSONObject()
            .put("spiritRootID", dto.spiritRootID)
            .put("realmID", dto.realmID)
            .put("qi", dto.qi)
            .put("ascensionCount", dto.ascensionCount)
            .put("tribulationSuccessCount", dto.tribulationSuccessCount)
            .put("tribulationFailureCount", dto.tribulationFailureCount)
            .put("baseTasksRemaining", dto.baseTasksRemaining)
            .put("extraRefreshes", dto.extraRefreshes)
            .put("taskCounter", dto.taskCounter)
            .put("currentTask", dto.currentTask)
            .put("phaseIdentifier", dto.phaseIdentifier)
            .put("lastSavedDate", dto.lastSavedDate)
            .toString()
    }

    fun fromJson(text: String): CultivationSyncDto {
        val json = JSONObject(text)
        return CultivationSyncDto(
            spiritRootID = json.optString("spiritRootID").ifBlank { null },
            realmID = json.optString("realmID", "qi"),
            qi = json.optInt("qi", 0),
            ascensionCount = json.optInt("ascensionCount", 0),
            tribulationSuccessCount = json.optInt("tribulationSuccessCount", 0),
            tribulationFailureCount = json.optInt("tribulationFailureCount", 0),
            baseTasksRemaining = json.optInt("baseTasksRemaining", DAILY_BASE_STAMINA),
            extraRefreshes = json.optInt("extraRefreshes", 0),
            taskCounter = json.optInt("taskCounter", 0),
            currentTask = json.optString("currentTask").ifBlank { null },
            phaseIdentifier = json.optString("phaseIdentifier", "start"),
            lastSavedDate = json.optString("lastSavedDate").ifBlank { null },
        )
    }
}

package com.tenm.cultivation.sync

import com.tenm.cultivation.shared.CultivationSyncDto
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.asSharedFlow

sealed interface WearIncomingEvent {
    data class SyncState(val dto: CultivationSyncDto) : WearIncomingEvent
    data class TribulationResult(val result: String) : WearIncomingEvent
    data class Membership(val unlocked: Boolean) : WearIncomingEvent
}

object WearIncomingEventsBus {
    private val _events = MutableSharedFlow<WearIncomingEvent>(extraBufferCapacity = 32)
    val events = _events.asSharedFlow()

    fun emit(event: WearIncomingEvent) {
        _events.tryEmit(event)
    }
}

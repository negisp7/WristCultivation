package com.tenm.cultivation.sync

import com.tenm.cultivation.shared.CultivationSyncDto
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.asSharedFlow

sealed interface PhoneIncomingEvent {
    data class SyncState(val dto: CultivationSyncDto) : PhoneIncomingEvent
    data class TribulationResult(val result: String) : PhoneIncomingEvent
    data class Membership(val unlocked: Boolean) : PhoneIncomingEvent
}

object PhoneIncomingEventsBus {
    private val _events = MutableSharedFlow<PhoneIncomingEvent>(extraBufferCapacity = 32)
    val events = _events.asSharedFlow()

    fun emit(event: PhoneIncomingEvent) {
        _events.tryEmit(event)
    }
}

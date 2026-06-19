package com.tenm.cultivation.sync

import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.WearableListenerService
import com.tenm.cultivation.shared.SyncJson

class WearDataLayerListenerService : WearableListenerService() {
    override fun onDataChanged(dataEvents: DataEventBuffer) {
        dataEvents.forEach { event ->
            if (event.dataItem.uri.path == SyncPaths.STATE_DATA) {
                val payload = event.dataItem.data?.decodeToString()
                if (!payload.isNullOrBlank()) {
                    runCatching { SyncJson.fromJson(payload) }
                        .onSuccess { WearIncomingEventsBus.emit(WearIncomingEvent.SyncState(it)) }
                }
            }
        }
    }

    override fun onMessageReceived(messageEvent: MessageEvent) {
        val payload = messageEvent.data.decodeToString()
        when (messageEvent.path) {
            SyncPaths.STATE_MESSAGE -> {
                runCatching { SyncJson.fromJson(payload) }
                    .onSuccess { WearIncomingEventsBus.emit(WearIncomingEvent.SyncState(it)) }
            }
            SyncPaths.TRIBULATION -> {
                WearIncomingEventsBus.emit(WearIncomingEvent.TribulationResult(payload))
            }
            SyncPaths.MEMBERSHIP -> {
                WearIncomingEventsBus.emit(WearIncomingEvent.Membership(payload == "true"))
            }
        }
    }
}

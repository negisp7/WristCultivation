package com.tenm.cultivation.sync

import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.WearableListenerService
import com.tenm.cultivation.shared.SyncJson

class PhoneDataLayerListenerService : WearableListenerService() {
    override fun onDataChanged(dataEvents: DataEventBuffer) {
        dataEvents.forEach { event ->
            if (event.dataItem.uri.path == SyncPaths.STATE_DATA) {
                val payload = event.dataItem.data?.decodeToString()
                if (!payload.isNullOrBlank()) {
                    runCatching { SyncJson.fromJson(payload) }
                        .onSuccess { PhoneIncomingEventsBus.emit(PhoneIncomingEvent.SyncState(it)) }
                }
            }
        }
    }

    override fun onMessageReceived(messageEvent: MessageEvent) {
        val payload = messageEvent.data.decodeToString()
        when (messageEvent.path) {
            SyncPaths.STATE_MESSAGE -> {
                runCatching { SyncJson.fromJson(payload) }
                    .onSuccess { PhoneIncomingEventsBus.emit(PhoneIncomingEvent.SyncState(it)) }
            }
            SyncPaths.TRIBULATION -> {
                PhoneIncomingEventsBus.emit(PhoneIncomingEvent.TribulationResult(payload))
            }
            SyncPaths.MEMBERSHIP -> {
                val unlocked = payload == "true"
                PhoneIncomingEventsBus.emit(PhoneIncomingEvent.Membership(unlocked))
            }
        }
    }
}

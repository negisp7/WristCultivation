package com.tenm.cultivation.sync

import android.content.Context
import com.google.android.gms.wearable.PutDataRequest
import com.google.android.gms.wearable.Wearable
import com.tenm.cultivation.shared.CultivationSyncDto
import com.tenm.cultivation.shared.SyncJson
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.tasks.await

class WearDataLayerClient(
    context: Context,
) {
    private val dataClient = Wearable.getDataClient(context)
    private val messageClient = Wearable.getMessageClient(context)
    private val nodeClient = Wearable.getNodeClient(context)
    private val _isPhoneReachable = MutableStateFlow(false)

    val isPhoneReachable = _isPhoneReachable.asStateFlow()

    suspend fun refreshConnectedState() {
        val nodes = nodeClient.connectedNodes.await()
        _isPhoneReachable.value = nodes.isNotEmpty()
    }

    suspend fun syncState(dto: CultivationSyncDto) {
        val payload = SyncJson.toJson(dto).toByteArray()
        val request = PutDataRequest.create(SyncPaths.STATE_DATA).setData(payload).setUrgent()
        dataClient.putDataItem(request).await()
        sendMessageToAll(SyncPaths.STATE_MESSAGE, payload)
        refreshConnectedState()
    }

    suspend fun sendTribulationResult(result: String) {
        sendMessageToAll(SyncPaths.TRIBULATION, result.toByteArray())
        refreshConnectedState()
    }

    suspend fun sendMembership(unlocked: Boolean) {
        sendMessageToAll(SyncPaths.MEMBERSHIP, unlocked.toString().toByteArray())
        refreshConnectedState()
    }

    private suspend fun sendMessageToAll(path: String, payload: ByteArray) {
        val nodes = nodeClient.connectedNodes.await()
        _isPhoneReachable.value = nodes.isNotEmpty()
        nodes.forEach { node ->
            runCatching {
                messageClient.sendMessage(node.id, path, payload).await()
            }
        }
    }
}

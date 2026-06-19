package com.tenm.cultivation.sync

import android.content.Context
import android.util.Log
import com.google.android.gms.wearable.PutDataRequest
import com.google.android.gms.wearable.Wearable
import com.tenm.cultivation.shared.CultivationSyncDto
import com.tenm.cultivation.shared.SyncJson
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.tasks.await

class PhoneDataLayerClient(
    private val context: Context,
) {
    private val dataClient = Wearable.getDataClient(context)
    private val messageClient = Wearable.getMessageClient(context)
    private val nodeClient = Wearable.getNodeClient(context)
    private val _isWatchReachable = MutableStateFlow(false)

    val isWatchReachable = _isWatchReachable.asStateFlow()

    suspend fun refreshConnectedState() {
        val nodes = fetchConnectedNodesSafely()
        _isWatchReachable.value = nodes.isNotEmpty()
    }

    suspend fun syncState(dto: CultivationSyncDto) {
        val payload = SyncJson.toJson(dto).toByteArray()
        val request = PutDataRequest.create(SyncPaths.STATE_DATA).setData(payload).setUrgent()
        runCatching {
            dataClient.putDataItem(request).await()
        }.onFailure {
            Log.w(TAG, "DataLayer putDataItem failed, skip syncState", it)
        }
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
        val nodes = fetchConnectedNodesSafely()
        _isWatchReachable.value = nodes.isNotEmpty()
        nodes.forEach { node ->
            runCatching {
                messageClient.sendMessage(node.id, path, payload).await()
            }.onFailure {
                Log.w(TAG, "DataLayer sendMessage failed for ${node.id} path=$path", it)
            }
        }
    }

    private suspend fun fetchConnectedNodesSafely() =
        runCatching { nodeClient.connectedNodes.await() }
            .onFailure {
                // Some phones/tablets report Wearable API unavailable (ApiException 17).
                Log.w(TAG, "Wearable API unavailable on this device, disable DataLayer", it)
            }
            .getOrDefault(emptyList())

    companion object {
        private const val TAG = "PhoneDataLayerClient"
    }
}

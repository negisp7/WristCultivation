package com.tenm.cultivation

import android.content.Context
import android.net.Uri
import android.util.Log
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import com.tenm.cultivation.billing.BillingRepository
import com.tenm.cultivation.data.PhoneStateStore
import com.tenm.cultivation.health.HealthConnectRepository
import com.tenm.cultivation.health.HealthSnapshot
import com.tenm.cultivation.shared.CloudItem
import com.tenm.cultivation.shared.CultivationCatalog
import com.tenm.cultivation.shared.CultivationProgress
import com.tenm.cultivation.shared.CultivationRules
import com.tenm.cultivation.shared.CultivationTask
import com.tenm.cultivation.shared.Monster
import com.tenm.cultivation.shared.PhaseIdentifier
import com.tenm.cultivation.shared.SpiritRoot
import com.tenm.cultivation.shared.StoryEvent
import com.tenm.cultivation.sync.PhoneDataLayerClient
import com.tenm.cultivation.sync.PhoneIncomingEvent
import com.tenm.cultivation.sync.PhoneIncomingEventsBus
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import kotlinx.coroutines.delay
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

private const val HEALTH_DEBUG_TAG = "HealthConnectDebug"

data class TaskResultDialog(
    val titleZh: String,
    val titleEn: String,
    val contentZh: String,
    val contentEn: String,
    val reward: Int,
    val isCrit: Boolean,
)

data class BattleState(
    val monster: Monster,
    val hp: Int,
    val maxHp: Int,
    val isPunch: Boolean,
)

data class FloatingQiHint(
    val id: Long,
    val text: String,
    val isCrit: Boolean,
    val isNegative: Boolean,
)

data class PhoneUiState(
    val progress: CultivationProgress = CultivationProgress(),
    val scanning: Boolean = false,
    val gachaResult: SpiritRoot? = null,
    val battle: BattleState? = null,
    val resultDialog: TaskResultDialog? = null,
    val toastMessage: String? = null,
    val breakthroughMessage: String? = null,
    val showTribulationConfirm: Boolean = false,
    val tribulationResult: String? = null,
    val isPhoneInitiatedTribulation: Boolean = false,
    val summaryVisible: Boolean = false,
    val healthSnapshot: HealthSnapshot = HealthSnapshot(0, null, 0.0, 0.0),
    val healthPermissionGranted: Boolean = false,
    val membershipUnlocked: Boolean = false,
    val membershipPrice: String = "¥9.90",
    val showMembershipPaywall: Boolean = false,
    val watchReachable: Boolean = false,
    val floatingQiHints: List<FloatingQiHint> = emptyList(),
    val nickname: String = "无名散人",
    val avatarUri: String? = null,
) {
    val canDoTask: Boolean
        get() = progress.phaseIdentifier == PhaseIdentifier.GAME && progress.totalTasksRemaining > 0
}

class PhoneAppViewModel(
    private val appContext: Context,
) : ViewModel() {
    private val stateStore = PhoneStateStore(appContext)
    private val syncClient = PhoneDataLayerClient(appContext)
    val healthRepository = HealthConnectRepository(appContext)
    private val billingRepository = BillingRepository(appContext)
    private var billingSynced = false
    private val dataLayerEnabled = false

    private val _uiState = MutableStateFlow(
        PhoneUiState(
            progress = stateStore.load(),
            nickname = stateStore.loadNickname(),
            avatarUri = stateStore.loadAvatarUri(),
        ),
    )
    val uiState: StateFlow<PhoneUiState> = _uiState.asStateFlow()

    init {
        ensureTaskIfNeeded()
        billingRepository.start()

        // 当前 Android 版本默认按“无手表模式”运行，不做手表可达性判断。
        _uiState.update { it.copy(watchReachable = false) }
        viewModelScope.launch {
            billingRepository.uiState.collect { billing ->
                _uiState.update {
                    it.copy(
                        membershipUnlocked = billing.unlocked,
                        membershipPrice = billing.priceText,
                        showMembershipPaywall = if (billing.unlocked) false else it.showMembershipPaywall,
                    )
                }
                if (billing.unlocked && !billingSynced) {
                    billingSynced = true
                    syncMembership(true)
                }
            }
        }
        if (dataLayerEnabled) {
            viewModelScope.launch {
                PhoneIncomingEventsBus.events.collect { event ->
                    when (event) {
                        is PhoneIncomingEvent.SyncState -> applyIncomingState(event.dto)
                        is PhoneIncomingEvent.TribulationResult -> {
                            _uiState.update {
                                it.copy(
                                    tribulationResult = event.result,
                                    isPhoneInitiatedTribulation = false,
                                    summaryVisible = false,
                                )
                            }
                        }
                        is PhoneIncomingEvent.Membership -> {
                            billingRepository.updateFromRemote(event.unlocked)
                        }
                    }
                }
            }
        }
        viewModelScope.launch {
            if (!healthRepository.isAvailable()) {
                Log.d(HEALTH_DEBUG_TAG, "init health check: repository not available")
                _uiState.update { it.copy(healthPermissionGranted = false) }
                return@launch
            }
            val granted = runCatching { healthRepository.hasAllPermissions() }.getOrDefault(false)
            Log.d(HEALTH_DEBUG_TAG, "init health check: hasAllPermissions=$granted")
            _uiState.update { it.copy(healthPermissionGranted = granted) }
            if (granted) refreshHealthData()
        }
        if (dataLayerEnabled) {
            syncCurrentState()
        }
    }

    fun clearToast() {
        _uiState.update { it.copy(toastMessage = null) }
    }

    fun clearBreakthroughMessage() {
        _uiState.update { it.copy(breakthroughMessage = null) }
    }

    fun startGacha() {
        _uiState.update { it.copy(scanning = true, gachaResult = null) }
        viewModelScope.launch {
            delay(5000)
            val root = CultivationRules.drawSpiritRoot()
            _uiState.update { it.copy(scanning = false, gachaResult = root) }
        }
    }

    fun acceptGacha() {
        val root = _uiState.value.gachaResult ?: return
        if (!root.isValid) {
            _uiState.update { it.copy(gachaResult = null) }
            return
        }
        val task = CultivationRules.generateTask()
        val progress = CultivationProgress(
            spiritRootID = root.id,
            realmID = "qi",
            qi = 0,
            ascensionCount = _uiState.value.progress.ascensionCount,
            tribulationSuccessCount = _uiState.value.progress.tribulationSuccessCount,
            tribulationFailureCount = _uiState.value.progress.tribulationFailureCount,
            baseTasksRemaining = com.tenm.cultivation.shared.DAILY_BASE_STAMINA,
            extraRefreshes = _uiState.value.progress.extraRefreshes,
            taskCounter = 1,
            currentTask = task,
            phaseIdentifier = PhaseIdentifier.GAME,
        )
        _uiState.update { it.copy(gachaResult = null, progress = progress) }
        persistAndSync()
    }

    fun runTask() {
        val state = _uiState.value
        val progress = state.progress
        val task = progress.currentTask ?: return
        if (!state.canDoTask) {
            showToast(appContext.getString(R.string.msg_daily_exhausted))
            return
        }

        when (task.type) {
            com.tenm.cultivation.shared.TaskType.FIGHT_PUNCH,
            com.tenm.cultivation.shared.TaskType.FIGHT_SLASH,
            -> startBattle(task)
            com.tenm.cultivation.shared.TaskType.CLOUD_TRAVEL -> openCloudDialog(progress)
            com.tenm.cultivation.shared.TaskType.STORY_EVENT -> openStoryDialog(progress)
        }
    }

    fun attackBattle() {
        val battle = _uiState.value.battle ?: return
        val newHp = battle.hp - 1
        if (newHp > 0) {
            _uiState.update { it.copy(battle = battle.copy(hp = newHp)) }
            return
        }
        val progress = _uiState.value.progress
        val reward = CultivationRules.battleReward(progress.realmIndex, battle.monster.realmIndex)
        val consumed = CultivationRules.consumeTask(progress)
        val changed = CultivationRules.applyQiChange(consumed, reward)
        val withTask = changed.copy(
            taskCounter = changed.taskCounter + 1,
            currentTask = CultivationRules.generateTask(),
        )
        _uiState.update { it.copy(battle = null, progress = withTask) }
        maybeShowBreakthrough(progress, withTask)
        pushFloatingQiHint(amount = reward, isCrit = false)
        persistAndSync()
    }

    fun confirmResultDialog() {
        val dialog = _uiState.value.resultDialog ?: return
        val consumed = CultivationRules.consumeTask(_uiState.value.progress)
        val changed = CultivationRules.applyQiChange(consumed, dialog.reward)
        val withTask = changed.copy(
            taskCounter = changed.taskCounter + 1,
            currentTask = CultivationRules.generateTask(),
        )
        val before = _uiState.value.progress
        _uiState.update { it.copy(resultDialog = null, progress = withTask) }
        maybeShowBreakthrough(before, withTask)
        pushFloatingQiHint(amount = dialog.reward, isCrit = dialog.isCrit)
        persistAndSync()
    }

    fun openTribulationConfirm() {
        if (!_uiState.value.membershipUnlocked) {
            _uiState.update { it.copy(showMembershipPaywall = true) }
            return
        }
        _uiState.update { it.copy(showTribulationConfirm = true) }
    }

    fun openMembershipPaywall() {
        _uiState.update { it.copy(showMembershipPaywall = true) }
    }

    fun closeMembershipPaywall() {
        _uiState.update { it.copy(showMembershipPaywall = false) }
    }

    fun cancelTribulation() {
        _uiState.update { it.copy(showTribulationConfirm = false) }
    }

    fun confirmTribulation() {
        if (!_uiState.value.membershipUnlocked) {
            _uiState.update {
                it.copy(
                    showTribulationConfirm = false,
                    showMembershipPaywall = true,
                )
            }
            return
        }
        val success = CultivationRules.tribulationResult()
        val old = _uiState.value.progress
        val updated = old.copy(
            spiritRootID = null,
            realmID = "qi",
            qi = 0,
            ascensionCount = old.ascensionCount + 1,
            tribulationSuccessCount = old.tribulationSuccessCount + if (success) 1 else 0,
            tribulationFailureCount = old.tribulationFailureCount + if (success) 0 else 1,
            baseTasksRemaining = com.tenm.cultivation.shared.DAILY_BASE_STAMINA,
            extraRefreshes = 0,
            taskCounter = 0,
            currentTask = null,
            phaseIdentifier = PhaseIdentifier.START,
        )
        _uiState.update {
            it.copy(
                progress = updated,
                showTribulationConfirm = false,
                showMembershipPaywall = false,
                tribulationResult = if (success) "success" else "failure",
                isPhoneInitiatedTribulation = true,
                summaryVisible = false,
            )
        }
        persistAndSync()
        if (dataLayerEnabled) {
            viewModelScope.launch {
                syncClient.sendTribulationResult(if (success) "success" else "failure")
            }
        }
    }

    fun updateNickname(nickname: String) {
        val safe = nickname.trim().ifBlank { "无名散人" }.take(10)
        stateStore.saveNickname(safe)
        _uiState.update { it.copy(nickname = safe) }
    }

    fun updateAvatarUri(uri: String?) {
        if (uri.isNullOrBlank()) {
            stateStore.saveAvatarUri(null)
            _uiState.update { it.copy(avatarUri = null) }
            return
        }
        viewModelScope.launch(Dispatchers.IO) {
            val persisted = persistAvatarToPrivateStorage(uri) ?: uri
            stateStore.saveAvatarUri(persisted)
            _uiState.update { it.copy(avatarUri = persisted) }
        }
    }

    fun replayTribulationSuccess() {
        val state = _uiState.value
        if (state.progress.tribulationSuccessCount <= 0) {
            showToast("暂无渡劫成功记录")
            return
        }
        _uiState.update {
            it.copy(
                tribulationResult = "success",
                isPhoneInitiatedTribulation = false,
                summaryVisible = false,
            )
        }
    }

    fun replayTribulationFailure() {
        val state = _uiState.value
        if (state.progress.tribulationFailureCount <= 0) {
            showToast("暂无渡劫失败记录")
            return
        }
        _uiState.update {
            it.copy(
                tribulationResult = "failure",
                isPhoneInitiatedTribulation = false,
                summaryVisible = false,
            )
        }
    }

    fun closeSummary() {
        _uiState.update { it.copy(summaryVisible = false, tribulationResult = null) }
    }

    fun dismissTribulationOverlay() {
        _uiState.update { it.copy(tribulationResult = null, isPhoneInitiatedTribulation = false) }
    }

    fun onTribulationVideoFinished() {
        val state = _uiState.value
        if (state.isPhoneInitiatedTribulation) {
            _uiState.update {
                it.copy(
                    summaryVisible = true,
                    isPhoneInitiatedTribulation = false,
                )
            }
        } else {
            _uiState.update {
                it.copy(
                    tribulationResult = null,
                    isPhoneInitiatedTribulation = false,
                )
            }
        }
    }

    fun onHealthPermissionsResult(grantedPermissions: Set<String>) {
        val granted = healthRepository.areRequiredPermissionsGranted(grantedPermissions)
        Log.d(
            HEALTH_DEBUG_TAG,
            "onHealthPermissionsResult granted=$granted rawPermissions=${grantedPermissions.size}",
        )
        if (grantedPermissions.isEmpty()) {
            Log.w(
                HEALTH_DEBUG_TAG,
                "permission callback returned empty set; user likely cancelled or provider returned no grants",
            )
            Log.w(
                HEALTH_DEBUG_TAG,
                "empty callback provider info: ${healthRepository.providerDebugInfo()}",
            )
        }
        _uiState.update { it.copy(healthPermissionGranted = granted) }
        if (granted) {
            refreshHealthData()
        }
    }

    fun onHealthConnectUnavailable() {
        Log.d(HEALTH_DEBUG_TAG, "onHealthConnectUnavailable")
        showToast(appContext.getString(R.string.msg_health_connect_unavailable))
    }

    fun refreshHealthStateOnVisible() {
        viewModelScope.launch {
            if (!healthRepository.isAvailable()) {
                Log.d(HEALTH_DEBUG_TAG, "refreshHealthStateOnVisible: repository unavailable")
                _uiState.update { it.copy(healthPermissionGranted = false) }
                return@launch
            }
            val granted = runCatching { healthRepository.hasAllPermissions() }.getOrDefault(false)
            Log.d(HEALTH_DEBUG_TAG, "refreshHealthStateOnVisible hasAllPermissions=$granted")
            _uiState.update { it.copy(healthPermissionGranted = granted) }
            if (!granted) return@launch
            val snapshot = runCatching { healthRepository.readTodaySnapshot() }.getOrNull()
            if (snapshot == null) {
                Log.w(HEALTH_DEBUG_TAG, "refreshHealthStateOnVisible read snapshot failed")
                return@launch
            }
            applyHealthSnapshot(snapshot)
        }
    }

    fun refreshHealthData() {
        viewModelScope.launch {
            if (!healthRepository.isAvailable()) {
                Log.d(HEALTH_DEBUG_TAG, "refreshHealthData skipped: repository unavailable")
                showToast(appContext.getString(R.string.msg_health_connect_unavailable))
                return@launch
            }
            val granted = runCatching { healthRepository.hasAllPermissions() }.getOrDefault(false)
            Log.d(HEALTH_DEBUG_TAG, "refreshHealthData hasAllPermissions=$granted")
            _uiState.update { it.copy(healthPermissionGranted = granted) }
            if (!granted) {
                showToast(appContext.getString(R.string.status_health_denied))
                return@launch
            }
            val snapshot = runCatching { healthRepository.readTodaySnapshot() }.getOrElse {
                Log.w(HEALTH_DEBUG_TAG, "refreshHealthData read snapshot failed: ${it.message}")
                showToast("读取健康数据失败，请检查授权")
                return@launch
            }
            Log.d(
                HEALTH_DEBUG_TAG,
                "snapshot steps=${snapshot.steps} mindful=${snapshot.mindfulMinutes} " +
                    "activeCalories=${snapshot.activeCalories} sleep=${snapshot.sleepHours}",
            )
            applyHealthSnapshot(snapshot)
        }
    }

    private fun applyHealthSnapshot(snapshot: HealthSnapshot) {
        val extra = CultivationRules.updateExtraRefreshesFromHealth(
            totalSteps = snapshot.steps,
            mindfulMinutes = snapshot.mindfulMinutes ?: 0.0,
            activeEnergy = snapshot.activeCalories,
            sleepHours = snapshot.sleepHours,
        )
        _uiState.update {
            it.copy(
                healthSnapshot = snapshot,
                progress = it.progress.copy(extraRefreshes = extra),
            )
        }
        persistAndSync()
    }

    fun purchaseMembership(activity: android.app.Activity) {
        val started = billingRepository.launchPurchase(activity)
        if (!started) {
            showToast("购买未就绪，请稍后重试")
        }
    }

    fun restoreMembership() {
        billingRepository.restorePurchases()
    }

    fun setMembershipForTest(unlocked: Boolean) {
        billingRepository.updateFromRemote(unlocked)
        _uiState.update {
            it.copy(
                membershipUnlocked = unlocked,
                showMembershipPaywall = false,
            )
        }
    }

    fun addQiForTest(amount: Int) {
        if (amount == 0) return
        val state = _uiState.value
        if (state.progress.spiritRootID == null) {
            showToast("请先启动测灵并踏入仙途")
            return
        }
        val updated = CultivationRules.applyQiChange(state.progress, amount)
        _uiState.update { it.copy(progress = updated) }
        maybeShowBreakthrough(state.progress, updated)
        pushFloatingQiHint(amount = amount, isCrit = false)
        persistAndSync()
    }

    private fun startBattle(task: CultivationTask) {
        val progress = _uiState.value.progress
        val monster = CultivationRules.pickMonster(progress.realmIndex)
        val hp = 5 + monster.realmIndex
        _uiState.update {
            it.copy(
                battle = BattleState(
                    monster = monster,
                    hp = hp,
                    maxHp = hp,
                    isPunch = task.type == com.tenm.cultivation.shared.TaskType.FIGHT_PUNCH,
                ),
            )
        }
    }

    private fun openCloudDialog(progress: CultivationProgress) {
        val item: CloudItem = CultivationRules.pickCloudItem()
        val reward = CultivationRules.cloudReward(progress.realmIndex, item)
        _uiState.update {
            it.copy(
                resultDialog = TaskResultDialog(
                    titleZh = "云游机缘",
                    titleEn = "Cloud Travel Encounter",
                    contentZh = "你在一处秘境中发现了「${item.nameZh}」\n${item.descZh}\n灵力 +$reward",
                    contentEn = "You found ${item.nameEn}.\n${item.descEn}\nQi +$reward",
                    reward = reward,
                    isCrit = item.weight <= 20,
                ),
            )
        }
    }

    private fun openStoryDialog(progress: CultivationProgress) {
        val event: StoryEvent = CultivationRules.pickStoryEvent(progress.realmIndex)
        val delta = CultivationRules.storyEventQiDelta(progress.realmIndex, event)
        val sign = if (delta >= 0) "+" else ""
        _uiState.update {
            it.copy(
                resultDialog = TaskResultDialog(
                    titleZh = "【${event.tagZh}】",
                    titleEn = event.tagEn,
                    contentZh = "${event.descZh}\n灵力 $sign$delta",
                    contentEn = "${event.descEn}\nQi $sign$delta",
                    reward = delta,
                    isCrit = CultivationRules.critByEventPercent(event.percent),
                ),
            )
        }
    }

    private fun ensureTaskIfNeeded() {
        val current = _uiState.value.progress
        if (current.phaseIdentifier == PhaseIdentifier.GAME && current.currentTask == null) {
            _uiState.update {
                it.copy(
                    progress = current.copy(
                        taskCounter = current.taskCounter + 1,
                        currentTask = CultivationRules.generateTask(),
                    ),
                )
            }
        }
    }

    private fun applyIncomingState(dto: com.tenm.cultivation.shared.CultivationSyncDto) {
        val localDto = CultivationRules.toDto(_uiState.value.progress, null)
        val compare = CultivationRules.comparePriority(dto, localDto)
        if (compare > 0) {
            var incoming = CultivationRules.fromDto(dto)
            if (incoming.phaseIdentifier == PhaseIdentifier.GAME && incoming.currentTask == null) {
                incoming = incoming.copy(
                    taskCounter = incoming.taskCounter + 1,
                    currentTask = CultivationRules.generateTask(),
                )
            }
            _uiState.update { it.copy(progress = incoming) }
            stateStore.save(incoming)
        } else if (compare < 0) {
            syncCurrentState()
        }
    }

    private fun showToast(message: String) {
        _uiState.update { it.copy(toastMessage = message) }
        viewModelScope.launch {
            delay(2500)
            if (_uiState.value.toastMessage == message) {
                _uiState.update { it.copy(toastMessage = null) }
            }
        }
    }

    private fun pushFloatingQiHint(amount: Int, isCrit: Boolean) {
        if (amount == 0) return
        val sign = if (amount > 0) "+" else ""
        val hint = FloatingQiHint(
            id = System.nanoTime(),
            text = "灵力 $sign$amount",
            isCrit = isCrit,
            isNegative = amount < 0,
        )
        _uiState.update { state ->
            state.copy(
                floatingQiHints = (state.floatingQiHints + hint).takeLast(3),
            )
        }
        viewModelScope.launch {
            delay(1300)
            _uiState.update { state ->
                state.copy(
                    floatingQiHints = state.floatingQiHints.filterNot { it.id == hint.id },
                )
            }
        }
    }

    private fun persistAvatarToPrivateStorage(rawUri: String): String? {
        val source = Uri.parse(rawUri)
        val profileDir = File(appContext.filesDir, "profile").apply { mkdirs() }
        val ext = extensionFromMime(appContext.contentResolver.getType(source))
        // Use a unique file name so image loader cache won't pin old avatar.
        val output = File(profileDir, "avatar_${System.currentTimeMillis()}$ext")
        return runCatching {
            profileDir.listFiles()?.forEach { file ->
                if (file.name.startsWith("avatar_")) {
                    runCatching { file.delete() }
                }
            }
            val input =
                if (source.scheme == "file") {
                    FileInputStream(source.path ?: return null)
                } else {
                    appContext.contentResolver.openInputStream(source) ?: return null
                }
            input.use { ins ->
                FileOutputStream(output, false).use { out ->
                    ins.copyTo(out)
                }
            }
            Uri.fromFile(output).toString()
        }.getOrElse {
            null
        }
    }

    private fun extensionFromMime(mime: String?): String {
        return when (mime) {
            "image/png" -> ".png"
            "image/webp" -> ".webp"
            "image/gif" -> ".gif"
            else -> ".jpg"
        }
    }

    private fun maybeShowBreakthrough(old: CultivationProgress, updated: CultivationProgress) {
        if (updated.realmIndex <= old.realmIndex) return
        val realmName = updated.realm.nameZh
        val message = appContext.getString(R.string.msg_breakthrough, realmName)
        _uiState.update { it.copy(breakthroughMessage = message) }
        viewModelScope.launch {
            delay(2600)
            if (_uiState.value.breakthroughMessage == message) {
                _uiState.update { it.copy(breakthroughMessage = null) }
            }
        }
    }

    private fun persistAndSync() {
        stateStore.save(_uiState.value.progress)
        syncCurrentState()
    }

    private fun syncCurrentState() {
        if (!dataLayerEnabled) return
        val dto = CultivationRules.toDto(_uiState.value.progress, null)
        viewModelScope.launch {
            syncClient.syncState(dto)
        }
    }

    private fun syncMembership(unlocked: Boolean) {
        if (!dataLayerEnabled) return
        viewModelScope.launch {
            syncClient.sendMembership(unlocked)
        }
    }

    class Factory(
        private val context: Context,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return PhoneAppViewModel(context) as T
        }
    }
}

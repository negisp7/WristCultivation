package com.tenm.cultivation

import android.content.Context
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import com.tenm.cultivation.data.WearStateStore
import com.tenm.cultivation.shared.CultivationProgress
import com.tenm.cultivation.shared.CultivationRules
import com.tenm.cultivation.shared.CultivationTask
import com.tenm.cultivation.shared.Monster
import com.tenm.cultivation.shared.PhaseIdentifier
import com.tenm.cultivation.shared.SpiritRoot
import com.tenm.cultivation.sync.WearDataLayerClient
import com.tenm.cultivation.sync.WearIncomingEvent
import com.tenm.cultivation.sync.WearIncomingEventsBus
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

enum class WearPhase {
    START,
    SCANNING,
    GACHA_RESULT,
    GAME,
    END,
    TRIBULATION,
    SUMMARY,
}

data class WearBattleState(
    val monster: Monster,
    val hp: Int,
    val maxHp: Int,
    val isPunch: Boolean,
)

data class WearUiState(
    val progress: CultivationProgress = CultivationProgress(),
    val phase: WearPhase = WearPhase.START,
    val gachaRoot: SpiritRoot? = null,
    val battle: WearBattleState? = null,
    val toast: String? = null,
    val membershipUnlocked: Boolean = false,
    val tribulationSuccess: Boolean? = null,
    val phoneReachable: Boolean = false,
)

class WearAppViewModel(
    context: Context,
) : ViewModel() {
    private val appContext = context.applicationContext
    private val store = WearStateStore(appContext)
    private val syncClient = WearDataLayerClient(appContext)

    private val _uiState = MutableStateFlow(WearUiState(progress = store.load()))
    val uiState: StateFlow<WearUiState> = _uiState.asStateFlow()

    init {
        ensureTaskIfNeeded()
        resetPhaseFromProgress()
        viewModelScope.launch { syncClient.refreshConnectedState() }
        viewModelScope.launch {
            syncClient.isPhoneReachable.collect { reachable ->
                _uiState.update { it.copy(phoneReachable = reachable) }
            }
        }
        viewModelScope.launch {
            WearIncomingEventsBus.events.collect { event ->
                when (event) {
                    is WearIncomingEvent.SyncState -> applyIncomingState(event.dto)
                    is WearIncomingEvent.Membership -> _uiState.update { it.copy(membershipUnlocked = event.unlocked) }
                    is WearIncomingEvent.TribulationResult -> {
                        _uiState.update {
                            it.copy(
                                tribulationSuccess = event.result == "success",
                                phase = WearPhase.SUMMARY,
                            )
                        }
                    }
                }
            }
        }
        syncCurrentState()
    }

    fun startGacha() {
        _uiState.update { it.copy(phase = WearPhase.SCANNING) }
        viewModelScope.launch {
            delay(7000)
            val root = CultivationRules.drawSpiritRoot()
            _uiState.update { it.copy(gachaRoot = root, phase = WearPhase.GACHA_RESULT) }
        }
    }

    fun acceptGacha() {
        val root = _uiState.value.gachaRoot ?: return
        if (!root.isValid) {
            _uiState.update {
                it.copy(
                    gachaRoot = null,
                    phase = WearPhase.START,
                    progress = it.progress.copy(spiritRootID = null, phaseIdentifier = PhaseIdentifier.START),
                )
            }
            persistAndSync()
            return
        }
        val task = CultivationRules.generateTask()
        val progress = CultivationProgress(
            spiritRootID = root.id,
            phaseIdentifier = PhaseIdentifier.GAME,
            currentTask = task,
            taskCounter = 1,
        )
        _uiState.update {
            it.copy(
                gachaRoot = null,
                phase = WearPhase.GAME,
                progress = progress,
            )
        }
        persistAndSync()
    }

    fun runTask() {
        val state = _uiState.value
        val progress = state.progress
        val task = progress.currentTask ?: return
        if (progress.totalTasksRemaining <= 0) {
            showToast(appContext.getString(R.string.msg_daily_exhausted))
            return
        }
        when (task.type) {
            com.tenm.cultivation.shared.TaskType.FIGHT_PUNCH,
            com.tenm.cultivation.shared.TaskType.FIGHT_SLASH,
            -> {
                val monster = CultivationRules.pickMonster(progress.realmIndex)
                val hp = 5 + monster.realmIndex
                _uiState.update {
                    it.copy(
                        battle = WearBattleState(
                            monster = monster,
                            hp = hp,
                            maxHp = hp,
                            isPunch = task.type == com.tenm.cultivation.shared.TaskType.FIGHT_PUNCH,
                        ),
                    )
                }
            }
            com.tenm.cultivation.shared.TaskType.CLOUD_TRAVEL -> {
                val item = CultivationRules.pickCloudItem()
                val reward = CultivationRules.cloudReward(progress.realmIndex, item)
                applyTaskReward(reward)
            }
            com.tenm.cultivation.shared.TaskType.STORY_EVENT -> {
                val event = CultivationRules.pickStoryEvent(progress.realmIndex)
                val reward = CultivationRules.storyEventQiDelta(progress.realmIndex, event)
                applyTaskReward(reward)
            }
        }
    }

    fun attackBattle() {
        val battle = _uiState.value.battle ?: return
        val hp = battle.hp - 1
        if (hp > 0) {
            _uiState.update { it.copy(battle = battle.copy(hp = hp)) }
            return
        }
        val progress = _uiState.value.progress
        val reward = CultivationRules.battleReward(progress.realmIndex, battle.monster.realmIndex)
        _uiState.update { it.copy(battle = null) }
        applyTaskReward(reward)
    }

    fun offerTribulation() {
        if (!_uiState.value.membershipUnlocked) {
            showToast("请先解锁会员")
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
                phase = WearPhase.TRIBULATION,
                tribulationSuccess = success,
            )
        }
        persistAndSync()
        viewModelScope.launch {
            syncClient.sendTribulationResult(if (success) "success" else "failure")
            delay(if (success) 18_000 else 15_000)
            _uiState.update { state -> state.copy(phase = WearPhase.SUMMARY) }
        }
    }

    fun startNextLife() {
        _uiState.update {
            it.copy(
                phase = WearPhase.START,
                tribulationSuccess = null,
            )
        }
        persistAndSync()
    }

    private fun applyTaskReward(reward: Int) {
        val consumed = CultivationRules.consumeTask(_uiState.value.progress)
        val updated = CultivationRules.applyQiChange(consumed, reward)
        val withTask = if (updated.phaseIdentifier == PhaseIdentifier.END) {
            updated.copy(currentTask = null)
        } else {
            updated.copy(
                taskCounter = updated.taskCounter + 1,
                currentTask = CultivationRules.generateTask(),
                phaseIdentifier = PhaseIdentifier.GAME,
            )
        }
        _uiState.update {
            it.copy(
                progress = withTask,
                phase = if (withTask.phaseIdentifier == PhaseIdentifier.END) WearPhase.END else WearPhase.GAME,
            )
        }
        persistAndSync()
    }

    private fun ensureTaskIfNeeded() {
        val progress = _uiState.value.progress
        if (progress.phaseIdentifier == PhaseIdentifier.GAME && progress.currentTask == null) {
            _uiState.update {
                it.copy(
                    progress = progress.copy(
                        taskCounter = progress.taskCounter + 1,
                        currentTask = CultivationRules.generateTask(),
                    ),
                )
            }
        }
    }

    private fun resetPhaseFromProgress() {
        val phase = when (_uiState.value.progress.phaseIdentifier) {
            PhaseIdentifier.START -> WearPhase.START
            PhaseIdentifier.GAME -> WearPhase.GAME
            PhaseIdentifier.END -> WearPhase.END
        }
        _uiState.update { it.copy(phase = phase) }
    }

    private fun applyIncomingState(dto: com.tenm.cultivation.shared.CultivationSyncDto) {
        val local = CultivationRules.toDto(_uiState.value.progress, null)
        val compare = CultivationRules.comparePriority(dto, local)
        if (compare <= 0) return
        var incoming = CultivationRules.fromDto(dto)
        if (incoming.phaseIdentifier == PhaseIdentifier.GAME && incoming.currentTask == null) {
            incoming = incoming.copy(
                taskCounter = incoming.taskCounter + 1,
                currentTask = CultivationRules.generateTask(),
            )
        }
        _uiState.update {
            it.copy(
                progress = incoming,
                phase = when (incoming.phaseIdentifier) {
                    PhaseIdentifier.START -> WearPhase.START
                    PhaseIdentifier.GAME -> WearPhase.GAME
                    PhaseIdentifier.END -> WearPhase.END
                },
            )
        }
        store.save(incoming)
    }

    private fun showToast(message: String) {
        _uiState.update { it.copy(toast = message) }
        viewModelScope.launch {
            delay(2000)
            if (_uiState.value.toast == message) {
                _uiState.update { it.copy(toast = null) }
            }
        }
    }

    private fun persistAndSync() {
        store.save(_uiState.value.progress)
        syncCurrentState()
    }

    private fun syncCurrentState() {
        val dto = CultivationRules.toDto(_uiState.value.progress, null)
        viewModelScope.launch {
            syncClient.syncState(dto)
        }
    }

    class Factory(
        private val context: Context,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return WearAppViewModel(context) as T
        }
    }
}

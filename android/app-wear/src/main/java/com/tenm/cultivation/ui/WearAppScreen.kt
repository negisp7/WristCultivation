package com.tenm.cultivation.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.wear.compose.material3.Button
import androidx.wear.compose.material3.Card
import androidx.wear.compose.material3.CardDefaults
import androidx.wear.compose.material3.CircularProgressIndicator
import androidx.wear.compose.material3.Text
import com.tenm.cultivation.R
import com.tenm.cultivation.WearAppViewModel
import com.tenm.cultivation.WearPhase

@Composable
fun WearAppScreen(
    viewModel: WearAppViewModel,
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    val progress = uiState.progress

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black),
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(stringResource(R.string.title_app), color = Color.White)
            Text(stringResource(R.string.title_cycle, progress.ascensionCount + 1), color = Color(0xFF9CA3AF))

            when (uiState.phase) {
                WearPhase.START -> {
                    Button(onClick = { viewModel.startGacha() }) {
                        Text(stringResource(R.string.action_start_scan))
                    }
                }
                WearPhase.SCANNING -> {
                    Text("灵根检测中...", color = Color.White)
                }
                WearPhase.GACHA_RESULT -> {
                    val root = uiState.gachaRoot
                    if (root != null) {
                        Card(
                            onClick = { },
                            colors = CardDefaults.cardColors(containerColor = Color(0xFF111827)),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(Modifier.padding(8.dp)) {
                                Text(stringResource(R.string.label_root_detected), color = Color.White)
                                Text(root.nameZh, color = Color.White)
                                Text(root.descZh, color = Color(0xFFD1D5DB))
                                Spacer(Modifier.height(6.dp))
                                Button(onClick = { viewModel.acceptGacha() }) {
                                    Text(
                                        if (root.isValid) stringResource(R.string.action_enter_path)
                                        else stringResource(R.string.action_reincarnate),
                                    )
                                }
                            }
                        }
                    }
                }
                WearPhase.GAME -> {
                    Card(
                        onClick = { },
                        colors = CardDefaults.cardColors(containerColor = Color(0xFF111827)),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(Modifier.padding(8.dp)) {
                            Text(progress.realm.nameZh, color = Color.White)
                            Text("${stringResource(R.string.label_realm_progress)} ${progress.qi}/${progress.realm.maxQi}", color = Color.White)
                            Text("剩余机缘 ${progress.totalTasksRemaining}", color = Color(0xFFD1D5DB))
                            Text(progress.currentTask?.nameZh ?: "", color = Color.White)
                            Button(onClick = { viewModel.runTask() }) {
                                Text(stringResource(R.string.action_run_task))
                            }
                        }
                    }
                }
                WearPhase.END -> {
                    Card(
                        onClick = { },
                        colors = CardDefaults.cardColors(containerColor = Color(0xFF111827)),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(Modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text(stringResource(R.string.title_end_of_life), color = Color(0xFFFBBF24))
                            Button(onClick = { viewModel.offerTribulation() }) {
                                Text(stringResource(R.string.action_start_tribulation))
                            }
                        }
                    }
                }
                WearPhase.TRIBULATION -> {
                    Text(if (uiState.tribulationSuccess == true) "羽化飞升..." else "兵解转世...", color = Color.White)
                }
                WearPhase.SUMMARY -> {
                    Card(
                        onClick = { },
                        colors = CardDefaults.cardColors(containerColor = Color(0xFF111827)),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(Modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(
                                if (uiState.tribulationSuccess == true) stringResource(R.string.label_result_success)
                                else stringResource(R.string.label_result_failure),
                                color = if (uiState.tribulationSuccess == true) Color(0xFFFBBF24) else Color(0xFFEF4444),
                            )
                            Text("失败 ${progress.tribulationFailureCount} 次", color = Color.White)
                            Text("成功 ${progress.tribulationSuccessCount} 次", color = Color.White)
                            Button(onClick = { viewModel.startNextLife() }) {
                                Text(stringResource(R.string.action_next_life))
                            }
                        }
                    }
                }
            }

            uiState.battle?.let { battle ->
                Card(
                    onClick = { viewModel.attackBattle() },
                    colors = CardDefaults.cardColors(containerColor = Color(0xFF1F2937)),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(Modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(battle.monster.nameZh, color = Color.White)
                        Text("HP ${battle.hp}/${battle.maxHp}", color = Color.White)
                        Text(if (battle.isPunch) "挥拳攻击怪物!" else "挥剑斩击怪物!", color = Color.White)
                    }
                }
            }
        }

        if (uiState.phase == WearPhase.SCANNING) {
            Box(modifier = Modifier.fillMaxSize()) {
                WearFullScreenVideo(resId = R.raw.scanning, loop = true)
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Color.Black.copy(alpha = 0.3f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        CircularProgressIndicator()
                        Spacer(Modifier.height(8.dp))
                        Text("灵根检测中...", color = Color.White)
                    }
                }
            }
        }

        if (uiState.phase == WearPhase.TRIBULATION) {
            Box(modifier = Modifier.fillMaxSize()) {
                WearFullScreenVideo(
                    resId = if (uiState.tribulationSuccess == true) R.raw.tribulation_success else R.raw.tribulation_fail,
                    loop = false,
                )
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Color.Black.copy(alpha = 0.2f)),
                    contentAlignment = Alignment.BottomCenter,
                ) {
                    Text(
                        text = if (uiState.tribulationSuccess == true) stringResource(R.string.label_result_success)
                        else stringResource(R.string.label_result_failure),
                        color = if (uiState.tribulationSuccess == true) Color(0xFFFBBF24) else Color(0xFFEF4444),
                        modifier = Modifier.padding(12.dp),
                    )
                }
            }
        }

        uiState.toast?.let { msg ->
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(bottom = 10.dp),
                contentAlignment = Alignment.BottomCenter,
            ) {
                Card(
                    onClick = { },
                    colors = CardDefaults.cardColors(containerColor = Color.White),
                ) {
                    Text(msg, color = Color.Black, modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp))
                }
            }
        }
    }
}

package com.tenm.cultivation.ui

import android.app.Activity
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.SystemClock
import android.util.Log
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.SoundPool
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import androidx.core.content.FileProvider
import androidx.core.view.drawToBitmap
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import coil.compose.AsyncImage
import coil.request.ImageRequest
import com.tenm.cultivation.BattleState
import com.tenm.cultivation.FloatingQiHint
import com.tenm.cultivation.PhoneAppViewModel
import com.tenm.cultivation.PhoneUiState
import com.tenm.cultivation.R
import com.tenm.cultivation.shared.CultivationCatalog
import com.tenm.cultivation.shared.CultivationProgress
import com.tenm.cultivation.shared.DAILY_BASE_STAMINA
import com.tenm.cultivation.shared.PhaseIdentifier
import com.tenm.cultivation.shared.SpiritRoot
import com.tenm.cultivation.shared.TaskType
import kotlin.random.Random
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.coroutines.resume
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.VolumeOff
import androidx.compose.material.icons.rounded.VolumeUp
import com.tenm.cultivation.shared.BuildConfig

// Set to false for release builds to hide all test controls.
private val SHOW_TEST_CONTROLS
    get() = BuildConfig.DEBUG
private const val REPLAY_DEBUG_TAG = "ReplayDebug"
private const val HEALTH_DEBUG_TAG = "HealthConnectDebug"

@Composable
fun PhoneAppScreen(
    viewModel: PhoneAppViewModel,
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val rootView = LocalView.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val bgmController = remember { BackgroundMusicController(context.applicationContext) }
    var isSoundOn by remember { mutableStateOf(true) }
    LaunchedEffect(isSoundOn) {
        bgmController.setEnabled(isSoundOn)
    }
    DisposableEffect(Unit) {
        onDispose { bgmController.release() }
    }
    DisposableEffect(lifecycleOwner, isSoundOn) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> {
                    bgmController.onForeground()
                    viewModel.refreshHealthStateOnVisible()
                }

                Lifecycle.Event.ON_STOP -> bgmController.onBackground()
                else -> Unit
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose {
            lifecycleOwner.lifecycle.removeObserver(observer)
        }
    }
    var showHealthPermissionDialog by remember { mutableStateOf(false) }
    LaunchedEffect(uiState.healthPermissionGranted) {
        if (uiState.healthPermissionGranted) {
            showHealthPermissionDialog = false
        }
    }
    val healthPermissionLauncher = rememberLauncherForActivityResult(
        PermissionController.createRequestPermissionResultContract(),
    ) { grantedPermissions ->
        val requiredGranted =
            viewModel.healthRepository.areRequiredPermissionsGranted(grantedPermissions)
        Log.d(
            HEALTH_DEBUG_TAG,
            "permission launcher callback granted=${grantedPermissions.size} " +
                    "requiredOk=$requiredGranted",
        )
        viewModel.onHealthPermissionsResult(grantedPermissions)
        if (!requiredGranted) {
            showHealthPermissionDialog = true
        }
    }
    val avatarLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.GetContent(),
    ) { uri ->
        if (uri != null) {
            viewModel.updateAvatarUri(uri.toString())
        }
    }
    var showNicknameDialog by remember { mutableStateOf(false) }
    var nicknameDraft by remember(uiState.nickname) { mutableStateOf(uiState.nickname) }
    var showVipOwnedDialog by remember { mutableStateOf(false) }
    var testQiInput by remember { mutableStateOf("100") }
    var sharingInProgress by remember { mutableStateOf(false) }
    val shareScope = rememberCoroutineScope()

    val health = uiState.healthSnapshot
    val stepsOpportunity = min((health.steps / 1000), 100)
    val mindfulOpportunity = min(((health.mindfulMinutes ?: 0.0).toInt() / 3), 100)
    val caloriesOpportunity = min((health.activeCalories.toInt() / 50), 100)
    val sleepOpportunity = min(health.sleepHours.toInt(), 100)
    val totalOpportunity =
        stepsOpportunity + caloriesOpportunity + sleepOpportunity + if (health.mindfulMinutes != null) mindfulOpportunity else 0
    val dailyCompleted = max(0, DAILY_BASE_STAMINA - uiState.progress.baseTasksRemaining)
    val dailyTotal = DAILY_BASE_STAMINA + totalOpportunity
    val hasBlockingOverlay =
        uiState.scanning ||
                uiState.gachaResult != null ||
                uiState.battle != null ||
                uiState.resultDialog != null ||
                (uiState.tribulationResult != null && !uiState.summaryVisible) ||
                uiState.summaryVisible ||
                uiState.showTribulationConfirm ||
                uiState.showMembershipPaywall ||
                (showVipOwnedDialog && uiState.membershipUnlocked) ||
                showHealthPermissionDialog ||
                showNicknameDialog ||
                sharingInProgress

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF0D1011)),
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Box(modifier = Modifier.fillMaxWidth()) {
                HeroHeader(
                    progress = uiState.progress,
                    membershipUnlocked = uiState.membershipUnlocked,
                    onOpenMembership = {
                        if (uiState.membershipUnlocked) {
                            showVipOwnedDialog = true
                        } else {
                            viewModel.openMembershipPaywall()
                        }
                    },
                    onToggleMusic = {
                        isSoundOn = !isSoundOn
                    },
                    onShare = {
                        if (sharingInProgress) return@HeroHeader
                        shareScope.launch {
                            sharingInProgress = true
                            try {
                                val result = shareHomeImage(
                                    context = context,
                                    sourceView = rootView,
                                    uiState = uiState,
                                    dailyCompleted = dailyCompleted,
                                    dailyTotal = dailyTotal,
                                    stepsOpportunity = stepsOpportunity,
                                    mindfulOpportunity = mindfulOpportunity,
                                    caloriesOpportunity = caloriesOpportunity,
                                    sleepOpportunity = sleepOpportunity,
                                )
                                if (!result.success) {
                                    val detail = result.errorMessage?.take(80) ?: "未知错误"
                                    Toast.makeText(context, "分享失败：$detail", Toast.LENGTH_SHORT)
                                        .show()
                                }
                            } finally {
                                // Never permanently block UI even if sharing throws.
                                sharingInProgress = false
                            }
                        }
                    },
                    isSoundOn = isSoundOn,
                    nickname = uiState.nickname,
                    avatarUri = uiState.avatarUri,
                    onAvatarClick = { avatarLauncher.launch("image/*") },
                    onEditNickname = {
                        nicknameDraft = uiState.nickname
                        showNicknameDialog = true
                    },
                    onReplaySuccess = { viewModel.replayTribulationSuccess() },
                    onReplayFailure = { viewModel.replayTribulationFailure() },
                )

                RealmStatusCard(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .offset(y = 186.dp),
                    uiState = uiState,
                    onStartGacha = { viewModel.startGacha() },
                    onRunTask = { viewModel.runTask() },
                    onOpenTribulation = {
                        if (uiState.membershipUnlocked) {
                            viewModel.openTribulationConfirm()
                        } else {
                            viewModel.openMembershipPaywall()
                        }
                    },
                )
            }

            Spacer(Modifier.height(176.dp))

            TribulationSummaryCard(uiState = uiState)

            DailyOpportunityCard(
                dailyCompleted = dailyCompleted,
                dailyTotal = dailyTotal,
                includeMindfulness = health.mindfulMinutes != null,
            )

            HealthTilesCard(
                uiState = uiState,
                stepsOpportunity = stepsOpportunity,
                mindfulOpportunity = mindfulOpportunity,
                caloriesOpportunity = caloriesOpportunity,
                sleepOpportunity = sleepOpportunity,
                onRequestHealth = {
                    val status = viewModel.healthRepository.sdkStatus()
                    Log.d(
                        HEALTH_DEBUG_TAG,
                        "request health clicked status=$status granted=${uiState.healthPermissionGranted}",
                    )
                    Log.d(
                        HEALTH_DEBUG_TAG,
                        "provider info: ${viewModel.healthRepository.providerDebugInfo()}",
                    )
                    when (status) {
                        HealthConnectClient.SDK_AVAILABLE -> {
                            if (uiState.healthPermissionGranted) {
                                Log.d(HEALTH_DEBUG_TAG, "permissions already granted, refresh data")
                                viewModel.refreshHealthData()
                            } else {
                                runCatching {
                                    Log.d(
                                        HEALTH_DEBUG_TAG,
                                        "launch permission request: ${viewModel.healthRepository.permissions}",
                                    )
                                    healthPermissionLauncher.launch(viewModel.healthRepository.permissions)
                                }.onFailure {
                                    Log.w(
                                        HEALTH_DEBUG_TAG,
                                        "launch permission request failed: ${it.message}"
                                    )
                                    Toast.makeText(
                                        context,
                                        "无法拉起健康授权页",
                                        Toast.LENGTH_SHORT
                                    ).show()
                                }
                            }
                        }

                        else -> {
                            Log.d(HEALTH_DEBUG_TAG, "health connect unavailable, open entry")
                            viewModel.healthRepository.openHealthConnectEntry()
                            viewModel.onHealthConnectUnavailable()
                        }
                    }
                },
            )
            if (SHOW_TEST_CONTROLS) {
                DebugMembershipButtonsRow(
                    isUnlocked = uiState.membershipUnlocked,
                    onEnable = { viewModel.setMembershipForTest(true) },
                    onDisable = { viewModel.setMembershipForTest(false) },
                )
            }
            // WatchSourceCapsule()

            Spacer(Modifier.height(20.dp))
        }

        if (SHOW_TEST_CONTROLS) {
            DebugTopQiPanel(
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .statusBarsPadding()
                    .padding(top = 56.dp, end = 12.dp)
                    .zIndex(4f),
                amountInput = testQiInput,
                onAmountInputChange = { raw ->
                    testQiInput = raw.filter { it.isDigit() || it == '-' }.take(6)
                },
                onAddQi = {
                    val amount = testQiInput.toIntOrNull() ?: 100
                    viewModel.addQiForTest(amount)
                },
            )
        }

        if (hasBlockingOverlay) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                    ) {},
            )
        }

        if (sharingInProgress) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black.copy(alpha = 0.55f)),
                contentAlignment = Alignment.Center,
            ) {
                Surface(
                    shape = RoundedCornerShape(16.dp),
                    color = Color(0xE6101419),
                    border = BorderStroke(0.8.dp, Color.White.copy(alpha = 0.2f)),
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(18.dp),
                            color = Color(0xFF67E8F9),
                            strokeWidth = 2.dp,
                        )
                        Text("正在生成分享图...", color = Color.White.copy(alpha = 0.9f))
                    }
                }
            }
        }

        if (uiState.scanning) {
            Box(modifier = Modifier.fillMaxSize()) {
                FullScreenVideoSurface(resId = R.raw.scanning, loop = true)
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Color.Black.copy(alpha = 0.28f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        CircularProgressIndicator(color = Color.White)
                        Spacer(Modifier.height(16.dp))
                        Text(
                            "灵根检测中...",
                            color = Color.White,
                            style = MaterialTheme.typography.titleLarge
                        )
                        Text("探查先天灵脉", color = Color.White.copy(alpha = 0.7f))
                    }
                }
            }
        }

        uiState.gachaResult?.let { root ->
            GachaResultOverlay(root = root) { viewModel.acceptGacha() }
        }

        uiState.battle?.let { battle ->
            BattleFullScreenOverlay(
                battle = battle,
                onAttack = { viewModel.attackBattle() },
            )
        }

        if (uiState.floatingQiHints.isNotEmpty()) {
            Box(
                modifier = Modifier.fillMaxSize(),
                contentAlignment = Alignment.Center,
            ) {
                FloatingQiHintOverlay(items = uiState.floatingQiHints)
            }
        }
    }

    if (uiState.tribulationResult != null && !uiState.summaryVisible) {
        Box(modifier = Modifier.fillMaxSize()) {
            FullScreenVideoSurface(
                resId = if (uiState.tribulationResult == "success") R.raw.tribulation_success else R.raw.tribulation_fail,
                loop = false,
                onFinished = { viewModel.onTribulationVideoFinished() },
            )
        }
    }

    if (uiState.summaryVisible && uiState.tribulationResult != null) {
        ReincarnationSummaryOverlay(
            uiState = uiState,
            onNextLife = { viewModel.closeSummary() },
        )
    }

    uiState.resultDialog?.let { dialog ->
        TaskResultOverlay(
            title = dialog.titleZh,
            content = dialog.contentZh,
            isCrit = dialog.isCrit,
            onConfirm = { viewModel.confirmResultDialog() },
        )
    }

    if (uiState.showTribulationConfirm) {
        TribulationConfirmOverlay(
            onClose = { viewModel.cancelTribulation() },
            onConfirm = { viewModel.confirmTribulation() },
        )
    }

    if (uiState.showMembershipPaywall) {
        MembershipPaywallOverlay(
            priceText = uiState.membershipPrice,
            onClose = { viewModel.closeMembershipPaywall() },
            onPurchase = { (context as? Activity)?.let { viewModel.purchaseMembership(it) } },
            onRestore = { viewModel.restoreMembership() },
        )
    }

    if (showVipOwnedDialog && uiState.membershipUnlocked) {
        VipOwnedOverlay(onClose = { showVipOwnedDialog = false })
    }

    if (showNicknameDialog) {
        NicknameEditOverlay(
            nickname = nicknameDraft,
            onNicknameChange = { nicknameDraft = it.take(10) },
            onClose = { showNicknameDialog = false },
            onSave = {
                viewModel.updateNickname(nicknameDraft)
                showNicknameDialog = false
            },
        )
    }

    if (showHealthPermissionDialog) {
        HealthPermissionExplainOverlay(
            onClose = { showHealthPermissionDialog = false },
            onGoSettings = {
                showHealthPermissionDialog = false
                viewModel.healthRepository.openHealthConnectEntry()
            },
        )
    }

    uiState.toastMessage?.let { msg ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(bottom = 56.dp),
            contentAlignment = Alignment.BottomCenter,
        ) {
            Card(colors = CardDefaults.cardColors(containerColor = Color.White)) {
                Text(
                    text = msg,
                    modifier = Modifier.padding(horizontal = 20.dp, vertical = 10.dp),
                    color = Color.Black,
                )
            }
        }
    }

    uiState.breakthroughMessage?.let { message ->
        BreakthroughBanner(
            message = message,
            onDismiss = { viewModel.clearBreakthroughMessage() },
        )
    }
}

@Composable
private fun HeroHeader(
    progress: CultivationProgress,
    membershipUnlocked: Boolean,
    onOpenMembership: () -> Unit,
    onToggleMusic: () -> Unit,
    onShare: () -> Unit,
    isSoundOn: Boolean,
    nickname: String,
    avatarUri: String?,
    onAvatarClick: () -> Unit,
    onEditNickname: () -> Unit,
    onReplaySuccess: () -> Unit,
    onReplayFailure: () -> Unit,
    showTopActions: Boolean = true,
    showReplayEntry: Boolean = true,
    shareVideoFrame: Bitmap? = null,
) {
    val localContext = LocalContext.current
    val realm = progress.realm
    val realmColor = colorFromHex(realm.colorHex)
    val currentRealmIndex = progress.realmIndex
    var replayTransitionName by remember { mutableStateOf<String?>(null) }
    var replayTriggerKey by remember { mutableStateOf(0L) }
    var showRealmPicker by remember { mutableStateOf(false) }
    val labelInteraction = remember { MutableInteractionSource() }
    val isPressed by labelInteraction.collectIsPressedAsState()
    val avatarModel = remember(avatarUri, localContext) {
        if (avatarUri.isNullOrBlank()) {
            null
        } else {
            ImageRequest.Builder(localContext)
                .data(avatarUri)
                .allowHardware(false)
                .build()
        }
    }
    val labelScale by animateFloatAsState(
        targetValue = if (isPressed) 0.96f else 1f,
        animationSpec = tween(durationMillis = 110),
        label = "realmLabelScale",
    )
    val glowTransition = rememberInfiniteTransition(label = "realmLabelGlow")
    // Keep a fixed lowered position to avoid visual jumping when menu toggles.
    val replayBlockBottomPadding = 96.dp
    val glowAlpha by glowTransition.animateFloat(
        initialValue = 0.35f,
        targetValue = 0.8f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1700),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "realmLabelGlowAlpha",
    )
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .aspectRatio(1176f / 1764f),
    ) {
        if (shareVideoFrame != null) {
            Image(
                bitmap = shareVideoFrame.asImageBitmap(),
                contentDescription = "share-video-frame",
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.Crop,
            )
        } else {
            RealmHeroVideoSurface(
                realmId = realm.id,
                replayTransitionName = replayTransitionName,
                replayTriggerKey = replayTriggerKey,
                onReplayFinished = { replayTransitionName = null },
            )
        }

        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    brush = Brush.verticalGradient(
                        0f to Color.Transparent,
                        0.66f to Color.Transparent,
                        0.83f to Color.White.copy(alpha = 0.3f),
                        1f to Color(0xFF0D1011),
                    ),
                ),
        )

        Row(
            modifier = Modifier
                .align(Alignment.TopCenter)
                .fillMaxWidth()
                .statusBarsPadding()
                .padding(horizontal = 20.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Surface(
                shape = CircleShape,
                color = Color.Black.copy(alpha = 0.4f),
                modifier = Modifier.size(36.dp)
            ) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = if (showTopActions) Modifier.clickable(onClick = onAvatarClick) else Modifier,
                ) {
                    if (!avatarUri.isNullOrBlank()) {
                        AsyncImage(
                            model = avatarModel,
                            contentDescription = "avatar",
                            contentScale = ContentScale.Crop,
                            modifier = Modifier
                                .fillMaxSize()
                                .clip(CircleShape),
                        )
                    } else {
                        Icon(
                            imageVector = Icons.Rounded.Person,
                            contentDescription = "avatar",
                            tint = Color.White.copy(alpha = 0.8f),
                            modifier = Modifier.size(20.dp),
                        )
                    }
                }
            }
            Spacer(Modifier.width(8.dp))
            Surface(
                shape = RoundedCornerShape(999.dp),
                color = Color.Black.copy(alpha = 0.85f),
                modifier = if (showTopActions) Modifier.clickable(onClick = onEditNickname) else Modifier,
            ) {
                Column(modifier = Modifier.padding(horizontal = 12.dp, vertical = 5.dp)) {
                    Text(
                        text = "道友",
                        color = Color.White.copy(alpha = 0.6f),
                        style = MaterialTheme.typography.labelSmall
                    )
                    Text(
                        text = nickname,
                        color = Color.White,
                        style = MaterialTheme.typography.labelMedium,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
            Spacer(Modifier.weight(1f))
            if (showTopActions) {
                CircleAction(onClick = onOpenMembership) {
                    Image(
                        painter = painterResource(id = R.drawable.vip),
                        contentDescription = "vip",
                        modifier = Modifier
                            .size(30.dp)
                            .padding(3.dp),
                    )
                }
                Spacer(Modifier.width(8.dp))
                CircleAction(onClick = onToggleMusic) {
                    Icon(
                        imageVector = if (isSoundOn) Icons.Rounded.VolumeUp else Icons.Rounded.VolumeOff,
                        contentDescription = "sound",
                        tint = Color.Cyan,
                        modifier = Modifier.size(20.dp),
                    )
                }
                Spacer(Modifier.width(8.dp))
                CircleAction(onClick = onShare) {
                    Icon(
                        imageVector = Icons.Rounded.Share,
                        contentDescription = "share",
                        tint = Color.Cyan,
                        modifier = Modifier.size(20.dp),
                    )
                }
            }
        }

        if (showReplayEntry) {
            Column(
                modifier = Modifier
                    .align(Alignment.BottomStart)
                    .zIndex(6f)
                    .padding(start = 20.dp, bottom = replayBlockBottomPadding),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (showRealmPicker) {
                    RealmReplayMenu(
                        realmColor = realmColor,
                        currentRealmIndex = currentRealmIndex,
                        isAllUnlocked = progress.ascensionCount > 0,
                        successCount = progress.tribulationSuccessCount,
                        failureCount = progress.tribulationFailureCount,
                        onReplayRealmTransition = { fromRealmId ->
                            if (membershipUnlocked) {
                                val target = buildReplayTransitionName(fromRealmId)
                                Log.d(
                                    REPLAY_DEBUG_TAG,
                                    "menu click fromRealm=$fromRealmId target=$target currentRealm=${realm.id} key=$replayTriggerKey",
                                )
                                if (target.isNullOrBlank()) {
                                    Log.w(
                                        REPLAY_DEBUG_TAG,
                                        "target transition name empty, close menu only"
                                    )
                                    showRealmPicker = false
                                    return@RealmReplayMenu
                                }
                                replayTransitionName = target
                                replayTriggerKey += 1L
                                Log.d(
                                    REPLAY_DEBUG_TAG,
                                    "trigger replay name=$replayTransitionName key=$replayTriggerKey",
                                )
                                showRealmPicker = false
                            } else {
                                Log.d(REPLAY_DEBUG_TAG, "menu click blocked: membership required")
                                onOpenMembership()
                                showRealmPicker = false
                            }
                        },
                        onReplaySuccess = {
                            if (membershipUnlocked) {
                                onReplaySuccess()
                            } else {
                                onOpenMembership()
                            }
                            showRealmPicker = false
                        },
                        onReplayFailure = {
                            if (membershipUnlocked) {
                                onReplayFailure()
                            } else {
                                onOpenMembership()
                            }
                            showRealmPicker = false
                        },
                    )
                }
                Box {
                    // iOS-like glow aura around the realm capsule.
                    Box(
                        modifier = Modifier
                            .matchParentSize()
                            .padding(horizontal = 4.dp, vertical = 2.dp)
                            .clip(RoundedCornerShape(999.dp))
                            .background(realmColor.copy(alpha = 0.36f * glowAlpha))
                            .blur(12.dp),
                    )
                    Surface(
                        modifier = Modifier
                            .graphicsLayer {
                                scaleX = labelScale
                                scaleY = labelScale
                            }
                            .clickable(
                                interactionSource = labelInteraction,
                                indication = null,
                            ) {
                                showRealmPicker = !showRealmPicker
                            },
                        shape = RoundedCornerShape(999.dp),
                        color = Color.Black,
                        border = BorderStroke(0.5.dp, realmColor.copy(alpha = 0.5f)),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            modifier = Modifier.padding(horizontal = 18.dp, vertical = 8.dp),
                        ) {
                            Text(
                                text = "${realm.nameZh}  ·  ${realm.descZh}",
                                color = realmColor,
                                fontWeight = FontWeight.SemiBold,
                            )
                            Text("›", color = realmColor, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CircleAction(
    onClick: () -> Unit,
    content: @Composable () -> Unit,
) {
    Surface(
        shape = CircleShape,
        color = Color.Black.copy(alpha = 0.4f),
        modifier = Modifier
            .size(36.dp)
            .clickable(onClick = onClick),
    ) {
        Box(contentAlignment = Alignment.Center) {
            content()
        }
    }
}

@Composable
private fun BreakthroughBanner(
    message: String,
    onDismiss: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .padding(bottom = 118.dp),
        contentAlignment = Alignment.BottomCenter,
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 22.dp)
                .height(78.dp)
                .blur(14.dp)
                .clip(RoundedCornerShape(18.dp))
                .background(Color(0xFFFFD54F).copy(alpha = 0.30f)),
        )
        Card(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
                .clickable(onClick = onDismiss),
            colors = CardDefaults.cardColors(containerColor = Color(0xF0130F07)),
            border = BorderStroke(1.dp, Color(0xFFFFD54F).copy(alpha = 0.75f)),
            shape = RoundedCornerShape(18.dp),
        ) {
            Row(
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("✨", style = MaterialTheme.typography.titleLarge)
                Column {
                    Text(
                        text = "境界突破",
                        color = Color(0xFFFFE082),
                        fontWeight = FontWeight.Black,
                        style = MaterialTheme.typography.labelLarge,
                    )
                    Text(
                        text = message,
                        color = Color.White,
                        style = MaterialTheme.typography.bodyMedium,
                    )
                }
            }
        }
    }
}

@Composable
private fun RealmReplayMenu(
    realmColor: Color,
    currentRealmIndex: Int,
    isAllUnlocked: Boolean,
    successCount: Int,
    failureCount: Int,
    onReplayRealmTransition: (String) -> Unit,
    onReplaySuccess: () -> Unit,
    onReplayFailure: () -> Unit,
) {
    val realms = CultivationCatalog.realms
    val lastPlayableRealmIndex = realms.lastIndex - 1
    Card(
        modifier = Modifier.width(200.dp),
        colors = CardDefaults.cardColors(containerColor = Color.Black),
        border = BorderStroke(1.dp, realmColor.copy(alpha = 0.3f)),
        shape = RoundedCornerShape(12.dp),
    ) {
        Column(modifier = Modifier.padding(vertical = 8.dp)) {
            Text(
                text = "重温境界突破",
                color = Color.White.copy(alpha = 0.8f),
                style = MaterialTheme.typography.labelSmall,
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp),
            )
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 8.dp)
                    .height(1.dp)
                    .background(realmColor.copy(alpha = 0.2f)),
            )

            realms.forEachIndexed { index, replayRealm ->
                if (index <= lastPlayableRealmIndex) {
                    val canSelect =
                        (isAllUnlocked && index <= lastPlayableRealmIndex) || (index < currentRealmIndex && index <= lastPlayableRealmIndex)
                    val isCurrent = index == currentRealmIndex
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(
                                if (isCurrent) replayRealm.colorHex.let(::colorFromHex)
                                    .copy(alpha = 0.1f) else Color.Transparent
                            )
                            .clickable(enabled = canSelect) { onReplayRealmTransition(replayRealm.id) }
                            .padding(horizontal = 16.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = replayRealm.nameZh,
                            color = if (canSelect) colorFromHex(replayRealm.colorHex) else colorFromHex(
                                replayRealm.colorHex
                            ).copy(alpha = 0.3f),
                            style = MaterialTheme.typography.bodySmall,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                    if (index < lastPlayableRealmIndex) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 8.dp)
                                .height(1.dp)
                                .background(colorFromHex(replayRealm.colorHex).copy(alpha = 0.2f)),
                        )
                    }
                }
            }

            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 8.dp)
                    .height(1.dp)
                    .background(realmColor.copy(alpha = 0.2f)),
            )
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable(enabled = successCount > 0, onClick = onReplaySuccess)
                    .padding(horizontal = 16.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "羽化飞升",
                    color = if (successCount > 0) Color(0xFFFFD700) else Color(0xFFFFD700).copy(
                        alpha = 0.3f
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    fontWeight = FontWeight.SemiBold,
                )
                Spacer(Modifier.weight(1f))
                Text(
                    "✦",
                    color = if (successCount > 0) Color(0xFFFFD700) else Color(0xFFFFD700).copy(
                        alpha = 0.3f
                    )
                )
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 8.dp)
                    .height(1.dp)
                    .background(realmColor.copy(alpha = 0.15f)),
            )
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable(enabled = failureCount > 0, onClick = onReplayFailure)
                    .padding(horizontal = 16.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "兵解转世",
                    color = if (failureCount > 0) Color(0xFFEF4444) else Color(0xFFEF4444).copy(
                        alpha = 0.3f
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    fontWeight = FontWeight.SemiBold,
                )
                Spacer(Modifier.weight(1f))
                Text(
                    "⚡",
                    color = if (failureCount > 0) Color(0xFFEF4444) else Color(0xFFEF4444).copy(
                        alpha = 0.3f
                    )
                )
            }
        }
    }
}

@Composable
private fun RealmStatusCard(
    modifier: Modifier = Modifier,
    uiState: PhoneUiState,
    onStartGacha: () -> Unit,
    onRunTask: () -> Unit,
    onOpenTribulation: () -> Unit,
) {
    val progress = uiState.progress
    val realm = progress.realm
    val realmColor = colorFromHex(realm.colorHex)
    val spiritRoot = CultivationCatalog.spiritRootById(progress.spiritRootID)

    GlassCard(
        modifier = modifier,
        containerColor = Color(0xCC12161C),
    ) {
        spiritRoot?.let { root ->
            Box(modifier = Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                Surface(
                    shape = RoundedCornerShape(999.dp),
                    color = Color.Transparent,
                    border = BorderStroke(0.5.dp, colorFromHex(root.colorHex).copy(alpha = 0.3f)),
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.Center,
                    ) {
                        Box(
                            modifier = Modifier
                                .size(6.dp)
                                .clip(CircleShape)
                                .background(colorFromHex(root.colorHex)),
                        )
                        Spacer(Modifier.width(8.dp))
                        Text(
                            root.nameZh,
                            color = Color.White,
                            fontWeight = FontWeight.Bold,
                            style = MaterialTheme.typography.labelMedium
                        )
                    }
                }
            }
        }

        Text(
            text = "第${progress.ascensionCount + 1}世轮回",
            color = Color.White.copy(alpha = 0.5f),
            modifier = Modifier.fillMaxWidth(),
            textAlign = TextAlign.Center,
        )

        Text(
            text = realm.nameZh,
            color = Color.White,
            modifier = Modifier.fillMaxWidth(),
            textAlign = TextAlign.Center,
            fontFamily = FontFamily.Monospace,
            fontWeight = FontWeight.Black,
            style = MaterialTheme.typography.headlineLarge,
        )

        Spacer(Modifier.height(2.dp))
        RealmProgressBar(
            progress = (progress.qi.toFloat() / realm.maxQi.toFloat()).coerceIn(0f, 1f),
            color = realmColor,
        )

        Row(modifier = Modifier.fillMaxWidth()) {
            Text("灵力 ${progress.qi}", color = Color.White.copy(alpha = 0.8f))
            Spacer(Modifier.weight(1f))
            Text("突破 ${realm.maxQi}", color = Color.White.copy(alpha = 0.8f))
        }

        when {
            progress.phaseIdentifier == PhaseIdentifier.START && !uiState.scanning && uiState.gachaResult == null -> {
                GradientCapsuleButton(
                    text = stringResource(R.string.action_start_scan),
                    colors = listOf(Color(0xFF164E63), Color(0xFF0E7490)),
                    borderColor = Color.Cyan.copy(alpha = 0.4f),
                    onClick = onStartGacha,
                    attentionEffect = true,
                    hapticOnClick = true,
                )
            }

            progress.phaseIdentifier == PhaseIdentifier.END -> {
                GradientCapsuleButton(
                    text = stringResource(R.string.action_start_tribulation),
                    colors = listOf(Color(0xFF78350F), Color(0xFFB45309)),
                    borderColor = Color.Yellow.copy(alpha = 0.4f),
                    onClick = onOpenTribulation,
                    textColor = Color.Yellow,
                    attentionEffect = true,
                    hapticOnClick = true,
                )
            }

            else -> {
                val task = progress.currentTask
                val isCloud = task?.type == TaskType.CLOUD_TRAVEL
                val gradient = if (isCloud) {
                    listOf(Color(0xFF4C1D95), Color(0xFF6366F1))
                } else {
                    listOf(Color(0xFF17222A), Color(0xFF17222A))
                }
                GradientCapsuleButton(
                    text = when (task?.type) {
                        TaskType.FIGHT_PUNCH -> "除魔卫道"
                        TaskType.FIGHT_SLASH -> "斩妖除魔"
                        TaskType.CLOUD_TRAVEL -> "云游四方"
                        TaskType.STORY_EVENT -> "机缘巧合"
                        else -> stringResource(R.string.action_run_task)
                    },
                    subtitle = "剩余机缘: ${progress.totalTasksRemaining}",
                    leading = when (task?.type) {
                        TaskType.FIGHT_PUNCH -> "✋"
                        TaskType.FIGHT_SLASH -> "🛡"
                        TaskType.CLOUD_TRAVEL -> "☁"
                        TaskType.STORY_EVENT -> "✨"
                        else -> "⚡"
                    },
                    colors = gradient,
                    borderColor = if (isCloud) {
                        Color.White.copy(alpha = 0.28f)
                    } else {

//                        Color(0xFF6366F1)
                        (spiritRoot?.colorHex?.let(::colorFromHex)
                            ?: Color(0xFFAEB7C8)).copy(alpha = 0.9f)
                    },
                    onClick = onRunTask,
                    attentionEffect = true,
                    hapticOnClick = true,
                )
            }
        }
    }
}

@Composable
private fun TribulationSummaryCard(uiState: PhoneUiState) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Box(
                modifier = Modifier
                    .weight(1f)
                    .height(1.dp)
                    .background(Color.White.copy(alpha = 0.16f))
            )
            Text(
                "万世轮回记录",
                color = Color.White.copy(alpha = 0.7f),
                style = MaterialTheme.typography.labelMedium
            )
            Box(
                modifier = Modifier
                    .weight(1f)
                    .height(1.dp)
                    .background(Color.White.copy(alpha = 0.16f))
            )
        }
        Card(
            modifier = Modifier.fillMaxWidth(),
            colors = CardDefaults.cardColors(containerColor = Color.White.copy(alpha = 0.05f)),
            border = BorderStroke(0.5.dp, Color.White.copy(alpha = 0.06f)),
            shape = RoundedCornerShape(20.dp),
        ) {
            Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("⛈", color = Color(0xFFA855F7))
                    Spacer(Modifier.width(8.dp))
                    Column {
                        Text("累计渡劫失败", color = Color.White)
                        Text(
                            "修炼速度 +${uiState.progress.tribulationFailureCount * 10}%",
                            color = Color(0xFF22C55E),
                            style = MaterialTheme.typography.labelSmall,
                        )
                    }
                    Spacer(Modifier.weight(1f))
                    Text(
                        "${uiState.progress.tribulationFailureCount} 次",
                        color = Color(0xFF6366F1),
                        fontWeight = FontWeight.Bold
                    )
                }
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 8.dp)
                        .height(1.dp)
                        .background(Color.White.copy(alpha = 0.08f))
                )
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("✨", color = Color(0xFFF59E0B))
                    Spacer(Modifier.width(8.dp))
                    Column {
                        Text("累计渡劫成功", color = Color.White)
                        Text(
                            "功德圆满",
                            color = Color.White.copy(alpha = 0.7f),
                            style = MaterialTheme.typography.labelSmall
                        )
                    }
                    Spacer(Modifier.weight(1f))
                    Text(
                        "${uiState.progress.tribulationSuccessCount} 次",
                        color = Color(0xFFFBBF24),
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }
}

@Composable
private fun ReincarnationSummaryOverlay(
    uiState: PhoneUiState,
    onNextLife: () -> Unit,
) {
    val success = uiState.tribulationResult == "success"
    val accent = if (success) Color(0xFFFBBF24) else Color(0xFFEF4444)
    var revealResult by remember { mutableStateOf(false) }
    val glowTransition = rememberInfiniteTransition(label = "summaryResultGlow")
    val glowAlpha by glowTransition.animateFloat(
        initialValue = 0.30f,
        targetValue = 0.78f,
        animationSpec = infiniteRepeatable(
            animation = tween(1500),
            repeatMode = RepeatMode.Reverse
        ),
        label = "summaryGlowAlpha",
    )
    val resultScale by animateFloatAsState(
        targetValue = if (revealResult) 1f else 0.82f,
        animationSpec = tween(420),
        label = "summaryResultScale",
    )
    val resultAlpha by animateFloatAsState(
        targetValue = if (revealResult) 1f else 0f,
        animationSpec = tween(360),
        label = "summaryResultAlpha",
    )
    LaunchedEffect(Unit) {
        revealResult = true
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.95f))
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
            ) {},
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Spacer(Modifier.height(72.dp))
            Text(
                text = "轮回之书",
                color = Color.White.copy(alpha = 0.52f),
                style = MaterialTheme.typography.labelLarge,
            )
            Text(
                text = stringResource(R.string.title_summary),
                color = Color.White,
                style = MaterialTheme.typography.headlineLarge,
                fontWeight = FontWeight.Black,
            )

            Spacer(Modifier.height(30.dp))
            Text("这一世结局", color = Color.White.copy(alpha = 0.55f))
            Box(
                modifier = Modifier
                    .padding(top = 8.dp)
                    .graphicsLayer {
                        alpha = resultAlpha
                        scaleX = resultScale
                        scaleY = resultScale
                    },
            ) {
                // Box(
                //     modifier = Modifier
                //         .matchParentSize()
                //         .padding(horizontal = 6.dp, vertical = 2.dp)
                //         .clip(RoundedCornerShape(999.dp))
                //         .background(accent.copy(alpha = 0.26f * glowAlpha))
                //         .blur(14.dp),
                // )
                Text(
                    text = if (success) stringResource(R.string.label_result_success) else stringResource(
                        R.string.label_result_failure
                    ),
                    color = accent,
                    style = MaterialTheme.typography.headlineMedium,
                    fontWeight = FontWeight.Black,
                )
            }
            Text(
                text = if (success) stringResource(R.string.desc_result_success) else stringResource(
                    R.string.desc_result_failure
                ),
                color = Color.White.copy(alpha = 0.74f),
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(top = 10.dp),
            )

            Spacer(Modifier.height(32.dp))
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .height(1.dp)
                    .background(Color.White.copy(alpha = 0.08f))
            )
            Text(
                text = "万世轮回记录",
                color = Color.White.copy(alpha = 0.4f),
                style = MaterialTheme.typography.labelMedium,
                modifier = Modifier.padding(vertical = 12.dp),
            )
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .height(1.dp)
                    .background(Color.White.copy(alpha = 0.08f))
            )

            Spacer(Modifier.height(20.dp))
            SummaryRecordRow(
                icon = "🌩️",
                label = "累计渡劫失败",
                value = "${uiState.progress.tribulationFailureCount} 次",
                bonus = if (uiState.progress.tribulationFailureCount > 0) {
                    "(修炼速度+${uiState.progress.tribulationFailureCount * 10}%)"
                } else {
                    null
                },
                color = Color(0xFFEF4444),
            )
            Spacer(Modifier.height(14.dp))
            SummaryRecordRow(
                icon = "✨",
                label = "累计渡劫成功",
                value = "${uiState.progress.tribulationSuccessCount} 次",
                bonus = null,
                color = Color(0xFFFBBF24),
            )

            Spacer(Modifier.height(44.dp))
            Button(
                onClick = onNextLife,
                shape = RoundedCornerShape(999.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Color.Transparent),
                contentPadding = androidx.compose.foundation.layout.PaddingValues(0.dp),
            ) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(
                            Brush.horizontalGradient(
                                listOf(Color(0xFFFBBF24), Color(0xFFF59E0B)),
                            ),
                        )
                        .padding(horizontal = 48.dp, vertical = 15.dp),
                ) {
                    Text(
                        text = stringResource(R.string.action_next_life),
                        color = Color.Black,
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
            Spacer(Modifier.height(80.dp))
        }
    }
}

@Composable
private fun SummaryRecordRow(
    icon: String,
    label: String,
    value: String,
    bonus: String?,
    color: Color,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 8.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(icon)
            Spacer(Modifier.width(8.dp))
            Text(label, color = Color.White.copy(alpha = 0.72f))
            Spacer(Modifier.weight(1f))
            Text(
                value,
                color = color,
                fontWeight = FontWeight.Bold,
                style = MaterialTheme.typography.titleMedium
            )
        }
        bonus?.let {
            Text(
                text = it,
                color = color.copy(alpha = 0.86f),
                style = MaterialTheme.typography.labelSmall,
                modifier = Modifier.fillMaxWidth(),
                textAlign = TextAlign.End,
            )
        }
    }
}

@Composable
private fun DailyOpportunityCard(
    dailyCompleted: Int,
    dailyTotal: Int,
    includeMindfulness: Boolean,
) {
    GlassCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .clip(CircleShape)
                    .background(Color(0xFF6366F1).copy(alpha = 0.16f)),
                contentAlignment = Alignment.Center,
            ) {
                Text("⚡", color = Color(0xFF6366F1))
            }
            Spacer(Modifier.width(10.dp))
            Column {
                Text(
                    "今日机缘",
                    color = Color.White,
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    "已完成任务",
                    color = Color.White.copy(alpha = 0.5f),
                    style = MaterialTheme.typography.labelSmall
                )
            }
            Spacer(Modifier.weight(1f))
            Row(verticalAlignment = Alignment.Bottom) {
                Text(
                    "$dailyCompleted",
                    color = Color(0xFF6366F1),
                    style = MaterialTheme.typography.headlineMedium,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    " / $dailyTotal",
                    color = Color.White.copy(alpha = 0.5f),
                    style = MaterialTheme.typography.labelMedium,
                    modifier = Modifier.padding(bottom = 4.dp),
                )
            }
        }
        Text("修炼说明：", color = Color(0xFF99AAD6), fontWeight = FontWeight.Bold)
        Text(
            if (includeMindfulness) {
                "可通过步数、正念、活动卡路里、睡眠获得机缘。"
            } else {
                "可通过步数、活动卡路里、睡眠获得机缘。"
            },
            color = Color.White.copy(alpha = 0.7f),
            style = MaterialTheme.typography.bodySmall,
        )
        Text(
            "消耗机缘进行修炼，提升灵力并突破境界。",
            color = Color.White.copy(alpha = 0.7f),
            style = MaterialTheme.typography.bodySmall,
        )
    }
}

@Composable
private fun HealthTilesCard(
    uiState: PhoneUiState,
    stepsOpportunity: Int,
    mindfulOpportunity: Int,
    caloriesOpportunity: Int,
    sleepOpportunity: Int,
    onRequestHealth: () -> Unit,
) {
    val health = uiState.healthSnapshot
    val hasMindfulness = health.mindfulMinutes != null
    GlassCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("健康数据增益", color = Color.White, style = MaterialTheme.typography.titleMedium)
            Spacer(Modifier.weight(1f))
            if (!uiState.healthPermissionGranted) {
                Button(
                    onClick = onRequestHealth,
                    shape = RoundedCornerShape(999.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF0E7490)),
                ) {
                    Text(stringResource(R.string.action_request_health_permission))
                }
            }
        }
        Text(
            if (uiState.healthPermissionGranted) stringResource(R.string.status_health_granted) else stringResource(
                R.string.status_health_denied
            ),
            color = Color.White.copy(alpha = 0.55f),
        )
        if (hasMindfulness) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                HealthTile(
                    "行万里路",
                    "${health.steps}",
                    "步",
                    "机缘+$stepsOpportunity",
                    Color(0xFF22C55E),
                    "🚶",
                    Modifier.weight(1f)
                )
                HealthTile(
                    "澄心静气",
                    "${health.mindfulMinutes.toInt()}",
                    "分",
                    "机缘+$mindfulOpportunity",
                    Color(0xFF22D3EE),
                    "🌙",
                    Modifier.weight(1f)
                )
            }
            Row(
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                HealthTile(
                    "淬炼体魄",
                    "${health.activeCalories.toInt()}",
                    "千卡",
                    "机缘+$caloriesOpportunity",
                    Color(0xFFF97316),
                    "🔥",
                    Modifier.weight(1f)
                )
                HealthTile(
                    "神游大梦",
                    String.format("%.1f", health.sleepHours),
                    "时",
                    "机缘+$sleepOpportunity",
                    Color(0xFFA855F7),
                    "〰",
                    Modifier.weight(1f)
                )
            }
        } else {
            Row(
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                HealthTile(
                    "行万里路",
                    "${health.steps}",
                    "步",
                    "机缘+$stepsOpportunity",
                    Color(0xFF22C55E),
                    "🚶",
                    Modifier.weight(1f)
                )
                HealthTile(
                    "淬炼体魄",
                    "${health.activeCalories.toInt()}",
                    "千卡",
                    "机缘+$caloriesOpportunity",
                    Color(0xFFF97316),
                    "🔥",
                    Modifier.weight(1f)
                )
            }
            Row(
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                HealthTile(
                    "神游大梦",
                    String.format("%.1f", health.sleepHours),
                    "时",
                    "机缘+$sleepOpportunity",
                    Color(0xFFA855F7),
                    "〰",
                    Modifier.weight(1f)
                )
                Spacer(Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun HealthPermissionExplainOverlay(
    onClose: () -> Unit,
    onGoSettings: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.72f))
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
            ) {},
        contentAlignment = Alignment.Center,
    ) {
        VipGlowDialogPanel(glowColor = Color(0xFF22D3EE)) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp, vertical = 18.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    text = stringResource(R.string.title_health_permission_explain),
                    color = Color.White,
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    text = stringResource(R.string.desc_health_permission_explain),
                    color = Color.White.copy(alpha = 0.82f),
                    style = MaterialTheme.typography.bodyMedium,
                    textAlign = TextAlign.Center,
                )
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    OutlinedButton(
                        onClick = onClose,
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(999.dp),
                        border = BorderStroke(1.dp, Color.White.copy(alpha = 0.3f)),
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 10.dp),
                    ) {
                        DialogActionText(
                            text = stringResource(R.string.action_later),
                            color = Color.White.copy(alpha = 0.9f),
                        )
                    }
                    Button(
                        onClick = onGoSettings,
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(999.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF0891B2)),
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 10.dp),
                    ) {
                        DialogActionText(
                            text = stringResource(R.string.action_open_health_settings),
                            color = Color.White,
                            bold = true,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun WatchSourceCapsule() {
    GlassCard {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(999.dp))
                .background(Color.White.copy(alpha = 0.05f))
                .padding(horizontal = 18.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text("⌚", color = Color.White.copy(alpha = 0.6f))
            Spacer(Modifier.width(10.dp))
            Column {
                Text("数据源于Apple Watch", color = Color.White, fontWeight = FontWeight.Bold)
                Text(
                    "前往手表端修炼以同步境界",
                    color = Color.White.copy(alpha = 0.5f),
                    style = MaterialTheme.typography.labelSmall
                )
            }
        }
    }
}

@Composable
private fun DebugMembershipButtonsRow(
    isUnlocked: Boolean,
    onEnable: () -> Unit,
    onDisable: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Button(
            onClick = onEnable,
            modifier = Modifier.weight(1f),
            shape = RoundedCornerShape(999.dp),
            colors = ButtonDefaults.buttonColors(
                containerColor = if (isUnlocked) Color(0xFF166534) else Color(0xFF14532D),
            ),
        ) { Text(stringResource(R.string.action_test_enable_vip)) }
        OutlinedButton(
            onClick = onDisable,
            modifier = Modifier.weight(1f),
            shape = RoundedCornerShape(999.dp),
            border = BorderStroke(1.dp, Color.White.copy(alpha = 0.35f)),
        ) { Text(stringResource(R.string.action_test_disable_vip)) }
    }
}

@Composable
private fun DebugTopQiPanel(
    modifier: Modifier = Modifier,
    amountInput: String,
    onAmountInputChange: (String) -> Unit,
    onAddQi: () -> Unit,
) {
    var expanded by remember { mutableStateOf(false) }
    if (!expanded) {
        Surface(
            modifier = modifier.clickable { expanded = true },
            color = Color.Black.copy(alpha = 0.68f),
            border = BorderStroke(0.8.dp, Color.Cyan.copy(alpha = 0.35f)),
            shape = RoundedCornerShape(999.dp),
        ) {
            Text(
                text = "⚡ 灵力+",
                color = Color.Cyan,
                style = MaterialTheme.typography.labelSmall,
                modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp),
            )
        }
        return
    }
    Card(
        modifier = modifier.width(220.dp),
        colors = CardDefaults.cardColors(containerColor = Color.Black.copy(alpha = 0.78f)),
        border = BorderStroke(0.8.dp, Color.Cyan.copy(alpha = 0.35f)),
        shape = RoundedCornerShape(14.dp),
    ) {
        Column(
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(
                    "测试灵力",
                    color = Color.White.copy(alpha = 0.85f),
                    style = MaterialTheme.typography.labelSmall
                )
                Spacer(Modifier.weight(1f))
                TextButton(onClick = { expanded = false }) {
                    Text("收起", color = Color.Cyan, style = MaterialTheme.typography.labelSmall)
                }
            }
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                TextField(
                    value = amountInput,
                    onValueChange = onAmountInputChange,
                    singleLine = true,
                    modifier = Modifier.width(82.dp),
                )
                Button(
                    onClick = onAddQi,
                    shape = RoundedCornerShape(999.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF0EA5E9)),
                ) {
                    Text("加灵力", color = Color.Black, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

private fun buildReplayTransitionName(fromRealmId: String): String? {
    val order = listOf(
        "qi",
        "foundation",
        "core",
        "nascent",
        "deity",
        "void",
        "merge",
        "ascend",
        "tribulation"
    )
    val fromIndex = order.indexOf(fromRealmId)
    if (fromIndex < 0 || fromIndex >= order.lastIndex) return null
    return "${order[fromIndex]}_${order[fromIndex + 1]}"
}

@Composable
private fun TaskResultOverlay(
    title: String,
    content: String,
    isCrit: Boolean,
    onConfirm: () -> Unit,
) {
    val accent = if (isCrit) Color(0xFFFBBF24) else Color(0xFF93C5FD)
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.75f)),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            modifier = Modifier
                .padding(horizontal = 32.dp)
                .clip(RoundedCornerShape(24.dp))
                .background(Color(0xFF12161C))
                .padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Text(
                title,
                color = accent,
                style = MaterialTheme.typography.headlineSmall,
                fontWeight = FontWeight.Black
            )
            Text(
                text = content,
                color = Color.White.copy(alpha = 0.85f),
                textAlign = TextAlign.Center,
                lineHeight = MaterialTheme.typography.bodyMedium.lineHeight,
            )
            Button(
                onClick = onConfirm,
                shape = RoundedCornerShape(999.dp),
                colors = ButtonDefaults.buttonColors(containerColor = accent),
            ) {
                Text(
                    stringResource(R.string.action_acknowledge),
                    color = Color.Black,
                    fontWeight = FontWeight.Bold
                )
            }
        }
    }
}

@Composable
private fun HealthTile(
    title: String,
    value: String,
    unit: String,
    opportunity: String,
    accent: Color,
    leading: String,
    modifier: Modifier = Modifier,
) {
    Card(
        modifier = modifier,
        colors = CardDefaults.cardColors(containerColor = Color.White.copy(alpha = 0.05f)),
        border = BorderStroke(0.5.dp, Color.White.copy(alpha = 0.06f)),
        shape = RoundedCornerShape(20.dp),
    ) {
        Column(
            modifier = Modifier.padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(leading, color = accent)
                Spacer(Modifier.width(6.dp))
                Text(title, color = accent, fontWeight = FontWeight.Bold)
            }
            Row(verticalAlignment = Alignment.Bottom) {
                Text(
                    value,
                    color = Color.White,
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold
                )
                Spacer(Modifier.width(4.dp))
                Text(unit, color = Color.White.copy(alpha = 0.6f))
            }
            Text(opportunity, color = Color(0xFFFBBF24), fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
private fun FloatingQiHintOverlay(items: List<FloatingQiHint>) {
    Box(
        modifier = Modifier.fillMaxWidth(),
        contentAlignment = Alignment.Center,
    ) {
        items.forEachIndexed { index, item ->
            val color = when {
                item.isNegative -> Color(0xFFEF4444)
                item.isCrit -> Color(0xFFFBBF24)
                else -> Color.White
            }
            Text(
                text = item.text,
                color = color,
                fontWeight = FontWeight.Bold,
                style = if (item.isCrit) MaterialTheme.typography.headlineSmall else MaterialTheme.typography.titleLarge,
                modifier = Modifier
                    .offset(y = (-60 - index * 32).dp)
                    .clip(RoundedCornerShape(999.dp))
                    .background(Color.Black.copy(alpha = 0.55f))
                    .padding(horizontal = 14.dp, vertical = 6.dp)
                    .graphicsLayer {
                        alpha = 1f - index * 0.15f
                    },
            )
        }
    }
}

@Composable
private fun VipGlowDialogPanel(
    glowColor: Color,
    modifier: Modifier = Modifier,
    content: @Composable androidx.compose.foundation.layout.BoxScope.() -> Unit,
) {
    Box(modifier = modifier.width(300.dp)) {
        Box(
            modifier = Modifier
                .matchParentSize()
                .padding(2.dp)
                .clip(RoundedCornerShape(22.dp))
                .background(glowColor.copy(alpha = 0.22f))
                .blur(18.dp),
        )
        Box(
            modifier = Modifier
                .clip(RoundedCornerShape(20.dp))
                .background(
                    brush = Brush.verticalGradient(
                        listOf(
                            Color(0xFF141416),
                            Color(0xFF060608),
                        ),
                    ),
                )
                .border(
                    border = BorderStroke(1.dp, glowColor.copy(alpha = 0.58f)),
                    shape = RoundedCornerShape(20.dp),
                )
                .clickable(
                    indication = null,
                    interactionSource = remember { MutableInteractionSource() },
                    onClick = {},
                ),
            content = content,
        )
    }
}

@Composable
private fun TribulationConfirmOverlay(
    onClose: () -> Unit,
    onConfirm: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.82f))
            .clickable(onClick = onClose),
        contentAlignment = Alignment.Center,
    ) {
        VipGlowDialogPanel(glowColor = Color(0xFFEF4444)) {
            Column(
                modifier = Modifier
                    .padding(horizontal = 20.dp, vertical = 20.dp)
                    .fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("⚠", style = MaterialTheme.typography.displaySmall)
                Text(
                    text = stringResource(R.string.title_trib_warning),
                    color = Color.White,
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    text = stringResource(R.string.desc_trib_warning),
                    color = Color.White.copy(alpha = 0.82f),
                    textAlign = TextAlign.Center,
                    style = MaterialTheme.typography.bodyMedium,
                )
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    OutlinedButton(
                        onClick = onClose,
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(999.dp),
                        border = BorderStroke(1.dp, Color.White.copy(alpha = 0.35f)),
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 10.dp),
                    ) {
                        DialogActionText(
                            text = stringResource(R.string.action_cancel),
                            color = Color.White.copy(alpha = 0.88f),
                        )
                    }
                    Button(
                        onClick = onConfirm,
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(999.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = Color(0xFFEF4444)),
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 10.dp),
                    ) {
                        DialogActionText(
                            text = stringResource(R.string.action_confirm),
                            color = Color.White,
                            bold = true,
                        )
                    }
                }
            }
            TextButton(
                onClick = onClose,
                modifier = Modifier.align(Alignment.TopEnd),
            ) {
                Text("✕", color = Color.White.copy(alpha = 0.7f))
            }
        }
    }
}

@Composable
private fun MembershipPaywallOverlay(
    priceText: String,
    onClose: () -> Unit,
    onPurchase: () -> Unit,
    onRestore: () -> Unit,
) {
    val restoreTriggeredText = stringResource(R.string.msg_restore_triggered)
    var purchasing by remember { mutableStateOf(false) }
    var statusMessage by remember { mutableStateOf<String?>(null) }
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.82f))
            .clickable(onClick = onClose),
        contentAlignment = Alignment.Center,
    ) {
        VipGlowDialogPanel(glowColor = Color(0xFFFACC15)) {
            Column(
                modifier = Modifier.padding(bottom = 12.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Box(
                    modifier = Modifier
                        .padding(top = 20.dp)
                        .size(80.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        modifier = Modifier
                            .size(80.dp)
                            .clip(CircleShape)
                            .background(
                                Brush.radialGradient(
                                    listOf(
                                        Color.Yellow.copy(alpha = 0.7f),
                                        Color.Transparent,
                                    ),
                                ),
                            ),
                    )
                    Text(
                        "👑",
                        color = Color(0xFFFACC15),
                        style = MaterialTheme.typography.headlineMedium
                    )
                }

                Spacer(Modifier.height(4.dp))
                Text(
                    stringResource(R.string.title_membership),
                    color = Color.White,
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold
                )
                Text(
                    stringResource(R.string.subtitle_membership),
                    color = Color.White.copy(alpha = 0.7f),
                    style = MaterialTheme.typography.labelMedium
                )

                Column(
                    modifier = Modifier
                        .padding(horizontal = 20.dp, vertical = 12.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color.Black.copy(alpha = 0.85f))
                        .padding(horizontal = 18.dp, vertical = 14.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Text(
                        stringResource(R.string.desc_membership_header),
                        color = Color.White.copy(alpha = 0.7f),
                        style = MaterialTheme.typography.bodySmall
                    )
                    Text(
                        stringResource(R.string.desc_membership_item1),
                        color = Color.White.copy(alpha = 0.85f),
                        style = MaterialTheme.typography.bodySmall
                    )
                    Text(
                        stringResource(R.string.desc_membership_item2),
                        color = Color.White.copy(alpha = 0.85f),
                        style = MaterialTheme.typography.bodySmall
                    )
                }

                Button(
                    onClick = {
                        if (purchasing) return@Button
                        purchasing = true
                        onPurchase()
                        purchasing = false
                    },
                    shape = RoundedCornerShape(999.dp),
                    modifier = Modifier
                        .padding(horizontal = 26.dp)
                        .padding(top = 8.dp)
                        .fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(containerColor = Color.Transparent),
                    contentPadding = androidx.compose.foundation.layout.PaddingValues(0.dp),
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(999.dp))
                            .background(
                                Brush.horizontalGradient(
                                    listOf(Color(0xFFFDE047), Color(0xFFF97316)),
                                ),
                            )
                            .padding(vertical = 14.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            stringResource(R.string.action_purchase, priceText),
                            color = Color.Black,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }

                TextButton(onClick = {
                    onRestore()
                    statusMessage = restoreTriggeredText
                }) {
                    Text(
                        stringResource(R.string.action_restore_purchase),
                        color = Color.White.copy(alpha = 0.7f)
                    )
                }

                if (purchasing) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = Color(0xFFFACC15),
                        strokeWidth = 2.dp,
                    )
                }

                statusMessage?.let {
                    Text(
                        it,
                        color = Color.White.copy(alpha = 0.8f),
                        style = MaterialTheme.typography.labelSmall
                    )
                }
            }

            TextButton(
                onClick = onClose,
                modifier = Modifier.align(Alignment.TopEnd),
            ) {
                Text("✕", color = Color.White.copy(alpha = 0.7f))
            }
        }
    }
}

@Composable
private fun VipOwnedOverlay(
    onClose: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.82f))
            .clickable(onClick = onClose),
        contentAlignment = Alignment.Center,
    ) {
        VipGlowDialogPanel(glowColor = Color(0xFFFACC15)) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("👑", style = MaterialTheme.typography.displaySmall)
                Text(
                    stringResource(R.string.title_vip_owned),
                    color = Color.White,
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold
                )
                Text(
                    stringResource(R.string.desc_vip_owned),
                    color = Color.White.copy(alpha = 0.75f),
                    textAlign = TextAlign.Center
                )
                Button(
                    onClick = onClose,
                    shape = RoundedCornerShape(999.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = Color(0xFFFACC15)),
                ) {
                    Text(
                        stringResource(R.string.action_acknowledge),
                        color = Color.Black,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }
}

@Composable
private fun NicknameEditOverlay(
    nickname: String,
    onNicknameChange: (String) -> Unit,
    onClose: () -> Unit,
    onSave: () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.82f))
            .clickable(onClick = onClose),
        contentAlignment = Alignment.Center,
    ) {
        VipGlowDialogPanel(glowColor = Color(0xFF22D3EE)) {
            Column(
                modifier = Modifier.padding(bottom = 12.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Box(
                    modifier = Modifier
                        .padding(top = 20.dp)
                        .size(80.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        modifier = Modifier
                            .size(80.dp)
                            .clip(CircleShape)
                            .background(
                                Brush.radialGradient(
                                    listOf(
                                        Color(0xFF22D3EE).copy(alpha = 0.65f),
                                        Color.Transparent,
                                    ),
                                ),
                            ),
                    )
                    Text(
                        "✍",
                        color = Color(0xFF22D3EE),
                        style = MaterialTheme.typography.headlineMedium
                    )
                }
                Text(
                    stringResource(R.string.title_edit_nickname),
                    color = Color.White,
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    stringResource(R.string.desc_edit_nickname),
                    color = Color.White.copy(alpha = 0.7f),
                    style = MaterialTheme.typography.labelMedium,
                )
                Column(
                    modifier = Modifier
                        .padding(horizontal = 20.dp, vertical = 12.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFF0B0F16))
                        .border(
                            BorderStroke(1.dp, Color(0xFF22D3EE).copy(alpha = 0.3f)),
                            RoundedCornerShape(12.dp)
                        )
                        .padding(horizontal = 16.dp, vertical = 10.dp),
                ) {
                    Surface(
                        shape = RoundedCornerShape(12.dp),
                        color = Color(0xFF070B12),
                        border = BorderStroke(1.dp, Color(0xFF22D3EE).copy(alpha = 0.55f)),
                    ) {
                        TextField(
                            value = nickname,
                            onValueChange = { onNicknameChange(it.take(10)) },
                            singleLine = true,
                            textStyle = MaterialTheme.typography.titleMedium.copy(
                                color = Color.White,
                                fontWeight = FontWeight.Bold,
                            ),
                            placeholder = {
                                Text(
                                    text = stringResource(R.string.hint_nickname),
                                    color = Color.White.copy(alpha = 0.45f),
                                )
                            },
                            colors = TextFieldDefaults.colors(
                                focusedContainerColor = Color.Transparent,
                                unfocusedContainerColor = Color.Transparent,
                                disabledContainerColor = Color.Transparent,
                                focusedIndicatorColor = Color.Transparent,
                                unfocusedIndicatorColor = Color.Transparent,
                                disabledIndicatorColor = Color.Transparent,
                                focusedTextColor = Color.White,
                                unfocusedTextColor = Color.White,
                                cursorColor = Color(0xFF67E8F9),
                                focusedPlaceholderColor = Color.White.copy(alpha = 0.45f),
                                unfocusedPlaceholderColor = Color.White.copy(alpha = 0.35f),
                            ),
                        )
                    }
                    Text(
                        text = stringResource(R.string.desc_nickname_limit),
                        color = Color.White.copy(alpha = 0.55f),
                        style = MaterialTheme.typography.labelSmall,
                    )
                }

                Button(
                    onClick = onSave,
                    shape = RoundedCornerShape(999.dp),
                    modifier = Modifier
                        .padding(horizontal = 26.dp)
                        .padding(top = 8.dp)
                        .fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(containerColor = Color.Transparent),
                    contentPadding = androidx.compose.foundation.layout.PaddingValues(0.dp),
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(999.dp))
                            .background(
                                Brush.horizontalGradient(
                                    listOf(Color(0xFF22D3EE), Color(0xFF0EA5E9)),
                                ),
                            )
                            .padding(vertical = 14.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            stringResource(R.string.action_save),
                            color = Color.Black,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
            }
            TextButton(
                onClick = onClose,
                modifier = Modifier.align(Alignment.TopEnd),
            ) {
                Text("✕", color = Color.White.copy(alpha = 0.7f))
            }
        }
    }
}

@Composable
private fun GlassCard(
    modifier: Modifier = Modifier,
    containerColor: Color = Color.White.copy(alpha = 0.05f),
    borderColor: Color = Color.White.copy(alpha = 0.06f),
    content: @Composable () -> Unit,
) {
    Card(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp),
        colors = CardDefaults.cardColors(containerColor = containerColor),
        border = BorderStroke(1.dp, borderColor),
        shape = RoundedCornerShape(28.dp),
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            content()
        }
    }
}

@Composable
private fun RealmProgressBar(
    progress: Float,
    color: Color,
) {
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(8.dp)
            .clip(RoundedCornerShape(999.dp))
            .background(Color.Transparent),
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth(progress)
                .height(8.dp)
                .clip(RoundedCornerShape(999.dp))
                .background(color),
        )
    }
}

@Composable
private fun GradientCapsuleButton(
    text: String,
    subtitle: String? = null,
    leading: String? = null,
    colors: List<Color>,
    borderColor: Color,
    onClick: () -> Unit,
    textColor: Color = Color.White,
    attentionEffect: Boolean = false,
    hapticOnClick: Boolean = false,
) {
    val interactionSource = remember { MutableInteractionSource() }
    val isPressed by interactionSource.collectIsPressedAsState()
    val haptics = LocalHapticFeedback.current
    val attentionTransition = rememberInfiniteTransition(label = "capsuleAttention")
    val pulse by attentionTransition.animateFloat(
        initialValue = 0.45f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 2200),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "capsulePulse",
    )
    val spread by attentionTransition.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 3600, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "capsuleSpread",
    )
    val sweepProgress by attentionTransition.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1650, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "capsuleSweepProgress",
    )

    Box(
        modifier = Modifier.fillMaxWidth(),
    ) {
        if (attentionEffect) {
            // 图片风格外层雾光：上下渐变色雾，不改原按钮配色。
            // Box(
            //     modifier = Modifier
            //         .matchParentSize()
            //         .graphicsLayer {
            //             scaleX = 1f + 0.05f * pulse
            //             scaleY = 1f + 0.16f * pulse
            //         }
            //         .drawWithCache {
            //             val corner = CornerRadius(size.height / 2f, size.height / 2f)
            //             val auraBrush = Brush.verticalGradient(
            //                 colors = listOf(
            //                     Color(0xFFE879F9).copy(alpha = 0.20f * pulse),
            //                     borderColor.copy(alpha = 0.10f * pulse),
            //                     Color(0xFF2DD4BF).copy(alpha = 0.18f * pulse),
            //                     Color.Transparent,
            //                 ),
            //                 startY = -size.height * 0.35f,
            //                 endY = size.height * 1.45f,
            //             )
            //             onDrawBehind {
            //                 drawRoundRect(
            //                     brush = auraBrush,
            //                     cornerRadius = corner,
            //                 )
            //             }
            //         }
            //         .blur(18.dp),
            // )



            // 真正波纹时序：第 1 层到 1/3 时第 2 层出现，到 2/3 时第 3 层出现，循环无停顿。
            // 通过 1/3 相位错开实现“连续发射”，任意时刻都保持三层在不同扩散阶段。
            repeat(3) { index ->
                val phase = ((spread - index / 3f + 1f) % 1f).coerceIn(0f, 1f)
                // 胶囊宽高比大，竖向补偿更高，避免看起来只有横向扩散。
                val waveScaleX = 1f + 0.008f + 0.034f * phase
                val waveScaleY = 1f + 0.036f + 0.185f * phase
                val fade = (1f - phase).coerceIn(0f, 1f)
                val waveAlpha = (fade * fade * (0.19f + 0.12f * pulse)).coerceIn(0f, 1f)
                val waveBlur = (2.6f + 2.6f * phase).dp
                Box(
                    modifier = Modifier
                        .matchParentSize()
                        .graphicsLayer {
                            scaleX = waveScaleX
                            scaleY = waveScaleY
                        }
                        .border(
                            BorderStroke(
                                (1.12f - 0.52f * phase).dp,
                                borderColor.copy(alpha = waveAlpha),
                            ),
                            RoundedCornerShape(999.dp),
                        )
                        .blur(waveBlur),
                )
            }
        }

        Box(
            modifier = Modifier
                .fillMaxWidth()
                .graphicsLayer {
                    if (isPressed) {
                        scaleX = 0.988f
                        scaleY = 0.988f
                    }
                }
                .clip(RoundedCornerShape(999.dp))
                .background(Brush.horizontalGradient(colors))
                .border(BorderStroke(1.1.dp, borderColor), RoundedCornerShape(999.dp))
                .clickable(
                    interactionSource = interactionSource,
                    indication = null,
                ) {
                    if (hapticOnClick) {
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    }
                    onClick()
                }
        ) {
            if (attentionEffect) {
                Box(
                    modifier = Modifier
                        .matchParentSize()
                        .clip(RoundedCornerShape(999.dp))
                        .drawWithCache {
                            val corner = CornerRadius(size.height / 2f, size.height / 2f)
                            val travel = -size.width * 1.8f + (size.width * 3.6f * sweepProgress)
                            val fillWashBrush = Brush.verticalGradient(
                                colors = listOf(
                                    Color.White.copy(alpha = 0.10f * pulse),
                                    Color.White.copy(alpha = 0.04f * pulse),
                                    Color.White.copy(alpha = 0.10f * pulse),
                                ),
                            )
                            val fillShimmerBrush = Brush.linearGradient(
                                colors = listOf(
                                    Color.Transparent,
                                    Color.White.copy(alpha = 0.14f * pulse),
                                    Color.White.copy(alpha = 0.28f * pulse),
                                    Color.White.copy(alpha = 0.14f * pulse),
                                    Color.Transparent,
                                ),
                                start = Offset(travel - size.width * 1.05f, -size.height * 0.2f),
                                end = Offset(travel + size.width * 1.05f, size.height * 1.2f),
                            )
                            onDrawBehind {
                                drawRoundRect(
                                    brush = fillWashBrush,
                                    cornerRadius = corner,
                                )
                                drawRoundRect(
                                    brush = fillShimmerBrush,
                                    cornerRadius = corner,
                                )
                            }
                        },
                )
            }

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                leading?.let {
                    Text(text = it, color = textColor, fontWeight = FontWeight.Bold)
                }
                Column(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(2.dp),
                ) {
                    Text(text = text, color = textColor, fontWeight = FontWeight.SemiBold)
                    subtitle?.let {
                        Text(
                            text = it,
                            color = Color.White.copy(alpha = 0.7f),
                            style = MaterialTheme.typography.labelSmall,
                        )
                    }
                }
                Text(
                    text = "›",
                    color = textColor.copy(alpha = 0.55f),
                    fontWeight = FontWeight.SemiBold
                )
            }
        }
//        Surface(
//            modifier = Modifier.fillMaxSize(),
//            color = Color.Transparent,
//            shape = RoundedCornerShape(999.dp),
//            border = BorderStroke(1.1.dp, borderColor),
//        ) {}
    }
}

@Composable
private fun DialogActionText(
    text: String,
    color: Color,
    bold: Boolean = false,
) {
    Text(
        text = text,
        modifier = Modifier.fillMaxWidth(),
        color = color,
        maxLines = 1,
        softWrap = false,
        overflow = TextOverflow.Ellipsis,
        textAlign = TextAlign.Center,
        style = MaterialTheme.typography.bodyMedium,
        fontWeight = if (bold) FontWeight.Bold else FontWeight.Medium,
    )
}

@Composable
private fun GachaResultOverlay(
    root: SpiritRoot,
    onConfirm: () -> Unit,
) {
    val rootColor = colorFromHex(root.colorHex)
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.92f)),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            modifier = Modifier.padding(horizontal = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text("检测到先天灵根", color = Color.Gray)
            Text(
                root.nameZh,
                color = rootColor,
                style = MaterialTheme.typography.displaySmall,
                fontWeight = FontWeight.Black
            )
            Text(root.descZh, color = Color.White.copy(alpha = 0.8f))
            Button(
                onClick = onConfirm,
                shape = RoundedCornerShape(999.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (root.isValid) rootColor else Color.White.copy(
                        alpha = 0.15f
                    )
                ),
            ) {
                Text(
                    text = if (root.isValid) stringResource(R.string.action_enter_path) else stringResource(
                        R.string.action_reincarnate
                    ),
                    color = if (root.isValid) Color.Black else Color.White,
                )
            }
        }
    }
}

@Composable
private fun BattleFullScreenOverlay(
    battle: BattleState,
    onAttack: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val latestIsPunch by rememberUpdatedState(battle.isPunch)
    val latestOnAttack by rememberUpdatedState(onAttack)
    val soundEffects = remember { BattleSoundEffects(context.applicationContext) }
    DisposableEffect(Unit) {
        onDispose { soundEffects.release() }
    }

    var hitScale by remember { mutableFloatStateOf(1f) }
    var impactScale by remember { mutableFloatStateOf(0.3f) }
    var impactOpacity by remember { mutableFloatStateOf(0f) }
    var shakeX by remember { mutableFloatStateOf(0f) }
    var shakeY by remember { mutableFloatStateOf(0f) }

    var rayAngle by remember { mutableFloatStateOf(0f) }
    var rayInnerScale by remember { mutableFloatStateOf(0f) }
    var rayOuterScale by remember { mutableFloatStateOf(0f) }
    var rayInnerOpacity by remember { mutableFloatStateOf(0f) }
    var rayOuterOpacity by remember { mutableFloatStateOf(0f) }
    val realm = CultivationCatalog.realms[min(
        battle.monster.realmIndex,
        CultivationCatalog.realms.lastIndex
    )]
    val realmColor = colorFromHex(realm.colorHex)
    val hpProgress = (battle.hp.toFloat() / battle.maxHp.toFloat()).coerceIn(0f, 1f)

    fun playPunchEffect() {
        scope.launch {
            impactScale = 0.3f
            impactOpacity = 1f

            impactScale = 1.1f
            impactOpacity = 0.9f
            delay(70)
            impactScale = 1.2f
            impactOpacity = 0.5f
            delay(60)
            impactScale = 1.3f
            impactOpacity = 0f

            val d = 6f
            shakeX = -d
            shakeY = d
            delay(20)
            shakeX = d
            shakeY = -d
            delay(20)
            shakeX = -d
            shakeY = -d
            delay(20)
            shakeX = 0f
            shakeY = 0f

            hitScale = 1.15f
            delay(150)
            hitScale = 1f
        }
    }

    fun playSlashEffect() {
        scope.launch {
            rayAngle = Random.nextFloat() * 360f
            rayInnerScale = 0f
            rayOuterScale = 0f
            rayInnerOpacity = 1f
            rayOuterOpacity = 0.8f

            rayInnerScale = 1f
            delay(40)
            rayOuterScale = 1.4f
            rayOuterOpacity = 0f
            delay(80)
            rayInnerOpacity = 0f

            hitScale = 1.15f
            delay(150)
            hitScale = 1f
        }
    }

    fun triggerAttack() {
        if (latestIsPunch) {
            soundEffects.playPunch()
            playPunchEffect()
        } else {
            soundEffects.playSlash()
            playSlashEffect()
        }
        latestOnAttack()
    }

    DisposableEffect(Unit) {
        val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        val accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (sensorManager == null || accelerometer == null) {
            onDispose { }
        } else {
            val shakeListener = object : SensorEventListener {
                private var lastShakeAtMs: Long = 0L

                override fun onSensorChanged(event: SensorEvent?) {
                    val values = event?.values ?: return
                    if (values.size < 3) return
                    val gX = values[0] / SensorManager.GRAVITY_EARTH
                    val gY = values[1] / SensorManager.GRAVITY_EARTH
                    val gZ = values[2] / SensorManager.GRAVITY_EARTH
                    val gForce = sqrt(gX * gX + gY * gY + gZ * gZ)
                    if (gForce < 2.15f) return
                    val now = SystemClock.elapsedRealtime()
                    if (now - lastShakeAtMs < 420L) return
                    lastShakeAtMs = now
                    scope.launch {
                        triggerAttack()
                    }
                }

                override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
            }
            sensorManager.registerListener(
                shakeListener,
                accelerometer,
                SensorManager.SENSOR_DELAY_GAME,
            )
            onDispose {
                sensorManager.unregisterListener(shakeListener)
            }
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.85f))
            .clickable {
                triggerAttack()
            },
    ) {
        Text(
            text = realm.nameZh,
            color = realmColor.copy(alpha = 0.85f),
            fontWeight = FontWeight.Bold,
            modifier = Modifier
                .align(Alignment.TopCenter)
                .statusBarsPadding()
                .padding(top = 40.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(Color.Black.copy(alpha = 0.4f))
                .padding(horizontal = 14.dp, vertical = 4.dp),
        )
        Column(
            modifier = Modifier
                .align(Alignment.Center)
                .padding(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Box(
                modifier = Modifier
                    .size(320.dp)
                    .graphicsLayer {
                        translationX = shakeX
                        translationY = shakeY
                    },
                contentAlignment = Alignment.Center,
            ) {
                AsyncImage(
                    model = "file:///android_asset/monster/${battle.monster.imageAssetName}",
                    contentDescription = battle.monster.nameZh,
                    modifier = Modifier
                        .size(240.dp)
                        .graphicsLayer {
                            scaleX = hitScale
                            scaleY = hitScale
                        },
                )
                if (battle.isPunch) {
                    Box(
                        modifier = Modifier
                            .size(120.dp * impactScale)
                            .clip(CircleShape)
                            .background(Color.White.copy(alpha = impactOpacity)),
                    )
                } else {
                    Box(
                        modifier = Modifier
                            .size(320.dp)
                            .graphicsLayer { rotationZ = rayAngle },
                    ) {
                        Box(
                            modifier = Modifier
                                .align(Alignment.Center)
                                .width((260f * rayInnerScale).dp)
                                .height(4.dp)
                                .clip(RoundedCornerShape(999.dp))
                                .background(
                                    Brush.horizontalGradient(
                                        listOf(
                                            Color.Transparent,
                                            Color.White.copy(alpha = rayInnerOpacity),
                                            Color.Transparent,
                                        ),
                                    ),
                                ),
                        )
                        Box(
                            modifier = Modifier
                                .align(Alignment.Center)
                                .width((320f * rayOuterScale).dp)
                                .height(16.dp)
                                .clip(RoundedCornerShape(999.dp))
                                .background(
                                    Brush.horizontalGradient(
                                        listOf(
                                            Color.Transparent,
                                            Color.White.copy(alpha = rayOuterOpacity * 0.5f),
                                            Color.Transparent,
                                        ),
                                    ),
                                ),
                        )
                    }
                }
            }
            Text(
                battle.monster.nameZh,
                color = realmColor,
                style = MaterialTheme.typography.titleLarge,
                fontWeight = FontWeight.Bold
            )
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp),
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(14.dp)
                        .clip(RoundedCornerShape(999.dp))
                        .background(Color.White.copy(alpha = 0.15f)),
                )
                Box(
                    modifier = Modifier
                        .fillMaxWidth(hpProgress)
                        .height(14.dp)
                        .clip(RoundedCornerShape(999.dp))
                        .background(Color(0xFFEF4444)),
                )
                Text(
                    text = "HP: ${battle.hp}/${battle.maxHp}",
                    color = Color.White.copy(alpha = 0.9f),
                    style = MaterialTheme.typography.labelMedium,
                    modifier = Modifier.align(Alignment.Center),
                )
            }
            Text(
                text = if (battle.isPunch) "点击屏幕或摇一摇挥拳!" else "点击屏幕或摇一摇挥剑!",
                color = Color.White,
                textAlign = TextAlign.Center,
            )
        }
    }
}

private class BattleSoundEffects(context: Context) {
    private val soundPool = SoundPool.Builder()
        .setMaxStreams(2)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .build()
    private val punchId = soundPool.load(context, R.raw.punch, 1)
    private val slashId = soundPool.load(context, R.raw.slash, 1)

    fun playPunch() {
        soundPool.play(punchId, 1f, 1f, 1, 0, 1f)
    }

    fun playSlash() {
        soundPool.play(slashId, 1f, 1f, 1, 0, 1f)
    }

    fun release() {
        soundPool.release()
    }
}

private class BackgroundMusicController(private val context: Context) {
    private var mediaPlayer: MediaPlayer? = null
    private var isEnabled: Boolean = false

    fun setEnabled(enabled: Boolean) {
        isEnabled = enabled
        if (enabled) {
            ensurePlayer()
            onForeground()
        } else {
            onBackground()
        }
    }

    fun onForeground() {
        if (!isEnabled) return
        ensurePlayer()
        mediaPlayer?.start()
    }

    fun onBackground() {
        mediaPlayer?.pause()
    }

    private fun ensurePlayer() {
        if (mediaPlayer == null) {
            mediaPlayer = MediaPlayer.create(context, R.raw.background).apply {
                isLooping = true
                setVolume(0.65f, 0.65f)
            }
        }
    }

    fun release() {
        mediaPlayer?.release()
        mediaPlayer = null
    }
}

@Composable
private fun ShareSnapshotContent(
    uiState: PhoneUiState,
    dailyCompleted: Int,
    dailyTotal: Int,
    stepsOpportunity: Int,
    mindfulOpportunity: Int,
    caloriesOpportunity: Int,
    sleepOpportunity: Int,
    videoFirstFrame: Bitmap?,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(Color(0xFF0D1011)),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(modifier = Modifier.fillMaxWidth()) {
            HeroHeader(
                progress = uiState.progress,
                membershipUnlocked = uiState.membershipUnlocked,
                onOpenMembership = {},
                onToggleMusic = {},
                onShare = {},
                isSoundOn = false,
                nickname = uiState.nickname,
                avatarUri = uiState.avatarUri,
                onAvatarClick = {},
                onEditNickname = {},
                onReplaySuccess = {},
                onReplayFailure = {},
                showTopActions = false,
                showReplayEntry = false,
                shareVideoFrame = videoFirstFrame,
            )
            RealmStatusCard(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .offset(y = 186.dp),
                uiState = uiState,
                onStartGacha = {},
                onRunTask = {},
                onOpenTribulation = {},
            )
        }
        Spacer(Modifier.height(176.dp))
        TribulationSummaryCard(uiState = uiState)
        DailyOpportunityCard(
            dailyCompleted = dailyCompleted,
            dailyTotal = dailyTotal,
            includeMindfulness = uiState.healthSnapshot.mindfulMinutes != null,
        )
        HealthTilesCard(
            uiState = uiState,
            stepsOpportunity = stepsOpportunity,
            mindfulOpportunity = mindfulOpportunity,
            caloriesOpportunity = caloriesOpportunity,
            sleepOpportunity = sleepOpportunity,
            onRequestHealth = {},
        )
        Spacer(Modifier.height(20.dp))
    }
}

private data class ShareHomeImageResult(
    val success: Boolean,
    val errorMessage: String? = null,
)

private suspend fun shareHomeImage(
    context: Context,
    sourceView: android.view.View,
    uiState: PhoneUiState,
    dailyCompleted: Int,
    dailyTotal: Int,
    stepsOpportunity: Int,
    mindfulOpportunity: Int,
    caloriesOpportunity: Int,
    sleepOpportunity: Int,
): ShareHomeImageResult {
    return runCatching {
        val width =
            sourceView.width.takeIf { it > 0 } ?: sourceView.rootView.width.takeIf { it > 0 }
            ?: context.resources.displayMetrics.widthPixels
        val videoFirstFrame = toSoftwareBitmap(loadRealmVideoFirstFrame(context, uiState.progress.realmID))
        val activity =
            context as? Activity ?: throw IllegalStateException("分享必须在 Activity 上下文中执行")
        val decor = activity.window.decorView as? ViewGroup
            ?: throw IllegalStateException("无法获取 decor 容器")
        val shareHost =
            FrameLayout(context).apply {
                alpha = 0f
                isClickable = false
                layoutParams = ViewGroup.LayoutParams(width, ViewGroup.LayoutParams.WRAP_CONTENT)
            }
        val shareView = ComposeView(context)
        shareHost.addView(
            shareView,
            FrameLayout.LayoutParams(width, ViewGroup.LayoutParams.WRAP_CONTENT),
        )
        decor.addView(shareHost)
        try {
            shareView.setContent {
                MaterialTheme {
                    ShareSnapshotContent(
                        uiState = uiState,
                        dailyCompleted = dailyCompleted,
                        dailyTotal = dailyTotal,
                        stepsOpportunity = stepsOpportunity,
                        mindfulOpportunity = mindfulOpportunity,
                        caloriesOpportunity = caloriesOpportunity,
                        sleepOpportunity = sleepOpportunity,
                        videoFirstFrame = videoFirstFrame,
                    )
                }
            }
            suspendCancellableCoroutine { cont ->
                shareView.post {
                    if (cont.isActive) cont.resume(Unit)
                }
            }
            val widthSpec = android.view.View.MeasureSpec.makeMeasureSpec(
                width,
                android.view.View.MeasureSpec.EXACTLY
            )
            val heightSpec = android.view.View.MeasureSpec.makeMeasureSpec(
                0,
                android.view.View.MeasureSpec.UNSPECIFIED
            )
            var measuredHeight = 0
            for (attempt in 0 until 6) {
                shareView.measure(widthSpec, heightSpec)
                measuredHeight = shareView.measuredHeight
                if (measuredHeight > 0) break
                suspendCancellableCoroutine { cont ->
                    shareView.post {
                        if (cont.isActive) cont.resume(Unit)
                    }
                }
            }
            if (measuredHeight <= 0) throw IllegalStateException("分享长图布局高度无效")
            shareView.layout(0, 0, shareView.measuredWidth, measuredHeight)
            val bitmap = shareView.drawToBitmap(config = Bitmap.Config.ARGB_8888)

            val shareDir = File(context.cacheDir, "share")
            if (!shareDir.exists()) {
                shareDir.mkdirs()
            }
            val fileName =
                "home-${SimpleDateFormat("yyyyMMdd-HHmmss", Locale.US).format(Date())}.png"
            val outputFile = File(shareDir, fileName)
            FileOutputStream(outputFile).use { stream ->
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
            }
            val imageUri: Uri = FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                outputFile,
            )

            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, imageUri)
                putExtra(Intent.EXTRA_TEXT, "腕上修仙")
                clipData = ClipData.newUri(context.contentResolver, "home-share", imageUri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val resolved = context.packageManager.queryIntentActivities(
                sendIntent,
                PackageManager.MATCH_DEFAULT_ONLY
            )
            resolved.forEach { info ->
                context.grantUriPermission(
                    info.activityInfo.packageName,
                    imageUri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
            }
            val chooser = Intent.createChooser(sendIntent, "分享")
            context.startActivity(chooser)
        } finally {
            decor.removeView(shareHost)
        }
        ShareHomeImageResult(success = true)
    }.onFailure { error ->
        Log.e("ShareHomeImage", "share failed", error)
    }.getOrElse {
        ShareHomeImageResult(
            success = false,
            errorMessage = it.message ?: it.javaClass.simpleName,
        )
    }
}

private fun loadRealmVideoFirstFrame(context: Context, realmId: String): Bitmap? {
    val rawName = if (realmId == "void") "realm_void" else realmId
    val rawId =
        context.resources.getIdentifier(rawName, "raw", context.packageName)
            .takeIf { it != 0 }
            ?: context.resources.getIdentifier("scanning", "raw", context.packageName)
                .takeIf { it != 0 }
            ?: return null

    val retriever = MediaMetadataRetriever()
    return runCatching {
        context.resources.openRawResourceFd(rawId).use { afd ->
            retriever.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            retriever.getFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
        }
    }.getOrNull().also {
        runCatching { retriever.release() }
    }?.let(::toSoftwareBitmap)
}

private fun toSoftwareBitmap(source: Bitmap?): Bitmap? {
    source ?: return null
    val cfg = source.config
    if (cfg != Bitmap.Config.HARDWARE && cfg != null) return source
    return runCatching { source.copy(Bitmap.Config.ARGB_8888, false) }.getOrNull() ?: source
}

private fun colorFromHex(hex: String): Color {
    val safe = hex.removePrefix("#")
    val value = safe.toLongOrNull(16) ?: 0xFFFFFF
    val r = ((value shr 16) and 0xFF).toInt()
    val g = ((value shr 8) and 0xFF).toInt()
    val b = (value and 0xFF).toInt()
    return Color(r, g, b)
}

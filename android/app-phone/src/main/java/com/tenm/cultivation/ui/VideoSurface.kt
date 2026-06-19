package com.tenm.cultivation.ui

import android.net.Uri
import android.util.Log
import android.view.View
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView

private const val REPLAY_DEBUG_TAG = "ReplayDebug"

@Composable
fun FullScreenVideoSurface(
    resId: Int,
    loop: Boolean,
    onFinished: (() -> Unit)? = null,
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val videoUri = remember(resId) {
        Uri.parse("android.resource://${context.packageName}/$resId")
    }
    val player = remember(resId) {
        ExoPlayer.Builder(context).build().apply {
            setMediaItem(MediaItem.fromUri(videoUri))
            repeatMode = if (loop) Player.REPEAT_MODE_ONE else Player.REPEAT_MODE_OFF
            prepare()
            playWhenReady = true
        }
    }

    LaunchedEffect(loop) {
        if (loop) player.playWhenReady = true
    }

    DisposableEffect(player, loop, onFinished) {
        val listener = object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                if (!loop && playbackState == Player.STATE_ENDED) {
                    onFinished?.invoke()
                } else if (loop && playbackState == Player.STATE_ENDED) {
                    player.seekToDefaultPosition()
                    player.playWhenReady = true
                    player.play()
                }
            }
        }
        player.addListener(listener)
        onDispose {
            player.removeListener(listener)
            player.release()
        }
    }
    DisposableEffect(player, lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> {
                    if (player.playbackState == Player.STATE_ENDED) {
                        player.seekToDefaultPosition()
                    }
                    if (player.playbackState == Player.STATE_IDLE) {
                        player.prepare()
                    }
                    player.playWhenReady = true
                    player.play()
                }
                Lifecycle.Event.ON_STOP -> {
                    player.pause()
                }
                else -> Unit
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose {
            lifecycleOwner.lifecycle.removeObserver(observer)
        }
    }

    AndroidView(
        modifier = Modifier.fillMaxSize(),
        factory = { viewContext ->
            PlayerView(viewContext).apply {
                useController = false
                controllerAutoShow = false
                resizeMode = AspectRatioFrameLayout.RESIZE_MODE_ZOOM
                setKeepContentOnPlayerReset(true)
                this.player = player
                setOnTouchListener { _, _ -> true }
                setShutterBackgroundColor(android.graphics.Color.TRANSPARENT)
            }
        },
        update = { view ->
            view.player = player
            view.useController = false
            view.controllerAutoShow = false
            view.setKeepContentOnPlayerReset(true)
            view.setOnTouchListener { _, _ -> true }
            if (!player.playWhenReady) {
                player.playWhenReady = true
            }
        },
    )
}

@Composable
fun RealmHeroVideoSurface(
    realmId: String,
    replayTransitionName: String? = null,
    replayTriggerKey: Long = 0L,
    onReplayFinished: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    var previousRealmId by remember { mutableStateOf(realmId) }
    val basePlayer = remember {
        ExoPlayer.Builder(context).build().apply {
            volume = 0f
            playWhenReady = true
        }
    }
    val replayPlayer = remember {
        ExoPlayer.Builder(context).build().apply {
            volume = 0f
            repeatMode = Player.REPEAT_MODE_OFF
            playWhenReady = true
        }
    }
    var replayHasStarted by remember { mutableStateOf(false) }
    val replayActive by rememberUpdatedState(!replayTransitionName.isNullOrBlank())
    val replayVisible = !replayTransitionName.isNullOrBlank()
    val onReplayFinishedState by rememberUpdatedState(onReplayFinished)

    LaunchedEffect(realmId) {
        val mediaNames = buildRealmMediaSequence(previousRealmId, realmId)
        val mediaItems = mediaNames.mapNotNull { name ->
            val id = context.resources.getIdentifier(name, "raw", context.packageName)
            if (id == 0) null else MediaItem.fromUri(Uri.parse("android.resource://${context.packageName}/$id"))
        }
        val fallbackId = context.resources.getIdentifier("scanning", "raw", context.packageName)
        if (mediaItems.isEmpty() && fallbackId != 0) {
            basePlayer.setMediaItem(MediaItem.fromUri(Uri.parse("android.resource://${context.packageName}/$fallbackId")))
            basePlayer.repeatMode = Player.REPEAT_MODE_ONE
        } else {
            basePlayer.setMediaItems(mediaItems)
            basePlayer.repeatMode = Player.REPEAT_MODE_OFF
        }
        basePlayer.seekToDefaultPosition()
        basePlayer.prepare()
        basePlayer.playWhenReady = true
        basePlayer.play()
        previousRealmId = realmId
    }

    // 叠加层 B：仅在重温境界突破时显示，播完自动隐藏，底层 A 恢复显示。
    LaunchedEffect(replayTransitionName, replayTriggerKey) {
        Log.d(
            REPLAY_DEBUG_TAG,
            "replay effect enter name=$replayTransitionName key=$replayTriggerKey visible=$replayVisible",
        )
        if (replayTransitionName.isNullOrBlank()) {
            Log.d(REPLAY_DEBUG_TAG, "replay cleared -> stop replayPlayer and resume basePlayer")
            replayHasStarted = false
            replayPlayer.stop()
            replayPlayer.clearMediaItems()
            basePlayer.playWhenReady = true
            basePlayer.play()
            return@LaunchedEffect
        }
        val transitionId = context.resources.getIdentifier(replayTransitionName, "raw", context.packageName)
        Log.d(REPLAY_DEBUG_TAG, "resolved replay resource name=$replayTransitionName id=$transitionId")
        if (transitionId == 0) {
            Log.e(REPLAY_DEBUG_TAG, "missing replay resource for name=$replayTransitionName")
            onReplayFinished?.invoke()
            return@LaunchedEffect
        }
        basePlayer.pause()
        replayHasStarted = false
        replayPlayer.setMediaItem(
            MediaItem.fromUri(Uri.parse("android.resource://${context.packageName}/$transitionId")),
        )
        replayPlayer.seekToDefaultPosition()
        replayPlayer.prepare()
        replayPlayer.playWhenReady = true
        replayPlayer.play()
        Log.d(REPLAY_DEBUG_TAG, "replay start requested for id=$transitionId")
    }

    DisposableEffect(basePlayer, replayPlayer) {
        val baseListener = object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                Log.d(
                    REPLAY_DEBUG_TAG,
                    "base state=${stateName(playbackState)} replayActive=$replayActive items=${basePlayer.mediaItemCount}",
                )
                if (!replayActive && playbackState == Player.STATE_ENDED) {
                    val lastIndex = (basePlayer.mediaItemCount - 1).coerceAtLeast(0)
                    basePlayer.repeatMode = Player.REPEAT_MODE_ONE
                    basePlayer.seekTo(lastIndex, 0L)
                    basePlayer.playWhenReady = true
                    basePlayer.play()
                }
            }
        }
        val replayListener = object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) {
                if (replayActive && isPlaying) {
                    replayHasStarted = true
                    Log.d(REPLAY_DEBUG_TAG, "replay is playing -> started=true")
                }
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                Log.d(
                    REPLAY_DEBUG_TAG,
                    "replay state=${stateName(playbackState)} active=$replayActive pos=${replayPlayer.currentPosition} dur=${replayPlayer.duration}",
                )
                if (replayActive && playbackState == Player.STATE_ENDED) {
                    if (replayHasStarted) {
                        Log.d(REPLAY_DEBUG_TAG, "replay ended after started -> notify UI")
                        replayHasStarted = false
                        onReplayFinishedState?.invoke()
                    } else {
                        Log.w(REPLAY_DEBUG_TAG, "ignore ended before actual playback start")
                    }
                }
            }

            override fun onPlayerError(error: androidx.media3.common.PlaybackException) {
                Log.e(REPLAY_DEBUG_TAG, "replay player error", error)
            }
        }
        basePlayer.addListener(baseListener)
        replayPlayer.addListener(replayListener)
        onDispose {
            basePlayer.removeListener(baseListener)
            replayPlayer.removeListener(replayListener)
            replayPlayer.release()
            basePlayer.release()
        }
    }
    DisposableEffect(basePlayer, replayPlayer, replayTransitionName, lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> {
                    if (basePlayer.mediaItemCount == 0) {
                        val fallbackId = context.resources.getIdentifier("scanning", "raw", context.packageName)
                        if (fallbackId != 0) {
                            basePlayer.setMediaItem(
                                MediaItem.fromUri(
                                    Uri.parse("android.resource://${context.packageName}/$fallbackId"),
                                ),
                            )
                            basePlayer.repeatMode = Player.REPEAT_MODE_ONE
                            basePlayer.prepare()
                        }
                    }
                    if (basePlayer.playbackState == Player.STATE_ENDED) {
                        val lastIndex = (basePlayer.mediaItemCount - 1).coerceAtLeast(0)
                        basePlayer.seekTo(lastIndex, 0L)
                    }
                    if (basePlayer.playbackState == Player.STATE_IDLE) {
                        basePlayer.prepare()
                    }
                    if (replayTransitionName.isNullOrBlank()) {
                        basePlayer.playWhenReady = true
                        basePlayer.play()
                    } else {
                        if (replayPlayer.playbackState == Player.STATE_ENDED) {
                            replayPlayer.seekToDefaultPosition()
                        }
                        if (replayPlayer.playbackState == Player.STATE_IDLE) {
                            replayPlayer.prepare()
                        }
                        replayPlayer.playWhenReady = true
                        replayPlayer.play()
                    }
                }
                Lifecycle.Event.ON_STOP -> {
                    basePlayer.pause()
                    replayPlayer.pause()
                }
                else -> Unit
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose {
            lifecycleOwner.lifecycle.removeObserver(observer)
        }
    }

    Box(modifier = modifier.fillMaxSize()) {
        AndroidView(
            modifier = Modifier.fillMaxSize(),
            factory = { viewContext ->
                PlayerView(viewContext).apply {
                    useController = false
                    controllerAutoShow = false
                    resizeMode = AspectRatioFrameLayout.RESIZE_MODE_ZOOM
                    setKeepContentOnPlayerReset(true)
                    this.player = basePlayer
                    setOnTouchListener { _, _ -> true }
                    setShutterBackgroundColor(android.graphics.Color.TRANSPARENT)
                }
            },
            update = { view ->
                view.player = basePlayer
                view.useController = false
                view.controllerAutoShow = false
                view.setKeepContentOnPlayerReset(true)
                view.setOnTouchListener { _, _ -> true }
            },
        )
        AndroidView(
            modifier = Modifier.fillMaxSize(),
            factory = { viewContext ->
                PlayerView(viewContext).apply {
                    useController = false
                    controllerAutoShow = false
                    resizeMode = AspectRatioFrameLayout.RESIZE_MODE_ZOOM
                    setKeepContentOnPlayerReset(true)
                    if (replayVisible) {
                        this.player = replayPlayer
                        visibility = View.VISIBLE
                    } else {
                        this.player = null
                        visibility = View.GONE
                    }
                    setOnTouchListener { _, _ -> replayVisible }
                    setShutterBackgroundColor(android.graphics.Color.TRANSPARENT)
                }
            },
            update = { view ->
                view.useController = false
                view.controllerAutoShow = false
                view.setKeepContentOnPlayerReset(true)
                if (replayVisible) {
                    view.visibility = View.VISIBLE
                    if (view.player !== replayPlayer) {
                        view.player = replayPlayer
                    }
                    view.setOnTouchListener { _, _ -> true }
                } else {
                    view.player = null
                    view.visibility = View.GONE
                    view.setOnTouchListener { _, _ -> false }
                }
            },
        )
    }
}

private fun buildRealmMediaSequence(previousRealmId: String, currentRealmId: String): List<String> {
    val order = listOf("qi", "foundation", "core", "nascent", "deity", "void", "merge", "ascend", "tribulation")
    fun loopVideoName(realmId: String): String = if (realmId == "void") "realm_void" else realmId
    val oldIndex = order.indexOf(previousRealmId)
    val newIndex = order.indexOf(currentRealmId)
    if (oldIndex < 0 || newIndex < 0 || newIndex <= oldIndex) {
        return listOf(loopVideoName(currentRealmId))
    }
    val transitions = (oldIndex until newIndex).map { idx -> "${order[idx]}_${order[idx + 1]}" }
    return transitions + loopVideoName(currentRealmId)
}

private fun stateName(state: Int): String {
    return when (state) {
        Player.STATE_IDLE -> "IDLE"
        Player.STATE_BUFFERING -> "BUFFERING"
        Player.STATE_READY -> "READY"
        Player.STATE_ENDED -> "ENDED"
        else -> "UNKNOWN($state)"
    }
}


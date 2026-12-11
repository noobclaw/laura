package com.laura.spindle

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaDataSource
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow

data class Deck(val song: Song = Demo.shelf.songs.first(), val playing: Boolean = false, val position: Int = 0,
    val duration: Int = song.duration, val queue: List<String> = emptyList(), val order: Order = Order.LIST,
    val timer: Int = 0, val loading: Boolean = false)

class Transport(private val app: SpindleApp) {
    val state = MutableStateFlow(Deck())
    val queue = PlayQueue()
    fun play(songs: List<Song>, song: Song) {
        queue.select(songs.map { it.id }, song.id)
        command("select")
    }
    fun command(action: String, value: Int = 0) {
        app.startForegroundService(Intent(app, PlaybackService::class.java).setAction(action).putExtra("value", value))
    }
    fun move(index: Int, offset: Int) {
        if (queue.current == null) {
            val songs = app.library.shelf.value.songs
            songs.firstOrNull()?.let { queue.select(songs.map { track -> track.id }, it.id) }
        }
        queue.move(index, offset)
        state.value = state.value.copy(queue = queue.ids)
    }
}

class PlaybackService : Service() {
    private val app get() = application as SpindleApp
    private val deck get() = app.transport.state
    private val queue get() = app.transport.queue
    private val audio by lazy { requireNotNull(getSystemService(AudioManager::class.java)) }
    private val notifications by lazy { requireNotNull(getSystemService(NotificationManager::class.java)) }
    private val attrs = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private lateinit var session: MediaSession
    private var player: MediaPlayer? = null
    private var remote: MediaDataSource? = null
    private var loadJob: Job? = null
    private var inForeground = false
    private var prepared = false
    private var wanted = false
    private var resumeOnGain = false
    private var duck = 1f
    private var deadline = 0L
    private var lastMotion = 0L
    private var retries = 0
    private var network = false
    private var targetPosition = 0
    private var focused = false
    private val focus by lazy {
        AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN).setAudioAttributes(attrs)
            .setOnAudioFocusChangeListener { change ->
                when (change) {
                    AudioManager.AUDIOFOCUS_GAIN -> {
                        duck = 1f
                        if (resumeOnGain) { resumeOnGain = false; startAudio() }
                        volume()
                    }
                    AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                        resumeOnGain = wanted || resumeOnGain
                        pause(keepFocus = true)
                    }
                    AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> { duck = 0.22f; volume() }
                    AudioManager.AUDIOFOCUS_LOSS -> pause()
                }
            }.build()
    }
    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) { if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) pause() }
    }
    override fun onCreate() {
        super.onCreate()
        notifications.createNotificationChannel(NotificationChannel("music", "SPINDLE", NotificationManager.IMPORTANCE_LOW))
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(noisy, filter, RECEIVER_EXPORTED) else registerReceiver(noisy, filter)
        session = MediaSession(this, "Spindle").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() { app.transport.command("play") }
                override fun onPause() = pause()
                override fun onSkipToNext() = app.transport.command("next")
                override fun onSkipToPrevious() = app.transport.command("previous")
                override fun onSeekTo(pos: Long) = seek(pos.toInt())
                override fun onStop() { pause(); stopSelf() }
            })
            isActive = true
        }
        scope.launch { while (isActive) { delay(300); tick() } }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(33, notification())
        inForeground = true
        if (queue.current == null) {
            val songs = app.library.shelf.value.songs
            songs.firstOrNull()?.let { queue.select(songs.map { s -> s.id }, it.id) }
        }
        val value = intent?.getIntExtra("value", 0) ?: 0
        when (intent?.action) {
            "select" -> load(0, true)
            "play" -> startAudio()
            "toggle" -> if (wanted) pause() else startAudio()
            "pause" -> pause()
            "next" -> step(1)
            "previous" -> step(-1)
            "seek" -> seek(value)
            "order" -> {
                queue.order = Order.entries[(queue.order.ordinal + 1) % Order.entries.size]
                deck.value = deck.value.copy(order = queue.order)
            }
            "sleep" -> if (app.billing.state.value.pro && value in listOf(-1, 0, 15, 30, 45, 60)) {
                deadline = if (value > 0) SystemClock.elapsedRealtime() + value * 60000L else 0L
                deck.value = deck.value.copy(timer = value)
                volume()
            }
        }
        if (!wanted && !resumeOnGain) detachForeground()
        return START_NOT_STICKY
    }
    private fun startAudio() {
        if (!focused) focused = audio.requestAudioFocus(focus) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        if (!focused) { pause(); return }
        wanted = true
        lastMotion = SystemClock.elapsedRealtime()
        if (player == null) { load(deck.value.position, false); return }
        if (prepared) {
            volume()
            player?.start()
            deck.value = deck.value.copy(playing = true, loading = false)
            publish()
        }
    }
    private fun pause(keepFocus: Boolean = false) {
        wanted = false
        if (prepared && player?.isPlaying == true) player?.pause()
        if (!keepFocus) {
            resumeOnGain = false
            if (focused) audio.abandonAudioFocusRequest(focus)
            focused = false
            duck = 1f
        }
        deck.value = deck.value.copy(playing = false, loading = false)
        publish()
        if (!keepFocus) detachForeground()
    }
    private fun releasePlayer() {
        loadJob?.cancel()
        prepared = false
        val old = player
        player = null
        old?.release()
        remote?.close()
        remote = null
    }
    private fun load(position: Int, fresh: Boolean) {
        val song = app.library.shelf.value.songs.firstOrNull { it.id == queue.current }
        if (song == null) { pause(); return }
        if (fresh) retries = 0
        releasePlayer()
        wanted = true
        targetPosition = position
        lastMotion = SystemClock.elapsedRealtime()
        network = false
        deck.value = deck.value.copy(song = song, position = position, duration = song.duration,
            queue = queue.ids, order = queue.order, loading = true, playing = false)
        publish()
        val mp = MediaPlayer()
        player = mp
        loadJob = scope.launch {
            try {
                val source = app.library.shelf.value.sources.first { it.id == song.source }
                val local = withContext(Dispatchers.IO) { app.library.local(song) }
                network = local == null && !source.folder
                mp.setAudioAttributes(attrs)
                mp.setWakeMode(this@PlaybackService, PowerManager.PARTIAL_WAKE_LOCK)
                when {
                    local != null -> mp.setDataSource(local.absolutePath)
                    source.folder -> mp.setDataSource(this@PlaybackService, Uri.parse(song.location))
                    else -> {
                        val data = app.library.dav(source).media(song)
                        remote = data
                        mp.setDataSource(data)
                    }
                }
                mp.setOnPreparedListener {
                    if (player === it) {
                        prepared = true
                        deck.value = deck.value.copy(duration = it.duration.coerceAtLeast(0), loading = false)
                        if (targetPosition > 0) seek(targetPosition)
                        if (wanted) startAudio()
                    }
                }
                mp.setOnCompletionListener {
                    if (player === it) {
                        if (deck.value.timer == -1) { cancelTimer(); pause(); seek(0) }
                        else if (wanted) { queue.advance(); load(0, true) }
                    }
                }
                mp.setOnErrorListener { failed, _, _ ->
                    if (player === failed) {
                        prepared = false
                        scope.launch { yield(); if (player === failed) recover() }
                    }
                    true
                }
                mp.prepareAsync()
            } catch (e: CancellationException) { throw e }
            catch (_: Exception) { if (player === mp) recover() }
        }
    }
    private fun recover() {
        val pos = deck.value.position
        if (network && wanted && retries++ < 3) {
            load(pos, false)
        } else {
            releasePlayer()
            app.library.notice.value = "play_error"
            pause()
        }
    }
    private fun seek(ms: Int) {
        targetPosition = ms.coerceIn(0, deck.value.duration.coerceAtLeast(0))
        if (prepared) player?.seekTo(targetPosition.toLong(), MediaPlayer.SEEK_CLOSEST)
        deck.value = deck.value.copy(position = targetPosition)
        lastMotion = SystemClock.elapsedRealtime()
        publish()
    }
    private fun step(direction: Int) {
        queue.advance(direction, automatic = false)
        load(0, true)
    }
    private fun cancelTimer() { deadline = 0; deck.value = deck.value.copy(timer = 0); volume() }
    private fun volume() {
        if (!prepared) return
        val remaining = when {
            deadline > 0 -> deadline - SystemClock.elapsedRealtime()
            deck.value.timer == -1 && deck.value.duration > 0 -> (deck.value.duration - deck.value.position).toLong()
            else -> 10000L
        }
        val level = duck * (remaining / 10000f).coerceIn(0f, 1f)
        player?.setVolume(level, level)
    }
    private fun tick() {
        val now = SystemClock.elapsedRealtime()
        if (deadline > 0 && now >= deadline) { pause(); cancelTimer(); return }
        if (!wanted) return
        if (prepared) {
            val pos = player?.currentPosition ?: 0
            if (pos != deck.value.position) lastMotion = now
            deck.value = deck.value.copy(position = pos)
            volume()
        }
        if (network && now - lastMotion > 8000) recover()
    }
    private fun actionIntent(action: String) = PendingIntent.getForegroundService(this, action.hashCode(),
        Intent(this, PlaybackService::class.java).setAction(action), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    private fun notification(): Notification {
        val d = deck.value
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE)
        return Notification.Builder(this, "music").setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(d.song.title).setContentText(d.song.artist).setContentIntent(open).setOnlyAlertOnce(true)
            .setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken).setShowActionsInCompactView(0, 1, 2))
            .addAction(android.R.drawable.ic_media_previous, "◀", actionIntent("previous"))
            .addAction(if (d.playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
                "Ⅱ / ▶", actionIntent("toggle"))
            .addAction(android.R.drawable.ic_media_next, "▶", actionIntent("next")).build()
    }
    private fun detachForeground() {
        if (inForeground) {
            stopForeground(STOP_FOREGROUND_DETACH)
            inForeground = false
        }
    }

    private fun publish() {
        val d = deck.value
        session.setMetadata(MediaMetadata.Builder().putString(MediaMetadata.METADATA_KEY_TITLE, d.song.title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, d.song.artist)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, d.duration.toLong()).build())
        val actions = PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_SEEK_TO or PlaybackState.ACTION_SKIP_TO_NEXT or PlaybackState.ACTION_SKIP_TO_PREVIOUS
        session.setPlaybackState(PlaybackState.Builder().setActions(actions)
            .setState(if (d.playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                d.position.toLong(), if (d.playing) 1f else 0f).build())
        if (inForeground) startForeground(33, notification())
    }
    override fun onDestroy() {
        scope.cancel()
        releasePlayer()
        if (focused) audio.abandonAudioFocusRequest(focus)
        unregisterReceiver(noisy)
        session.release()
        deck.value = deck.value.copy(playing = false, loading = false, timer = 0)
        super.onDestroy()
    }
    override fun onBind(intent: Intent?): IBinder? = null
}

package com.noobclaw.groovelens

import android.annotation.SuppressLint
import android.content.Context
import android.media.*
import android.net.Uri
import java.io.*
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.concurrent.thread
import kotlin.math.*


private const val MAX_FRAMES = RATE * 600
enum class Mix { Original, Backing, Drums }

fun writePcm(file: File, pcm: ShortArray) {
    file.outputStream().buffered().use { out ->
        val buf = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
        var offset = 0
        while (offset < pcm.size) {
            val n = min(buf.capacity()/2, pcm.size-offset)
            buf.asShortBuffer().put(pcm, offset, n)
            out.write(buf.array(),0,n*2)
            offset += n
        }
    }
}

fun readPcm(file: File): ShortArray {
    require(file.length() in 2L..MAX_FRAMES*2L)
    val result = ShortArray((file.length()/2).toInt())
    DataInputStream(file.inputStream().buffered()).use { stream ->
        val bytes = ByteArray(8192)
        var offset = 0
        while (offset < result.size) {
            val n = min(bytes.size/2, result.size-offset)
            stream.readFully(bytes,0,n*2)
            ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(result,offset,n)
            offset += n
        }
    }
    return result
}

object NativeAudio {
    /** Decode the first audio stream, downmix and resample across codec buffer boundaries. */
    fun decode(context: Context, uri: Uri, dest: File) {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(context,uri,null)
            val stream = (0 until extractor.trackCount).first { extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true }
            extractor.selectTrack(stream)
            val format = extractor.getTrackFormat(stream)
            val codec = MediaCodec.createDecoderByType(requireNotNull(format.getString(MediaFormat.KEY_MIME)))
            try {
                codec.configure(format,null,null,0)
                codec.start()
                val info = MediaCodec.BufferInfo()
                var inputEnd = false
                var rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                var channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                var encoding = AudioFormat.ENCODING_PCM_16BIT
                var source = 0L
                var next = 0.0
                var previous = 0.0
                var written = 0
                dest.outputStream().buffered().use { output ->
                    while (true) {
                        if (!inputEnd) {
                            val i = codec.dequeueInputBuffer(10000)
                            if (i >= 0) {
                                val buf = requireNotNull(codec.getInputBuffer(i))
                                val size = extractor.readSampleData(buf,0)
                                inputEnd = size < 0
                                codec.queueInputBuffer(i,0,max(0,size),if (inputEnd) 0 else extractor.sampleTime,
                                    if (inputEnd) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                                if (!inputEnd) extractor.advance()
                            }
                        }
                        val idx = codec.dequeueOutputBuffer(info,10000)
                        if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                            val outputFormat = codec.outputFormat
                            rate = outputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                            channels = outputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                            if (outputFormat.containsKey(MediaFormat.KEY_PCM_ENCODING)) encoding = outputFormat.getInteger(MediaFormat.KEY_PCM_ENCODING)
                            require(encoding == AudioFormat.ENCODING_PCM_16BIT || encoding == AudioFormat.ENCODING_PCM_FLOAT)
                        }
                        if (idx < 0) continue
                        val buf = requireNotNull(codec.getOutputBuffer(idx)).order(ByteOrder.nativeOrder())
                        buf.position(info.offset); buf.limit(info.offset+info.size)
                        val bytes = if (encoding == AudioFormat.ENCODING_PCM_FLOAT) 4 else 2
                        while (buf.remaining() >= channels * bytes) {
                            var sample = 0.0
                            repeat(channels) { sample += if (bytes == 4) buf.float * 32767.0 else buf.short.toDouble() }
                            sample /= channels
                            while (next <= source) {
                                require(++written <= MAX_FRAMES) { "duration" }
                                val value = (sample + (previous - sample) * (source - next)).roundToInt().coerceIn(-32768,32767)
                                output.write(value and 255); output.write(value shr 8 and 255)
                                next += rate.toDouble()/RATE
                            }
                            previous = sample
                            source++
                        }
                        codec.releaseOutputBuffer(idx,false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                    }
                }
            } finally { codec.release() }
        } finally { extractor.release() }
    }

    @SuppressLint("MissingPermission") // All callers use the RECORD_AUDIO permission launcher.
    fun capture(file: File?, running: () -> Boolean, started: () -> Unit = {}, onset: (Long) -> Unit = {}) {
        val size = AudioRecord.getMinBufferSize(RATE,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT)
        require(size > 0)
        val recorder = AudioRecord(MediaRecorder.AudioSource.MIC,RATE,AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,max(4096,size))
        try {
            recorder.startRecording()
            check(recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING)
            started()
            val data = ShortArray(256)
            var last = 0L
            var floor = 150.0
            var count = 0
            file?.outputStream()?.buffered().use { output ->
                while (running() && count < MAX_FRAMES) {
                    val n = recorder.read(data,0,data.size)
                    check(n > 0)
                    var sum = 0.0
                    for (i in 0 until n) {
                        val s = data[i].toInt()
                        sum += s.toDouble()*s
                        if (output != null) { output.write(s and 255); output.write(s shr 8 and 255) }
                    }
                    val rms = sqrt(sum/n)
                    val now = System.nanoTime()
                    if (rms > max(400.0,floor*2.6) && now-last > 65_000_000L) {
                        onset(now - n*500_000_000L/RATE)
                        last = now
                    }
                    floor = floor*.9+rms*.1
                    count += n
                }
            }
        } finally { recorder.release() }
    }
}

data class Sound(val original: ShortArray, val drums: ShortArray) {
    companion object {
        fun demo(chart: Chart): Sound {
            val size = (chart.duration * RATE).roundToInt()
            val drums = DrumSynth.render(chart)
            val bass = doubleArrayOf(82.41,98.0,73.42,110.0)
            val original = ShortArray(size) {
                val t = it.toDouble()/RATE
                val beat = t*chart.bpm/60
                val freq = bass[(beat.toInt()/4)%4]
                (drums[it] + (sin(2*PI*freq*t)*3000 + sin(PI*3*freq*t)*900)*exp(-3*(beat%1))).toInt().coerceIn(-32768,32767).toShort()
            }
            return Sound(original,drums)
        }
    }
}

/** Six independently retriggerable, memory-resident drum sounds. */
class PadBank : AutoCloseable {
    private val voices = mutableMapOf<Piece,AudioTrack>()
    init {
        try {
            for ((piece,data) in DrumSynth.voices) {
                val track = AudioTrack.Builder()
                    .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                    .setAudioFormat(AudioFormat.Builder().setSampleRate(RATE).setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT).build())
                    .setBufferSizeInBytes(data.size*2).setTransferMode(AudioTrack.MODE_STATIC).build()
                voices[piece] = track
                check(track.write(data,0,data.size) == data.size)
            }
        } catch (e: Exception) { close(); throw e }
    }
    fun strike(piece: Piece) {
        val voice = voices[piece] ?: return
        if (voice.playState != AudioTrack.PLAYSTATE_STOPPED) voice.stop()
        voice.reloadStaticData()
        voice.play()
    }
    override fun close() { voices.values.forEach { it.release() }; voices.clear() }
}

/** AudioTrack playback head is the chart clock, including at reduced playback rates. */
class Transport(val sound: Sound, start: Double, end: Double, speed: Double, mix: Mix) : AutoCloseable {
    private val first = (start*RATE).roundToInt().coerceIn(0,sound.original.size-1)
    private val limit = (end*RATE).roundToInt().coerceIn(first+1,sound.original.size)
    private val track = AudioTrack.Builder().setAudioAttributes(AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_GAME).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
        .setAudioFormat(AudioFormat.Builder().setSampleRate(RATE).setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT).build())
        .setBufferSizeInBytes(max(4096,AudioTrack.getMinBufferSize(RATE,AudioFormat.CHANNEL_OUT_MONO,AudioFormat.ENCODING_PCM_16BIT)))
        .setTransferMode(AudioTrack.MODE_STREAM).build()
    @Volatile private var live = true
    @Volatile var failed = false
        private set
    private val writer: Thread
    init {
        try {
            check(track.setPlaybackRate((RATE*speed).roundToInt()) == AudioTrack.SUCCESS)
            track.play()
        } catch (e: Exception) { track.release(); throw e }
        writer = thread(name = "Groovelens playback") {
            try {
                val chunk = ShortArray(1024)
                var cursor = first
                while (live && cursor < limit) {
                    val n = min(chunk.size,limit-cursor)
                    for (i in 0 until n) {
                        val idx = cursor+i
                        chunk[i] = when (mix) {
                            Mix.Original -> sound.original[idx]
                            Mix.Drums -> sound.drums[idx]
                            Mix.Backing -> (sound.original[idx]-sound.drums[idx]).coerceIn(-32768,32767).toShort()
                        }
                    }
                    val sent = track.write(chunk,0,n,AudioTrack.WRITE_NON_BLOCKING)
                    check(sent >= 0)
                    if (sent == 0) Thread.sleep(4) else cursor += sent
                }
                // Pad a partial final hardware buffer so its last samples play out.
                if (live) track.write(ShortArray(track.bufferSizeInFrames),0,track.bufferSizeInFrames,AudioTrack.WRITE_NON_BLOCKING)
            } catch (_: Exception) { failed = live }
        }
    }
    val position get() = (first + min(limit-first,track.playbackHeadPosition)).toDouble()/RATE
    val finished get() = track.playbackHeadPosition >= limit-first
    override fun close() {
        live = false
        writer.join()
        track.release()
    }
}

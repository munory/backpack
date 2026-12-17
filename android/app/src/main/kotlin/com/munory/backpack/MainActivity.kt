package com.munory.backpack

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var shareChannel: MethodChannel? = null
    private var pendingShare: Map<String, String?>? = null
    private var introPlayer: MediaPlayer? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractShare(intent)?.let { pendingShare = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "consumeInitialShare") {
                    result.success(pendingShare)
                    pendingShare = null
                } else {
                    result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, INTRO_AUDIO_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    playIntroAudio()
                    result.success(null)
                }
                "stop" -> {
                    stopIntroAudio()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onPause() {
        stopIntroAudio()
        super.onPause()
    }

    override fun onDestroy() {
        stopIntroAudio()
        super.onDestroy()
    }

    private fun playIntroAudio() {
        stopIntroAudio()
        try {
            val afd = resources.openRawResourceFd(R.raw.intro_v8) ?: return
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            player.setOnPreparedListener { mp ->
                if (introPlayer === mp) {
                    try { mp.start() } catch (_: Exception) {}
                } else {
                    try { mp.release() } catch (_: Exception) {}
                }
            }
            player.setOnCompletionListener { mp ->
                if (introPlayer === mp) introPlayer = null
                try { mp.release() } catch (_: Exception) {}
            }
            player.setOnErrorListener { mp, _, _ ->
                if (introPlayer === mp) introPlayer = null
                try { mp.release() } catch (_: Exception) {}
                true
            }
            introPlayer = player
            player.prepareAsync()
        } catch (_: Exception) {
            stopIntroAudio()
        }
    }

    private fun stopIntroAudio() {
        val player = introPlayer ?: return
        introPlayer = null
        try {
            if (player.isPlaying) player.stop()
        } catch (_: Exception) {}
        try {
            player.release()
        } catch (_: Exception) {}
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = extractShare(intent) ?: return
        val channel = shareChannel
        if (channel != null) {
            channel.invokeMethod("sharedText", payload)
        } else {
            pendingShare = payload
        }
    }

    private fun extractShare(intent: Intent?): Map<String, String?>? {
        if (intent?.action != Intent.ACTION_SEND) return null
        if (intent.type?.startsWith("text/") != true) return null
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)?.takeIf { it.isNotBlank() } ?: return null
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.takeIf { it.isNotBlank() }
        return mapOf("text" to text, "subject" to subject)
    }

    companion object {
        private const val SHARE_CHANNEL = "com.munory.backpack/share"
        private const val INTRO_AUDIO_CHANNEL = "com.munory.backpack/intro_audio"
    }
}

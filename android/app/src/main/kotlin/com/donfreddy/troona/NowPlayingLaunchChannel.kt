package com.donfreddy.troona

import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Tells Dart the app was opened from the widget, to show Now Playing.
 *
 * Kept until Dart takes it, for the process, as [OpenedFileChannel] keeps
 * its file: on a cold start the intent arrives long before the app can
 * show a page. Dart is told when a new one comes ("offered"), then takes it.
 */
class NowPlayingLaunchChannel(messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, NAME)

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "take" -> {
                    val asked = pending
                    pending = false
                    result.success(asked)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Keeps [intent] when it comes from the widget. */
    fun offer(intent: Intent?) {
        if (intent?.action != NowPlayingWidget.ACTION_OPEN_PLAYER) return
        // Reopened from the recent apps, the launch intent comes again.
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return
        pending = true
        channel.invokeMethod("offered", null)
    }

    fun dispose() = channel.setMethodCallHandler(null)

    companion object {
        const val NAME = "troona/now_playing_launch"

        /** A widget tap waiting for Dart, for the process. */
        @Volatile
        private var pending = false
    }
}

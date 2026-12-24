package com.donfreddy.troona.widget

import android.content.Context
import android.content.Intent
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

/**
 * Passes what Dart says is playing on to the app's widget, as a broadcast
 * to its own package.
 *
 * The widget lives in the app, which owns its layouts and its storage; this
 * plugin only carries the values, so it is registered on every engine,
 * including the one audio_service starts without an activity.
 */
class TroonaWidgetPlugin : FlutterPlugin {
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "publish" -> {
                        publish(context, call.arguments as? Map<*, *> ?: emptyMap<String, Any>())
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun publish(context: Context, values: Map<*, *>) {
        val intent = Intent(ACTION_PUBLISH).setPackage(context.packageName)
        (values["title"] as? String)?.let { intent.putExtra(EXTRA_TITLE, it) }
        (values["artist"] as? String)?.let { intent.putExtra(EXTRA_ARTIST, it) }
        (values["artworkPath"] as? String)?.let { intent.putExtra(EXTRA_ARTWORK, it) }
        intent.putExtra(EXTRA_PLAYING, values["playing"] as? Boolean ?: false)
        context.sendBroadcast(intent)
    }

    companion object {
        const val CHANNEL = "troona/now_playing_widget"

        /** Received by the app's widget; no title means nothing is loaded. */
        const val ACTION_PUBLISH = "com.donfreddy.troona.widget.PUBLISH"
        const val EXTRA_TITLE = "title"
        const val EXTRA_ARTIST = "artist"
        const val EXTRA_ARTWORK = "artworkPath"
        const val EXTRA_PLAYING = "playing"
    }
}

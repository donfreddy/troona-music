package com.donfreddy.troona

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.util.SizeF
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import com.donfreddy.troona.widget.TroonaWidgetPlugin
import java.io.File
import java.util.concurrent.Executors

/**
 * The home screen widget: the song playing, its cover, Previous, Play or
 * Pause, and Next. Two layouts, a row and a taller block, picked by the
 * room the launcher gives it.
 *
 * Dart sends what plays through the troona_widget plugin
 * ([NowPlayingPublishReceiver]); it is kept here ([NowPlayingWidgetState]),
 * so the widget still shows the last song after the app is gone. The
 * buttons are media keys sent to audio_service's media button receiver:
 * they work without the app's Dart running, and Play with nothing loaded
 * resumes the last session, as a headset does. Play and Pause is one key,
 * toggled by the player from its real state: the icon drawn may be stale
 * when the process died while playing.
 */
class NowPlayingWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        drawAsync(context, ids)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) {
        // Below Android 12 the layout follows the size by hand.
        drawAsync(context, intArrayOf(id))
    }

    private fun drawAsync(context: Context, ids: IntArray) {
        val pending = goAsync()
        val app = context.applicationContext
        worker.execute {
            try {
                draw(app, ids)
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        private const val TAG = "NowPlayingWidget"
        private const val MEDIA_BUTTON_RECEIVER = "com.ryanheise.audioservice.MediaButtonReceiver"

        /** Opens the app on Now Playing (see `NowPlayingLaunchChannel`). */
        const val ACTION_OPEN_PLAYER = "com.donfreddy.troona.action.OPEN_PLAYER"

        /**
         * The height the block needs (its cover, its buttons, its padding):
         * one row of the home screen is about 100 dp tall in portrait, two
         * about 220.
         */
        private const val TALL_DP = 160f

        /** The cover's side in pixels: under the size limit of a widget update. */
        private const val COVER_PX = 256

        /** Decoding a cover takes a few milliseconds: never on the main thread. */
        internal val worker = Executors.newSingleThreadExecutor()

        /**
         * Whether Dart said what plays since this process started. Until it
         * does, the song kept is drawn paused: the process may have died
         * while it played, and a cold start says nothing before a song.
         */
        @Volatile
        internal var heardThisProcess = false

        /** The last cover drawn, kept for a play or pause that changes nothing else. */
        private var cover: Pair<String, Bitmap>? = null

        /** Draws every widget placed, from the state kept. Runs on [worker]. */
        internal fun drawAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, NowPlayingWidget::class.java))
            if (ids.isNotEmpty()) draw(context, ids)
        }

        private fun draw(context: Context, ids: IntArray) {
            val manager = AppWidgetManager.getInstance(context)
            val kept = NowPlayingWidgetState.read(context)
            val state = if (heardThisProcess) kept else kept.copy(playing = false)
            val art = state.artworkPath?.let { coverOf(it) }
            for (id in ids) {
                val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    RemoteViews(
                        mapOf(
                            SizeF(110f, 40f) to build(context, state, art, tall = false),
                            SizeF(110f, TALL_DP) to build(context, state, art, tall = true),
                        ),
                    )
                } else {
                    // The portrait height: the minimum is the landscape one.
                    val height = manager.getAppWidgetOptions(id)
                        .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
                    build(context, state, art, tall = height >= TALL_DP)
                }
                manager.updateAppWidget(id, views)
            }
        }

        private fun build(
            context: Context,
            state: NowPlayingWidgetState,
            art: Bitmap?,
            tall: Boolean,
        ): RemoteViews {
            val layout = if (tall) R.layout.widget_now_playing_tall else R.layout.widget_now_playing_row
            val views = RemoteViews(context.packageName, layout)
            views.setOnClickPendingIntent(android.R.id.background, openPlayer(context))

            val title = state.title
            views.setContentDescription(
                android.R.id.background,
                context.getString(if (title == null) R.string.app_name else R.string.widget_open),
            )
            if (title == null) {
                // Nothing loaded (the player dismissed, or nothing sent yet
                // since the widget came): no button, a tap opens the app.
                views.setTextViewText(R.id.widget_title, context.getString(R.string.widget_idle))
                views.setViewVisibility(R.id.widget_artist, View.GONE)
                views.setImageViewResource(R.id.widget_cover, R.mipmap.ic_launcher)
                for (button in controls) views.setViewVisibility(button, View.GONE)
                return views
            }
            views.setTextViewText(R.id.widget_title, title)
            views.setViewVisibility(R.id.widget_artist, View.VISIBLE)
            views.setTextViewText(
                R.id.widget_artist,
                state.artist?.takeIf { it.isNotBlank() }
                    ?: context.getString(R.string.widget_unknown_artist),
            )
            if (art != null) {
                views.setImageViewBitmap(R.id.widget_cover, art)
            } else {
                views.setImageViewResource(R.id.widget_cover, R.drawable.widget_cover_placeholder)
            }

            views.setImageViewResource(
                R.id.widget_play,
                if (state.playing) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
            )
            views.setContentDescription(
                R.id.widget_play,
                context.getString(if (state.playing) R.string.widget_pause else R.string.widget_play),
            )
            views.setOnClickPendingIntent(
                R.id.widget_play,
                mediaKey(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE),
            )
            views.setOnClickPendingIntent(
                R.id.widget_previous,
                mediaKey(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS),
            )
            views.setOnClickPendingIntent(
                R.id.widget_next,
                mediaKey(context, KeyEvent.KEYCODE_MEDIA_NEXT),
            )
            return views
        }

        private val controls = intArrayOf(R.id.widget_previous, R.id.widget_play, R.id.widget_next)

        private fun openPlayer(context: Context): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .setAction(ACTION_OPEN_PLAYER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        /** A media key, as a headset sends it: audio_service starts if needed. */
        private fun mediaKey(context: Context, keyCode: Int): PendingIntent {
            val intent = Intent(Intent.ACTION_MEDIA_BUTTON)
                .setComponent(ComponentName(context, MEDIA_BUTTON_RECEIVER))
                .putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
            return PendingIntent.getBroadcast(
                context,
                keyCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        /** The cover at [COVER_PX], rounded; null when the file cannot be read. */
        private fun coverOf(path: String): Bitmap? {
            val file = File(path)
            val key = "$path:${file.lastModified()}"
            cover?.let { (k, bitmap) -> if (k == key) return bitmap }
            val decoded = try {
                decode(file)
            } catch (e: Exception) {
                Log.w(TAG, "Cover not read: ${e.javaClass.simpleName}")
                null
            } ?: return null
            val rounded = rounded(decoded)
            if (rounded !== decoded) decoded.recycle()
            cover = key to rounded
            return rounded
        }

        private fun decode(file: File): Bitmap? {
            if (!file.isFile) return null
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.path, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            val short = minOf(bounds.outWidth, bounds.outHeight)
            val long = maxOf(bounds.outWidth, bounds.outHeight)
            var sample = 1
            // Down to the cover's size, and never a long strip at full size.
            while (short / (sample * 2) >= COVER_PX || long / sample > COVER_PX * 8) {
                sample *= 2
            }
            val options = BitmapFactory.Options().apply { inSampleSize = sample }
            return BitmapFactory.decodeFile(file.path, options)
        }

        /** Centre-cropped to a square of [COVER_PX] with rounded corners. */
        private fun rounded(source: Bitmap): Bitmap {
            val side = minOf(source.width, source.height)
            val out = Bitmap.createBitmap(COVER_PX, COVER_PX, Bitmap.Config.ARGB_8888)
            val scale = COVER_PX.toFloat() / side
            val shader = BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(
                    android.graphics.Matrix().apply {
                        setScale(scale, scale)
                        postTranslate(
                            -(source.width - side) / 2f * scale,
                            -(source.height - side) / 2f * scale,
                        )
                    },
                )
            }
            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                this.shader = shader
            }
            val radius = COVER_PX * 0.12f
            Canvas(out).drawRoundRect(
                RectF(0f, 0f, COVER_PX.toFloat(), COVER_PX.toFloat()),
                radius,
                radius,
                paint,
            )
            return out
        }
    }
}

/**
 * Takes what Dart publishes through the troona_widget plugin. Not exported:
 * only the app itself may say what plays (the widget provider has to be, for
 * the launcher).
 */
class NowPlayingPublishReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != TroonaWidgetPlugin.ACTION_PUBLISH) return
        val state = NowPlayingWidgetState(
            title = intent.getStringExtra(TroonaWidgetPlugin.EXTRA_TITLE),
            artist = intent.getStringExtra(TroonaWidgetPlugin.EXTRA_ARTIST),
            artworkPath = intent.getStringExtra(TroonaWidgetPlugin.EXTRA_ARTWORK),
            playing = intent.getBooleanExtra(TroonaWidgetPlugin.EXTRA_PLAYING, false),
        )
        val pending = goAsync()
        val app = context.applicationContext
        NowPlayingWidget.worker.execute {
            try {
                state.write(app)
                NowPlayingWidget.heardThisProcess = true
                NowPlayingWidget.drawAll(app)
            } finally {
                pending.finish()
            }
        }
    }
}

/** What the widget shows, kept for the next launcher redraw; no title: nothing loaded. */
data class NowPlayingWidgetState(
    val title: String?,
    val artist: String?,
    val artworkPath: String?,
    val playing: Boolean,
) {
    fun write(context: Context) {
        prefs(context).edit()
            .putString(TITLE, title)
            .putString(ARTIST, artist)
            .putString(ARTWORK, artworkPath)
            .putBoolean(PLAYING, playing)
            .apply()
    }

    companion object {
        private const val PREFS = "now_playing_widget"
        private const val TITLE = "title"
        private const val ARTIST = "artist"
        private const val ARTWORK = "artwork_path"
        private const val PLAYING = "playing"

        private fun prefs(context: Context) =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        fun read(context: Context): NowPlayingWidgetState {
            val prefs = prefs(context)
            return NowPlayingWidgetState(
                title = prefs.getString(TITLE, null),
                artist = prefs.getString(ARTIST, null),
                artworkPath = prefs.getString(ARTWORK, null),
                playing = prefs.getBoolean(PLAYING, false),
            )
        }
    }
}

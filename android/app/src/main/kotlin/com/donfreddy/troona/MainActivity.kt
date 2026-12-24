package com.donfreddy.troona

import android.content.Intent
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    private var backupFolder: BackupFolderChannel? = null
    private var opened: OpenedFileChannel? = null
    private var edges: TrackEdgesChannel? = null
    private var widgetLaunch: NowPlayingLaunchChannel? = null

    /** Recreated by the system: its launch intent was already handled. */
    private var restored = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Before super: it configures the engine.
        restored = savedInstanceState != null
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        backupFolder?.dispose()
        backupFolder = BackupFolderChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        opened?.dispose()
        opened = OpenedFileChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        edges?.dispose()
        edges = TrackEdgesChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        widgetLaunch?.dispose()
        widgetLaunch = NowPlayingLaunchChannel(flutterEngine.dartExecutor.binaryMessenger)
        // Cold start: the file or the widget the app was launched from.
        if (!restored) {
            opened?.offer(intent)
            widgetLaunch?.offer(intent)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // The engine outlives the activity (audio_service keeps it).
        backupFolder?.dispose()
        backupFolder = null
        opened?.dispose()
        opened = null
        widgetLaunch?.dispose()
        widgetLaunch = null
        // Left in place: it needs no activity, and the player asks for the
        // next song's edges while music plays on without one.
        edges = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("Activity results still arrive here on a FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (backupFolder?.onActivityResult(requestCode, resultCode, data) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        // Already running (singleTask: one activity).
        opened?.offer(intent)
        widgetLaunch?.offer(intent)
    }
}

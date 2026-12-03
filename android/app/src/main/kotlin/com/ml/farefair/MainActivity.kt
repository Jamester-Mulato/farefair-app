package com.ml.farefair

import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // True edge-to-edge: let the Flutter UI occupy the entire physical
        // window frame (status bar, display cutout and navigation bar regions)
        // so the sticky-immersive fullscreen mode draws behind system insets
        // with no black band at the top of the screen.
        WindowCompat.setDecorFitsSystemWindows(window, false)
        // Keep the process alive (and its half-second health/sync loops
        // running) while the app sits in the background.
        KeepAliveService.start(this)
    }
}

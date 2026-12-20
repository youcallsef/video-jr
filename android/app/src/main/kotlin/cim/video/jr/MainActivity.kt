package cim.video.jr

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    private val thumbs = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cim.video.jr/thumbs")
            .setMethodCallHandler { call, result ->
                if (call.method != "frame") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                val outPath = call.argument<String>("outPath")
                val timeMs = (call.argument<Number>("timeMs") ?: 0).toLong()
                val maxWidth = (call.argument<Number>("maxWidth") ?: 512).toInt()
                val quality = (call.argument<Number>("quality") ?: 72).toInt()

                if (path.isNullOrEmpty() || outPath.isNullOrEmpty()) {
                    result.error("bad_args", "path and outPath are required", null)
                    return@setMethodCallHandler
                }

                thumbs.execute {
                    var retriever: MediaMetadataRetriever? = null
                    var frame: Bitmap? = null
                    var scaled: Bitmap? = null
                    try {
                        retriever = MediaMetadataRetriever()
                        if (path.startsWith("content://")) {
                            retriever.setDataSource(applicationContext, Uri.parse(path))
                        } else {
                            retriever.setDataSource(path)
                        }
                        frame = retriever.getFrameAtTime(
                            timeMs * 1000L,
                            MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                        )
                        if (frame == null) {
                            main.post { result.success(null) }
                            return@execute
                        }
                        scaled = if (maxWidth > 0 && frame.width > maxWidth) {
                            val h = (frame.height.toFloat() * maxWidth / frame.width).toInt()
                                .coerceAtLeast(1)
                            Bitmap.createScaledBitmap(frame, maxWidth, h, true)
                        } else {
                            frame
                        }
                        val target = File(outPath)
                        target.parentFile?.mkdirs()
                        FileOutputStream(target).use { out ->
                            scaled.compress(Bitmap.CompressFormat.JPEG, quality.coerceIn(1, 100), out)
                        }
                        main.post { result.success(target.absolutePath) }
                    } catch (t: Throwable) {
                        main.post {
                            result.error("thumb_failed", t.message ?: t.toString(), null)
                        }
                    } finally {
                        if (scaled != null && scaled !== frame) scaled.recycle()
                        if (frame != null) frame.recycle()
                        try {
                            retriever?.release()
                        } catch (_: Throwable) {
                        }
                    }
                }
            }
    }

    override fun onDestroy() {
        thumbs.shutdownNow()
        super.onDestroy()
    }
}
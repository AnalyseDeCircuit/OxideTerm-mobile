package com.oxideterm.oxideterm_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts.PickVisualMedia
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.concurrent.thread
import kotlin.math.roundToInt

class MainActivity : FlutterFragmentActivity() {
    private var photoChannel: MethodChannel? = null
    private var photoReply: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        photoChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.oxideterm.oxidetermMobile/terminal_background",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when {
                    call.method != "pickPhoto" -> result.notImplemented()
                    photoReply != null -> result.error("photoPickerUnavailable", null, null)
                    else -> {
                        photoReply = result
                        try {
                            val intent = PickVisualMedia().createIntent(
                                this, PickVisualMediaRequest(PickVisualMedia.ImageOnly),
                            )
                            startActivityForResult(intent, terminalPhotoRequest)
                        } catch (_: ActivityNotFoundException) {
                            photoReply = null
                            result.error("photoPickerUnavailable", null, null)
                        }
                    }
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        photoChannel?.setMethodCallHandler(null)
        photoChannel = null
        photoReply = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != terminalPhotoRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val reply = photoReply ?: return
        val uri = PickVisualMedia().parseResult(resultCode, data)
        if (uri == null) {
            photoReply = null
            reply.success(null)
            return
        }
        thread(name = "terminal-background-import") {
            val bytes = try {
                readPhoto(uri)
            } catch (_: Exception) {
                null
            }
            runOnUiThread {
                if (photoReply === reply) {
                    photoReply = null
                    if (bytes == null) {
                        reply.error("invalidPhoto", null, null)
                    } else {
                        reply.success(bytes)
                    }
                }
            }
        }
    }

    private fun readPhoto(uri: Uri): ByteArray? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            return contentResolver.openInputStream(uri)?.use { input ->
                val output = ByteArrayOutputStream()
                val buffer = ByteArray(8192)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    if (output.size() + count > 20 * 1024 * 1024) return null
                    output.write(buffer, 0, count)
                }
                output.toByteArray()
            }
        }
        val source = ImageDecoder.createSource(contentResolver, uri)
        val bitmap = ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
            val size = info.size
            val scale = minOf(1.0, 2048.0 / maxOf(size.width, size.height))
            decoder.setTargetSize(
                maxOf(1, (size.width * scale).roundToInt()),
                maxOf(1, (size.height * scale).roundToInt()),
            )
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
        }
        return try {
            val format = if (bitmap.hasAlpha()) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG
            val output = ByteArrayOutputStream()
            if (bitmap.compress(format, 94, output)) output.toByteArray() else null
        } finally {
            bitmap.recycle()
        }
    }

    private companion object {
        const val terminalPhotoRequest = 0x4F58
    }
}

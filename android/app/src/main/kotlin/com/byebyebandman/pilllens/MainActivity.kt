package com.byebyebandman.pilllens

import android.content.pm.ApplicationInfo
import android.net.Uri
import com.googlecode.tesseract.android.TessBaseAPI
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File

// 네이버 로그인 SDK가 FragmentActivity를 요구한다.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // OCR runs serially off the UI thread, including after a Dart timeout.
        MethodChannel(
            messenger,
            "pilllens/ocr_lab",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler { call, result ->
            if (call.method == "extractMlKitText") {
                recognizeMlKit(call.argument<String>("imagePath"), result)
                return@setMethodCallHandler
            }
            if (call.method != "extractHocr" ||
                (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) == 0
            ) {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val path = call.argument<String>("imagePath")
            val data = call.argument<String>("tessData")
            val language = call.argument<String>("language")
            val mode = call.argument<Int>("pageMode")
            if (path.isNullOrEmpty() || data.isNullOrEmpty() || language.isNullOrEmpty() ||
                mode !in setOf(3, 6, 7, 8, 11, 13)
            ) {
                result.error("INVALID_OCR_ARGUMENTS", null, null)
                return@setMethodCallHandler
            }

            try {
                val api = TessBaseAPI()
                val hocr = try {
                    if (api.init(data, language)) {
                        api.setPageSegMode(requireNotNull(mode))
                        api.setImage(File(path))
                        api.getHOCRText(0)
                    } else {
                        null
                    }
                } finally {
                    api.recycle()
                }
                if (hocr == null) {
                    result.error("INIT_ERROR", null, null)
                } else {
                    result.success(hocr)
                }
            } catch (_: RuntimeException) {
                result.error("OCR_ERROR", null, null)
            }
        }
    }
    private fun recognizeMlKit(path: String?, result: MethodChannel.Result) {
        val image = try {
            if (path.isNullOrEmpty()) throw IllegalArgumentException()
            InputImage.fromFilePath(this, Uri.fromFile(File(path)))
        } catch (_: Exception) {
            result.error("ML_KIT_IMAGE_ERROR", null, null)
            return
        }

        try {
            val recognizer = TextRecognition.getClient(
                KoreanTextRecognizerOptions.Builder().build(),
            )
            try {
                recognizer.process(image)
                    .addOnCompleteListener { task ->
                        try {
                            if (task.isSuccessful) {
                                val recognized = task.result
                                val sideways = image.rotationDegrees == 90 || image.rotationDegrees == 270
                                result.success(
                                    mapOf(
                                        "text" to recognized.text,
                                        "imageWidth" to if (sideways) image.height else image.width,
                                        "imageHeight" to if (sideways) image.width else image.height,
                                        "lines" to recognized.textBlocks.flatMapIndexed { block, textBlock ->
                                            textBlock.lines.map { line ->
                                                val box = line.boundingBox
                                                mapOf(
                                                    "block" to block,
                                                    "text" to line.text,
                                                    "bbox" to box?.let {
                                                        listOf(it.left, it.top, it.right, it.bottom)
                                                    },
                                                    "elements" to line.elements.map { element ->
                                                        mapOf(
                                                            "text" to element.text,
                                                            "bbox" to element.boundingBox?.let {
                                                                listOf(it.left, it.top, it.right, it.bottom)
                                                            },
                                                        )
                                                    },
                                                )
                                            }
                                        },
                                    ),
                                )
                            } else {
                                result.error("ML_KIT_OCR_ERROR", null, null)
                            }
                        } finally {
                            recognizer.close()
                        }
                    }
            } catch (error: RuntimeException) {
                recognizer.close()
                throw error
            }
        } catch (_: RuntimeException) {
            result.error("ML_KIT_OCR_ERROR", null, null)
        }
    }

}

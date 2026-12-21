package com.showmeproduct.mobile

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var speechResult: MethodChannel.Result? = null
    private val speechRequestCode = 301

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "3next/widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installationToken" -> result.success(Installation.token)
                    // Flutter cho widget biết địa chỉ API, widget tự gọi API khi cập nhật.
                    "setApiBaseUrl" -> {
                        WidgetPrefs(this).baseUrl = call.arguments as? String
                        result.success(null)
                    }
                    "refresh" -> {
                        Top3Widget.requestRefresh(applicationContext)
                        result.success(null)
                    }
                    "pin" -> result.success(pinWidget())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "3next/speech")
            .setMethodCallHandler { call, result ->
                if (call.method != "recognize") {
                    result.notImplemented()
                } else if (speechResult != null) {
                    result.error("BUSY", "Đang nhận dạng giọng nói.", null)
                } else {
                    recognizeSpeech(result)
                }
            }
    }

    /** true nếu launcher hiện hộp thoại thêm widget, false nếu không hỗ trợ. */
    private fun pinWidget(): Boolean {
        val manager = AppWidgetManager.getInstance(this)
        if (!manager.isRequestPinAppWidgetSupported) return false
        return manager.requestPinAppWidget(ComponentName(this, Top3Widget::class.java), null, null)
    }

    @Suppress("DEPRECATION")
    private fun recognizeSpeech(result: MethodChannel.Result) {
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "vi-VN")
            putExtra(RecognizerIntent.EXTRA_PROMPT, "Bạn cần làm gì?")
        }
        speechResult = result
        try {
            startActivityForResult(intent, speechRequestCode)
        } catch (_: ActivityNotFoundException) {
            speechResult = null
            result.error("UNAVAILABLE", "Máy chưa có dịch vụ nhận dạng giọng nói. Bạn có thể nhập văn bản.", null)
        } catch (_: SecurityException) {
            speechResult = null
            result.error("UNAVAILABLE", "Không mở được nhận dạng giọng nói. Bạn có thể nhập văn bản.", null)
        }
    }

    @Deprecated("Android recognition activity returns its result through this callback.")
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != speechRequestCode) return
        val result = speechResult ?: return
        speechResult = null
        val transcript = if (resultCode == Activity.RESULT_OK)
            data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
        else null
        result.success(transcript)
    }
}

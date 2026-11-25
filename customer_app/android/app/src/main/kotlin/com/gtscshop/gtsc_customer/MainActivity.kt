package com.gtscshop.gtsc_customer

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.app.Activity
import android.content.Intent

class MainActivity : FlutterActivity() {
    private val saveReportRequest = 8041
    private var pendingResult: MethodChannel.Result? = null
    private var pendingPdf: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.gtsc.customer/reports")
            .setMethodCallHandler { call, result ->
                if (call.method != "savePdf") {
                    result.notImplemented()
                } else if (pendingResult != null) {
                    result.error("SAVE_IN_PROGRESS", "Finish saving the current report first.", null)
                } else {
                    val bytes = call.argument<ByteArray>("bytes")
                    val name = call.argument<String>("name")
                    if (bytes == null || bytes.size < 5 || name == null) {
                        result.error("INVALID_PDF", "This report is unavailable.", null)
                    } else {
                        pendingPdf = bytes
                        pendingResult = result
                        try {
                            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/pdf"
                                putExtra(Intent.EXTRA_TITLE, name.replace(Regex("[^A-Za-z0-9_.-]"), "_"))
                            }, saveReportRequest)
                        } catch (_: Exception) {
                            pendingResult = null
                            pendingPdf = null
                            result.error("SAVE_UNAVAILABLE", "A document-saving app is unavailable on this device.", null)
                        }
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != saveReportRequest) return
        val result = pendingResult ?: return
        val bytes = pendingPdf
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || bytes == null) {
            pendingResult = null
            pendingPdf = null
            result.success(false)
            return
        }
        Thread {
            val saved = runCatching {
                val output = contentResolver.openOutputStream(uri, "w")
                    ?: throw java.io.IOException("The selected location is unavailable.")
                output.use { it.write(bytes) }
            }.isSuccess
            runOnUiThread {
                pendingResult = null
                pendingPdf = null
                if (saved) result.success(true)
                else result.error("PDF_SAVE_FAILED", "Unable to save the report. Please choose another location.", null)
            }
        }.start()
    }
}

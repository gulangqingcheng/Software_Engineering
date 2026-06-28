package com.example.mobile_flutter

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mobile_flutter/share")
            .setMethodCallHandler { call, result ->
                if (call.method != "shareReport") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                try {
                    val fileName = call.argument<String>("fileName") ?: "interview_report.docx"
                    val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                    if (bytes.isEmpty()) {
                        result.error("EMPTY_REPORT", "报告文件为空，请稍后重试", null)
                        return@setMethodCallHandler
                    }

                    val mimeType = call.argument<String>("mimeType")
                        ?: "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
                    val title = call.argument<String>("title") ?: "分享面试报告"
                    val shareDir = File(cacheDir, "shared_reports").apply { mkdirs() }
                    val safeName = fileName.replace(Regex("[\\\\/:*?\"<>|]"), "_")
                    val reportFile = File(shareDir, safeName)
                    reportFile.writeBytes(bytes)

                    val uri = FileProvider.getUriForFile(
                        this,
                        "${applicationContext.packageName}.fileprovider",
                        reportFile
                    )
                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                        type = mimeType
                        putExtra(Intent.EXTRA_STREAM, uri)
                        putExtra(Intent.EXTRA_SUBJECT, title)
                        clipData = ClipData.newUri(contentResolver, safeName, uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    packageManager.queryIntentActivities(
                        shareIntent,
                        PackageManager.MATCH_DEFAULT_ONLY
                    ).forEach { resolveInfo ->
                        grantUriPermission(
                            resolveInfo.activityInfo.packageName,
                            uri,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION
                        )
                    }

                    val chooser = Intent.createChooser(shareIntent, title).apply {
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(chooser)
                    result.success(null)
                } catch (error: ActivityNotFoundException) {
                    result.error("NO_SHARE_TARGET", "没有可用的分享应用", null)
                } catch (error: Exception) {
                    result.error("SHARE_FAILED", error.message ?: "分享失败", null)
                }
            }
    }
}

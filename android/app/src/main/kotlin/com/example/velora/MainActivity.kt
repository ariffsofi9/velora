package com.example.velora

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import android.provider.OpenableColumns
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.util.Locale

class MainActivity : FlutterActivity() {
    private companion object {
        const val DATASET_REQUEST = 4401
        const val MAX_DATASET_BYTES = 256 * 1024
    }

    private var datasetResult: MethodChannel.Result? = null
    private var pendingInvitation: String? = null
    private var invitationDeadline = 0L
    private val invitationPattern = Regex(
        """https://rest-api\.velora-smart-inventory\.workers\.dev/staff/accept#invite=([a-f0-9]{32}\.[a-f0-9]{64})"""
    )

    private fun captureInvitation(incoming: Intent?): Boolean {
        if (incoming == null || incoming.action != Intent.ACTION_VIEW) return false
        pendingInvitation = null
        invitationDeadline = 0L
        val match = invitationPattern.matchEntire(incoming.dataString ?: "")
        incoming.data = null
        if (match == null) return false
        pendingInvitation = match.groupValues[1]
        invitationDeadline = SystemClock.elapsedRealtime() + 15 * 60 * 1000L
        return true
    }

    private fun showInvitationNotice() {
        Toast.makeText(this,
            "Invitation received. Sign in with your invited email and choose Join with an Invitation.",
            Toast.LENGTH_LONG).show()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        val captured = captureInvitation(intent)
        super.onCreate(savedInstanceState)
        if (captured) showInvitationNotice()
    }

    override fun onNewIntent(intent: Intent) {
        val captured = captureInvitation(intent)
        super.onNewIntent(intent)
        setIntent(intent)
        if (captured) showInvitationNotice()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.plugins.add(AndroidSqliteJournalPlugin())
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "velora/dataset_preview").setMethodCallHandler { call, result ->
            when {
                call.method != "openCsv" -> result.notImplemented()
                datasetResult != null -> result.error("busy", null, null)
                else -> {
                    datasetResult = result
                    try {
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }, DATASET_REQUEST)
                    } catch (_: ActivityNotFoundException) {
                        datasetResult = null
                        result.error("unavailable", null, null)
                    } catch (_: SecurityException) {
                        datasetResult = null
                        result.error("unavailable", null, null)
                    }
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "velora/invitation_sharing").setMethodCallHandler { call, result ->
            val action = when (call.method) {
                "email" -> call.argument<String>("uri")?.let {
                    val uri = Uri.parse(it)
                    if (uri.scheme == "mailto") Intent(Intent.ACTION_SENDTO, uri) else null
                }
                "share" -> Intent.createChooser(Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject"))
                    putExtra(Intent.EXTRA_TEXT, call.argument<String>("text"))
                }, null)
                else -> { result.notImplemented(); null }
            }
            if (action == null) {
                if (call.method == "email") result.success(false)
            } else {
                try {
                    startActivity(action)
                    result.success(true)
                } catch (_: ActivityNotFoundException) {
                    result.success(false)
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "velora/account_links").setMethodCallHandler { call, result ->
            when (call.method) {
                "takeInvitation" -> {
                    val code = if (SystemClock.elapsedRealtime() < invitationDeadline)
                        pendingInvitation else null
                    pendingInvitation = null
                    invitationDeadline = 0L
                    result.success(code)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != DATASET_REQUEST) return
        val pending = datasetResult ?: return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            datasetResult = null
            pending.success(null)
            return
        }
        Thread {
            try {
                val bytes = readCsv(uri)
                runOnUiThread { finishCsv(pending) { it.success(bytes) } }
            } catch (error: IllegalArgumentException) {
                val code = when (error.message) {
                    "type" -> "type"
                    "size" -> "size"
                    else -> "unavailable"
                }
                runOnUiThread { finishCsv(pending) { it.error(code, null, null) } }
            } catch (_: IOException) {
                runOnUiThread { finishCsv(pending) { it.error("unavailable", null, null) } }
            } catch (_: RuntimeException) {
                runOnUiThread { finishCsv(pending) { it.error("unavailable", null, null) } }
            }
        }.start()
    }

    private fun finishCsv(pending: MethodChannel.Result, reply: (MethodChannel.Result) -> Unit) {
        if (datasetResult !== pending) return
        datasetResult = null
        reply(pending)
    }

    private fun readCsv(uri: Uri): ByteArray {
        require(uri.scheme == "content") { "type" }
        val name = contentResolver.query(
            uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null
        )?.use { cursor ->
            if (!cursor.moveToFirst()) return@use null
            val size = cursor.getColumnIndex(OpenableColumns.SIZE)
            require(size < 0 || cursor.isNull(size) || cursor.getLong(size) <= MAX_DATASET_BYTES) { "size" }
            val column = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (column < 0) null else cursor.getString(column)
        }
        require(name?.lowercase(Locale.ROOT)?.endsWith(".csv") == true) { "type" }
        return contentResolver.openInputStream(uri)?.use { input ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                if (count == 0) throw IOException()
                require(count <= MAX_DATASET_BYTES - output.size()) { "size" }
                output.write(buffer, 0, count)
            }
            output.toByteArray()
        } ?: throw IOException()
    }

    override fun onDestroy() {
        datasetResult?.error("unavailable", null, null)
        datasetResult = null
        super.onDestroy()
    }
}

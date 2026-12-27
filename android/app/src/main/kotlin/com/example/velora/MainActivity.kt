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
        const val DATASET_SAVE = 4402
        const val MAX_CSV_BYTES = 256 * 1024
        const val MAX_XLSX_BYTES = 1024 * 1024
    }

    private var workbookSelection = false
    private var datasetSaveBytes: ByteArray? = null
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
                call.method !in setOf("openCsv", "openDataset", "saveDataset") -> result.notImplemented()
                datasetResult != null -> result.error("busy", null, null)
                call.method == "saveDataset" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val name = call.argument<String>("name")
                    if (bytes == null || bytes.isEmpty() || bytes.size > MAX_XLSX_BYTES ||
                        name == null || !name.matches(Regex("[a-zA-Z0-9_-]{1,100}\\.xlsx"))) {
                        result.error("type", null, null)
                    } else {
                        datasetResult = result
                        datasetSaveBytes = bytes
                        try {
                            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                                putExtra(Intent.EXTRA_TITLE, name)
                            }, DATASET_SAVE)
                        } catch (_: ActivityNotFoundException) {
                            finishDataset(result) { it.error("unavailable", null, null) }
                        } catch (_: SecurityException) {
                            finishDataset(result) { it.error("unavailable", null, null) }
                        }
                    }
                }
                else -> {
                    datasetResult = result
                    workbookSelection = call.method == "openDataset"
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
        if (requestCode != DATASET_REQUEST && requestCode != DATASET_SAVE) return
        val pending = datasetResult ?: return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            finishDataset(pending) { it.success(null) }
            return
        }
        if (requestCode == DATASET_SAVE) {
            val bytes = datasetSaveBytes
            Thread {
                try {
                    require(uri.scheme == "content" && bytes != null)
                    contentResolver.openOutputStream(uri, "w")?.use { it.write(bytes) }
                        ?: throw IOException()
                    runOnUiThread { finishDataset(pending) { it.success(true) } }
                } catch (_: IOException) {
                    runOnUiThread { finishDataset(pending) { it.error("unavailable", null, null) } }
                } catch (_: RuntimeException) {
                    runOnUiThread { finishDataset(pending) { it.error("unavailable", null, null) } }
                }
            }.start()
            return
        }
        val allowWorkbook = workbookSelection
        Thread {
            try {
                val (bytes, xlsx) = readDataset(uri, allowWorkbook)
                runOnUiThread {
                    finishDataset(pending) { it.success(if (allowWorkbook) mapOf("bytes" to bytes, "xlsx" to xlsx) else bytes) }
                }
            } catch (error: IllegalArgumentException) {
                val code = when (error.message) {
                    "type" -> "type"
                    "size" -> "size"
                    else -> "unavailable"
                }
                runOnUiThread { finishDataset(pending) { it.error(code, null, null) } }
            } catch (_: IOException) {
                runOnUiThread { finishDataset(pending) { it.error("unavailable", null, null) } }
            } catch (_: RuntimeException) {
                runOnUiThread { finishDataset(pending) { it.error("unavailable", null, null) } }
            }
        }.start()
    }

    private fun finishDataset(pending: MethodChannel.Result, reply: (MethodChannel.Result) -> Unit) {
        if (datasetResult !== pending) return
        datasetResult = null
        datasetSaveBytes = null
        reply(pending)
    }

    private fun readDataset(uri: Uri, allowWorkbook: Boolean): Pair<ByteArray, Boolean> {
        require(uri.scheme == "content") { "type" }
        val (name, advertisedSize) = contentResolver.query(
            uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null
        )?.use { cursor ->
            if (!cursor.moveToFirst()) return@use null
            val size = cursor.getColumnIndex(OpenableColumns.SIZE)
            val column = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            (if (column < 0) null else cursor.getString(column)) to
                (if (size < 0 || cursor.isNull(size)) null else cursor.getLong(size))
        } ?: throw IOException()
        val label = name?.lowercase(Locale.ROOT).orEmpty()
        val xlsx = label.endsWith(".xlsx")
        require(label.endsWith(".csv") || (allowWorkbook && xlsx)) { "type" }
        val maxBytes = if (xlsx) MAX_XLSX_BYTES else MAX_CSV_BYTES
        require(advertisedSize == null || advertisedSize <= maxBytes) { "size" }
        return contentResolver.openInputStream(uri)?.use { input ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                if (count == 0) throw IOException()
                require(count <= maxBytes - output.size()) { "size" }
                output.write(buffer, 0, count)
            }
            output.toByteArray() to xlsx
        } ?: throw IOException()
    }

    override fun onDestroy() {
        datasetResult?.error("unavailable", null, null)
        datasetResult = null
        datasetSaveBytes = null
        super.onDestroy()
    }
}

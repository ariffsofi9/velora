package com.example.velora

import android.content.Intent
import android.os.Bundle
import android.os.SystemClock
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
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
}

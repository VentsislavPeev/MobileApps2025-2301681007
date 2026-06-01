package com.example.eco_echo

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts a tiny MethodChannel ("eco_echo/dnd") so the Flutter side can drive the
 * system Do Not Disturb interruption filter, used to silence notifications
 * while Deep Focus Mode is on. Replaces the unmaintained flutter_dnd plugin.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "eco_echo/dnd"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                when (call.method) {
                    // True once the user has granted "Do Not Disturb access".
                    "isAccessGranted" -> result.success(nm.isNotificationPolicyAccessGranted)

                    // Open the system screen where that access is granted.
                    "requestAccess" -> {
                        startActivity(
                            Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                        )
                        result.success(null)
                    }

                    // Suppress all notifications (full DND).
                    "silence" -> {
                        if (nm.isNotificationPolicyAccessGranted) {
                            nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
                        }
                        result.success(null)
                    }

                    // Restore normal behaviour (nothing suppressed).
                    "restore" -> {
                        if (nm.isNotificationPolicyAccessGranted) {
                            nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
                        }
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }
}

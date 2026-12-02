package com.callstoper.call_stoper

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.quicksettings.TileService
import androidx.core.content.ContextCompat

object ShieldController {
    const val ACTION_STATE_CHANGED = "com.callstoper.call_stoper.ACTION_STATE_CHANGED"

    fun setShieldActive(context: Context, active: Boolean) {
        val appCtx = context.applicationContext
        val prefs = CallStoperPrefs(appCtx)
        val wasActive = prefs.isActive
        prefs.isActive = active

        if (active && !wasActive) {
            prefs.sessionBlockedCount = 0
        }

        syncDndState(appCtx, prefs, active, wasActive)

        if (active) {
            startShieldService(appCtx)
        } else {
            stopShieldService(appCtx)
        }

        notifyStateChanged(appCtx)
    }

    fun syncDndOnSettingsChange(context: Context) {
        val appCtx = context.applicationContext
        val prefs = CallStoperPrefs(appCtx)
        if (!prefs.isActive) return

        val nm = appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (!nm.isNotificationPolicyAccessGranted) return

        try {
            if (prefs.enableDnd) {
                if (prefs.previousDndFilter == -1) {
                    prefs.previousDndFilter = nm.currentInterruptionFilter
                }
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALARMS)
            } else {
                val restore = prefs.previousDndFilter
                if (restore != -1) {
                    nm.setInterruptionFilter(restore)
                    prefs.previousDndFilter = -1
                } else {
                    nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
                }
            }
        } catch (_: SecurityException) {
        }

        ShieldForegroundService.updateNotification(appCtx)
        notifyStateChanged(appCtx)
    }

    private fun syncDndState(
        context: Context,
        prefs: CallStoperPrefs,
        active: Boolean,
        wasActive: Boolean
    ) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (!nm.isNotificationPolicyAccessGranted) return

        try {
            if (active && prefs.enableDnd) {
                if (!wasActive || prefs.previousDndFilter == -1) {
                    prefs.previousDndFilter = nm.currentInterruptionFilter
                }
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALARMS)
            } else if (!active && wasActive) {
                val restore = prefs.previousDndFilter
                if (restore != -1) {
                    nm.setInterruptionFilter(restore)
                    prefs.previousDndFilter = -1
                }
            }
        } catch (_: SecurityException) {
        }
    }

    private fun startShieldService(context: Context) {
        val intent = Intent(context, ShieldForegroundService::class.java).apply {
            action = ShieldForegroundService.ACTION_START
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                ContextCompat.startForegroundService(context, intent)
            } else {
                context.startService(intent)
            }
        } catch (_: Exception) {
        }
    }

    private fun stopShieldService(context: Context) {
        val intent = Intent(context, ShieldForegroundService::class.java)
        try {
            context.stopService(intent)
        } catch (_: Exception) {
        }
    }

    fun notifyStateChanged(context: Context) {
        val appCtx = context.applicationContext
        val intent = Intent(ACTION_STATE_CHANGED).apply {
            setPackage(appCtx.packageName)
        }
        appCtx.sendBroadcast(intent)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                TileService.requestListeningState(
                    appCtx,
                    ComponentName(appCtx, ShieldQuickTileService::class.java)
                )
            } catch (_: Exception) {
            }
        }
    }
}

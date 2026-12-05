package com.callstoper.call_stoper

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

class ShieldForegroundService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                ShieldController.setShieldActive(this, false)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE -> {
                val prefs = CallStoperPrefs(this)
                if (!prefs.isActive) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                val notification = buildNotification(this, prefs)
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.notify(NOTIFICATION_ID, notification)
                return START_STICKY
            }
            else -> {
                val prefs = CallStoperPrefs(this)
                if (!prefs.isActive) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                ensureChannel(this)
                val notification = buildNotification(this, prefs)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                    )
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
                return START_STICKY
            }
        }
    }

    companion object {
        const val ACTION_START = "com.callstoper.call_stoper.ACTION_START"
        const val ACTION_STOP = "com.callstoper.call_stoper.ACTION_STOP"
        const val ACTION_UPDATE = "com.callstoper.call_stoper.ACTION_UPDATE"

        private const val CHANNEL_ID = "callstoper_shield_channel"
        private const val NOTIFICATION_ID = 4201

        fun updateNotification(context: Context) {
            val prefs = CallStoperPrefs(context)
            if (!prefs.isActive) return
            ensureChannel(context)
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIFICATION_ID, buildNotification(context, prefs))
        }

        private fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val existing = nm.getNotificationChannel(CHANNEL_ID)
                if (existing == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        "Bouclier CallStoper",
                        NotificationManager.IMPORTANCE_LOW
                    ).apply {
                        description = "Indique quand la protection anti-appels est active pendant tes parties."
                        setShowBadge(false)
                    }
                    nm.createNotificationChannel(channel)
                }
            }
        }

        private fun buildNotification(context: Context, prefs: CallStoperPrefs): Notification {
            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(
                context,
                1,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val stopIntent = Intent(context, ShieldForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            val stopPending = PendingIntent.getService(
                context,
                2,
                stopIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val modeLabel = if (prefs.mode == CallStoperPrefs.MODE_BLOCK_ALL) {
                "Mode Tout bloquer"
            } else {
                "Mode Liste noire"
            }
            val count = prefs.sessionBlockedCount
            val countText = when (count) {
                0 -> "Aucun appel bloqué sur cette session"
                1 -> "1 appel bloqué sur cette session"
                else -> "$count appels bloqués sur cette session"
            }
            val finalText = if (prefs.isCallForwardActive) {
                "$countText • Renvoi 4G actif (##21# pour couper)"
            } else {
                countText
            }

            return NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_shield_tile)
                .setContentTitle("CallStoper actif — $modeLabel")
                .setContentText(finalText)
                .setOngoing(true)
                .setSilent(true)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setContentIntent(openPending)
                .addAction(
                    android.R.drawable.ic_menu_close_clear_cancel,
                    "Désactiver",
                    stopPending
                )
                .build()
        }
    }
}

package com.callstoper.call_stoper

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

class ShieldNotificationListenerService : NotificationListenerService() {

    // Prevent logging / firing decline repeatedly for rapid updates of the same call notification
    private val recentHandledCalls = ConcurrentHashMap<String, Long>()

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        if (pkg == packageName) return

        val prefs = CallStoperPrefs(this)
        if (!prefs.isActive) return

        val notification = sbn.notification ?: return
        val extras = notification.extras

        val title = extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val text = extras?.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        val subText = extras?.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()?.trim().orEmpty()
        val bigText = extras?.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim().orEmpty()

        val isWhatsApp = pkg == PKG_WHATSAPP || pkg == PKG_WHATSAPP_BUSINESS
        val isIncomingCall = isIncomingVoipCall(notification, isWhatsApp, title, text, subText, bigText)

        if (isIncomingCall) {
            if (isWhatsApp && !prefs.blockWhatsappCalls) {
                return
            }
            // For other VoIP apps (Messenger, Telegram, etc.), only intercept in BLOCK_ALL or if matched
            if (!isWhatsApp && !prefs.blockWhatsappCalls) {
                return
            }

            val callerTitle = resolveCallerTitle(title, text, subText)
            val callerPhoneGuess = extractPhoneCandidate(callerTitle, text)
            val shouldBlock = prefs.shouldBlock(callerPhoneGuess, callerTitle)

            if (shouldBlock) {
                val declined = tryTriggerDeclineAction(notification)
                try {
                    cancelNotification(sbn.key)
                } catch (_: Exception) {
                }

                val dedupeKey = "$pkg|${callerTitle.lowercase()}"
                val now = System.currentTimeMillis()
                val last = recentHandledCalls[dedupeKey] ?: 0L
                if (now - last > 4000L) {
                    recentHandledCalls[dedupeKey] = now
                    pruneOldEntries(now)

                    prefs.addBlockedLog(
                        BlockedEvent(
                            id = UUID.randomUUID().toString(),
                            timestamp = now,
                            callerName = callerTitle.ifBlank { if (isWhatsApp) "Appel WhatsApp" else "Appel VoIP" },
                            callerNumber = callerPhoneGuess,
                            source = if (isWhatsApp) "WHATSAPP" else "VOIP",
                            action = if (declined) "DECLINED" else "MUTED",
                            mode = prefs.mode
                        )
                    )
                    ShieldForegroundService.updateNotification(this)
                    ShieldController.notifyStateChanged(this)
                }
            }
            return
        }

        // Non-call notifications handling while Gaming Shield is active
        if (isSystemProtectedPackage(pkg)) return
        if (sbn.isOngoing) return

        // In BLOCK_LIST mode, also silence WhatsApp messages from blacklisted people
        if (isWhatsApp && prefs.mode == CallStoperPrefs.MODE_BLOCK_LIST) {
            val callerPhoneGuess = extractPhoneCandidate(title, text)
            if (prefs.matchesBlacklist(callerPhoneGuess, title)) {
                try {
                    cancelNotification(sbn.key)
                } catch (_: Exception) {
                }
                return
            }
        }

        // If user enabled "Bloquer toutes les notifications", dismiss distracting banners
        if (prefs.blockAllNotifications) {
            try {
                cancelNotification(sbn.key)
            } catch (_: Exception) {
            }
        }
    }

    private fun isIncomingVoipCall(
        notification: Notification,
        isWhatsApp: Boolean,
        title: String,
        text: String,
        subText: String,
        bigText: String
    ): Boolean {
        if (notification.category == Notification.CATEGORY_CALL) {
            return true
        }
        if (isWhatsApp && notification.fullScreenIntent != null) {
            return true
        }

        val combined = "$text $subText $bigText".lowercase()
        val hasCallKeywords = CALL_TEXT_KEYWORDS.any { combined.contains(it) }
        if (isWhatsApp && hasCallKeywords) {
            return true
        }

        val actions = notification.actions ?: return false
        val hasDeclineAction = actions.any { action ->
            val label = action.title?.toString()?.lowercase().orEmpty()
            DECLINE_KEYWORDS.any { label.contains(it) }
        }
        val hasAnswerAction = actions.any { action ->
            val label = action.title?.toString()?.lowercase().orEmpty()
            ANSWER_KEYWORDS.any { label.contains(it) }
        }

        return (hasDeclineAction && hasAnswerAction) || (isWhatsApp && hasDeclineAction)
    }

    private fun tryTriggerDeclineAction(notification: Notification): Boolean {
        val actions = notification.actions ?: return false
        if (actions.isEmpty()) return false

        // 1. Direct keyword match on action title (works across French, English, Spanish, etc.)
        for (action in actions) {
            val label = action.title?.toString()?.lowercase()?.trim().orEmpty()
            if (DECLINE_KEYWORDS.any { label.contains(it) }) {
                return sendActionIntent(action)
            }
        }

        // 2. If there are 2 actions and one clearly matches "Answer", fire the other one!
        if (actions.size == 2) {
            val label0 = actions[0].title?.toString()?.lowercase()?.trim().orEmpty()
            val label1 = actions[1].title?.toString()?.lowercase()?.trim().orEmpty()
            val is0Answer = ANSWER_KEYWORDS.any { label0.contains(it) }
            val is1Answer = ANSWER_KEYWORDS.any { label1.contains(it) }

            if (is1Answer && !is0Answer) {
                return sendActionIntent(actions[0])
            }
            if (is0Answer && !is1Answer) {
                return sendActionIntent(actions[1])
            }
            // Last resort only for CATEGORY_CALL notifications where neither matched answer
            if (notification.category == Notification.CATEGORY_CALL && !is0Answer) {
                return sendActionIntent(actions[0])
            }
        }

        return false
    }

    private fun sendActionIntent(action: Notification.Action): Boolean {
        return try {
            action.actionIntent?.send()
            action.actionIntent != null
        } catch (_: Exception) {
            false
        }
    }

    private fun resolveCallerTitle(title: String, text: String, subText: String): String {
        val genericTitles = setOf("whatsapp", "whatsapp business", "appel entrant", "incoming call")
        if (title.isNotBlank() && !genericTitles.contains(title.lowercase())) {
            return title
        }
        if (subText.isNotBlank() && !genericTitles.contains(subText.lowercase())) {
            return subText
        }
        return title.ifBlank { text }
    }

    private fun extractPhoneCandidate(title: String, text: String): String {
        val phoneRegex = Regex("""\+?\d[\d\s\-().]{6,}\d""")
        phoneRegex.find(title)?.let { return it.value.trim() }
        phoneRegex.find(text)?.let { return it.value.trim() }
        return ""
    }

    private fun isSystemProtectedPackage(pkg: String): Boolean {
        return pkg == "android" ||
            pkg == "com.android.systemui" ||
            pkg == "com.android.phone" ||
            pkg == "com.android.telecom" ||
            pkg == "com.android.deskclock" ||
            pkg == "com.google.android.deskclock"
    }

    private fun pruneOldEntries(now: Long) {
        val iterator = recentHandledCalls.entries.iterator()
        while (iterator.hasNext()) {
            val entry = iterator.next()
            if (now - entry.value > 30_000L) {
                iterator.remove()
            }
        }
    }

    companion object {
        private const val PKG_WHATSAPP = "com.whatsapp"
        private const val PKG_WHATSAPP_BUSINESS = "com.whatsapp.w4b"

        private val CALL_TEXT_KEYWORDS = listOf(
            "appel vocal",
            "appel vidéo",
            "appel video",
            "appel entrant",
            "appel whatsapp",
            "incoming voice call",
            "incoming video call",
            "incoming call",
            "voice call",
            "video call",
            "whatsapp voice",
            "whatsapp video",
            "llamada entrante",
            "eingehender anruf"
        )

        private val DECLINE_KEYWORDS = listOf(
            "refus",
            "rejet",
            "declin",
            "reject",
            "dismiss",
            "ignor",
            "raccroch",
            "hang up",
            "hangup",
            "end call",
            "termin",
            "annul",
            "rechaz",
            "ablehn"
        )

        private val ANSWER_KEYWORDS = listOf(
            "répond",
            "repond",
            "answer",
            "accept",
            "décroch",
            "decroch",
            "contest",
            "annehm"
        )
    }
}

package com.callstoper.call_stoper

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.text.Normalizer
import java.util.UUID

data class ContactEntry(
    val id: String,
    val name: String,
    val phone: String
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("name", name)
        put("phone", phone)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "id" to id,
        "name" to name,
        "phone" to phone
    )

    companion object {
        fun fromJson(obj: JSONObject): ContactEntry = ContactEntry(
            id = obj.optString("id", UUID.randomUUID().toString()),
            name = obj.optString("name", ""),
            phone = obj.optString("phone", "")
        )

        fun fromMap(map: Map<*, *>): ContactEntry = ContactEntry(
            id = (map["id"] as? String)?.takeIf { it.isNotBlank() } ?: UUID.randomUUID().toString(),
            name = (map["name"] as? String).orEmpty().trim(),
            phone = (map["phone"] as? String).orEmpty().trim()
        )
    }
}

data class BlockedEvent(
    val id: String,
    val timestamp: Long,
    val callerName: String,
    val callerNumber: String,
    val source: String, // "PHONE", "WHATSAPP", "VOIP", "NOTIFICATION"
    val action: String, // "REJECTED", "DECLINED", "MUTED"
    val mode: String
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("timestamp", timestamp)
        put("callerName", callerName)
        put("callerNumber", callerNumber)
        put("source", source)
        put("action", action)
        put("mode", mode)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "id" to id,
        "timestamp" to timestamp,
        "callerName" to callerName,
        "callerNumber" to callerNumber,
        "source" to source,
        "action" to action,
        "mode" to mode
    )

    companion object {
        fun fromJson(obj: JSONObject): BlockedEvent = BlockedEvent(
            id = obj.optString("id", UUID.randomUUID().toString()),
            timestamp = obj.optLong("timestamp", System.currentTimeMillis()),
            callerName = obj.optString("callerName", ""),
            callerNumber = obj.optString("callerNumber", ""),
            source = obj.optString("source", "PHONE"),
            action = obj.optString("action", "REJECTED"),
            mode = obj.optString("mode", CallStoperPrefs.MODE_BLOCK_ALL)
        )
    }
}

class CallStoperPrefs(context: Context) {

    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    var isActive: Boolean
        get() = prefs.getBoolean(KEY_IS_ACTIVE, false)
        set(value) = prefs.edit().putBoolean(KEY_IS_ACTIVE, value).apply()

    var mode: String
        get() = prefs.getString(KEY_MODE, MODE_BLOCK_ALL) ?: MODE_BLOCK_ALL
        set(value) {
            val safe = if (value == MODE_BLOCK_LIST) MODE_BLOCK_LIST else MODE_BLOCK_ALL
            prefs.edit().putString(KEY_MODE, safe).apply()
        }

    var blockClassicCalls: Boolean
        get() = prefs.getBoolean(KEY_BLOCK_CLASSIC_CALLS, true)
        set(value) = prefs.edit().putBoolean(KEY_BLOCK_CLASSIC_CALLS, value).apply()

    var blockWhatsappCalls: Boolean
        get() = prefs.getBoolean(KEY_BLOCK_WHATSAPP_CALLS, true)
        set(value) = prefs.edit().putBoolean(KEY_BLOCK_WHATSAPP_CALLS, value).apply()

    var blockAllNotifications: Boolean
        get() = prefs.getBoolean(KEY_BLOCK_ALL_NOTIFICATIONS, true)
        set(value) = prefs.edit().putBoolean(KEY_BLOCK_ALL_NOTIFICATIONS, value).apply()

    var enableDnd: Boolean
        get() = prefs.getBoolean(KEY_ENABLE_DND, true)
        set(value) = prefs.edit().putBoolean(KEY_ENABLE_DND, value).apply()

    var previousDndFilter: Int
        get() = prefs.getInt(KEY_PREVIOUS_DND_FILTER, -1)
        set(value) = prefs.edit().putInt(KEY_PREVIOUS_DND_FILTER, value).apply()

    var sessionBlockedCount: Int
        get() = prefs.getInt(KEY_SESSION_BLOCKED_COUNT, 0)
        set(value) = prefs.edit().putInt(KEY_SESSION_BLOCKED_COUNT, value).apply()

    var forwardTargetNumber: String
        get() = prefs.getString(KEY_FORWARD_TARGET_NUMBER, "") ?: ""
        set(value) = prefs.edit().putString(KEY_FORWARD_TARGET_NUMBER, sanitizeDialNumber(value)).apply()

    var isCallForwardActive: Boolean
        get() = prefs.getBoolean(KEY_IS_CALL_FORWARD_ACTIVE, false)
        set(value) = prefs.edit().putBoolean(KEY_IS_CALL_FORWARD_ACTIVE, value).apply()

    fun getWhitelist(): List<ContactEntry> = readContactList(KEY_WHITELIST)

    fun saveWhitelist(entries: List<ContactEntry>) = writeContactList(KEY_WHITELIST, entries)

    fun getBlacklist(): List<ContactEntry> = readContactList(KEY_BLACKLIST)

    fun saveBlacklist(entries: List<ContactEntry>) = writeContactList(KEY_BLACKLIST, entries)

    fun getBlockedLogs(): List<BlockedEvent> {
        val raw = prefs.getString(KEY_BLOCKED_LOGS, "[]") ?: "[]"
        val list = mutableListOf<BlockedEvent>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                list.add(BlockedEvent.fromJson(obj))
            }
        } catch (_: Exception) {
        }
        return list
    }

    fun addBlockedLog(event: BlockedEvent) {
        val current = getBlockedLogs().toMutableList()
        current.add(0, event)
        val trimmed = if (current.size > MAX_LOGS) current.subList(0, MAX_LOGS) else current
        val arr = JSONArray()
        trimmed.forEach { arr.put(it.toJson()) }
        prefs.edit()
            .putString(KEY_BLOCKED_LOGS, arr.toString())
            .putInt(KEY_SESSION_BLOCKED_COUNT, sessionBlockedCount + 1)
            .apply()
    }

    fun clearBlockedLogs() {
        prefs.edit()
            .putString(KEY_BLOCKED_LOGS, "[]")
            .putInt(KEY_SESSION_BLOCKED_COUNT, 0)
            .apply()
    }

    /**
     * Determines whether an incoming call (classic or WhatsApp) should be blocked
     * given the current mode and lists.
     */
    fun shouldBlock(callerNumber: String?, callerName: String?): Boolean {
        return when (mode) {
            MODE_BLOCK_ALL -> {
                val allowed = matchesAny(getWhitelist(), callerNumber, callerName)
                !allowed
            }
            MODE_BLOCK_LIST -> {
                matchesAny(getBlacklist(), callerNumber, callerName)
            }
            else -> true
        }
    }

    fun matchesBlacklist(callerNumber: String?, callerName: String?): Boolean {
        return matchesAny(getBlacklist(), callerNumber, callerName)
    }

    private fun matchesAny(
        entries: List<ContactEntry>,
        callerNumber: String?,
        callerName: String?
    ): Boolean {
        if (entries.isEmpty()) return false
        val normIncomingPhone = normalizePhone(callerNumber)
        val normIncomingName = normalizeName(callerName)
        // Sometimes WhatsApp puts the phone number inside the title (callerName)
        val phoneFromName = normalizePhone(callerName)

        for (entry in entries) {
            val normEntryPhone = normalizePhone(entry.phone)
            val normEntryName = normalizeName(entry.name)

            if (normEntryPhone.isNotEmpty()) {
                if (phonesMatch(normIncomingPhone, normEntryPhone) ||
                    phonesMatch(phoneFromName, normEntryPhone)
                ) {
                    return true
                }
            }

            if (normEntryName.isNotEmpty() && normIncomingName.isNotEmpty()) {
                if (namesMatch(normIncomingName, normEntryName)) {
                    return true
                }
            }
        }
        return false
    }

    private fun readContactList(key: String): List<ContactEntry> {
        val raw = prefs.getString(key, "[]") ?: "[]"
        val list = mutableListOf<ContactEntry>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                list.add(ContactEntry.fromJson(obj))
            }
        } catch (_: Exception) {
        }
        return list
    }

    private fun writeContactList(key: String, entries: List<ContactEntry>) {
        val arr = JSONArray()
        entries.forEach { arr.put(it.toJson()) }
        prefs.edit().putString(key, arr.toString()).apply()
    }

    companion object {
        const val PREFS_NAME = "callstoper_prefs"
        const val MODE_BLOCK_ALL = "BLOCK_ALL"
        const val MODE_BLOCK_LIST = "BLOCK_LIST"

        private const val KEY_IS_ACTIVE = "is_active"
        private const val KEY_MODE = "mode"
        private const val KEY_BLOCK_CLASSIC_CALLS = "block_classic_calls"
        private const val KEY_BLOCK_WHATSAPP_CALLS = "block_whatsapp_calls"
        private const val KEY_BLOCK_ALL_NOTIFICATIONS = "block_all_notifications"
        private const val KEY_ENABLE_DND = "enable_dnd"
        private const val KEY_PREVIOUS_DND_FILTER = "previous_dnd_filter"
        private const val KEY_SESSION_BLOCKED_COUNT = "session_blocked_count"
        private const val KEY_FORWARD_TARGET_NUMBER = "forward_target_number"
        private const val KEY_IS_CALL_FORWARD_ACTIVE = "is_call_forward_active"
        private const val KEY_WHITELIST = "whitelist_json"
        private const val KEY_BLACKLIST = "blacklist_json"
        private const val KEY_BLOCKED_LOGS = "blocked_logs_json"
        private const val MAX_LOGS = 150

        fun sanitizeDialNumber(raw: String?): String {
            if (raw.isNullOrBlank()) return ""
            return raw.trim().filterIndexed { index, ch ->
                ch.isDigit() || (ch == '+' && index == 0)
            }
        }

        fun normalizePhone(raw: String?): String {
            if (raw.isNullOrBlank()) return ""
            var digits = raw.filter { it.isDigit() }
            while (digits.startsWith("00") && digits.length > 8) {
                digits = digits.substring(2)
            }
            return digits
        }

        fun phonesMatch(a: String, b: String): Boolean {
            if (a.isEmpty() || b.isEmpty()) return false
            if (a == b) return true
            // Compare last 8 digits to match local vs international formats (+33/+225/+237 vs 0...)
            if (a.length >= 8 && b.length >= 8) {
                val tailA = a.takeLast(8)
                val tailB = b.takeLast(8)
                if (tailA == tailB) return true
            }
            return false
        }

        fun normalizeName(raw: String?): String {
            if (raw.isNullOrBlank()) return ""
            val decomposed = Normalizer.normalize(raw.trim().lowercase(), Normalizer.Form.NFD)
            return decomposed
                .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
                .replace(Regex("\\s+"), " ")
                .trim()
        }

        fun namesMatch(incoming: String, target: String): Boolean {
            if (incoming == target) return true
            // Avoid matching tiny 1-2 char nicknames accidentally inside unrelated names
            if (target.length >= 3) {
                if (incoming.contains(target)) return true
            }
            if (incoming.length >= 3 && target.contains(incoming)) {
                return true
            }
            return false
        }
    }
}

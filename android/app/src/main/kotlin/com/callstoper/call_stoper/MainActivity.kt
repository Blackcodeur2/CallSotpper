package com.callstoper.call_stoper

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.app.role.RoleManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.ContactsContract
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var eventSink: EventChannel.EventSink? = null
    private var pendingContactResult: MethodChannel.Result? = null
    private var pendingRoleResult: MethodChannel.Result? = null
    private var receiverRegistered = false

    private val stateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            pushStateUpdate()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMethodCall(call, result)
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    registerStateReceiver()
                    pushStateUpdate()
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    unregisterStateReceiver()
                }
            })
    }

    override fun onResume() {
        super.onResume()
        pushStateUpdate()
    }

    override fun onDestroy() {
        unregisterStateReceiver()
        super.onDestroy()
    }

    private fun registerStateReceiver() {
        if (receiverRegistered) return
        val filter = IntentFilter(ShieldController.ACTION_STATE_CHANGED)
        ContextCompat.registerReceiver(
            this,
            stateReceiver,
            filter,
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
        receiverRegistered = true
    }

    private fun unregisterStateReceiver() {
        if (!receiverRegistered) return
        try {
            unregisterReceiver(stateReceiver)
        } catch (_: Exception) {
        }
        receiverRegistered = false
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val prefs = CallStoperPrefs(this)

        when (call.method) {
            "getState" -> {
                result.success(buildFullStateMap())
            }

            "setActive" -> {
                val active = call.argument<Boolean>("active") ?: false
                ShieldController.setShieldActive(this, active)
                result.success(buildFullStateMap())
            }

            "setMode" -> {
                val mode = call.argument<String>("mode") ?: CallStoperPrefs.MODE_BLOCK_ALL
                prefs.mode = mode
                ShieldForegroundService.updateNotification(this)
                ShieldController.notifyStateChanged(this)
                result.success(buildFullStateMap())
            }

            "updateSettings" -> {
                call.argument<Boolean>("blockClassicCalls")?.let { prefs.blockClassicCalls = it }
                call.argument<Boolean>("blockWhatsappCalls")?.let { prefs.blockWhatsappCalls = it }
                call.argument<Boolean>("blockAllNotifications")?.let { prefs.blockAllNotifications = it }
                call.argument<Boolean>("enableDnd")?.let { prefs.enableDnd = it }
                ShieldController.syncDndOnSettingsChange(this)
                result.success(buildFullStateMap())
            }

            "saveWhitelist" -> {
                val rawList = call.argument<List<*>>("contacts") ?: emptyList<Any>()
                val entries = rawList.mapNotNull { it as? Map<*, *> }.map { ContactEntry.fromMap(it) }
                prefs.saveWhitelist(entries)
                ShieldController.notifyStateChanged(this)
                result.success(buildFullStateMap())
            }

            "saveBlacklist" -> {
                val rawList = call.argument<List<*>>("contacts") ?: emptyList<Any>()
                val entries = rawList.mapNotNull { it as? Map<*, *> }.map { ContactEntry.fromMap(it) }
                prefs.saveBlacklist(entries)
                ShieldController.notifyStateChanged(this)
                result.success(buildFullStateMap())
            }

            "clearLogs" -> {
                prefs.clearBlockedLogs()
                ShieldForegroundService.updateNotification(this)
                ShieldController.notifyStateChanged(this)
                result.success(buildFullStateMap())
            }

            "testRule" -> {
                val name = call.argument<String>("name")
                val phone = call.argument<String>("phone")
                val blocked = prefs.shouldBlock(phone, name)
                result.success(
                    mapOf(
                        "blocked" to blocked,
                        "mode" to prefs.mode,
                        "isActive" to prefs.isActive
                    )
                )
            }

            "getPermissionsStatus" -> {
                result.success(buildPermissionsMap())
            }

            "requestCallScreeningRole" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val roleManager = getSystemService(RoleManager::class.java)
                    if (roleManager != null && roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) {
                        if (roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)) {
                            result.success(true)
                        } else {
                            pendingRoleResult?.success(false)
                            pendingRoleResult = result
                            val intent = roleManager.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING)
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_CALL_SCREENING_ROLE)
                        }
                    } else {
                        result.success(false)
                    }
                } else {
                    result.success(false)
                }
            }

            "openNotificationListenerSettings" -> {
                try {
                    val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            "openDndSettings" -> {
                try {
                    val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            "requestBatteryOptimizationExemption" -> {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                        startActivity(intent)
                    }
                    result.success(true)
                } catch (_: Exception) {
                    try {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
            }

            "requestPostNotificationsPermission" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        REQ_POST_NOTIFICATIONS
                    )
                }
                result.success(true)
            }

            "openMobileNetworkSettings" -> {
                val opened = tryStartIntent(Settings.ACTION_DATA_ROAMING_SETTINGS) ||
                    tryStartIntent(Settings.ACTION_NETWORK_OPERATOR_SETTINGS) ||
                    tryStartIntent(Settings.ACTION_WIRELESS_SETTINGS)
                result.success(opened)
            }

            "saveForwardConfig" -> {
                val target = call.argument<String>("forwardTargetNumber").orEmpty()
                prefs.forwardTargetNumber = target
                ShieldController.notifyStateChanged(this)
                result.success(buildFullStateMap())
            }

            "setForwardActiveState" -> {
                val active = call.argument<Boolean>("active") ?: false
                prefs.isCallForwardActive = active
                ShieldForegroundService.updateNotification(this)
                ShieldController.notifyStateChanged(this)
                result.success(buildFullStateMap())
            }

            "requestCallPhonePermission" -> {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.CALL_PHONE),
                    REQ_CALL_PHONE
                )
                result.success(true)
            }

            "launchMmiCode" -> {
                val code = call.argument<String>("code").orEmpty().trim()
                val directCall = call.argument<Boolean>("directCall") ?: false
                if (code.isEmpty()) {
                    result.success(mapOf("launched" to false, "usedDirectCall" to false))
                } else {
                    val uri = Uri.fromParts("tel", code, null)
                    val canDirect = directCall && isCallPhoneGranted()
                    val action = if (canDirect) Intent.ACTION_CALL else Intent.ACTION_DIAL
                    val launched = try {
                        startActivity(Intent(action, uri))
                        true
                    } catch (_: Exception) {
                        if (canDirect) {
                            try {
                                startActivity(Intent(Intent.ACTION_DIAL, uri))
                                true
                            } catch (_: Exception) {
                                false
                            }
                        } else {
                            false
                        }
                    }
                    result.success(mapOf("launched" to launched, "usedDirectCall" to canDirect))
                }
            }

            "pickContact" -> {
                try {
                    pendingContactResult?.success(null)
                    pendingContactResult = result
                    val intent = Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, REQ_PICK_CONTACT)
                } catch (_: Exception) {
                    pendingContactResult = null
                    result.success(null)
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun tryStartIntent(action: String): Boolean {
        return try {
            startActivity(Intent(action))
            true
        } catch (_: Exception) {
            false
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        when (requestCode) {
            REQ_CALL_SCREENING_ROLE -> {
                val granted = isCallScreeningHeld()
                pendingRoleResult?.success(granted)
                pendingRoleResult = null
                pushStateUpdate()
            }

            REQ_PICK_CONTACT -> {
                val res = pendingContactResult
                pendingContactResult = null
                if (res == null) return

                if (resultCode == Activity.RESULT_OK && data?.data != null) {
                    val contact = readPickedContact(data.data!!)
                    res.success(contact)
                } else {
                    res.success(null)
                }
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        pushStateUpdate()
    }

    private fun readPickedContact(contactUri: Uri): Map<String, String>? {
        return try {
            val projection = arrayOf(
                ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                ContactsContract.CommonDataKinds.Phone.NUMBER
            )
            contentResolver.query(contactUri, projection, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIdx = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
                    val numIdx = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.NUMBER)
                    val name = if (nameIdx >= 0) cursor.getString(nameIdx).orEmpty().trim() else ""
                    val phone = if (numIdx >= 0) cursor.getString(numIdx).orEmpty().trim() else ""
                    mapOf("name" to name, "phone" to phone)
                } else {
                    null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun pushStateUpdate() {
        val sink = eventSink ?: return
        runOnUiThread {
            try {
                sink.success(buildFullStateMap())
            } catch (_: Exception) {
            }
        }
    }

    private fun buildFullStateMap(): Map<String, Any> {
        val prefs = CallStoperPrefs(this)
        return mapOf(
            "isActive" to prefs.isActive,
            "mode" to prefs.mode,
            "blockClassicCalls" to prefs.blockClassicCalls,
            "blockWhatsappCalls" to prefs.blockWhatsappCalls,
            "blockAllNotifications" to prefs.blockAllNotifications,
            "enableDnd" to prefs.enableDnd,
            "sessionBlockedCount" to prefs.sessionBlockedCount,
            "forwardTargetNumber" to prefs.forwardTargetNumber,
            "isCallForwardActive" to prefs.isCallForwardActive,
            "whitelist" to prefs.getWhitelist().map { it.toMap() },
            "blacklist" to prefs.getBlacklist().map { it.toMap() },
            "logs" to prefs.getBlockedLogs().map { it.toMap() },
            "permissions" to buildPermissionsMap(),
            "androidSdkInt" to Build.VERSION.SDK_INT
        )
    }

    private fun buildPermissionsMap(): Map<String, Boolean> {
        return mapOf(
            "callScreening" to isCallScreeningHeld(),
            "notificationListener" to isNotificationListenerEnabled(),
            "dndAccess" to isDndAccessGranted(),
            "batteryOptimization" to isIgnoringBatteryOptimizations(),
            "postNotifications" to isPostNotificationsGranted(),
            "callPhone" to isCallPhoneGranted()
        )
    }

    private fun isCallScreeningHeld(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val roleManager = getSystemService(RoleManager::class.java) ?: return false
        return roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val enabledListeners = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners"
        ) ?: return false
        val expected = ComponentName(this, ShieldNotificationListenerService::class.java)
        return enabledListeners.split(":").any { raw ->
            ComponentName.unflattenFromString(raw) == expected
        }
    }

    private fun isDndAccessGranted(): Boolean {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        return nm.isNotificationPolicyAccessGranted
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return false
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun isPostNotificationsGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun isCallPhoneGranted(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.CALL_PHONE
        ) == PackageManager.PERMISSION_GRANTED
    }

    companion object {
        private const val METHOD_CHANNEL = "com.callstoper.call_stoper/shield"
        private const val EVENT_CHANNEL = "com.callstoper.call_stoper/events"
        private const val REQ_CALL_SCREENING_ROLE = 2001
        private const val REQ_PICK_CONTACT = 2002
        private const val REQ_POST_NOTIFICATIONS = 2003
        private const val REQ_CALL_PHONE = 2004
    }
}

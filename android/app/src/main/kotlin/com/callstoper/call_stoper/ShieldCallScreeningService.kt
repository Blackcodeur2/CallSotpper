package com.callstoper.call_stoper

import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.ContactsContract
import android.telecom.Call
import android.telecom.CallScreeningService
import androidx.core.content.ContextCompat
import java.util.UUID

class ShieldCallScreeningService : CallScreeningService() {

    override fun onScreenCall(callDetails: Call.Details) {
        val prefs = CallStoperPrefs(this)

        // Only screen incoming calls
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            callDetails.callDirection != Call.Details.DIRECTION_INCOMING
        ) {
            respondToCall(callDetails, CallResponse.Builder().build())
            return
        }

        if (!prefs.isActive || !prefs.blockClassicCalls) {
            respondToCall(callDetails, CallResponse.Builder().build())
            return
        }

        val rawNumber = callDetails.handle?.schemeSpecificPart?.trim().orEmpty()
        val contactName = resolveContactName(rawNumber)

        val shouldBlock = prefs.shouldBlock(rawNumber, contactName)

        if (shouldBlock) {
            val response = CallResponse.Builder()
                .setDisallowCall(true)
                .setRejectCall(true)
                .setSkipCallLog(false)
                .setSkipNotification(true)
                .build()
            respondToCall(callDetails, response)

            val displayName = contactName.ifBlank {
                rawNumber.ifBlank { "Numéro masqué" }
            }
            prefs.addBlockedLog(
                BlockedEvent(
                    id = UUID.randomUUID().toString(),
                    timestamp = System.currentTimeMillis(),
                    callerName = displayName,
                    callerNumber = rawNumber,
                    source = "PHONE",
                    action = "REJECTED",
                    mode = prefs.mode
                )
            )
            ShieldForegroundService.updateNotification(this)
            ShieldController.notifyStateChanged(this)
        } else {
            respondToCall(callDetails, CallResponse.Builder().build())
        }
    }

    private fun resolveContactName(phoneNumber: String): String {
        if (phoneNumber.isBlank()) return ""
        val hasPermission = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_CONTACTS
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasPermission) return ""

        return try {
            val uri = Uri.withAppendedPath(
                ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
                Uri.encode(phoneNumber)
            )
            contentResolver.query(
                uri,
                arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    cursor.getString(0).orEmpty()
                } else {
                    ""
                }
            }.orEmpty()
        } catch (_: Exception) {
            ""
        }
    }
}

package com.callstoper.call_stoper

import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi

@RequiresApi(Build.VERSION_CODES.N)
class ShieldQuickTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        refreshTile()
    }

    override fun onClick() {
        super.onClick()
        val prefs = CallStoperPrefs(this)
        ShieldController.setShieldActive(this, !prefs.isActive)
        refreshTile()
    }

    private fun refreshTile() {
        val tile = qsTile ?: return
        val prefs = CallStoperPrefs(this)
        val active = prefs.isActive

        tile.state = if (active) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = "CallStoper"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = if (active) {
                if (prefs.mode == CallStoperPrefs.MODE_BLOCK_ALL) "Tout bloquer" else "Liste noire"
            } else {
                "Désactivé"
            }
        }
        tile.updateTile()
    }
}

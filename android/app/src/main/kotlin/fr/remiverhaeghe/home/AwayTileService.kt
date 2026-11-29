package fr.remiverhaeghe.home

import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** Tuile des réglages rapides : allumée quand la maison est en absence, un appui bascule. */
class AwayTileService : TileService() {
    override fun onStartListening() {
        refresh()
    }

    override fun onClick() {
        val action = if (NativeCommands.isAway(this)) {
            NativeCommands.ACTION_BACK
        } else {
            NativeCommands.ACTION_AWAY
        }
        NativeCommands.handle(this, action)
        refresh()
    }

    private fun refresh() {
        val tile = qsTile ?: return
        tile.label = getString(R.string.tile_away_label)
        tile.state = if (NativeCommands.isAway(this)) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.updateTile()
    }
}

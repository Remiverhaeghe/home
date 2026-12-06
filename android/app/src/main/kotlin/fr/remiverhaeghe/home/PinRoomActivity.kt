package fr.remiverhaeghe.home

import android.app.Activity
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle

/**
 * Reçoit la demande d'épinglage d'une pièce (`home-pin:///<nom>`) envoyée par l'appli et demande à
 * Android d'ajouter un raccourci sur l'écran d'accueil ; Android demande confirmation à
 * l'utilisateur. Le raccourci ouvre `home:///piece/<nom>`, que l'appli lit au démarrage. Aucune
 * interface, rien n'est envoyé sur Internet.
 */
class PinRoomActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val room = intent?.data?.lastPathSegment
        if (!room.isNullOrBlank() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(ShortcutManager::class.java)
            if (manager != null && manager.isRequestPinShortcutSupported) {
                val open = Intent(Intent.ACTION_VIEW, Uri.parse("home:///piece/" + Uri.encode(room)))
                    .setClassName(packageName, "$packageName.MainActivity")
                val info = ShortcutInfo.Builder(this, "room-$room")
                    .setShortLabel(room)
                    .setLongLabel(room)
                    .setIcon(Icon.createWithResource(this, R.mipmap.ic_launcher))
                    .setIntent(open)
                    .build()
                manager.requestPinShortcut(info, null)
            }
        }
        finish()
    }
}

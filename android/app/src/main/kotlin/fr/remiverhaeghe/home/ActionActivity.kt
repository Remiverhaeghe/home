package fr.remiverhaeghe.home

import android.app.Activity
import android.os.Bundle

/**
 * Cible des raccourcis d'appli (appui long sur l'icône) : note la demande et se ferme, sans rien
 * afficher. Pas d'interface, donc pas de moteur Flutter à démarrer.
 */
class ActionActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        NativeCommands.handle(this, intent?.action)
        finish()
    }
}

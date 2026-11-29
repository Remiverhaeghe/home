package fr.remiverhaeghe.home

import android.content.Context
import android.widget.Toast
import org.json.JSONObject
import java.io.File
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId

/**
 * Demandes que l'Android natif adresse à Home : le widget, la tuile de réglages rapides et les
 * raccourcis d'appli n'ont pas de moteur Dart, ils notent la demande dans `commandes_natives.jsonl`.
 * Le service de relevé la prend au tour suivant, ou l'appli à sa prochaine ouverture (voir
 * `lib/storage/native_inbox.dart`). Les noms d'action sont ceux de `NativeAction` côté Dart.
 */
object NativeCommands {
    const val ACTION_AWAY = "fr.remiverhaeghe.home.ACTION_AWAY"
    const val ACTION_BACK = "fr.remiverhaeghe.home.ACTION_BACK"

    private const val AWAY = "away"
    private const val BACK = "back"

    private fun folder(context: Context) = File(context.dataDir, "app_flutter")

    private fun inbox(context: Context) = File(folder(context), "commandes_natives.jsonl")

    /** Note « absent » ou « retour » selon l'action Android reçue ; false pour une autre action. */
    fun handle(context: Context, androidAction: String?): Boolean {
        val name = when (androidAction) {
            ACTION_AWAY -> AWAY
            ACTION_BACK -> BACK
            else -> return false
        }
        post(context, name)
        Toast.makeText(
            context,
            if (name == AWAY) "Absence notée : Home l'applique au prochain tour"
            else "Retour noté : Home reprend le plan au prochain tour",
            Toast.LENGTH_SHORT,
        ).show()
        return true
    }

    private fun post(context: Context, name: String) {
        val file = inbox(context)
        file.parentFile?.mkdirs()
        val line = JSONObject().put("action", name).put("at", LocalDateTime.now().toString())
        file.appendText(line.toString() + "\n")
    }

    /**
     * Vrai quand la maison est en absence : la dernière demande en attente l'emporte, sinon c'est
     * `vacances.json`, écrit par Home, qui décide.
     */
    fun isAway(context: Context): Boolean {
        pending(context)?.let { return it == AWAY }
        return try {
            val file = File(folder(context), "vacances.json")
            if (!file.exists()) return false
            val json = JSONObject(file.readText())
            val now = LocalDateTime.now()
            !now.isBefore(parse(json.getString("from"))) && now.isBefore(parse(json.getString("until")))
        } catch (e: Exception) {
            false
        }
    }

    private fun pending(context: Context): String? {
        val file = inbox(context)
        if (!file.exists()) return null
        return try {
            file.readLines().lastOrNull { it.isNotBlank() }?.let { JSONObject(it).getString("action") }
        } catch (e: Exception) {
            null
        }
    }

    /** Dart écrit l'heure locale sans fuseau, ou en UTC avec un « Z » : les deux se lisent. */
    private fun parse(text: String): LocalDateTime =
        if (text.endsWith("Z")) {
            LocalDateTime.ofInstant(Instant.parse(text), ZoneId.systemDefault())
        } else {
            LocalDateTime.parse(text)
        }
}

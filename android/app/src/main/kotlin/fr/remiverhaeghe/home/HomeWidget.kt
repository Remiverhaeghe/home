package fr.remiverhaeghe.home

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.util.Locale

/**
 * Widget d'écran d'accueil : la température et l'humidité de quelques pièces, puis les alertes en
 * cours.
 *
 * Il ne lit que `widget.json`, écrit par le relevé en arrière-plan dans le dossier des documents
 * de l'appli. Aucun réseau, aucune autre donnée. Android ne rafraîchit un widget que toutes les
 * 30 minutes au mieux : une alarme inexacte, reprogrammée à chaque passage, le relit toutes les
 * cinq minutes tant qu'un widget est posé. Les boutons « Absent » et « Retour » notent une demande
 * pour Home (voir [NativeCommands]).
 */
class HomeWidget : AppWidgetProvider() {

    override fun onEnabled(context: Context) {
        scheduleRefresh(context)
    }

    override fun onDisabled(context: Context) {
        alarmManager(context).cancel(refreshIntent(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (NativeCommands.handle(context, intent.action)) {
            return
        }
        if (intent.action == ACTION_REFRESH) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, HomeWidget::class.java))
            if (ids.isNotEmpty()) {
                onUpdate(context, manager, ids)
            }
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val data = readData(context)
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_IMMUTABLE)
        }
        for (id in ids) {
            val views = RemoteViews(context.packageName, R.layout.home_widget)
            fill(
                views,
                intArrayOf(
                    R.id.widget_line1, R.id.widget_line2, R.id.widget_line3,
                    R.id.widget_line4, R.id.widget_line5, R.id.widget_line6,
                ),
                data.lines,
            )
            fill(
                views,
                intArrayOf(R.id.widget_alert1, R.id.widget_alert2, R.id.widget_alert3),
                data.alerts,
            )
            if (open != null) {
                views.setOnClickPendingIntent(R.id.widget_root, open)
            }
            views.setOnClickPendingIntent(
                R.id.widget_away,
                actionIntent(context, NativeCommands.ACTION_AWAY, 2),
            )
            views.setOnClickPendingIntent(
                R.id.widget_back,
                actionIntent(context, NativeCommands.ACTION_BACK, 3),
            )
            manager.updateAppWidget(id, views)
        }
        scheduleRefresh(context)
    }

    /** Une ligne sans contenu ne prend pas de place : une zone plus grande en montre plus. */
    private fun fill(views: RemoteViews, slots: IntArray, lines: List<String>) {
        for ((index, slot) in slots.withIndex()) {
            val line = lines.getOrNull(index)
            views.setTextViewText(slot, line ?: "")
            views.setViewVisibility(slot, if (line == null) View.GONE else View.VISIBLE)
        }
    }

    private class Data(val lines: List<String>, val alerts: List<String>)

    private fun readData(context: Context): Data {
        val file = File(context.dataDir, "app_flutter/widget.json")
        if (!file.exists()) {
            return Data(listOf("Active le suivi des capteurs dans Home"), emptyList())
        }
        return try {
            val json = JSONObject(file.readText())
            val rooms = json.getJSONArray("pieces")
            val lines = (0 until rooms.length()).map {
                val room = rooms.getJSONObject(it)
                String.format(
                    Locale.FRANCE,
                    "%s  %.1f °C  %d %%",
                    room.getString("nom"),
                    room.getDouble("temp"),
                    Math.round(room.getDouble("hum")),
                )
            }
            val found = json.optJSONArray("alertes")
            val alerts = if (found == null) emptyList() else (0 until found.length()).map {
                found.getString(it)
            }
            Data(lines, alerts)
        } catch (e: Exception) {
            Data(listOf("Relevés illisibles"), emptyList())
        }
    }

    /** Bouton du widget : la demande part en diffusion vers ce même widget, qui la note. */
    private fun actionIntent(context: Context, action: String, code: Int): PendingIntent {
        val intent = Intent(context, HomeWidget::class.java).setAction(action)
        return PendingIntent.getBroadcast(context, code, intent, PendingIntent.FLAG_IMMUTABLE)
    }

    private fun alarmManager(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun refreshIntent(context: Context): PendingIntent {
        val intent = Intent(context, HomeWidget::class.java).setAction(ACTION_REFRESH)
        return PendingIntent.getBroadcast(context, 1, intent, PendingIntent.FLAG_IMMUTABLE)
    }

    /** Alarme inexacte, sans permission particulière : elle peut glisser quand le téléphone dort. */
    private fun scheduleRefresh(context: Context) {
        alarmManager(context).setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME,
            SystemClock.elapsedRealtime() + REFRESH_MILLIS,
            refreshIntent(context),
        )
    }

    private companion object {
        const val ACTION_REFRESH = "fr.remiverhaeghe.home.WIDGET_REFRESH"
        const val REFRESH_MILLIS = 5 * 60 * 1000L
    }
}

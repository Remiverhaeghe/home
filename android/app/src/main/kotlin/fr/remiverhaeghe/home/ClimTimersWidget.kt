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

/**
 * Widget des prochaines programmations de clim : heure, clim et action, cinq lignes au plus. Comme
 * [HomeWidget], il ne lit que `programmations-widget.json`, écrit par le service d'arrière-plan.
 */
class ClimTimersWidget : AppWidgetProvider() {

    override fun onEnabled(context: Context) {
        scheduleRefresh(context)
    }

    override fun onDisabled(context: Context) {
        alarmManager(context).cancel(refreshIntent(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, ClimTimersWidget::class.java))
            if (ids.isNotEmpty()) {
                onUpdate(context, manager, ids)
            }
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val data = read(context)
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_IMMUTABLE)
        }
        for (id in ids) {
            val views = RemoteViews(context.packageName, R.layout.clim_timers_widget)
            views.setTextViewText(
                R.id.timers_title,
                context.getString(if (data?.tomorrow == true) R.string.timers_widget_tomorrow else R.string.timers_widget_today),
            )
            val rows = intArrayOf(R.id.timers_row_0, R.id.timers_row_1, R.id.timers_row_2, R.id.timers_row_3, R.id.timers_row_4)
            val lines = data?.lines ?: emptyList()
            for ((index, row) in rows.withIndex()) {
                if (index < lines.size) {
                    views.setTextViewText(row, lines[index])
                    views.setViewVisibility(row, View.VISIBLE)
                } else {
                    views.setViewVisibility(row, View.GONE)
                }
            }
            views.setTextViewText(R.id.timers_empty, context.getString(R.string.timers_widget_empty))
            views.setViewVisibility(R.id.timers_empty, if (lines.isEmpty()) View.VISIBLE else View.GONE)
            if (open != null) {
                views.setOnClickPendingIntent(R.id.timers_root, open)
            }
            manager.updateAppWidget(id, views)
        }
        scheduleRefresh(context)
    }

    private class Data(val tomorrow: Boolean, val lines: List<String>)

    private fun read(context: Context): Data? {
        val file = File(context.dataDir, "app_flutter/programmations-widget.json")
        if (!file.exists()) return null
        return try {
            val json = JSONObject(file.readText())
            val rows = json.getJSONArray("lignes")
            Data(
                json.optBoolean("demain", false),
                (0 until rows.length()).map {
                    val row = rows.getJSONObject(it)
                    "${row.getString("heure")}  ${row.getString("clim")} : ${row.getString("action")}"
                },
            )
        } catch (e: Exception) {
            null
        }
    }

    private fun alarmManager(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun refreshIntent(context: Context): PendingIntent {
        val intent = Intent(context, ClimTimersWidget::class.java).setAction(ACTION_REFRESH)
        return PendingIntent.getBroadcast(context, 5, intent, PendingIntent.FLAG_IMMUTABLE)
    }

    private fun scheduleRefresh(context: Context) {
        alarmManager(context).setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME,
            SystemClock.elapsedRealtime() + REFRESH_MILLIS,
            refreshIntent(context),
        )
    }

    private companion object {
        const val ACTION_REFRESH = "fr.remiverhaeghe.home.CLIM_TIMERS_WIDGET_REFRESH"
        const val REFRESH_MILLIS = 5 * 60 * 1000L
    }
}

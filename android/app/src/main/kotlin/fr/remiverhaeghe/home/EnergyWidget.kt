package fr.remiverhaeghe.home

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File

/**
 * Widget de l'énergie de la semaine : une roue qui partage les kWh entre les clims (bleu) et le
 * poêle (ambre), le total au centre. Comme [HomeWidget], il ne lit que `energie-widget.json`,
 * écrit par le service d'arrière-plan.
 */
class EnergyWidget : AppWidgetProvider() {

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
            val ids = manager.getAppWidgetIds(ComponentName(context, EnergyWidget::class.java))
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
            val views = RemoteViews(context.packageName, R.layout.energy_widget)
            views.setTextViewText(R.id.energy_title, context.getString(R.string.energy_widget_title))
            if (data == null) {
                views.setViewVisibility(R.id.energy_wheel, View.GONE)
                views.setViewVisibility(R.id.energy_legend, View.GONE)
                views.setViewVisibility(R.id.energy_empty, View.VISIBLE)
                views.setTextViewText(R.id.energy_empty, context.getString(R.string.energy_widget_empty))
            } else {
                views.setViewVisibility(R.id.energy_wheel, View.VISIBLE)
                views.setViewVisibility(R.id.energy_legend, View.VISIBLE)
                views.setViewVisibility(R.id.energy_empty, View.GONE)
                views.setImageViewBitmap(R.id.energy_wheel, wheel(data))
                views.setTextViewText(R.id.energy_clim, context.getString(R.string.energy_widget_clim, data.clim))
                views.setTextViewText(R.id.energy_stove, context.getString(R.string.energy_widget_stove, data.stove))
            }
            if (open != null) {
                views.setOnClickPendingIntent(R.id.energy_root, open)
            }
            manager.updateAppWidget(id, views)
        }
        scheduleRefresh(context)
    }

    private class Data(val clim: Int, val stove: Int) {
        val total: Int get() = clim + stove
    }

    private fun read(context: Context): Data? {
        val file = File(context.dataDir, "app_flutter/energie-widget.json")
        if (!file.exists()) return null
        return try {
            val json = JSONObject(file.readText())
            val data = Data(json.getInt("clim"), json.getInt("poele"))
            if (data.total > 0) data else null
        } catch (e: Exception) {
            null
        }
    }

    /** La roue : un arc bleu pour les clims, un arc ambre pour le poêle, le total au centre. */
    private fun wheel(data: Data): Bitmap {
        val size = 240
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val stroke = 36f
        val rect = RectF(stroke / 2, stroke / 2, size - stroke / 2, size - stroke / 2)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
        }
        val climSweep = 360f * data.clim / data.total
        paint.color = Color.parseColor("#64B5F6")
        canvas.drawArc(rect, -90f, climSweep, false, paint)
        paint.color = Color.parseColor("#FFB74D")
        canvas.drawArc(rect, -90f + climSweep, 360f - climSweep, false, paint)
        val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textAlign = Paint.Align.CENTER
            textSize = 54f
            isFakeBoldText = true
        }
        canvas.drawText("${data.total}", size / 2f, size / 2f + 12f, text)
        text.textSize = 28f
        text.isFakeBoldText = false
        canvas.drawText("kWh", size / 2f, size / 2f + 46f, text)
        return bitmap
    }

    private fun alarmManager(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun refreshIntent(context: Context): PendingIntent {
        val intent = Intent(context, EnergyWidget::class.java).setAction(ACTION_REFRESH)
        return PendingIntent.getBroadcast(context, 6, intent, PendingIntent.FLAG_IMMUTABLE)
    }

    private fun scheduleRefresh(context: Context) {
        alarmManager(context).setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME,
            SystemClock.elapsedRealtime() + REFRESH_MILLIS,
            refreshIntent(context),
        )
    }

    private companion object {
        const val ACTION_REFRESH = "fr.remiverhaeghe.home.ENERGY_WIDGET_REFRESH"
        const val REFRESH_MILLIS = 30 * 60 * 1000L
    }
}

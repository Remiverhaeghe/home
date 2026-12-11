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
import android.graphics.Path
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.util.Locale

/**
 * Widget d'une seule pièce : la première de « Pièces du widget », sa température, son humidité et
 * la mini-courbe des dernières 24 h. Comme [HomeWidget], il ne lit que `widget.json`.
 */
class RoomWidget : AppWidgetProvider() {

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
            val ids = manager.getAppWidgetIds(ComponentName(context, RoomWidget::class.java))
            if (ids.isNotEmpty()) {
                onUpdate(context, manager, ids)
            }
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val room = readRoom(context)
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_IMMUTABLE)
        }
        for (id in ids) {
            val views = RemoteViews(context.packageName, R.layout.room_widget)
            views.setTextViewText(R.id.room_name, room?.name ?: "Active le suivi des capteurs")
            views.setTextViewText(R.id.room_value, room?.value ?: "")
            if (room != null && room.decision.isNotEmpty()) {
                views.setTextViewText(R.id.room_decision, room.decision)
                views.setViewVisibility(R.id.room_decision, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.room_decision, View.GONE)
            }
            if (room != null && room.curve.size >= 3) {
                views.setImageViewBitmap(R.id.room_curve, draw(room.curve))
                views.setViewVisibility(R.id.room_curve, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.room_curve, View.GONE)
            }
            if (open != null) {
                views.setOnClickPendingIntent(R.id.room_root, open)
            }
            manager.updateAppWidget(id, views)
        }
        scheduleRefresh(context)
    }

    private class Room(val name: String, val value: String, val curve: List<Double>, val decision: String)

    private fun readRoom(context: Context): Room? {
        val file = File(context.dataDir, "app_flutter/widget.json")
        if (!file.exists()) return null
        return try {
            val rooms = JSONObject(file.readText()).getJSONArray("pieces")
            if (rooms.length() == 0) return null
            val room = rooms.getJSONObject(0)
            val points = room.optJSONArray("courbe")
            Room(
                room.getString("nom"),
                String.format(
                    Locale.FRANCE,
                    "%.1f °C  %d %%",
                    room.getDouble("temp"),
                    Math.round(room.getDouble("hum")),
                ),
                if (points == null) emptyList() else (0 until points.length()).map { points.getDouble(it) },
                room.optString("decision", ""),
            )
        } catch (e: Exception) {
            null
        }
    }

    /** Ligne ambre sur fond transparent, graduée par le plus bas et le plus haut du jour. */
    private fun draw(curve: List<Double>): Bitmap {
        val width = 480
        val height = 160
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val low = curve.min()
        val high = curve.max()
        val span = if (high - low < 1.0) 1.0 else high - low
        val left = 8f
        val right = width - 8f
        val top = 34f
        val bottom = height - 10f
        val path = Path()
        for ((index, value) in curve.withIndex()) {
            val x = left + (right - left) * index / (curve.size - 1)
            val y = (bottom - (bottom - top) * (value - low) / span).toFloat()
            if (index == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        canvas.drawPath(
            path,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#FFB74D")
                style = Paint.Style.STROKE
                strokeWidth = 5f
                strokeJoin = Paint.Join.ROUND
            },
        )
        val label = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#B0B0B0")
            textSize = 24f
        }
        canvas.drawText(String.format(Locale.FRANCE, "%.1f", high), left, 24f, label)
        canvas.drawText(String.format(Locale.FRANCE, "%.1f", low), right - 56f, 24f, label)
        return bitmap
    }

    private fun alarmManager(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun refreshIntent(context: Context): PendingIntent {
        val intent = Intent(context, RoomWidget::class.java).setAction(ACTION_REFRESH)
        return PendingIntent.getBroadcast(context, 4, intent, PendingIntent.FLAG_IMMUTABLE)
    }

    private fun scheduleRefresh(context: Context) {
        alarmManager(context).setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME,
            SystemClock.elapsedRealtime() + REFRESH_MILLIS,
            refreshIntent(context),
        )
    }

    private companion object {
        const val ACTION_REFRESH = "fr.remiverhaeghe.home.ROOM_WIDGET_REFRESH"
        const val REFRESH_MILLIS = 5 * 60 * 1000L
    }
}

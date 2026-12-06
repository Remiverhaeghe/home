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
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.util.Locale

/**
 * Widget d'écran d'accueil du plan : les pièces d'un étage dessinées de dessus, chacune colorée
 * par sa température (bleu au froid, ambre au chaud), avec son nom et sa température.
 *
 * Il ne lit que `plan-widget.json`, écrit par le relevé en arrière-plan (la couleur est déjà
 * calculée côté Dart). Aucun réseau. Une alarme inexacte le relit toutes les cinq minutes. Le fichier
 * donne chaque étage relevé : un toucher passe à l'étage suivant (le choix est gardé dans les
 * préférences du widget), le bouton « Home » en bas à droite ouvre l'appli.
 */
class PlanWidget : AppWidgetProvider() {

    override fun onEnabled(context: Context) {
        scheduleRefresh(context)
    }

    override fun onDisabled(context: Context) {
        alarmManager(context).cancel(refreshIntent(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, PlanWidget::class.java))
        if (intent.action == ACTION_NEXT_FLOOR) {
            val floors = readFloors(context)
            if (floors.size > 1) {
                val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                val current = prefs.getInt(KEY_FLOOR, floors.defaultIndex).coerceIn(0, floors.size - 1)
                prefs.edit().putInt(KEY_FLOOR, (current + 1) % floors.size).apply()
            }
        }
        if ((intent.action == ACTION_REFRESH || intent.action == ACTION_NEXT_FLOOR) && ids.isNotEmpty()) {
            onUpdate(context, manager, ids)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val floors = readFloors(context)
        val chosen = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getInt(KEY_FLOOR, floors.defaultIndex)
        val rooms = floors.getOrNull(chosen) ?: floors.getOrNull(floors.defaultIndex)
        val bitmap = rooms?.let { draw(it) }
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            PendingIntent.getActivity(context, 4, it, PendingIntent.FLAG_IMMUTABLE)
        }
        val next = PendingIntent.getBroadcast(
            context,
            5,
            Intent(context, PlanWidget::class.java).setAction(ACTION_NEXT_FLOOR),
            PendingIntent.FLAG_IMMUTABLE,
        )
        for (id in ids) {
            val views = RemoteViews(context.packageName, R.layout.plan_widget)
            if (bitmap == null) {
                views.setImageViewBitmap(R.id.plan_image, null)
                views.setTextViewText(R.id.plan_empty, context.getString(R.string.plan_widget_empty))
            } else {
                views.setImageViewBitmap(R.id.plan_image, bitmap)
                views.setTextViewText(R.id.plan_empty, "")
            }
            views.setOnClickPendingIntent(R.id.plan_root, next)
            if (open != null) {
                views.setOnClickPendingIntent(R.id.plan_open, open)
            }
            manager.updateAppWidget(id, views)
        }
        scheduleRefresh(context)
    }

    private fun alarmManager(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun refreshIntent(context: Context): PendingIntent {
        val intent = Intent(context, PlanWidget::class.java).setAction(ACTION_REFRESH)
        return PendingIntent.getBroadcast(context, 6, intent, PendingIntent.FLAG_IMMUTABLE)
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
        const val ACTION_REFRESH = "fr.remiverhaeghe.home.PLAN_WIDGET_REFRESH"
        const val ACTION_NEXT_FLOOR = "fr.remiverhaeghe.home.PLAN_WIDGET_NEXT_FLOOR"
        const val REFRESH_MILLIS = 5 * 60 * 1000L
        const val PREFS = "plan_widget"
        const val KEY_FLOOR = "floor"
    }

    private class Room(val name: String, val temp: Double?, val color: Int, val zones: List<IntArray>)

    /** Les étages du fichier, et la place de celui à montrer par défaut. */
    private class Floors(val list: List<List<Room>>, val defaultIndex: Int) {
        val size get() = list.size
        fun getOrNull(index: Int) = list.getOrNull(index)
    }

    private fun readFloors(context: Context): Floors {
        val file = File(context.dataDir, "app_flutter/plan-widget.json")
        if (!file.exists()) {
            return Floors(emptyList(), 0)
        }
        return try {
            val json = JSONObject(file.readText())
            val floors = json.getJSONArray("etages")
            Floors(
                (0 until floors.length()).map { f ->
                    val rooms = floors.getJSONObject(f).getJSONArray("pieces")
                    (0 until rooms.length()).map {
                        val room = rooms.getJSONObject(it)
                        val zones = room.getJSONArray("zones")
                        Room(
                            room.getString("nom"),
                            if (room.isNull("temp")) null else room.getDouble("temp"),
                            room.getLong("couleur").toInt(),
                            (0 until zones.length()).map { z ->
                                val zone = zones.getJSONArray(z)
                                IntArray(4) { i -> zone.getInt(i) }
                            },
                        )
                    }
                }.filter { it.isNotEmpty() },
                json.optInt("defaut", 0),
            )
        } catch (e: Exception) {
            Floors(emptyList(), 0)
        }
    }

    /** Pièces mises à l'échelle dans une image de 600 × 600, les plus petites lisibles aussi. */
    private fun draw(rooms: List<Room>): Bitmap {
        val size = 600
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val zones = rooms.flatMap { it.zones }
        val left = zones.minOf { it[0] }
        val top = zones.minOf { it[1] }
        val width = zones.maxOf { it[0] + it[2] } - left
        val depth = zones.maxOf { it[1] + it[3] } - top
        val margin = 8f
        val scale = (size - 2 * margin) / maxOf(width, depth)
        val offsetX = (size - width * scale) / 2
        val offsetY = (size - depth * scale) / 2
        val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        val edge = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4f
            color = Color.parseColor("#1C1B1F")
        }
        val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#1C1B1F")
            textAlign = Paint.Align.CENTER
        }
        for (room in rooms) {
            fill.color = room.color
            var biggest = RectF()
            for (zone in room.zones) {
                val rect = RectF(
                    offsetX + (zone[0] - left) * scale,
                    offsetY + (zone[1] - top) * scale,
                    offsetX + (zone[0] + zone[2] - left) * scale,
                    offsetY + (zone[1] + zone[3] - top) * scale,
                )
                canvas.drawRect(rect, fill)
                canvas.drawRect(rect, edge)
                if (rect.width() * rect.height() > biggest.width() * biggest.height()) {
                    biggest = rect
                }
            }
            if (room.temp != null) {
                text.textSize = 34f
                text.isFakeBoldText = true
                canvas.drawText(
                    String.format(Locale.FRANCE, "%.1f°", room.temp),
                    biggest.centerX(),
                    biggest.centerY() + 6f,
                    text,
                )
            }
            text.textSize = 24f
            text.isFakeBoldText = false
            canvas.drawText(room.name, biggest.centerX(), biggest.centerY() + 38f, text)
        }
        return bitmap
    }
}

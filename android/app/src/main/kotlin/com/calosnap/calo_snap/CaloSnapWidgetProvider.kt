package com.calosnap.calo_snap

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

class CaloSnapWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id)
        }
    }

    companion object {
        const val PREFS_NAME = "calosnap_widget"
        const val ACTION_OPEN_TODAY = "com.calosnap.ACTION_OPEN_TODAY"
        const val ACTION_QUICK_SNAP = "com.calosnap.ACTION_QUICK_SNAP"
        const val ACTION_QUICK_DESCRIBE = "com.calosnap.ACTION_QUICK_DESCRIBE"

        fun refreshAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(
                ComponentName(context, CaloSnapWidgetProvider::class.java)
            )
            for (id in ids) {
                updateWidget(context, mgr, id)
            }
        }

        private fun pendingLaunch(
            context: Context,
            requestCode: Int,
            action: String
        ): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                this.action = action
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            val savedDate = prefs.getString("date", "") ?: ""
            val isSameDay = savedDate == today

            val lang = prefs.getString("lang", "vi") ?: "vi"
            val isVi = lang == "vi"
            val goal = prefs.getInt("goal", 2000).coerceAtLeast(1)
            val eaten = if (isSameDay) prefs.getInt("eaten", 0) else 0
            val protein = if (isSameDay) prefs.getInt("protein", 0) else 0
            val carbs = if (isSameDay) prefs.getInt("carbs", 0) else 0
            val fat = if (isSameDay) prefs.getInt("fat", 0) else 0

            val diff = goal - eaten
            val over = diff < 0
            val pct = ((eaten.toDouble() / goal.toDouble()) * 100.0)
                .roundToInt()
                .coerceIn(0, 100)

            val views = RemoteViews(context.packageName, R.layout.calosnap_widget)
            views.setTextViewText(
                R.id.widget_sub,
                if (isVi) "Đã nạp $eaten / $goal kcal" else "Eaten $eaten / $goal kcal"
            )
            views.setTextViewText(R.id.widget_remaining, abs(diff).toString())
            views.setTextColor(
                R.id.widget_remaining,
                if (over) Color.parseColor("#FDA4AF") else Color.WHITE
            )
            views.setTextViewText(
                R.id.widget_remaining_label,
                if (over) {
                    if (isVi) "Vượt mức (kcal)" else "Over (kcal)"
                } else {
                    if (isVi) "Còn lại (kcal)" else "Remaining (kcal)"
                }
            )
            views.setProgressBar(R.id.widget_progress, 100, pct, false)

            views.setTextViewText(
                R.id.widget_protein,
                if (isVi) "Đạm ${protein}g" else "P ${protein}g"
            )
            views.setTextViewText(
                R.id.widget_carbs,
                if (isVi) "Bột ${carbs}g" else "C ${carbs}g"
            )
            views.setTextViewText(
                R.id.widget_fat,
                if (isVi) "Béo ${fat}g" else "F ${fat}g"
            )

            views.setTextViewText(
                R.id.widget_btn_snap,
                if (isVi) "📸 Chụp nhanh" else "📸 Quick snap"
            )
            views.setTextViewText(
                R.id.widget_btn_describe,
                if (isVi) "✨ Mô tả AI" else "✨ Describe"
            )

            views.setOnClickPendingIntent(
                R.id.widget_root,
                pendingLaunch(context, 100, ACTION_OPEN_TODAY)
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_snap,
                pendingLaunch(context, 101, ACTION_QUICK_SNAP)
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_describe,
                pendingLaunch(context, 102, ACTION_QUICK_DESCRIBE)
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}

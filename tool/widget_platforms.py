#!/usr/bin/env python3
"""Sinh mã nguồn widget native Android/iOS từ dữ liệu Flutter hiện có."""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ANDROID_PACKAGE = "vn.lichviet.vietnamese_calendar_premium"
IOS_BUNDLE_ID = "vn.lichviet.vietnameseCalendarPremium"
APP_GROUP_ID = "group.vn.lichviet.vietnameseCalendarPremium"


def write(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def _android_grid_cells() -> str:
    rows = []
    for row in range(6):
        cells = []
        for column in range(7):
            index = row * 7 + column
            cells.append(
                f"""                    <LinearLayout
                        android:id="@+id/day_cell_{index}"
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_weight="1"
                        android:gravity="center"
                        android:orientation="vertical"
                        android:paddingTop="1dp"
                        android:paddingBottom="1dp">
                        <TextView
                            android:id="@+id/day_text_{index}"
                            android:layout_width="wrap_content"
                            android:layout_height="wrap_content"
                            android:textColor="#102A28"
                            android:textSize="8sp"
                            android:textStyle="bold" />
                        <TextView
                            android:id="@+id/lunar_text_{index}"
                            android:layout_width="wrap_content"
                            android:layout_height="wrap_content"
                            android:textColor="#4B5F5B"
                            android:textSize="6sp" />
                        <View
                            android:id="@+id/dot_{index}"
                            android:layout_width="3dp"
                            android:layout_height="3dp"
                            android:background="#00000000" />
                    </LinearLayout>"""
            )
        rows.append(
            """                <LinearLayout
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:orientation="horizontal">
"""
            + "\n".join(cells)
            + "\n                </LinearLayout>"
        )
    return "\n".join(rows)


def _android_month_grid() -> str:
    weekdays = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
    headers = []
    for day in weekdays:
        headers.append(
            f"""                    <TextView
                        android:id="@+id/widget_weekday_{weekdays.index(day)}"
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_weight="1"
                        android:gravity="center"
                        android:text="{day}"
                        android:textColor="#4B5F5B"
                        android:textSize="6sp" />"""
        )
    return f"""            <LinearLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:orientation="vertical">
                <TextView
                    android:id="@+id/widget_month_label"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:textColor="#102A28"
                    android:textSize="8sp"
                    android:textStyle="bold" />
                <LinearLayout
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:orientation="horizontal">
{chr(10).join(headers)}
                </LinearLayout>
{_android_grid_cells()}
            </LinearLayout>"""


def _android_layouts() -> dict[str, str]:
    common_bg = "@drawable/widget_bg_jade_light"
    layouts = {
        "widget_1x1.xml": f"""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="{common_bg}"
    android:gravity="center_vertical"
    android:orientation="vertical"
    android:padding="10dp">
    <TextView
        android:id="@+id/widget_clock"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:textColor="#0F766E"
        android:textSize="24sp"
        android:textStyle="bold" />
    <TextView
        android:id="@+id/widget_weekday"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:textColor="#102A28"
        android:textSize="10sp" />
    <TextView
        android:id="@+id/widget_solar"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:textColor="#102A28"
        android:textSize="14sp"
        android:textStyle="bold" />
    <TextView
        android:id="@+id/widget_lunar"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:textColor="#4B5F5B"
        android:textSize="9sp" />
    <View
        android:id="@+id/widget_event_dot"
        android:layout_width="8dp"
        android:layout_height="8dp"
        android:layout_marginTop="2dp"
        android:background="#00000000" />
</LinearLayout>
""",
        "widget_2x2.xml": f"""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="{common_bg}"
    android:orientation="vertical"
    android:padding="12dp">
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="horizontal">
        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:orientation="vertical">
            <TextView
                android:id="@+id/widget_clock"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:textColor="#0F766E"
                android:textSize="25sp"
                android:textStyle="bold" />
            <TextView
                android:id="@+id/widget_weekday"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#102A28"
                android:textSize="10sp" />
        </LinearLayout>
    </LinearLayout>
    <TextView
        android:id="@+id/widget_solar"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:textColor="#102A28"
        android:textSize="11sp"
        android:textStyle="bold" />
    <TextView
        android:id="@+id/widget_lunar"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:textColor="#4B5F5B"
        android:textSize="9sp" />
    <TextView
        android:id="@+id/widget_canchi"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:textColor="#4B5F5B"
        android:textSize="8sp" />
    <View
        android:id="@+id/widget_event_dot"
        android:layout_width="8dp"
        android:layout_height="8dp"
        android:layout_marginTop="3dp"
        android:background="#00000000" />
    <TextView
        android:id="@+id/widget_event_title"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:maxLines="2"
        android:textColor="#0F766E"
        android:textSize="9sp"
        android:textStyle="bold" />
    <TextView
        android:id="@+id/widget_event_count"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:textColor="#4B5F5B"
        android:textSize="8sp" />
</LinearLayout>
""",
        "widget_2x4.xml": f"""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="{common_bg}"
    android:orientation="vertical"
    android:padding="8dp">
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center_vertical"
        android:orientation="horizontal">
        <TextView
            android:id="@+id/widget_clock"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:textColor="#0F766E"
            android:textSize="18sp"
            android:textStyle="bold" />
        <TextView
            android:id="@+id/widget_date_line"
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_marginStart="6dp"
            android:layout_weight="1"
            android:maxLines="1"
            android:textColor="#102A28"
            android:textSize="8sp" />
        <TextView
            android:id="@+id/widget_prev_month"
            android:layout_width="24dp"
            android:layout_height="24dp"
            android:gravity="center"
            android:text="‹"
            android:textColor="#0F766E"
            android:textSize="16sp" />
        <TextView
            android:id="@+id/widget_next_month"
            android:layout_width="24dp"
            android:layout_height="24dp"
            android:gravity="center"
            android:text="›"
            android:textColor="#0F766E"
            android:textSize="16sp" />
    </LinearLayout>
    <TextView
        android:id="@+id/widget_lunar"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:textColor="#4B5F5B"
        android:textSize="8sp" />
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"
        android:orientation="horizontal">
        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="match_parent"
            android:layout_weight="3"
            android:orientation="vertical">
{_android_month_grid()}
        </LinearLayout>
        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="match_parent"
            android:layout_weight="2"
            android:layout_marginStart="6dp"
            android:orientation="vertical">
            <View
                android:id="@+id/widget_event_dot"
                android:layout_width="8dp"
                android:layout_height="8dp"
                android:background="#00000000" />
            <TextView
                android:id="@+id/widget_event_title"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="3"
                android:textColor="#0F766E"
                android:textSize="8sp"
                android:textStyle="bold" />
            <TextView
                android:id="@+id/widget_event_count"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="2"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_event_hint"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:text="Chạm ngày để mở chi tiết"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
        </LinearLayout>
    </LinearLayout>
</LinearLayout>
""",
        "widget_4x4.xml": f"""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="{common_bg}"
    android:orientation="vertical"
    android:padding="8dp">
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:gravity="center_vertical"
        android:orientation="horizontal">
        <TextView
            android:id="@+id/widget_clock"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:textColor="#0F766E"
            android:textSize="20sp"
            android:textStyle="bold" />
        <TextView
            android:id="@+id/widget_solar"
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_marginStart="6dp"
            android:layout_weight="1"
            android:maxLines="1"
            android:textColor="#102A28"
            android:textSize="9sp"
            android:textStyle="bold" />
        <TextView
            android:id="@+id/widget_prev_month"
            android:layout_width="24dp"
            android:layout_height="24dp"
            android:gravity="center"
            android:text="‹"
            android:textColor="#0F766E"
            android:textSize="16sp" />
        <TextView
            android:id="@+id/widget_next_month"
            android:layout_width="24dp"
            android:layout_height="24dp"
            android:gravity="center"
            android:text="›"
            android:textColor="#0F766E"
            android:textSize="16sp" />
    </LinearLayout>
    <TextView
        android:id="@+id/widget_weekday"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:textColor="#102A28"
        android:textSize="8sp" />
    <TextView
        android:id="@+id/widget_lunar"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:maxLines="1"
        android:textColor="#4B5F5B"
        android:textSize="8sp" />
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="0dp"
        android:layout_weight="1"
        android:orientation="horizontal">
        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="match_parent"
            android:layout_weight="5"
            android:orientation="vertical">
{_android_month_grid()}
        </LinearLayout>
        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="match_parent"
            android:layout_weight="3"
            android:layout_marginStart="6dp"
            android:orientation="vertical">
            <TextView
                android:id="@+id/widget_event_title"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="2"
                android:textColor="#0F766E"
                android:textSize="7.5sp"
                android:textStyle="bold" />
            <TextView
                android:id="@+id/widget_event_title_2"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_event_count"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_holiday_line"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_canchi"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_solar_term"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_truc"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_than_ngay"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_stars"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="2"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_hours"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
            <TextView
                android:id="@+id/widget_directions"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:maxLines="1"
                android:textColor="#4B5F5B"
                android:textSize="7sp" />
        </LinearLayout>
    </LinearLayout>
</LinearLayout>
""",
    }
    return layouts


def _android_drawable(name: str, color: str, stroke: str = "") -> str:
    stroke_xml = ""
    if stroke:
        stroke_xml = f"""
    <stroke android:width="1dp" android:color="{stroke}" />"""
    return f"""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <solid android:color="{color}" />
    <corners android:radius="20dp" />{stroke_xml}
</shape>
"""


def _android_provider_info(widget: str, min_width: str, min_height: str, layout: str) -> str:
    return f"""<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:description="@string/app_name"
    android:initialLayout="@layout/{layout}"
    android:minWidth="{min_width}dp"
    android:minHeight="{min_height}dp"
    android:previewLayout="@layout/{layout}"
    android:resizeMode="horizontal|vertical"
    android:updatePeriodMillis="0"
    android:widgetCategory="home_screen" />
"""


def _android_widget_storage() -> str:
    return f"""package {ANDROID_PACKAGE}.widget

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

object WidgetStorage {{
    private const val PREFS = "vietnamese_calendar_widget"
    private const val KEY_PAYLOAD = "payload"
    private const val KEY_PROFILES = "profiles"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun savePayload(context: Context, payload: String) {{
        prefs(context).edit().putString(KEY_PAYLOAD, payload).apply()
    }}

    fun payloadString(context: Context): String =
        prefs(context).getString(KEY_PAYLOAD, "") ?: ""

    fun payload(context: Context): JSONObject? {{
        val raw = payloadString(context)
        if (raw.isBlank()) return null
        return try {{ JSONObject(raw) }} catch (_: Exception) {{ null }}
    }}

    fun saveProfiles(context: Context, profiles: String) {{
        prefs(context).edit().putString(KEY_PROFILES, profiles).apply()
    }}

    fun profiles(context: Context): JSONObject {{
        val raw = prefs(context).getString(KEY_PROFILES, "") ?: ""
        if (raw.isBlank()) return JSONObject()
        return try {{ JSONObject(raw) }} catch (_: Exception) {{ JSONObject() }}
    }}

    fun saveInstanceConfig(context: Context, id: String, config: String) {{
        prefs(context).edit().putString("instance_${{id}}_config", config).apply()
    }}

    fun instanceConfigString(context: Context, id: String): String {{
        val value = prefs(context).getString("instance_${{id}}_config", "") ?: ""
        if (value.isNotBlank()) return value
        val profiles = profiles(context)
        val size = sizeForInstance(context, id) ?: "1x1"
        val profile = profiles.optJSONObject("size:$size") ?: JSONObject()
        return profile.toString()
    }}

    fun config(context: Context, widgetId: Int, size: String): JSONObject {{
        val raw = prefs(context).getString("instance_${{widgetId}}_config", "") ?: ""
        if (raw.isNotBlank()) {{
            try {{ return JSONObject(raw) }} catch (_: Exception) {{ }}
        }}
        return profiles(context).optJSONObject("size:$size") ?: JSONObject()
    }}

    fun monthOffset(context: Context, widgetId: Int): Int =
        prefs(context).getInt("instance_${{widgetId}}_month", 0).coerceIn(-1, 1)

    fun setMonthOffset(context: Context, widgetId: Int, offset: Int) {{
        prefs(context).edit()
            .putInt("instance_${{widgetId}}_month", offset.coerceIn(-1, 1))
            .apply()
    }}

    fun sizeForInstance(context: Context, id: String): String? {{
        val widgetId = id.toIntOrNull() ?: return null
        val manager = android.appwidget.AppWidgetManager.getInstance(context)
        val classes = listOf(
            CalendarWidgetSmallProvider::class.java,
            CalendarWidgetMediumProvider::class.java,
            CalendarWidgetWideProvider::class.java,
            CalendarWidgetLargeProvider::class.java,
        )
        for (cls in classes) {{
            val ids = manager.getAppWidgetIds(
                android.content.ComponentName(context, cls),
            )
            if (ids.contains(widgetId)) {{
                return when (cls) {{
                    CalendarWidgetSmallProvider::class.java -> "1x1"
                    CalendarWidgetMediumProvider::class.java -> "2x2"
                    CalendarWidgetWideProvider::class.java -> "2x4"
                    else -> "4x4"
                }}
            }}
        }}
        return null
    }}

    fun instances(context: Context): List<Map<String, Any?>> {{
        val manager = android.appwidget.AppWidgetManager.getInstance(context)
        val result = ArrayList<Map<String, Any?>>()
        val classes = listOf(
            CalendarWidgetSmallProvider::class.java to "1x1",
            CalendarWidgetMediumProvider::class.java to "2x2",
            CalendarWidgetWideProvider::class.java to "2x4",
            CalendarWidgetLargeProvider::class.java to "4x4",
        )
        for ((cls, size) in classes) {{
            val ids = manager.getAppWidgetIds(
                android.content.ComponentName(context, cls),
            )
            for (id in ids) {{
                val map = HashMap<String, Any?>()
                map["id"] = id.toString()
                map["size"] = size
                map["profileId"] = "instance:$id"
                result.add(map)
            }}
        }}
        return result
    }}

    fun instanceConfigs(context: Context): Map<String, String> {{
        val result = HashMap<String, String>()
        for (item in instances(context)) {{
            val id = item["id"] as? String ?: continue
            globalInstanceConfig(context, id)?.let {{ result[id] = it }}
        }}
        return result
    }}

    private fun globalInstanceConfig(context: Context, id: String): String? {{
        val raw = prefs(context).getString("instance_${{id}}_config", "") ?: ""
        if (raw.isNotBlank()) return raw
        return null
    }}

    fun eventsArray(payload: JSONObject): JSONArray =
        payload.optJSONArray("events") ?: JSONArray()
}}
"""


def _android_widget_renderer() -> str:
    return f"""package {ANDROID_PACKAGE}.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import {ANDROID_PACKAGE}.MainActivity
import {ANDROID_PACKAGE}.R
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

object WidgetRenderer {{
    private val weekdayLabels = arrayOf(
        "Chủ Nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy",
    )

    private val providerClasses = listOf(
        CalendarWidgetSmallProvider::class.java,
        CalendarWidgetMediumProvider::class.java,
        CalendarWidgetWideProvider::class.java,
        CalendarWidgetLargeProvider::class.java,
    )

    fun updateAll(context: Context) {{
        val manager = AppWidgetManager.getInstance(context)
        for (cls in providerClasses) {{
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            for (widgetId in ids) {{
                renderWidget(context, manager, widgetId)
            }}
        }}
        WidgetUpdateScheduler.updateSchedule(context)
    }}

    fun renderWidget(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
    ) {{
        val size = resolveSize(context, manager, widgetId)
        val layout = layoutForSize(size)
        val views = RemoteViews(context.packageName, layout)
        val payload = WidgetStorage.payload(context)
        val config = WidgetStorage.config(context, widgetId, size)
        if (payload == null) {{
            renderMissing(context, views, layout)
            manager.updateAppWidget(widgetId, views)
            return
        }}
        val dark = isDark(context, config)
        val palette = Palette.create(config.optString("colorTheme", "jade"), dark)
        views.setInt(
            viewId(context, "widget_root"),
            "setBackgroundResource",
            backgroundDrawable(palette.theme, dark),
        )
        val now = Calendar.getInstance()
        val todayIso = String.format(
            Locale.US,
            "%04d-%02d-%02d",
            now.get(Calendar.YEAR),
            now.get(Calendar.MONTH) + 1,
            now.get(Calendar.DAY_OF_MONTH),
        )
        val use24 = config.optBoolean("use24Hour", true)
        val clock = formatClock(now.time, use24)
        val weekday = weekdayLabels[now.get(Calendar.DAY_OF_WEEK) - 1]
        val solar = String.format(
            Locale.US,
            "%02d/%02d/%04d",
            now.get(Calendar.DAY_OF_MONTH),
            now.get(Calendar.MONTH) + 1,
            now.get(Calendar.YEAR),
        )
        val payloadDate = payload.optString("date", "")
        val lunar = if (payloadDate == todayIso) {{
            payload.optString("lunarShortLabel", "")
        }} else {{
            lunarFromMonths(
                payload,
                now.get(Calendar.YEAR),
                now.get(Calendar.MONTH) + 1,
                now.get(Calendar.DAY_OF_MONTH),
            ) ?: payload.optString("lunarShortLabel", "")
        }}
        val eventEntries = WidgetStorage.eventsArray(payload)
        val eventTotal = payload.optInt("eventTotalCount", 0)
        val eventLimit = config.optInt("eventLimit", 2).coerceIn(1, 10)
        val hideTitles = config.optBoolean("hideEventTitles", false)
        val eventText = eventSummary(eventEntries, eventTotal, eventLimit, hideTitles)
        val remaining = remainingEvents(eventEntries, eventTotal, eventLimit)

        val showClock = config.optBoolean("showClock", true)
        val showSolar = config.optBoolean("showSolarDate", true)
        val showLunar = config.optBoolean("showLunarDate", true)
        val showWeekday = config.optBoolean("showWeekday", true)
        val showMonth = config.optBoolean("showMonthCalendar", true)
        val showEvents = config.optBoolean("showEvents", true)
        val showDots = config.optBoolean("showEventDots", true)
        val showCanChi = config.optBoolean("showCanChi", false)
        val showSolarTerm = config.optBoolean("showSolarTerm", false)
        val showPhongThuy = config.optBoolean("showPhongThuy", false)
        val scale = textScale(config)

        clickActivity(
            context,
            views,
            "widget_root",
            "lichviet://widget/day/$todayIso",
            widgetId * 100 + 62,
        )
        when (size) {{
            "1x1" -> renderSmall(
                context, views, palette, clock, weekday, solar, lunar,
                showClock, showSolar, showLunar, showWeekday, showDots,
                eventTotal, scale,
            )
            "2x2" -> renderMedium(
                context, views, palette, clock, weekday, solar, lunar,
                payload, showClock, showSolar, showLunar, showWeekday,
                showEvents, showDots, showCanChi, eventText, remaining,
                eventTotal, hideTitles, widgetId, todayIso, scale,
            )
            "2x4" -> renderWide(
                context, views, palette, clock, weekday, solar, lunar,
                payload, config, showClock, showSolar, showLunar,
                showWeekday, showMonth, showEvents, showDots, hideTitles,
                eventText, remaining, eventTotal, widgetId, todayIso,
                scale,
            )
            else -> renderLarge(
                context, views, palette, clock, weekday, solar, lunar,
                payload, config, showClock, showSolar, showLunar,
                showWeekday, showMonth, showEvents, showDots, showCanChi,
                showSolarTerm, showPhongThuy, hideTitles, eventText,
                remaining, eventTotal, widgetId, todayIso, scale,
            )
        }}
        manager.updateAppWidget(widgetId, views)
    }}

    private fun renderMissing(
        context: Context,
        views: RemoteViews,
        layout: Int,
    ) {{
        val id = viewId(context, "widget_clock")
        if (id != 0) views.setTextViewText(id, "Lịch Việt Nam")
        val solar = viewId(context, "widget_solar")
        if (solar != 0) views.setTextViewText(solar, "Mở ứng dụng để cập nhật lịch")
        clickActivity(
            context,
            views,
            "widget_root",
            "lichviet://widget/day/" + todayIso(),
            6200,
        )
        val solarTerm = viewId(context, "widget_date_line")
        if (solarTerm != 0) views.setViewVisibility(solarTerm, View.GONE)
    }}

    private fun renderSmall(
        context: Context,
        views: RemoteViews,
        palette: Palette,
        clock: String,
        weekday: String,
        solar: String,
        lunar: String,
        showClock: Boolean,
        showSolar: Boolean,
        showLunar: Boolean,
        showWeekday: Boolean,
        showDots: Boolean,
        eventTotal: Int,
        textScale: Float,
    ) {{
        applyTextSize(views, viewId(context, "widget_clock"), 24f, textScale)
        applyTextSize(views, viewId(context, "widget_weekday"), 10f, textScale)
        applyTextSize(views, viewId(context, "widget_solar"), 14f, textScale)
        applyTextSize(views, viewId(context, "widget_lunar"), 9f, textScale)
        views.setTextViewText(viewId(context, "widget_clock"), if (showClock) clock else "")
        views.setTextViewText(viewId(context, "widget_weekday"), if (showWeekday) weekday else "")
        views.setTextViewText(viewId(context, "widget_solar"), if (showSolar) shortSolar(solar) else "")
        views.setTextViewText(viewId(context, "widget_lunar"), if (showLunar) "ÂL $lunar" else "")
        views.setTextColor(viewId(context, "widget_clock"), palette.accent)
        views.setTextColor(viewId(context, "widget_weekday"), palette.text)
        views.setTextColor(viewId(context, "widget_solar"), palette.text)
        views.setTextColor(viewId(context, "widget_lunar"), palette.muted)
        val dot = viewId(context, "widget_event_dot")
        views.setViewVisibility(dot, if (showDots && eventTotal > 0) View.VISIBLE else View.GONE)
        if (showDots && eventTotal > 0) {{
            views.setInt(dot, "setBackgroundColor", palette.accent)
        }}
    }}

    private fun renderMedium(
        context: Context,
        views: RemoteViews,
        palette: Palette,
        clock: String,
        weekday: String,
        solar: String,
        lunar: String,
        payload: JSONObject,
        showClock: Boolean,
        showSolar: Boolean,
        showLunar: Boolean,
        showWeekday: Boolean,
        showEvents: Boolean,
        showDots: Boolean,
        showCanChi: Boolean,
        eventText: String,
        remaining: Int,
        eventTotal: Int,
        hideTitles: Boolean,
        widgetId: Int,
        todayIso: String,
        textScale: Float,
    ) {{
        applyTextSize(views, viewId(context, "widget_clock"), 25f, textScale)
        applyTextSize(views, viewId(context, "widget_weekday"), 10f, textScale)
        applyTextSize(views, viewId(context, "widget_solar"), 11f, textScale)
        applyTextSize(views, viewId(context, "widget_lunar"), 9f, textScale)
        applyTextSize(views, viewId(context, "widget_canchi"), 8f, textScale)
        applyTextSize(views, viewId(context, "widget_event_title"), 9f, textScale)
        applyTextSize(views, viewId(context, "widget_event_count"), 8f, textScale)
        views.setTextViewText(viewId(context, "widget_clock"), if (showClock) clock else "")
        views.setTextViewText(viewId(context, "widget_weekday"), if (showWeekday) weekday else "")
        views.setTextViewText(
            viewId(context, "widget_solar"),
            if (showSolar) "Dương $solar" else "",
        )
        views.setTextViewText(
            viewId(context, "widget_lunar"),
            if (showLunar) "Âm ${{payload.optString("lunarDisplay", lunar)}}" else "",
        )
        views.setTextViewText(
            viewId(context, "widget_canchi"),
            if (showCanChi) "${{payload.optString("dayCanChi", "")}} • ${{payload.optString("monthCanChiLabel", "")}}" else "",
        )
        views.setTextColor(viewId(context, "widget_clock"), palette.accent)
        views.setTextColor(viewId(context, "widget_weekday"), palette.text)
        views.setTextColor(viewId(context, "widget_solar"), palette.text)
        views.setTextColor(viewId(context, "widget_lunar"), palette.muted)
        views.setTextColor(viewId(context, "widget_canchi"), palette.muted)
        val dot = viewId(context, "widget_event_dot")
        views.setViewVisibility(dot, if (showEvents && showDots && eventTotal > 0) View.VISIBLE else View.GONE)
        if (showEvents && showDots && eventTotal > 0) {{
            views.setInt(dot, "setBackgroundColor", palette.accent)
        }}
        val eventTitle = viewId(context, "widget_event_title")
        views.setViewVisibility(eventTitle, if (showEvents) View.VISIBLE else View.GONE)
        views.setTextViewText(eventTitle, if (showEvents) eventText else "")
        views.setTextColor(eventTitle, palette.accent)
        clickActivity(
            context,
            views,
            "widget_event_title",
            "lichviet://widget/events",
            widgetId * 100 + 50,
        )
        val count = viewId(context, "widget_event_count")
        views.setViewVisibility(count, if (showEvents) View.VISIBLE else View.GONE)
        views.setTextViewText(
            count,
            if (showEvents && remaining > 0) "+$remaining sự kiện khác" else "",
        )
        views.setTextColor(count, palette.muted)
    }}

    private fun renderWide(
        context: Context,
        views: RemoteViews,
        palette: Palette,
        clock: String,
        weekday: String,
        solar: String,
        lunar: String,
        payload: JSONObject,
        config: JSONObject,
        showClock: Boolean,
        showSolar: Boolean,
        showLunar: Boolean,
        showWeekday: Boolean,
        showMonth: Boolean,
        showEvents: Boolean,
        showDots: Boolean,
        hideTitles: Boolean,
        eventText: String,
        remaining: Int,
        eventTotal: Int,
        widgetId: Int,
        todayIso: String,
        textScale: Float,
    ) {{
        applyTextSize(views, viewId(context, "widget_clock"), 18f, textScale)
        applyTextSize(views, viewId(context, "widget_date_line"), 8f, textScale)
        applyTextSize(views, viewId(context, "widget_prev_month"), 16f, textScale)
        applyTextSize(views, viewId(context, "widget_next_month"), 16f, textScale)
        applyTextSize(views, viewId(context, "widget_lunar"), 8f, textScale)
        applyTextSize(views, viewId(context, "widget_event_title"), 8f, textScale)
        applyTextSize(views, viewId(context, "widget_event_count"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_event_hint"), 7f, textScale)
        views.setTextViewText(viewId(context, "widget_clock"), if (showClock) clock else "")
        views.setTextViewText(
            viewId(context, "widget_date_line"),
            listOfNotNull(
                if (showWeekday) weekday else null,
                if (showSolar) solar else null,
                if (showLunar) "ÂL $lunar" else null,
            ).joinToString(" • "),
        )
        views.setTextViewText(viewId(context, "widget_lunar"), "")
        views.setTextColor(viewId(context, "widget_clock"), palette.accent)
        views.setTextColor(viewId(context, "widget_date_line"), palette.text)
        val dot = viewId(context, "widget_event_dot")
        views.setViewVisibility(dot, if (showEvents && showDots && eventTotal > 0) View.VISIBLE else View.GONE)
        if (showEvents && showDots && eventTotal > 0) {{
            views.setInt(dot, "setBackgroundColor", palette.accent)
        }}
        val eventTitle = viewId(context, "widget_event_title")
        views.setViewVisibility(eventTitle, if (showEvents) View.VISIBLE else View.GONE)
        views.setTextViewText(eventTitle, if (showEvents) eventText else "")
        views.setTextColor(eventTitle, palette.accent)
        clickActivity(
            context,
            views,
            "widget_event_title",
            "lichviet://widget/events",
            widgetId * 100 + 50,
        )
        val count = viewId(context, "widget_event_count")
        views.setViewVisibility(count, if (showEvents) View.VISIBLE else View.GONE)
        views.setTextViewText(
            count,
            if (showEvents && remaining > 0) "+$remaining sự kiện khác" else "",
        )
        views.setTextColor(count, palette.muted)
        renderMonth(
            context, views, palette, payload, config, showMonth, showDots,
            widgetId, todayIso, textScale,
        )
    }}

    private fun renderLarge(
        context: Context,
        views: RemoteViews,
        palette: Palette,
        clock: String,
        weekday: String,
        solar: String,
        lunar: String,
        payload: JSONObject,
        config: JSONObject,
        showClock: Boolean,
        showSolar: Boolean,
        showLunar: Boolean,
        showWeekday: Boolean,
        showMonth: Boolean,
        showEvents: Boolean,
        showDots: Boolean,
        showCanChi: Boolean,
        showSolarTerm: Boolean,
        showPhongThuy: Boolean,
        hideTitles: Boolean,
        eventText: String,
        remaining: Int,
        eventTotal: Int,
        widgetId: Int,
        todayIso: String,
        textScale: Float,
    ) {{
        applyTextSize(views, viewId(context, "widget_clock"), 20f, textScale)
        applyTextSize(views, viewId(context, "widget_solar"), 9f, textScale)
        applyTextSize(views, viewId(context, "widget_weekday"), 8f, textScale)
        applyTextSize(views, viewId(context, "widget_prev_month"), 16f, textScale)
        applyTextSize(views, viewId(context, "widget_next_month"), 16f, textScale)
        applyTextSize(views, viewId(context, "widget_lunar"), 8f, textScale)
        applyTextSize(views, viewId(context, "widget_event_title"), 7.5f, textScale)
        applyTextSize(views, viewId(context, "widget_event_title_2"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_event_count"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_holiday_line"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_canchi"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_solar_term"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_truc"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_than_ngay"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_stars"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_hours"), 7f, textScale)
        applyTextSize(views, viewId(context, "widget_directions"), 7f, textScale)
        views.setTextViewText(viewId(context, "widget_clock"), if (showClock) clock else "")
        views.setTextViewText(viewId(context, "widget_solar"), if (showSolar) solar else "")
        views.setTextViewText(viewId(context, "widget_weekday"), if (showWeekday) weekday else "")
        views.setTextViewText(
            viewId(context, "widget_lunar"),
            if (showLunar) "Âm $lunar" else "",
        )
        views.setTextColor(viewId(context, "widget_clock"), palette.accent)
        views.setTextColor(viewId(context, "widget_solar"), palette.text)
        views.setTextColor(viewId(context, "widget_weekday"), palette.text)
        views.setTextColor(viewId(context, "widget_lunar"), palette.muted)
        val eventTitle = viewId(context, "widget_event_title")
        views.setViewVisibility(eventTitle, if (showEvents) View.VISIBLE else View.GONE)
        views.setTextViewText(eventTitle, if (showEvents) eventText else "")
        views.setTextColor(eventTitle, palette.accent)
        clickActivity(
            context,
            views,
            "widget_event_title",
            "lichviet://widget/events",
            widgetId * 100 + 50,
        )
        val eventTitle2 = viewId(context, "widget_event_title_2")
        val entries = WidgetStorage.eventsArray(payload)
        val second = if (showEvents && !hideTitles && entries.length() > 1) {{
            eventLine(entries.optJSONObject(1))
        }} else ""
        views.setTextViewText(eventTitle2, second)
        views.setTextColor(eventTitle2, palette.muted)
        val count = viewId(context, "widget_event_count")
        views.setTextViewText(
            count,
            if (showEvents && remaining > 0) "+$remaining sự kiện khác" else "",
        )
        views.setTextColor(count, palette.muted)
        val holiday = payload.optJSONArray("holidays")
        val holidayText = if (showEvents && holiday != null && holiday.length() > 0) {{
            val first = holiday.optJSONObject(0)
            if (first != null) {{
                "Lễ: ${{first.optString("name")}} • ${{first.optString("date")}}"
            }} else ""
        }} else ""
        views.setTextViewText(viewId(context, "widget_holiday_line"), holidayText)
        views.setTextColor(viewId(context, "widget_holiday_line"), palette.muted)
        views.setTextViewText(
            viewId(context, "widget_canchi"),
            if (showCanChi) "Can Chi: ${{payload.optString("dayCanChi", "")}}" else "",
        )
        views.setTextColor(viewId(context, "widget_canchi"), palette.muted)
        val term = payload.optString("solarTermLabel", "")
        views.setTextViewText(
            viewId(context, "widget_solar_term"),
            if (showSolarTerm && term.isNotEmpty()) "Tiết khí: $term" else "",
        )
        views.setTextColor(viewId(context, "widget_solar_term"), palette.muted)
        val truc = payload.optString("trucName", "")
        val trucGood = payload.optBoolean("trucGood", true)
        views.setTextViewText(
            viewId(context, "widget_truc"),
            if (showPhongThuy && truc.isNotEmpty()) {{
                "Trực: $truc (${{if (trucGood) "tốt" else "xấu"}})"
            }} else "",
        )
        views.setTextColor(viewId(context, "widget_truc"), palette.muted)
        val thanNgayName = payload.optString("thanNgayName", "")
        val thanNgayStatus = if (payload.optBoolean("isHoangDao", false)) "hoàng đạo" else "hắc đạo"
        views.setTextViewText(
            viewId(context, "widget_than_ngay"),
            if (showPhongThuy && thanNgayName.isNotEmpty()) {{
                "Thần ngày: $thanNgayName • Ngày $thanNgayStatus"
            }} else "",
        )
        views.setTextColor(viewId(context, "widget_than_ngay"), palette.muted)
        val goodStars = payload.optJSONArray("goodStars")
        val badStars = payload.optJSONArray("badStars")
        val stars = StringBuilder()
        if (showPhongThuy) {{
            if (goodStars != null && goodStars.length() > 0) {{
                stars.append("Sao tốt: ").append(joinArray(goodStars))
            }}
            if (badStars != null && badStars.length() > 0) {{
                if (stars.isNotEmpty()) stars.append(" • ")
                stars.append("Sao xấu: ").append(joinArray(badStars))
            }}
        }}
        views.setTextViewText(viewId(context, "widget_stars"), stars.toString())
        views.setTextColor(viewId(context, "widget_stars"), palette.muted)
        val hours = payload.optJSONArray("auspiciousHours")
        val hourText = if (showPhongThuy && hours != null && hours.length() > 0) {{
            "Giờ hoàng đạo: ${{hours.optString(0)}}"
        }} else ""
        views.setTextViewText(viewId(context, "widget_hours"), hourText)
        views.setTextColor(viewId(context, "widget_hours"), palette.muted)
        val directions = if (showPhongThuy) {{
            "Tài Thần: ${{payload.optString("taiThanDirection", "")}} • Hỷ Thần: ${{payload.optString("hyThanDirection", "")}}"
        }} else ""
        views.setTextViewText(viewId(context, "widget_directions"), directions)
        views.setTextColor(viewId(context, "widget_directions"), palette.muted)
        renderMonth(
            context, views, palette, payload, config, showMonth, showDots,
            widgetId, todayIso, textScale,
        )
    }}

    private fun renderMonth(
        context: Context,
        views: RemoteViews,
        palette: Palette,
        payload: JSONObject,
        config: JSONObject,
        showMonth: Boolean,
        showDots: Boolean,
        widgetId: Int,
        todayIso: String,
        textScale: Float,
    ) {{
        val months = payload.optJSONArray("months")
        val offset = WidgetStorage.monthOffset(context, widgetId)
        var month = months?.optJSONObject(monthOffsetIndex(offset))
        if (month == null) month = months?.optJSONObject(1)
        val prev = viewId(context, "widget_prev_month")
        val next = viewId(context, "widget_next_month")
        if (!showMonth || month == null) {{
            if (prev != 0) views.setViewVisibility(prev, View.GONE)
            if (next != 0) views.setViewVisibility(next, View.GONE)
            val label = viewId(context, "widget_month_label")
            if (label != 0) views.setTextViewText(label, "")
            for (index in 0 until 42) {{
                val dayText = dynamicId(context, "day_text_$index")
                val lunarText = dynamicId(context, "lunar_text_$index")
                val dot = dynamicId(context, "dot_$index")
                views.setTextViewText(dayText, "")
                views.setTextViewText(lunarText, "")
                views.setViewVisibility(dot, View.GONE)
            }}
            return
        }}
        applyTextSize(views, viewId(context, "widget_month_label"), 8f, textScale)
        for (index in 0 until 7) {{
            applyTextSize(views, viewId(context, "widget_weekday_$index"), 6f, textScale)
        }}
        for (index in 0 until 42) {{
            applyTextSize(views, dynamicId(context, "day_text_$index"), 8f, textScale)
            applyTextSize(views, dynamicId(context, "lunar_text_$index"), 6f, textScale)
        }}
        val monthLabel = viewId(context, "widget_month_label")
        views.setTextViewText(monthLabel, month.optString("label", ""))
        views.setTextColor(monthLabel, palette.text)
        val currentOffset = month.optInt("offset", 0)
        if (prev != 0) {{
            views.setViewVisibility(
                prev,
                if (months != null && hasOffset(months, currentOffset - 1)) View.VISIBLE else View.GONE,
            )
            clickBroadcast(context, views, "widget_prev_month", WidgetActionReceiver.ACTION_PREV, widgetId)
        }}
        if (next != 0) {{
            views.setViewVisibility(
                next,
                if (months != null && hasOffset(months, currentOffset + 1)) View.VISIBLE else View.GONE,
            )
            clickBroadcast(context, views, "widget_next_month", WidgetActionReceiver.ACTION_NEXT, widgetId)
        }}
        val firstWeekday = month.optInt("firstWeekday", 1)
        val days = month.optJSONArray("days")
        val leading = (firstWeekday - 1).coerceIn(0, 6)
        val year = month.optInt("year", 0)
        val monthNumber = month.optInt("month", 1)
        for (index in 0 until 42) {{
            val dayIndex = index - leading
            val day = if (days != null && dayIndex in 0 until days.length()) {{
                days.optJSONObject(dayIndex)
            }} else null
            val dayText = dynamicId(context, "day_text_$index")
            val lunarText = dynamicId(context, "lunar_text_$index")
            val dot = dynamicId(context, "dot_$index")
            if (day == null) {{
                views.setTextViewText(dayText, "")
                views.setTextViewText(lunarText, "")
                views.setViewVisibility(dot, View.GONE)
                continue
            }}
            val solarDay = day.optInt("solarDay", 0)
            val isToday = day.optBoolean("isToday", false)
            views.setTextViewText(dayText, solarDay.toString())
            views.setTextColor(dayText, if (isToday) palette.onAccent else palette.text)
            views.setTextViewText(
                lunarText,
                if (config.optBoolean("showLunarDate", true)) {{
                    val lunarDay = day.optInt("lunarDay", 0)
                    if (day.optBoolean("lunarLeap", false)) "${{lunarDay}}N" else lunarDay.toString()
                }} else "",
            )
            views.setTextColor(lunarText, if (isToday) palette.onAccent else palette.muted)
            val hasEvent = day.optBoolean("hasEvent", false)
            val showCellDot = showDots && hasEvent && config.optBoolean("showEventDots", true)
            views.setViewVisibility(dot, if (showCellDot) View.VISIBLE else View.GONE)
            if (showCellDot) {{
                views.setInt(dot, "setBackgroundColor", if (isToday) palette.onAccent else palette.accent)
            }}
            val dateIso = String.format(Locale.US, "%04d-%02d-%02d", year, monthNumber, solarDay)
            clickActivity(
                context,
                views,
                "day_cell_$index",
                "lichviet://widget/day/$dateIso",
                widgetId * 100 + index,
            )
        }}
    }}

    private fun layoutForSize(size: String): Int = when (size) {{
        "1x1" -> R.layout.widget_1x1
        "2x2" -> R.layout.widget_2x2
        "2x4" -> R.layout.widget_2x4
        else -> R.layout.widget_4x4
    }}

    private fun resolveSize(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
    ): String {{
        val options = manager.getAppWidgetOptions(widgetId)
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        if (width <= 0 || height <= 0) {{
            for (cls in providerClasses) {{
                val ids = manager.getAppWidgetIds(ComponentName(context, cls))
                if (ids.contains(widgetId)) {{
                    return when (cls) {{
                        CalendarWidgetSmallProvider::class.java -> "1x1"
                        CalendarWidgetMediumProvider::class.java -> "2x2"
                        CalendarWidgetWideProvider::class.java -> "2x4"
                        else -> "4x4"
                    }}
                }}
            }}
            return "2x2"
        }}
        if (width >= 220 && height >= 220) return "4x4"
        if (width >= 220) return "2x4"
        if (width >= 150 && height >= 150) return "2x2"
        return "1x1"
    }}

    private fun isDark(context: Context, config: JSONObject): Boolean {{
        return when (config.optString("themeMode", "system")) {{
            "dark" -> true
            "light" -> false
            else -> (context.resources.configuration.uiMode and
                android.content.res.Configuration.UI_MODE_NIGHT_MASK) ==
                android.content.res.Configuration.UI_MODE_NIGHT_YES
        }}
    }}

    private fun backgroundDrawable(theme: String, dark: Boolean): Int {{
        if (dark) return R.drawable.widget_bg_dark
        return when (theme) {{
            "ivory" -> R.drawable.widget_bg_ivory_light
            "champagne" -> R.drawable.widget_bg_champagne_light
            else -> R.drawable.widget_bg_jade_light
        }}
    }}

    private class Palette(
        val theme: String,
        val accent: Int,
        val text: Int,
        val muted: Int,
        val onAccent: Int,
    ) {{
        companion object {{
            fun create(theme: String, dark: Boolean): Palette {{
                val accent = if (dark) {{
                    when (theme) {{
                        "ivory" -> Color.parseColor("#E7DFD0")
                        "champagne" -> Color.parseColor("#D8B96B")
                        else -> Color.parseColor("#7DD3C7")
                    }}
                }} else {{
                    when (theme) {{
                        "ivory" -> Color.parseColor("#102A28")
                        "champagne" -> Color.parseColor("#B8954A")
                        else -> Color.parseColor("#0F766E")
                    }}
                }}
                return Palette(
                    theme,
                    accent,
                    if (dark) Color.parseColor("#F2F7F4") else Color.parseColor("#102A28"),
                    if (dark) Color.parseColor("#B7C9C5") else Color.parseColor("#4B5F5B"),
                    if (dark) Color.parseColor("#0B1F1D") else Color.WHITE,
                )
            }}
        }}
    }}

    private fun formatClock(date: Date, use24: Boolean): String {{
        val pattern = if (use24) "HH:mm" else "hh:mm a"
        return SimpleDateFormat(pattern, Locale.getDefault()).format(date)
    }}

    private fun shortSolar(solar: String): String {{
        val parts = solar.split("/")
        return if (parts.size >= 2) "${{parts[0]}}/${{parts[1]}}" else solar
    }}

    private fun eventSummary(
        entries: JSONArray,
        total: Int,
        limit: Int,
        hideTitles: Boolean,
    ): String {{
        if (total <= 0 || entries.length() == 0) return "Không có sự kiện sắp tới"
        val first = entries.optJSONObject(0)
        if (hideTitles) {{
            return if (first?.optBoolean("isToday", false) == true) {{
                "Sự kiện hôm nay"
            }} else {{
                "Sự kiện sắp tới"
            }}
        }}
        return eventLine(first)
    }}

    private fun remainingEvents(entries: JSONArray, total: Int, limit: Int): Int {{
        val shown = if (entries.length() == 0) 0 else 1.coerceAtMost(limit)
        return (total - shown).coerceAtLeast(0)
    }}

    private fun eventLine(entry: JSONObject?): String {{
        if (entry == null) return ""
        val title = entry.optString("title", "")
        val date = entry.optString("date", "")
        val today = entry.optBoolean("isToday", false)
        return if (today) "$title • Hôm nay" else "$title • $date"
    }}

    private fun joinArray(array: JSONArray): String {{
        val parts = ArrayList<String>()
        for (index in 0 until array.length()) {{
            val value = array.optString(index)
            if (value.isNotBlank()) parts.add(value)
        }}
        return parts.joinToString(", ")
    }}

    private fun lunarFromMonths(
        payload: JSONObject,
        year: Int,
        month: Int,
        day: Int,
    ): String? {{
        val months = payload.optJSONArray("months") ?: return null
        for (index in 0 until months.length()) {{
            val item = months.optJSONObject(index) ?: continue
            if (item.optInt("year") != year || item.optInt("month") != month) continue
            val days = item.optJSONArray("days") ?: continue
            if (day < 1 || day > days.length()) continue
            val dayItem = days.optJSONObject(day - 1) ?: continue
            val lunarDay = dayItem.optInt("lunarDay", 0)
            val lunarMonth = dayItem.optInt("lunarMonth", 0)
            val leap = dayItem.optBoolean("lunarLeap", false)
            return if (leap) "$lunarDay/$lunarMonth nhuận" else "$lunarDay/$lunarMonth"
        }}
        return null
    }}

    private fun hasOffset(months: JSONArray, offset: Int): Boolean {{
        for (index in 0 until months.length()) {{
            if (months.optJSONObject(index)?.optInt("offset", 0) == offset) return true
        }}
        return false
    }}

    private fun monthOffsetIndex(offset: Int): Int = (offset + 1).coerceIn(0, 2)

    private fun viewId(context: Context, name: String): Int =
        context.resources.getIdentifier(name, "id", context.packageName)

    private fun dynamicId(context: Context, name: String): Int =
        context.resources.getIdentifier(name, "id", context.packageName)

    private fun textScale(config: JSONObject): Float = when (config.optString("textSize", "medium")) {{
        "small" -> 0.85f
        "large" -> 1.15f
        else -> 1.0f
    }}

    private fun applyTextSize(
        views: RemoteViews,
        id: Int,
        baseSp: Float,
        scale: Float,
    ) {{
        if (id != 0) {{
            views.setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, baseSp * scale)
        }}
    }}

    private fun clickActivity(
        context: Context,
        views: RemoteViews,
        viewName: String,
        uri: String,
        requestCode: Int,
    ) {{
        val id = viewId(context, viewName)
        if (id == 0) return
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri), context, MainActivity::class.java)
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val pending = PendingIntent.getActivity(context, requestCode, intent, flags)
        views.setOnClickPendingIntent(id, pending)
    }}

    private fun clickBroadcast(
        context: Context,
        views: RemoteViews,
        viewName: String,
        action: String,
        widgetId: Int,
    ) {{
        val id = viewId(context, viewName)
        if (id == 0) return
        val intent = Intent(context, WidgetActionReceiver::class.java).setAction(action)
            .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val pending = PendingIntent.getBroadcast(
            context,
            widgetId * 100 + if (action == WidgetActionReceiver.ACTION_PREV) 60 else 61,
            intent,
            flags,
        )
        views.setOnClickPendingIntent(id, pending)
    }}

    private fun todayIso(): String {{
        val now = Calendar.getInstance()
        return String.format(
            Locale.US,
            "%04d-%02d-%02d",
            now.get(Calendar.YEAR),
            now.get(Calendar.MONTH) + 1,
            now.get(Calendar.DAY_OF_MONTH),
        )
    }}
}}
"""


def _android_providers() -> str:
    return f"""package {ANDROID_PACKAGE}.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

abstract class BaseCalendarWidgetProvider : AppWidgetProvider() {{
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {{
        for (widgetId in appWidgetIds) {{
            WidgetRenderer.renderWidget(context, appWidgetManager, widgetId)
        }}
        WidgetUpdateScheduler.updateSchedule(context)
    }}

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {{
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        WidgetRenderer.renderWidget(context, appWidgetManager, appWidgetId)
    }}

    override fun onEnabled(context: Context) {{
        super.onEnabled(context)
        WidgetUpdateScheduler.updateSchedule(context)
    }}

    override fun onDisabled(context: Context) {{
        super.onDisabled(context)
        WidgetUpdateScheduler.updateSchedule(context)
    }}
}}

class CalendarWidgetSmallProvider : BaseCalendarWidgetProvider()

class CalendarWidgetMediumProvider : BaseCalendarWidgetProvider()

class CalendarWidgetWideProvider : BaseCalendarWidgetProvider()

class CalendarWidgetLargeProvider : BaseCalendarWidgetProvider()
"""


def _android_receivers() -> str:
    return f"""package {ANDROID_PACKAGE}.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build

class WidgetActionReceiver : BroadcastReceiver() {{
    override fun onReceive(context: Context, intent: Intent) {{
        when (intent.action) {{
            ACTION_REFRESH -> {{
                WidgetRenderer.updateAll(context)
            }}
            ACTION_PREV, ACTION_NEXT -> {{
                val widgetId = intent.getIntExtra(
                    AppWidgetManager.EXTRA_APPWIDGET_ID,
                    AppWidgetManager.INVALID_APPWIDGET_ID,
                )
                if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return
                val delta = if (intent.action == ACTION_PREV) -1 else 1
                val current = WidgetStorage.monthOffset(context, widgetId)
                WidgetStorage.setMonthOffset(context, widgetId, current + delta)
                WidgetRenderer.renderWidget(
                    context,
                    AppWidgetManager.getInstance(context),
                    widgetId,
                )
            }}
        }}
    }}

    companion object {{
        const val ACTION_REFRESH = "{ANDROID_PACKAGE}.widget.REFRESH"
        const val ACTION_PREV = "{ANDROID_PACKAGE}.widget.PREV_MONTH"
        const val ACTION_NEXT = "{ANDROID_PACKAGE}.widget.NEXT_MONTH"
    }}
}}

class WidgetSystemReceiver : BroadcastReceiver() {{
    override fun onReceive(context: Context, intent: Intent) {{
        WidgetUpdateScheduler.updateSchedule(context)
        WidgetRenderer.updateAll(context)
    }}
}}

object WidgetUpdateScheduler {{
    private const val INTERVAL_MS = 15 * 60 * 1000L

    fun updateSchedule(context: Context) {{
        val manager = AppWidgetManager.getInstance(context)
        val providerClasses = listOf(
            CalendarWidgetSmallProvider::class.java,
            CalendarWidgetMediumProvider::class.java,
            CalendarWidgetWideProvider::class.java,
            CalendarWidgetLargeProvider::class.java,
        )
        val hasWidget = providerClasses.any {{
            manager.getAppWidgetIds(ComponentName(context, it)).isNotEmpty()
        }}
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, WidgetActionReceiver::class.java)
            .setAction(WidgetActionReceiver.ACTION_REFRESH)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val pending = PendingIntent.getBroadcast(context, 1001, intent, flags)
        if (!hasWidget) {{
            alarmManager.cancel(pending)
            return
        }}
        alarmManager.setInexactRepeating(
            AlarmManager.RTC,
            System.currentTimeMillis() + 60_000L,
            INTERVAL_MS,
            pending,
        )
    }}
}}
"""


def _main_activity() -> str:
    return f"""package {ANDROID_PACKAGE}

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import {ANDROID_PACKAGE}.widget.WidgetRenderer
import {ANDROID_PACKAGE}.widget.WidgetStorage

class MainActivity : FlutterActivity() {{
    private val channelName = "vietnamese_calendar_premium/widget_bridge"

    override fun onCreate(savedInstanceState: Bundle?) {{
        super.onCreate(savedInstanceState)
    }}

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler {{ call, result ->
                try {{
                    when (call.method) {{
                        "writePayload" -> {{
                            WidgetStorage.savePayload(
                                this,
                                call.argument<String>("payload") ?: "",
                            )
                            result.success(null)
                        }}
                        "writeProfiles" -> {{
                            WidgetStorage.saveProfiles(
                                this,
                                call.argument<String>("profiles") ?: "",
                            )
                            result.success(null)
                        }}
                        "requestUpdate" -> {{
                            WidgetRenderer.updateAll(this)
                            result.success(null)
                        }}
                        "setInstanceConfig" -> {{
                            val id = call.argument<String>("id") ?: ""
                            val config = call.argument<String>("config") ?: ""
                            if (id.isNotEmpty()) {{
                                WidgetStorage.saveInstanceConfig(this, id, config)
                                WidgetRenderer.updateAll(this)
                            }}
                            result.success(null)
                        }}
                        "getInstances" -> result.success(WidgetStorage.instances(this))
                        "getInstanceConfigs" -> result.success(
                            WidgetStorage.instanceConfigs(this),
                        )
                        else -> result.notImplemented()
                    }}
                }} catch (error: Exception) {{
                    result.error("WIDGET_ERROR", error.message, null)
                }}
            }}
    }}
}}
"""


def patch_android_widgets() -> None:
    base = ROOT / "android/app/src/main/kotlin" / ANDROID_PACKAGE.replace(".", "/")
    write(base / "MainActivity.kt", _main_activity())
    widget_dir = base / "widget"
    write(widget_dir / "WidgetStorage.kt", _android_widget_storage())
    write(widget_dir / "WidgetRenderer.kt", _android_widget_renderer())
    write(widget_dir / "CalendarWidgetProviders.kt", _android_providers())
    write(widget_dir / "WidgetReceivers.kt", _android_receivers())

    res = ROOT / "android/app/src/main/res"
    for name, content in _android_layouts().items():
        write(res / "layout" / name, content)
    write(
        res / "drawable/widget_bg_jade_light.xml",
        _android_drawable("jade", "#FFFDF7", "#E7E0D2"),
    )
    write(
        res / "drawable/widget_bg_ivory_light.xml",
        _android_drawable("ivory", "#F7F1E3", "#CBC3B2"),
    )
    write(
        res / "drawable/widget_bg_champagne_light.xml",
        _android_drawable("champagne", "#F2E4C4", "#B8954A"),
    )
    write(
        res / "drawable/widget_bg_dark.xml",
        _android_drawable("dark", "#0B1F1D", "#2B4A46"),
    )
    write(
        res / "xml/calendar_widget_1x1_info.xml",
        _android_provider_info("1x1", "40", "40", "widget_1x1"),
    )
    write(
        res / "xml/calendar_widget_2x2_info.xml",
        _android_provider_info("2x2", "110", "110", "widget_2x2"),
    )
    write(
        res / "xml/calendar_widget_2x4_info.xml",
        _android_provider_info("2x4", "250", "110", "widget_2x4"),
    )
    write(
        res / "xml/calendar_widget_4x4_info.xml",
        _android_provider_info("4x4", "250", "250", "widget_4x4"),
    )
    patch_android_manifest_widgets()


def patch_android_manifest_widgets() -> None:
    manifest = ROOT / "android/app/src/main/AndroidManifest.xml"
    if not manifest.exists():
        return
    content = manifest.read_text(encoding="utf-8")
    if "flutter_deeplinking_enabled" not in content:
        content = content.replace(
            "</application>",
            '        <meta-data android:name="flutter_deeplinking_enabled" android:value="true" />\n'
            "    </application>",
            1,
        )
    if 'android:scheme="lichviet"' not in content:
        deep_link = """            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="lichviet" android:host="widget" />
            </intent-filter>
"""
        # Thêm vào activity chính ngay trước </activity> đầu tiên sau MainActivity.
        match = re.search(r"<activity[^>]*MainActivity[^>]*>", content)
        if match:
            start = match.end()
            end = content.find("</activity>", start)
            if end != -1:
                content = content[:end] + deep_link + content[end:]
    receiver_entries = []
    providers = [
        ("CalendarWidgetSmallProvider", "calendar_widget_1x1_info"),
        ("CalendarWidgetMediumProvider", "calendar_widget_2x2_info"),
        ("CalendarWidgetWideProvider", "calendar_widget_2x4_info"),
        ("CalendarWidgetLargeProvider", "calendar_widget_4x4_info"),
    ]
    for cls, info in providers:
        name = f".widget.{cls}"
        if name not in content:
            receiver_entries.append(
                f"""        <receiver
            android:name="{name}"
            android:exported="true"
            android:label="@string/app_name">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data
                android:name="android.appwidget.provider"
                android:resource="@xml/{info}" />
        </receiver>
"""
            )
    if ".widget.WidgetActionReceiver" not in content:
        receiver_entries.append(
            """        <receiver
            android:name=".widget.WidgetActionReceiver"
            android:exported="false" />
"""
        )
    if ".widget.WidgetSystemReceiver" not in content:
        receiver_entries.append(
            """        <receiver
            android:name=".widget.WidgetSystemReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.DATE_CHANGED" />
                <action android:name="android.intent.action.TIME_SET" />
                <action android:name="android.intent.action.TIMEZONE_CHANGED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
            </intent-filter>
        </receiver>
"""
        )
    if receiver_entries:
        content = content.replace(
            "</application>",
            "\n".join(receiver_entries) + "    </application>",
            1,
        )
    manifest.write_text(content, encoding="utf-8")


def _ios_widget_swift() -> str:
    return r"""import AppIntents
import WidgetKit
import SwiftUI

private let appGroupId = "__APP_GROUP__"

private func widgetDefaults() -> UserDefaults {
    return UserDefaults(suiteName: appGroupId) ?? UserDefaults.standard
}

private func parseObject(_ raw: String?) -> [String: Any] {
    guard let raw, let data = raw.data(using: .utf8),
          let value = try? JSONSerialization.jsonObject(with: data),
          let dict = value as? [String: Any] else { return [:] }
    return dict
}

private func loadPayload() -> [String: Any] {
    return parseObject(widgetDefaults().string(forKey: "payload"))
}

private func loadProfiles() -> [String: Any] {
    return parseObject(widgetDefaults().string(forKey: "profiles"))
}

private func profileSizeId(for family: WidgetFamily) -> String {
    switch family {
    case .systemSmall: return "2x2"
    case .systemMedium: return "2x4"
    default: return "4x4"
    }
}

private func loadConfig(profileId: String?, for family: WidgetFamily) -> [String: Any] {
    let profiles = loadProfiles()
    if let profileId, !profileId.isEmpty,
       let profile = profiles[profileId] as? [String: Any] {
        return profile
    }
    let size = profileSizeId(for: family)
    if let profile = profiles["size:\(size)"] as? [String: Any] {
        return profile
    }
    return [:]
}

private func cfgBool(_ config: [String: Any], _ key: String, _ fallback: Bool) -> Bool {
    if let value = config[key] as? Bool { return value }
    if let number = config[key] as? NSNumber { return number.boolValue }
    return fallback
}

private func cfgString(_ config: [String: Any], _ key: String, _ fallback: String) -> String {
    return (config[key] as? String) ?? fallback
}

private func widgetTextScale(_ config: [String: Any]) -> CGFloat {
    switch cfgString(config, "textSize", "medium") {
    case "small": return 0.85
    case "large": return 1.15
    default: return 1.0
    }
}

private func intValue(_ dict: [String: Any], _ key: String, _ fallback: Int) -> Int {
    if let value = dict[key] as? Int { return value }
    if let number = dict[key] as? NSNumber { return number.intValue }
    return fallback
}

private func boolValue(_ dict: [String: Any], _ key: String, _ fallback: Bool = false) -> Bool {
    if let value = dict[key] as? Bool { return value }
    if let number = dict[key] as? NSNumber { return number.boolValue }
    return fallback
}

private func formatClock(_ date: Date, _ use24: Bool) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "vi_VN")
    formatter.dateFormat = use24 ? "HH:mm" : "hh:mm a"
    return formatter.string(from: date)
}

private func todayIso(_ date: Date = Date()) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: date)
}

private struct WidgetPalette {
    let background: Color
    let surface: Color
    let accent: Color
    let text: Color
    let muted: Color
    let onAccent: Color

    init(theme: String, dark: Bool) {
        if dark {
            background = Color(red: 0.043, green: 0.122, blue: 0.114)
            surface = Color(red: 0.075, green: 0.192, blue: 0.180)
            if theme == "ivory" {
                accent = Color(red: 0.906, green: 0.875, blue: 0.816)
            } else if theme == "champagne" {
                accent = Color(red: 0.847, green: 0.725, blue: 0.420)
            } else {
                accent = Color(red: 0.490, green: 0.827, blue: 0.780)
            }
            text = Color(red: 0.949, green: 0.969, blue: 0.957)
            muted = Color(red: 0.718, green: 0.788, blue: 0.773)
            onAccent = Color(red: 0.043, green: 0.122, blue: 0.114)
        } else {
            background = Color(red: 1.0, green: 0.992, blue: 0.969)
            surface = Color(red: 0.937, green: 0.984, blue: 0.973)
            if theme == "ivory" {
                accent = Color(red: 0.063, green: 0.165, blue: 0.157)
            } else if theme == "champagne" {
                accent = Color(red: 0.722, green: 0.584, blue: 0.290)
            } else {
                accent = Color(red: 0.059, green: 0.463, blue: 0.431)
            }
            text = Color(red: 0.063, green: 0.165, blue: 0.157)
            muted = Color(red: 0.294, green: 0.373, blue: 0.357)
            onAccent = Color.white
        }
    }
}

private struct WidgetEntry: TimelineEntry {
    let date: Date
    let payload: [String: Any]
    let config: [String: Any]
}

private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry {
        WidgetEntry(date: Date(), payload: [:], config: [:])
    }

    func getSnapshot(in context: Context, completion: @escaping (WidgetEntry) -> Void) {
        completion(
            WidgetEntry(
                date: Date(),
                payload: loadPayload(),
                config: loadConfig(profileId: nil, for: context.family)
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WidgetEntry>) -> Void) {
        let now = Date()
        let payload = loadPayload()
        let config = loadConfig(profileId: nil, for: context.family)
        var entries: [WidgetEntry] = []
        for offset in 0..<4 {
            let date = Calendar.current.date(byAdding: .minute, value: offset * 15, to: now) ?? now
            entries.append(WidgetEntry(date: date, payload: payload, config: config))
        }
        let refresh = Calendar.current.date(byAdding: .minute, value: 60, to: now)
            ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }
}

@available(iOSApplicationExtension 17.0, *)
private struct WidgetIntentProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry {
        WidgetEntry(date: Date(), payload: [:], config: [:])
    }

    func snapshot(
        for configuration: WidgetProfileIntent,
        in context: Context
    ) async -> WidgetEntry {
        WidgetEntry(
            date: Date(),
            payload: loadPayload(),
            config: loadConfig(
                profileId: configuration.profile?.id,
                for: context.family
            )
        )
    }

    func timeline(
        for configuration: WidgetProfileIntent,
        in context: Context
    ) async -> Timeline<WidgetEntry> {
        let now = Date()
        let payload = loadPayload()
        let config = loadConfig(
            profileId: configuration.profile?.id,
            for: context.family
        )
        var entries: [WidgetEntry] = []
        for offset in 0..<4 {
            let date = Calendar.current.date(
                byAdding: .minute,
                value: offset * 15,
                to: now
            ) ?? now
            entries.append(WidgetEntry(date: date, payload: payload, config: config))
        }
        let refresh = Calendar.current.date(byAdding: .minute, value: 60, to: now)
            ?? now.addingTimeInterval(3600)
        return Timeline(entries: entries, policy: .after(refresh))
    }
}

private func eventEntries(_ payload: [String: Any]) -> [[String: Any]] {
    return (payload["events"] as? [[String: Any]]) ?? []
}

private func eventTitleText(
    _ payload: [String: Any],
    _ config: [String: Any]
) -> String {
    let total = intValue(payload, "eventTotalCount", 0)
    let entries = eventEntries(payload)
    if total <= 0 || entries.isEmpty { return "Không có sự kiện sắp tới" }
    let first = entries[0]
    let hide = cfgBool(config, "hideEventTitles", false)
    if hide {
        return boolValue(first, "isToday") ? "Sự kiện hôm nay" : "Sự kiện sắp tới"
    }
    let title = (first["title"] as? String) ?? ""
    if boolValue(first, "isToday") { return "\(title) • Hôm nay" }
    let date = (first["date"] as? String) ?? ""
    return "\(title) • \(date)"
}

private func monthOffsetZero(_ payload: [String: Any]) -> [String: Any]? {
    let months = (payload["months"] as? [[String: Any]]) ?? []
    for month in months {
        if intValue(month, "offset", 0) == 0 { return month }
    }
    return months.first
}

private func lunarLabel(_ day: [String: Any]) -> String {
    let lunarDay = intValue(day, "lunarDay", 0)
    if boolValue(day, "lunarLeap") {
        return "\(lunarDay)N"
    }
    return "\(lunarDay)"
}

private struct MonthGridView: View {
    let month: [String: Any]?
    let config: [String: Any]
    let palette: WidgetPalette
    let compact: Bool

    private let weekdays = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

    var body: some View {
        Group {
            if let month {
                content(month)
            } else {
                EmptyView()
            }
        }
    }

    private func content(_ month: [String: Any]) -> some View {
        let label = (month["label"] as? String) ?? ""
        let firstWeekday = intValue(month, "firstWeekday", 1)
        let days = (month["days"] as? [[String: Any]]) ?? []
        let leading = max(0, min(6, firstWeekday - 1))
        let year = intValue(month, "year", 0)
        let monthNumber = intValue(month, "month", 1)
        let showLunar = cfgBool(config, "showLunarDate", true)
        let showDots = cfgBool(config, "showEventDots", true)
        let scale = widgetTextScale(config)
        let fontDay: CGFloat = (compact ? 8 : 9) * scale
        let fontLunar: CGFloat = (compact ? 6 : 7) * scale
        return VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: (compact ? 8 : 9) * scale, weight: .bold))
                .foregroundColor(palette.text)
                .lineLimit(1)
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 1), count: 7),
                spacing: 1
            ) {
                ForEach(0..<7, id: \.self) { index in
                    Text(weekdays[index])
                        .font(.system(size: (compact ? 6 : 7) * scale, weight: .semibold))
                        .foregroundColor(palette.muted)
                        .lineLimit(1)
                }
                ForEach(0..<leading, id: \.self) { _ in
                    Color.clear.frame(height: compact ? 17 : 20)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    let solarDay = intValue(day, "solarDay", 0)
                    let isToday = boolValue(day, "isToday")
                    let hasEvent = boolValue(day, "hasEvent")
                    let dateIso = String(
                        format: "%04d-%02d-%02d",
                        year,
                        monthNumber,
                        solarDay
                    )
                    Link(destination: URL(string: "lichviet://widget/day/\(dateIso)")!) {
                        VStack(spacing: 0) {
                            Text("\(solarDay)")
                                .font(.system(size: fontDay, weight: .bold))
                                .foregroundColor(isToday ? palette.onAccent : palette.text)
                                .lineLimit(1)
                            if showLunar {
                                Text(lunarLabel(day))
                                    .font(.system(size: fontLunar))
                                    .foregroundColor(isToday ? palette.onAccent : palette.muted)
                                    .lineLimit(1)
                            }
                            if showDots && hasEvent {
                                Circle()
                                    .fill(isToday ? palette.onAccent : palette.accent)
                                    .frame(width: 3, height: 3)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 0.5)
                        .background(
                            RoundedRectangle(cornerRadius: 3)
                                .fill(isToday ? palette.accent : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct SmallWidgetView: View {
    let entry: WidgetEntry
    let palette: WidgetPalette
    let config: [String: Any]
    let payload: [String: Any]

    var body: some View {
        let showClock = cfgBool(config, "showClock", true)
        let showSolar = cfgBool(config, "showSolarDate", true)
        let showLunar = cfgBool(config, "showLunarDate", true)
        let showWeekday = cfgBool(config, "showWeekday", true)
        let showDots = cfgBool(config, "showEventDots", true)
        let total = intValue(payload, "eventTotalCount", 0)
        let dateIso = (payload["date"] as? String) ?? todayIso(entry.date)
        let scale = widgetTextScale(config)
        VStack(alignment: .leading, spacing: 2) {
            if payload.isEmpty {
                Text("Lịch Việt Nam")
                    .font(.system(size: 13 * scale, weight: .bold))
                    .foregroundColor(palette.accent)
                Text("Mở ứng dụng để cập nhật lịch")
                    .font(.system(size: 9 * scale))
                    .foregroundColor(palette.muted)
                    .lineLimit(2)
            } else {
                if showClock {
                    Text(formatClock(entry.date, cfgBool(config, "use24Hour", true)))
                        .font(.system(size: 25 * scale, weight: .heavy))
                        .foregroundColor(palette.accent)
                        .lineLimit(1)
                }
                if showWeekday {
                    Text((payload["weekdayLabel"] as? String) ?? "")
                        .font(.system(size: 9 * scale, weight: .semibold))
                        .foregroundColor(palette.text)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if showSolar {
                    Text("\(intValue(payload, "solarDay", 0))/\(intValue(payload, "solarMonth", 0))")
                        .font(.system(size: 13 * scale, weight: .bold))
                        .foregroundColor(palette.text)
                        .lineLimit(1)
                }
                if showLunar {
                    Text("ÂL \((payload["lunarShortLabel"] as? String) ?? "")")
                        .font(.system(size: 8 * scale))
                        .foregroundColor(palette.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                if showDots && total > 0 {
                    Circle()
                        .fill(palette.accent)
                        .frame(width: 7, height: 7)
                }
                if boolValue(payload, "isSample") {
                    Text("Dữ liệu mẫu")
                        .font(.system(size: 6 * scale, weight: .bold))
                        .foregroundColor(palette.muted)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(10)
        .widgetURL(URL(string: "lichviet://widget/day/\(dateIso)"))
    }
}

private struct MediumWidgetView: View {
    let entry: WidgetEntry
    let palette: WidgetPalette
    let config: [String: Any]
    let payload: [String: Any]

    var body: some View {
        let showClock = cfgBool(config, "showClock", true)
        let showSolar = cfgBool(config, "showSolarDate", true)
        let showLunar = cfgBool(config, "showLunarDate", true)
        let showWeekday = cfgBool(config, "showWeekday", true)
        let showMonth = cfgBool(config, "showMonthCalendar", true)
        let showEvents = cfgBool(config, "showEvents", true)
        let total = intValue(payload, "eventTotalCount", 0)
        let dateIso = (payload["date"] as? String) ?? todayIso(entry.date)
        let month = monthOffsetZero(payload)
        let scale = widgetTextScale(config)
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .bottom, spacing: 6) {
                if showClock {
                    Text(formatClock(entry.date, cfgBool(config, "use24Hour", true)))
                        .font(.system(size: 20 * scale, weight: .heavy))
                        .foregroundColor(palette.accent)
                        .lineLimit(1)
                }
                if showWeekday {
                    Text((payload["weekdayLabel"] as? String) ?? "")
                        .font(.system(size: 9 * scale, weight: .semibold))
                        .foregroundColor(palette.text)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            if showSolar || showLunar {
                Text(
                    [
                        showSolar
                            ? "Dương \(intValue(payload, "solarDay", 0))/\(intValue(payload, "solarMonth", 0))/\(intValue(payload, "solarYear", 0))"
                            : nil,
                        showLunar
                            ? "ÂL \((payload["lunarShortLabel"] as? String) ?? "")"
                            : nil,
                    ].compactMap { $0 }.joined(separator: " • ")
                )
                .font(.system(size: 8 * scale, weight: .semibold))
                .foregroundColor(palette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            HStack(alignment: .top, spacing: 6) {
                if showMonth {
                    MonthGridView(
                        month: month,
                        config: config,
                        palette: palette,
                        compact: true
                    )
                    .frame(maxWidth: .infinity)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if showEvents {
                        Text(eventTitleText(payload, config))
                            .font(.system(size: 8 * scale, weight: .bold))
                            .foregroundColor(palette.accent)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        if total > 1 {
                            Text("+\(total - 1) sự kiện khác")
                                .font(.system(size: 7 * scale))
                                .foregroundColor(palette.muted)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Text("Chạm ngày để mở chi tiết")
                        .font(.system(size: 6 * scale))
                        .foregroundColor(palette.muted)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .widgetURL(URL(string: "lichviet://widget/day/\(dateIso)"))
    }
}

private struct LargeWidgetView: View {
    let entry: WidgetEntry
    let palette: WidgetPalette
    let config: [String: Any]
    let payload: [String: Any]

    var body: some View {
        let showClock = cfgBool(config, "showClock", true)
        let showSolar = cfgBool(config, "showSolarDate", true)
        let showLunar = cfgBool(config, "showLunarDate", true)
        let showWeekday = cfgBool(config, "showWeekday", true)
        let showMonth = cfgBool(config, "showMonthCalendar", true)
        let showEvents = cfgBool(config, "showEvents", true)
        let showCanChi = cfgBool(config, "showCanChi", false)
        let showSolarTerm = cfgBool(config, "showSolarTerm", false)
        let showPhongThuy = cfgBool(config, "showPhongThuy", false)
        let hideTitles = cfgBool(config, "hideEventTitles", false)
        let total = intValue(payload, "eventTotalCount", 0)
        let entries = eventEntries(payload)
        let limit = min(max(intValue(config, "eventLimit", 3), 1), 10)
        let dateIso = (payload["date"] as? String) ?? todayIso(entry.date)
        let month = monthOffsetZero(payload)
        let holidays = (payload["holidays"] as? [[String: Any]]) ?? []
        let scale = widgetTextScale(config)
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .bottom, spacing: 6) {
                if showClock {
                    Text(formatClock(entry.date, cfgBool(config, "use24Hour", true)))
                        .font(.system(size: 18 * scale, weight: .heavy))
                        .foregroundColor(palette.accent)
                        .lineLimit(1)
                }
                if showWeekday {
                    Text((payload["weekdayLabel"] as? String) ?? "")
                        .font(.system(size: 8 * scale, weight: .semibold))
                        .foregroundColor(palette.text)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if boolValue(payload, "isSample") {
                    Text("Dữ liệu mẫu")
                        .font(.system(size: 6 * scale, weight: .bold))
                        .foregroundColor(palette.muted)
                }
            }
            if showSolar || showLunar {
                Text(
                    [
                        showSolar
                            ? "\(intValue(payload, "solarDay", 0))/\(intValue(payload, "solarMonth", 0))/\(intValue(payload, "solarYear", 0))"
                            : nil,
                        showLunar
                            ? "Âm \((payload["lunarShortLabel"] as? String) ?? "")"
                            : nil,
                    ].compactMap { $0 }.joined(separator: " • ")
                )
                .font(.system(size: 8 * scale))
                .foregroundColor(palette.muted)
                .lineLimit(1)
            }
            HStack(alignment: .top, spacing: 6) {
                if showMonth {
                    MonthGridView(
                        month: month,
                        config: config,
                        palette: palette,
                        compact: false
                    )
                    .frame(maxWidth: .infinity)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if showEvents {
                        Text(eventTitleText(payload, config))
                            .font(.system(size: 8 * scale, weight: .bold))
                            .foregroundColor(palette.accent)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        if !hideTitles {
                            ForEach(Array(entries.prefix(min(limit, 3)).enumerated()), id: \.offset) { index, item in
                                if index > 0 {
                                    let title = (item["title"] as? String) ?? ""
                                    let date = (item["date"] as? String) ?? ""
                                    Text("\(title) • \(date)")
                                        .font(.system(size: 7 * scale))
                                        .foregroundColor(palette.muted)
                                        .lineLimit(1)
                                }
                            }
                        }
                        if total > limit {
                            Text("+\(total - limit) sự kiện khác")
                                .font(.system(size: 7 * scale))
                                .foregroundColor(palette.muted)
                                .lineLimit(1)
                        }
                    }
                    if showEvents && !holidays.isEmpty {
                        let first = holidays[0]
                        Text("Lễ: \((first["name"] as? String) ?? "") • \((first["date"] as? String) ?? "")")
                            .font(.system(size: 7 * scale))
                            .foregroundColor(palette.muted)
                            .lineLimit(1)
                    }
                    if showCanChi {
                        Text("Can Chi: \((payload["dayCanChi"] as? String) ?? "")")
                            .font(.system(size: 7 * scale))
                            .foregroundColor(palette.muted)
                            .lineLimit(1)
                    }
                    if showSolarTerm && !((payload["solarTermLabel"] as? String) ?? "").isEmpty {
                        Text("Tiết khí: \((payload["solarTermLabel"] as? String) ?? "")")
                            .font(.system(size: 7 * scale))
                            .foregroundColor(palette.muted)
                            .lineLimit(2)
                    }
                    if showPhongThuy {
                        Text("Trực: \((payload["trucName"] as? String) ?? "")")
                            .font(.system(size: 7 * scale))
                            .foregroundColor(palette.muted)
                            .lineLimit(1)
                        let thanNgayName = (payload["thanNgayName"] as? String) ?? ""
                        if !thanNgayName.isEmpty {
                            let thanNgayStatus = boolValue(payload, "isHoangDao")
                                ? "hoàng đạo"
                                : "hắc đạo"
                            Text("Thần ngày: \(thanNgayName) • Ngày \(thanNgayStatus)")
                                .font(.system(size: 7 * scale))
                                .foregroundColor(palette.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        let good = ((payload["goodStars"] as? [String]) ?? []).joined(separator: ", ")
                        let bad = ((payload["badStars"] as? [String]) ?? []).joined(separator: ", ")
                        if !good.isEmpty || !bad.isEmpty {
                            Text("Sao tốt: \(good) • Sao xấu: \(bad)")
                                .font(.system(size: 7 * scale))
                                .foregroundColor(palette.muted)
                                .lineLimit(2)
                        }
                        let hours = (payload["auspiciousHours"] as? [String]) ?? []
                        if let firstHour = hours.first {
                            Text("Giờ hoàng đạo: \(firstHour)")
                                .font(.system(size: 7 * scale))
                                .foregroundColor(palette.muted)
                                .lineLimit(1)
                        }
                        Text("Tài Thần: \((payload["taiThanDirection"] as? String) ?? "") • Hỷ Thần: \((payload["hyThanDirection"] as? String) ?? "")")
                            .font(.system(size: 7 * scale))
                            .foregroundColor(palette.muted)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .widgetURL(URL(string: "lichviet://widget/day/\(dateIso)"))
    }
}

private struct LichVietWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: WidgetEntry

    var body: some View {
        let config = entry.config
        let payload = entry.payload
        let mode = cfgString(config, "themeMode", "system")
        let dark = mode == "dark" || (mode == "system" && colorScheme == .dark)
        let palette = WidgetPalette(
            theme: cfgString(config, "colorTheme", "jade"),
            dark: dark
        )
        let content = Group {
            if family == .systemSmall {
                SmallWidgetView(
                    entry: entry,
                    palette: palette,
                    config: config,
                    payload: payload
                )
            } else if family == .systemMedium {
                MediumWidgetView(
                    entry: entry,
                    palette: palette,
                    config: config,
                    payload: payload
                )
            } else {
                LargeWidgetView(
                    entry: entry,
                    palette: palette,
                    config: config,
                    payload: payload
                )
            }
        }
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(for: .widget) { palette.background }
        } else {
            content.background(palette.background)
        }
    }
}

@main
struct LichVietWidgetBundle: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        LichVietWidget()
    }
}

struct LichVietWidget: Widget {
    let kind = "LichVietWidget"

    func makeWidgetConfiguration() -> some WidgetConfiguration {
        if #available(iOSApplicationExtension 17.0, *) {
            return AppIntentConfiguration(
                kind: kind,
                intent: WidgetProfileIntent.self,
                provider: WidgetIntentProvider()
            ) { entry in
                LichVietWidgetView(entry: entry)
            }
        } else {
            return StaticConfiguration(kind: kind, provider: Provider()) { entry in
                LichVietWidgetView(entry: entry)
            }
        }
    }

    var body: some WidgetConfiguration {
        makeWidgetConfiguration()
            .configurationDisplayName("Lịch Việt Nam")
            .description("Đồng hồ, lịch âm dương và sự kiện sắp tới.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
"""


def _ios_widget_profile_intent_swift() -> str:
    return r"""import AppIntents
import Foundation

private let widgetProfileAppGroupId = "__APP_GROUP__"

private let standardWidgetProfileIds = [
    "size:1x1",
    "size:2x2",
    "size:2x4",
    "size:4x4",
]

func widgetProfileMap() -> [String: Any] {
    let store = UserDefaults(suiteName: widgetProfileAppGroupId) ?? UserDefaults.standard
    let raw = store.string(forKey: "profiles") ?? ""
    guard let data = raw.data(using: .utf8),
          let decoded = try? JSONSerialization.jsonObject(with: data),
          let map = decoded as? [String: Any] else {
        return [:]
    }
    return map
}

private func widgetSizeLabel(_ size: String) -> String {
    switch size {
    case "1x1": return "1×1"
    case "2x2": return "2×2"
    case "2x4": return "2×4"
    case "4x4": return "4×4"
    default: return size
    }
}

private func widgetColorLabel(_ theme: String) -> String {
    switch theme {
    case "ivory": return "Trắng ngà"
    case "champagne": return "Vàng champagne"
    case "jade": return "Xanh ngọc"
    default: return theme
    }
}

func widgetProfileDisplayName(_ id: String, _ config: [String: Any]?) -> String {
    var parts: [String] = []
    if let size = config?["size"] as? String, !size.isEmpty {
        parts.append(widgetSizeLabel(size))
    } else if id.hasPrefix("size:") {
        parts.append(widgetSizeLabel(String(id.dropFirst("size:".count))))
    } else if !id.isEmpty {
        parts.append(id)
    }
    if let theme = config?["colorTheme"] as? String, !theme.isEmpty {
        parts.append(widgetColorLabel(theme))
    }
    return parts.joined(separator: " • ")
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct WidgetProfileEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Hồ sơ widget")
    static var defaultQuery = WidgetProfileEntityQuery()

    let id: String
    let name: String

    init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(id)")
    }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct WidgetProfileEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WidgetProfileEntity] {
        let profiles = widgetProfileMap()
        return identifiers.compactMap { rawId in
            let id = rawId.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty else { return nil }
            return entity(for: id, profiles: profiles)
        }
    }

    func suggestedEntities() async throws -> [WidgetProfileEntity] {
        let profiles = widgetProfileMap()
        let ids = Set(profiles.keys).union(standardWidgetProfileIds)
        return ids.sorted().map { entity(for: $0, profiles: profiles) }
    }

    func defaultResult() async -> WidgetProfileEntity? {
        let profiles = widgetProfileMap()
        let ids = Set(profiles.keys)
        let id = standardWidgetProfileIds.first(where: { ids.contains($0) })
            ?? ids.sorted().first
        guard let id else { return nil }
        return entity(for: id, profiles: profiles)
    }

    private func entity(
        for id: String,
        profiles: [String: Any]
    ) -> WidgetProfileEntity {
        let name = widgetProfileDisplayName(id, profiles[id] as? [String: Any])
        return WidgetProfileEntity(id: id, name: name.isEmpty ? id : name)
    }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct WidgetProfileIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Cấu hình Lịch Việt"
    static var description = IntentDescription("Chọn hồ sơ cấu hình cho widget.")

    @Parameter(title: "Hồ sơ")
    var profile: WidgetProfileEntity?

    init() {}
}
"""


def _ios_info_plist() -> str:
    return """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>$(DEVELOPMENT_LANGUAGE)</string>
    <key>CFBundleDisplayName</key>
    <string>Lịch Việt Nam</string>
    <key>CFBundleExecutable</key>
    <string>$(EXECUTABLE_NAME)</string>
    <key>CFBundleIdentifier</key>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$(PRODUCT_NAME)</string>
    <key>CFBundlePackageType</key>
    <string>XPC!</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>NSExtension</key>
    <dict>
        <key>NSExtensionPointIdentifier</key>
        <string>com.apple.widgetkit-extension</string>
    </dict>
</dict>
</plist>
"""


def _ios_entitlements() -> str:
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.application-groups</key>
    <array>
        <string>{APP_GROUP_ID}</string>
    </array>
</dict>
</plist>
"""


def _ios_app_delegate_plugin() -> str:
    return f"""import WidgetKit

class WidgetBridgePlugin: NSObject, FlutterPlugin {{
    private let channel: FlutterMethodChannel

    private init(channel: FlutterMethodChannel) {{
        self.channel = channel
        super.init()
        self.channel.setMethodCallHandler {{ [weak self] call, result in
            self?.handle(call, result: result)
        }}
    }}

    static func register(with registrar: FlutterPluginRegistrar) {{
        let channel = FlutterMethodChannel(
            name: "vietnamese_calendar_premium/widget_bridge",
            binaryMessenger: registrar.messenger()
        )
        let instance = WidgetBridgePlugin(channel: channel)
        registrar.addMethodCallDelegate(instance, channel: channel)
    }}

    private func defaults() -> UserDefaults {{
        return UserDefaults(suiteName: "{APP_GROUP_ID}") ?? UserDefaults.standard
    }}

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {{
        let store = defaults()
        let args = (call.arguments as? [String: Any]) ?? [:]
        switch call.method {{
        case "writePayload":
            store.set(args["payload"] as? String ?? "", forKey: "payload")
            WidgetCenter.shared.reloadAllTimelines()
            result(nil)
        case "writeProfiles":
            store.set(args["profiles"] as? String ?? "", forKey: "profiles")
            WidgetCenter.shared.reloadAllTimelines()
            result(nil)
        case "requestUpdate":
            WidgetCenter.shared.reloadAllTimelines()
            result(nil)
        case "setInstanceConfig":
            let id = args["id"] as? String ?? ""
            let config = args["config"] as? String ?? ""
            if !id.isEmpty {{
                store.set(config, forKey: "instance_\\(id)_config")
                if #available(iOS 17.0, *) {{
                    let profileId = store.string(forKey: "instance_\\(id)_profile_id") ?? ""
                    if !profileId.isEmpty {{
                        updateProfile(profileId: profileId, config: config, store: store)
                    }}
                }} else if let size = sizeIdFromInstanceId(id) {{
                    updateProfile(size: size, config: config, store: store)
                }}
                WidgetCenter.shared.reloadAllTimelines()
            }}
            result(nil)
        case "getInstances":
            getInstances(result: result)
        case "getInstanceConfigs":
            getInstanceConfigs(result: result)
        default:
            result(FlutterMethodNotImplemented)
        }}
    }}

    private func sizeIdFromInstanceId(_ id: String) -> String? {{
        if id.contains("systemSmall") {{ return "2x2" }}
        if id.contains("systemMedium") {{ return "2x4" }}
        if id.contains("systemLarge") || id.contains("systemExtraLarge") {{ return "4x4" }}
        return nil
    }}

    private func updateProfile(size: String, config: String, store: UserDefaults) {{
        updateProfile(profileId: "size:\\(size)", config: config, store: store)
    }}

    private func updateProfile(profileId: String, config: String, store: UserDefaults) {{
        let raw = store.string(forKey: "profiles") ?? ""
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONSerialization.jsonObject(with: data),
              var profiles = decoded as? [String: Any] else {{ return }}
        if let configData = config.data(using: .utf8),
           let profile = try? JSONSerialization.jsonObject(with: configData) as? [String: Any] {{
            profiles[profileId] = profile
            if let encoded = try? JSONSerialization.data(withJSONObject: profiles),
               let string = String(data: encoded, encoding: .utf8) {{
                store.set(string, forKey: "profiles")
            }}
        }}
    }}

    private func resolveProfileId(
        for info: WidgetInfo,
        id: String,
        size: String,
        store: UserDefaults
    ) -> String {{
        var selected = ""
        if #available(iOS 17.0, *) {{
            if let intent = info.widgetConfigurationIntent(of: WidgetProfileIntent.self),
               let profile = intent.profile,
               !profile.id.isEmpty {{
                selected = profile.id
            }} else {{
                selected = "size:\\(size)"
            }}
        }} else {{
            selected = "instance:\\(id)"
        }}
        store.set(selected, forKey: "instance_\\(id)_profile_id")
        return selected
    }}

    private func getInstances(result: @escaping FlutterResult) {{
        WidgetCenter.shared.getCurrentConfigurations {{ configurations in
            let list: [WidgetInfo]
            switch configurations {{
            case .success(let infos):
                list = infos
            case .failure:
                list = []
            }}
            var output: [[String: Any]] = []
            let store = self.defaults()
            for (index, info) in list.enumerated() {{
                let size: String
                switch info.family {{
                case .systemSmall: size = "2x2"
                case .systemMedium: size = "2x4"
                default: size = "4x4"
                }}
                let id = "ios:\\(info.kind):\\(index)"
                let profileId = self.resolveProfileId(
                    for: info,
                    id: id,
                    size: size,
                    store: store
                )
                output.append([
                    "id": id,
                    "size": size,
                    "profileId": profileId,
                ])
            }}
            DispatchQueue.main.async {{
                result(output)
            }}
        }}
    }}

    private func getInstanceConfigs(result: @escaping FlutterResult) {{
        WidgetCenter.shared.getCurrentConfigurations {{ configurations in
            let list: [WidgetInfo]
            switch configurations {{
            case .success(let infos):
                list = infos
            case .failure:
                list = []
            }}
            let store = self.defaults()
            let profilesRaw = store.string(forKey: "profiles") ?? "{{}}"
            var profiles: [String: Any] = [:]
            if let data = profilesRaw.data(using: .utf8),
               let decoded = try? JSONSerialization.jsonObject(with: data),
               let map = decoded as? [String: Any] {{
                profiles = map
            }}
            var output: [String: String] = [:]
            for (index, info) in list.enumerated() {{
                let id = "ios:\\(info.kind):\\(index)"
                let size: String
                switch info.family {{
                case .systemSmall: size = "2x2"
                case .systemMedium: size = "2x4"
                default: size = "4x4"
                }}
                let profileId = self.resolveProfileId(
                    for: info,
                    id: id,
                    size: size,
                    store: store
                )
                var resolved = ""
                if #available(iOS 17.0, *),
                   let profile = profiles[profileId],
                   let data = try? JSONSerialization.data(withJSONObject: profile),
                   let string = String(data: data, encoding: .utf8) {{
                    resolved = string
                }}
                if resolved.isEmpty {{
                    resolved = store.string(forKey: "instance_\\(id)_config") ?? ""
                }}
                if resolved.isEmpty,
                   let profile = profiles["size:\\(size)"],
                   let data = try? JSONSerialization.data(withJSONObject: profile),
                   let string = String(data: data, encoding: .utf8) {{
                    resolved = string
                }}
                if !resolved.isEmpty {{
                    output[id] = resolved
                }}
            }}
            DispatchQueue.main.async {{
                result(output)
            }}
        }}
    }}
}}
"""


def patch_ios_widgets() -> None:
    ios = ROOT / "ios"
    runner = ios / "Runner"
    extension = ios / "WidgetExtension"
    if not runner.exists():
        return
    write(
        extension / "LichVietWidget.swift",
        _ios_widget_swift().replace("__APP_GROUP__", APP_GROUP_ID),
    )
    write(
        extension / "WidgetProfileIntent.swift",
        _ios_widget_profile_intent_swift().replace("__APP_GROUP__", APP_GROUP_ID),
    )
    write(extension / "Info.plist", _ios_info_plist())
    write(extension / "WidgetExtension.entitlements", _ios_entitlements())
    write(runner / "Runner.entitlements", _ios_entitlements())

    plist = runner / "Info.plist"
    if plist.exists():
        content = plist.read_text(encoding="utf-8")
        if "FlutterDeepLinkingEnabled" not in content:
            content = content.replace(
                "</dict>",
                "    <key>FlutterDeepLinkingEnabled</key>\n"
                "    <true/>\n"
                "</dict>",
                1,
            )
        if "lichviet" not in content:
            if "CFBundleURLSchemes" in content:
                content = re.sub(
                    r"(<key>CFBundleURLSchemes</key>\s*<array>)",
                    r"\1\n                <string>lichviet</string>",
                    content,
                    count=1,
                )
            elif "CFBundleURLTypes" in content:
                content = re.sub(
                    r"(<key>CFBundleURLTypes</key>\s*<array>)",
                    r"\1\n        <dict>\n"
                    "            <key>CFBundleTypeRole</key>\n"
                    "            <string>Editor</string>\n"
                    "            <key>CFBundleURLSchemes</key>\n"
                    "            <array>\n"
                    "                <string>lichviet</string>\n"
                    "            </array>\n"
                    "        </dict>",
                    content,
                    count=1,
                )
            else:
                content = content.replace(
                    "</dict>",
                    "    <key>CFBundleURLTypes</key>\n"
                    "    <array>\n"
                    "        <dict>\n"
                    "            <key>CFBundleTypeRole</key>\n"
                    "            <string>Editor</string>\n"
                    "            <key>CFBundleURLSchemes</key>\n"
                    "            <array>\n"
                    "                <string>lichviet</string>\n"
                    "            </array>\n"
                    "        </dict>\n"
                    "    </array>\n"
                    "</dict>",
                    1,
                )
        plist.write_text(content, encoding="utf-8")

    app_delegate = runner / "AppDelegate.swift"
    if app_delegate.exists():
        content = app_delegate.read_text(encoding="utf-8")
        if "WidgetBridgePlugin" not in content:
            if "import WidgetKit" not in content:
                content = content.replace(
                    "import Flutter",
                    "import Flutter\nimport WidgetKit",
                    1,
                )
            content = content.replace(
                "GeneratedPluginRegistrant.register(with: self)",
                "GeneratedPluginRegistrant.register(with: self)\n"
                "    if let registrar = self.registrar(forPlugin: \"WidgetBridgePlugin\") {\n"
                "      WidgetBridgePlugin.register(with: registrar)\n"
                "    }",
                1,
            )
            content = content + "\n\n" + _ios_app_delegate_plugin()
            app_delegate.write_text(content, encoding="utf-8")


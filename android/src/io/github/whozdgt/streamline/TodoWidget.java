package io.github.whozdgt.streamline;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.app.PendingIntent;
import android.view.View;
import android.widget.RemoteViews;

import org.json.JSONObject;

import java.util.List;

/**
 * Home-screen widget: the next to-dos (overdue and soonest first, then a few without a date). Tap the circle to tick
 * one off; tap anything else to open the app. Works while the app is closed: it reads what Reminders keeps, and the
 * app collects the ticks next time it runs.
 */
public class TodoWidget extends AppWidgetProvider {
    static final String ACT_TICK = Reminders.PKG + ".WIDGET_TICK";
    static final int MAX_ROWS = 6;

    static int res(Context ctx, String name, String type) {
        return ctx.getResources().getIdentifier(name, type, ctx.getPackageName());
    }

    static int colour(JSONObject d, String key, int fallback) {
        try { String s = d.optString(key, ""); return s.isEmpty() ? fallback : Color.parseColor(s); } catch (Throwable t) { return fallback; }
    }

    static void refresh(Context ctx) {
        try {
            AppWidgetManager m = AppWidgetManager.getInstance(ctx);
            int[] ids = m.getAppWidgetIds(new ComponentName(ctx, TodoWidget.class));
            for (int id : ids) render(ctx, m, id);
        } catch (Throwable t) { /* no widgets, or the launcher is busy */ }
    }

    @Override public void onUpdate(Context ctx, AppWidgetManager m, int[] ids) {
        for (int id : ids) render(ctx, m, id);
    }

    @Override public void onAppWidgetOptionsChanged(Context ctx, AppWidgetManager m, int id, Bundle options) {
        render(ctx, m, id);
    }

    @Override public void onReceive(Context ctx, Intent intent) {
        if (intent != null && ACT_TICK.equals(intent.getAction())) {
            String id = intent.getStringExtra("id");
            if (id != null && !id.isEmpty()) Reminders.tick(ctx.getApplicationContext(), id);
            refresh(ctx.getApplicationContext());
            return;
        }
        super.onReceive(ctx, intent);
    }

    static void render(Context ctx, AppWidgetManager m, int widgetId) {
        RemoteViews v = new RemoteViews(ctx.getPackageName(), res(ctx, "widget_todos", "layout"));
        JSONObject d = Reminders.data(ctx);
        int ground = colour(d, "ground", Color.BLACK);
        int ink = colour(d, "ink", Color.parseColor("#1bcc5d"));
        int soft = colour(d, "inkSoft", Color.GRAY);
        int warn = Color.parseColor("#e5484d");
        boolean round = d.optBoolean("round", true);

        v.setImageViewResource(res(ctx, "w_bg", "id"), res(ctx, round ? "widget_bg_round" : "widget_bg_square", "drawable"));
        v.setInt(res(ctx, "w_bg", "id"), "setColorFilter", ground);
        v.setTextColor(res(ctx, "w_title", "id"), ink);
        v.setTextColor(res(ctx, "w_count", "id"), soft);
        v.setTextColor(res(ctx, "w_empty", "id"), soft);
        PendingIntent open = Reminders.openApp(ctx, 40);
        v.setOnClickPendingIntent(res(ctx, "w_head", "id"), open);
        v.setOnClickPendingIntent(res(ctx, "w_empty", "id"), open);

        // as many rows as fit: the header takes about 44dp, each row 38dp
        int rows = MAX_ROWS;
        try {
            Bundle o = m.getAppWidgetOptions(widgetId);
            int h = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0);
            if (h > 0) rows = Math.max(1, Math.min(MAX_ROWS, (h - 44) / 38));
        } catch (Throwable t) { /* keep the most */ }

        List<JSONObject> list = Reminders.todos(ctx);
        String today = Reminders.today();
        int due = 0, late = 0;
        for (JSONObject o : list) {
            String dd = o.optString("d");
            if (dd.isEmpty()) continue;
            if (dd.equals(today)) due++; else if (dd.compareTo(today) < 0) late++;
        }
        String count = late > 0 ? (due > 0 ? due + " today · " + late + " overdue" : late + " overdue")
                                : due > 0 ? due + " due today" : "";
        v.setTextViewText(res(ctx, "w_count", "id"), count);
        v.setViewVisibility(res(ctx, "w_empty", "id"), list.isEmpty() ? View.VISIBLE : View.GONE);
        v.setTextViewText(res(ctx, "w_empty", "id"), d.has("todos") ? "Nothing to do. Nice." : "Open Streamline once to fill this in.");

        for (int i = 0; i < MAX_ROWS; i++) {
            int row = res(ctx, "w_row" + i, "id");
            if (i >= rows || i >= list.size()) { v.setViewVisibility(row, View.GONE); continue; }
            JSONObject o = list.get(i);
            v.setViewVisibility(row, View.VISIBLE);
            int c = colour(o, "c", soft);
            String dd = o.optString("d");
            String label = Reminders.dueLabel(dd);
            String sub = o.optString("s");
            String title = o.optString("t");
            int p = o.optInt("p", 0);
            if (p > 0) title = title + "  " + "!!!".substring(0, Math.min(3, p));
            v.setTextViewText(res(ctx, "w_check" + i, "id"), "○");
            v.setTextColor(res(ctx, "w_check" + i, "id"), c);
            v.setTextViewText(res(ctx, "w_text" + i, "id"), title);
            v.setTextColor(res(ctx, "w_text" + i, "id"), ink);
            v.setTextViewText(res(ctx, "w_due" + i, "id"), sub.isEmpty() ? label : (label.isEmpty() ? sub : sub + " · " + label));
            v.setTextColor(res(ctx, "w_due" + i, "id"), "Overdue".equals(label) ? warn : soft);

            Intent tick = new Intent(ctx, TodoWidget.class).setAction(ACT_TICK).putExtra("id", o.optString("id"))
                    .setData(Uri.parse("streamline-todo://" + Uri.encode(o.optString("id"))));     // one PendingIntent per to-do
            v.setOnClickPendingIntent(res(ctx, "w_check" + i, "id"),
                    PendingIntent.getBroadcast(ctx, 100 + i, tick, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT));
            v.setOnClickPendingIntent(res(ctx, "w_text" + i, "id"), open);
        }
        m.updateAppWidget(widgetId, v);
    }
}

package io.github.whozdgt.streamline;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapShader;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.graphics.Shader;
import android.widget.RemoteViews;

import org.json.JSONObject;

/**
 * Home-screen widget: the song that's playing, its cover, and previous / play-pause / next. MediaService tells it about
 * each new song and every play or pause. While the app isn't running, it shows the last song and any tap opens the app.
 */
public class NowPlayingWidget extends AppWidgetProvider {
    static final String ACT_PREV = Reminders.PKG + ".WIDGET_PREV";
    static final String ACT_TOGGLE = Reminders.PKG + ".WIDGET_TOGGLE";
    static final String ACT_NEXT = Reminders.PKG + ".WIDGET_NEXT";

    private static volatile String title = "", artist = "";
    private static volatile boolean playing;
    private static volatile Bitmap cover;
    private static String shown = "";

    /** From MediaService.update(): only redraws when the song, the cover or play/pause changed. */
    static synchronized void show(Context ctx, String t, String a, boolean p, Bitmap art) {
        String key = t + "\u0000" + a + "\u0000" + p + "\u0000" + (art == null ? 0 : System.identityHashCode(art));
        if (key.equals(shown)) return;
        shown = key;
        title = t == null ? "" : t;
        artist = a == null ? "" : a;
        playing = p;
        if (art != cover) cover = art == null ? null : small(art);
        Reminders.prefs(ctx).edit().putString("np_title", title).putString("np_artist", artist).apply();
        refresh(ctx);
    }

    /** Playback stopped (the notification was dismissed, or the app closed). */
    static synchronized void stopped(Context ctx) {
        playing = false;
        shown = "";
        refresh(ctx);
    }

    static void refresh(Context ctx) {
        try {
            AppWidgetManager m = AppWidgetManager.getInstance(ctx);
            int[] ids = m.getAppWidgetIds(new ComponentName(ctx, NowPlayingWidget.class));
            for (int id : ids) render(ctx, m, id);
        } catch (Throwable t) { /* no widgets */ }
    }

    @Override public void onUpdate(Context ctx, AppWidgetManager m, int[] ids) {
        for (int id : ids) render(ctx, m, id);
    }

    @Override public void onReceive(Context ctx, Intent intent) {
        String act = intent == null ? null : intent.getAction();
        if (ACT_PREV.equals(act) || ACT_TOGGLE.equals(act) || ACT_NEXT.equals(act)) {
            if (ACT_PREV.equals(act)) MediaService.send(3, 0);
            else if (ACT_NEXT.equals(act)) MediaService.send(2, 0);
            else MediaService.send(playing ? 1 : 0, 0);
            return;
        }
        super.onReceive(ctx, intent);
    }

    /** At most 256 pixels across, so the launcher accepts it. */
    private static Bitmap small(Bitmap b) {
        try {
            int w = b.getWidth(), h = b.getHeight(), m = Math.max(w, h);
            if (m <= 256) return b;
            return Bitmap.createScaledBitmap(b, Math.max(1, w * 256 / m), Math.max(1, h * 256 / m), true);
        } catch (Throwable t) { return null; }
    }

    private static Bitmap rounded(Bitmap b, float radius) {
        try {
            Bitmap out = Bitmap.createBitmap(b.getWidth(), b.getHeight(), Bitmap.Config.ARGB_8888);
            Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
            p.setShader(new BitmapShader(b, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP));
            new Canvas(out).drawRoundRect(new RectF(0, 0, b.getWidth(), b.getHeight()), radius, radius, p);
            return out;
        } catch (Throwable t) { return b; }
    }

    private PendingIntent button(Context ctx, String act, int code) {
        return PendingIntent.getBroadcast(ctx, code, new Intent(ctx, NowPlayingWidget.class).setAction(act),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }

    static void render(Context ctx, AppWidgetManager m, int widgetId) {
        new NowPlayingWidget().draw(ctx, m, widgetId);
    }

    private void draw(Context ctx, AppWidgetManager m, int widgetId) {
        RemoteViews v = new RemoteViews(ctx.getPackageName(), TodoWidget.res(ctx, "widget_now", "layout"));
        JSONObject d = Reminders.data(ctx);
        int ground = TodoWidget.colour(d, "ground", Color.BLACK);
        int ink = TodoWidget.colour(d, "ink", Color.parseColor("#1bcc5d"));
        int soft = TodoWidget.colour(d, "inkSoft", Color.GRAY);
        boolean round = d.optBoolean("round", true);
        boolean live = Reminders.appRunning;

        String t = title, a = artist;
        if (t.isEmpty()) t = Reminders.prefs(ctx).getString("np_title", "");
        if (a.isEmpty()) a = Reminders.prefs(ctx).getString("np_artist", "");
        if (!live) a = t.isEmpty() ? "Tap to open" : "Open Streamline to play";
        if (t.isEmpty()) t = live ? "Nothing playing" : "Streamline";

        v.setImageViewResource(TodoWidget.res(ctx, "n_bg", "id"),
                TodoWidget.res(ctx, round ? "widget_bg_round" : "widget_bg_square", "drawable"));
        v.setInt(TodoWidget.res(ctx, "n_bg", "id"), "setColorFilter", ground);
        v.setTextViewText(TodoWidget.res(ctx, "n_title", "id"), t);
        v.setTextColor(TodoWidget.res(ctx, "n_title", "id"), ink);
        v.setTextViewText(TodoWidget.res(ctx, "n_artist", "id"), a);
        v.setTextColor(TodoWidget.res(ctx, "n_artist", "id"), soft);
        Bitmap art = live ? cover : null;
        if (art != null) v.setImageViewBitmap(TodoWidget.res(ctx, "n_cover", "id"), round ? rounded(art, art.getWidth() * 0.14f) : art);
        else v.setImageViewResource(TodoWidget.res(ctx, "n_cover", "id"), TodoWidget.res(ctx, "ic_launcher", "mipmap"));
        v.setImageViewResource(TodoWidget.res(ctx, "n_play", "id"),
                live && playing ? android.R.drawable.ic_media_pause : android.R.drawable.ic_media_play);
        for (String b : new String[] {"n_prev", "n_play", "n_next"}) v.setInt(TodoWidget.res(ctx, b, "id"), "setColorFilter", ink);

        PendingIntent open = Reminders.openApp(ctx, 41);
        v.setOnClickPendingIntent(TodoWidget.res(ctx, "n_info", "id"), open);
        v.setOnClickPendingIntent(TodoWidget.res(ctx, "n_cover", "id"), open);
        v.setOnClickPendingIntent(TodoWidget.res(ctx, "n_prev", "id"), live ? button(ctx, ACT_PREV, 51) : open);
        v.setOnClickPendingIntent(TodoWidget.res(ctx, "n_play", "id"), live ? button(ctx, ACT_TOGGLE, 52) : open);
        v.setOnClickPendingIntent(TodoWidget.res(ctx, "n_next", "id"), live ? button(ctx, ACT_NEXT, 53) : open);
        m.updateAppWidget(widgetId, v);
    }
}

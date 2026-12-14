package io.github.whozdgt.streamline;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.os.PowerManager;
import android.provider.Settings;
import android.view.View;
import android.widget.RemoteViews;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * To-do reminders: a morning summary of what is due today (and overdue), and an evening heads-up of what is due
 * tomorrow. The app hands over its open to-dos and the settings with update() whenever they change; they are kept in
 * SharedPreferences, so the alarms (and the to-do widget) work while the app is closed and after the phone restarts.
 *
 * update() JSON: { morning, morningAt (minutes after midnight), evening, eveningAt, accent, ground, ink, inkSoft, box,
 *                  round, todos: [ { id, t (title), d (due, YYYY-MM-DD or ""), s (subject), p (priority 0-3), c (hex) } ] }
 */
public class Reminders extends BroadcastReceiver {
    static final String PKG = "io.github.whozdgt.streamline";
    static final String PREFS = "streamline_todos";
    // "reminders" pops up on screen; the first channel ("todos") only appeared in the list, and a channel's importance
    // can't be raised once made, so it's replaced
    static final String CHANNEL = "reminders";
    static final String OLD_CHANNEL = "todos";
    static final String ACT_MORNING = PKG + ".REMIND_MORNING";
    static final String ACT_EVENING = PKG + ".REMIND_EVENING";
    static final int NOTE_MORNING = 21, NOTE_EVENING = 22;

    /** True once the app's own code has started in this process (it calls update() at start-up). */
    static volatile boolean appRunning;

    // Registered by the app's C++ code (reminders.cpp): a to-do was ticked off on the widget.
    static native void nativeTicked();

    // ---- called from the app ----

    public static void update(Context ctx, String json) {
        Context app = ctx.getApplicationContext();
        appRunning = true;
        prefs(app).edit().putString("data", json == null ? "{}" : json).apply();
        schedule(app);
        TodoWidget.refresh(app);
        NowPlayingWidget.refresh(app);
    }

    /** The ids ticked off on the widget since the last call, one per line; they are forgotten once taken. */
    public static synchronized String takeTicked(Context ctx) {
        SharedPreferences p = prefs(ctx.getApplicationContext());
        Set<String> ids = p.getStringSet("ticked", null);
        if (ids == null || ids.isEmpty()) return "";
        p.edit().remove("ticked").apply();
        StringBuilder b = new StringBuilder();
        for (String id : ids) b.append(id).append('\n');
        return b.toString();
    }

    // ---- shared with the widget ----

    static SharedPreferences prefs(Context ctx) { return ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE); }

    static JSONObject data(Context ctx) {
        try { return new JSONObject(prefs(ctx).getString("data", "{}")); } catch (Throwable t) { return new JSONObject(); }
    }

    static synchronized Set<String> ticked(Context ctx) {
        Set<String> s = prefs(ctx).getStringSet("ticked", null);
        return s == null ? new HashSet<String>() : new HashSet<String>(s);
    }

    /** The widget ticked a to-do off: remember it for the app, and tell the app at once if it is running. */
    static synchronized void tick(Context ctx, String id) {
        Set<String> s = ticked(ctx);
        s.add(id);
        prefs(ctx).edit().putStringSet("ticked", s).apply();
        if (appRunning) {
            try { nativeTicked(); } catch (Throwable t) { /* the app side isn't running: it collects them when it starts */ }
        }
    }

    /** The open to-dos, without those ticked off on the widget that the app hasn't collected yet. */
    static List<JSONObject> todos(Context ctx) {
        List<JSONObject> out = new ArrayList<JSONObject>();
        Set<String> gone = ticked(ctx);
        JSONArray a = data(ctx).optJSONArray("todos");
        if (a == null) return out;
        for (int i = 0; i < a.length(); i++) {
            JSONObject o = a.optJSONObject(i);
            if (o != null && !gone.contains(o.optString("id"))) out.add(o);
        }
        return out;
    }

    static String today() { return LocalDate.now().toString(); }

    /** "Today", "Tomorrow", "Overdue", "Mon 14 Dec", or "" without a date. */
    static String dueLabel(String due) {
        if (due == null || due.isEmpty()) return "";
        try {
            LocalDate d = LocalDate.parse(due), t = LocalDate.now();
            if (d.isBefore(t)) return "Overdue";
            if (d.equals(t)) return "Today";
            if (d.equals(t.plusDays(1))) return "Tomorrow";
            return d.format(DateTimeFormatter.ofPattern(d.getYear() == t.getYear() ? "EEE d MMM" : "d MMM yyyy", Locale.getDefault()));
        } catch (Throwable e) {
            return "";
        }
    }

    // ---- alarms ----

    static void schedule(Context ctx) {
        AlarmManager am = (AlarmManager) ctx.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return;
        JSONObject d = data(ctx);
        set(ctx, am, ACT_MORNING, 1, d.optBoolean("morning", true), d.optInt("morningAt", 450));
        set(ctx, am, ACT_EVENING, 2, d.optBoolean("evening", true), d.optInt("eveningAt", 1080));
    }

    private static void set(Context ctx, AlarmManager am, String action, int code, boolean on, int minutes) {
        Intent i = new Intent(ctx, Reminders.class).setAction(action);
        PendingIntent pi = PendingIntent.getBroadcast(ctx, code, i, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        am.cancel(pi);
        if (!on) return;
        minutes = ((minutes % 1440) + 1440) % 1440;
        LocalDateTime when = LocalDate.now().atTime(minutes / 60, minutes % 60);
        if (!when.isAfter(LocalDateTime.now())) when = when.plusDays(1);
        long ms = when.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli();
        // on time, in Doze too (USE_EXACT_ALARM: a reminder is what it's for); where exact alarms aren't allowed,
        // as close as Android lets it
        try {
            if (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ms, pi);
            else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ms, pi);
        } catch (Throwable t) {
            try { am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, ms, pi); } catch (Throwable t2) { am.set(AlarmManager.RTC_WAKEUP, ms, pi); }
        }
    }

    @Override public void onReceive(Context context, Intent intent) {
        Context ctx = context.getApplicationContext();
        String act = intent == null ? null : intent.getAction();
        if (ACT_MORNING.equals(act)) morning(ctx);
        else if (ACT_EVENING.equals(act)) evening(ctx);
        // every case, including a restart, a clock or time-zone change and an app update: set the next ones
        schedule(ctx);
        TodoWidget.refresh(ctx);
    }

    // ---- the notifications ----

    /** From Settings › To-dos: the morning summary now, as it would come; if nothing is due, a note saying so. */
    public static void sample(Context ctx) {
        Context app = ctx.getApplicationContext();
        if (!morning(app)) {
            List<String> lines = new ArrayList<String>();
            lines.add("Nothing's due today, so this is just a preview. On days like this the real morning summary stays quiet.");
            post(app, NOTE_MORNING, "Your morning summary", lines);
        }
    }

    /** The priority as a symbol: a flame for high, steam for medium, gas for low. */
    static String heat(int p) {
        return p >= 3 ? "\uD83D\uDD25" : p == 2 ? "\u2668\uFE0F" : p == 1 ? "\uD83D\uDCA8" : "";
    }

    private static boolean morning(Context ctx) {
        String t = today();
        List<String> lines = new ArrayList<String>();
        int dueToday = 0, overdue = 0;
        String first = null;
        for (JSONObject o : todos(ctx)) {
            String d = o.optString("d");
            if (d.isEmpty() || d.compareTo(t) > 0) continue;
            if (d.equals(t)) dueToday++; else overdue++;
            if (first == null) first = o.optString("t");
            lines.add(line(o, d.equals(t) ? "" : "Overdue"));
        }
        if (lines.isEmpty()) return false;
        String title;
        if (dueToday == 1 && overdue == 0) title = "Due today: " + first;
        else if (overdue == 0) title = dueToday + " to-dos due today";
        else if (dueToday == 0) title = overdue == 1 ? "1 to-do overdue" : overdue + " to-dos overdue";
        else title = dueToday + " due today, " + overdue + " overdue";
        post(ctx, NOTE_MORNING, title, lines);
        return true;
    }

    private static void evening(Context ctx) {
        String tomorrow = LocalDate.now().plusDays(1).toString();
        List<String> lines = new ArrayList<String>();
        String first = null;
        for (JSONObject o : todos(ctx)) {
            if (!tomorrow.equals(o.optString("d"))) continue;
            if (first == null) first = o.optString("t");
            lines.add(line(o, ""));
        }
        if (lines.isEmpty()) return;
        post(ctx, NOTE_EVENING, lines.size() == 1 ? "Due tomorrow: " + first : lines.size() + " to-dos due tomorrow", lines);
    }

    private static String line(JSONObject o, String lead) {
        StringBuilder b = new StringBuilder();
        if (!lead.isEmpty()) b.append(lead).append(" · ");
        String s = o.optString("s");
        if (!s.isEmpty()) b.append(s).append(" — ");
        b.append(o.optString("t"));
        int p = o.optInt("p", 0);
        if (p > 0) b.append("  ").append(heat(p));
        return b.toString();
    }

    private static void post(Context ctx, int id, String title, List<String> lines) {
        NotificationManager nm = (NotificationManager) ctx.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm == null || !nm.areNotificationsEnabled()) return;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel ch = new NotificationChannel(CHANNEL, "To-do reminders", NotificationManager.IMPORTANCE_HIGH);
            ch.setDescription("What's due today each morning, and what's due tomorrow each evening");
            nm.createNotificationChannel(ch);
            try { nm.deleteNotificationChannel(OLD_CHANNEL); } catch (Throwable t) { /* never made */ }
        }
        Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, CHANNEL) : new Notification.Builder(ctx);
        int small = ctx.getResources().getIdentifier("ic_launcher_monochrome", "mipmap", ctx.getPackageName());
        if (small == 0) small = android.R.drawable.ic_popup_reminder;
        // the whole text, wrapped, when the notification is opened out. The built-in "big text" style isn't enough:
        // some phones (Xiaomi's HyperOS among them) still cut each to-do to one row, so it goes in a view of our own.
        StringBuilder all = new StringBuilder();
        for (int i = 0; i < lines.size() && i < 8; i++) { if (i > 0) all.append('\n'); all.append(lines.get(i)); }
        String more = lines.size() > 8 ? "and " + (lines.size() - 8) + " more" : "";
        int layout = ctx.getResources().getIdentifier("notif_list", "layout", ctx.getPackageName());
        int bodyId = ctx.getResources().getIdentifier("notif_body", "id", ctx.getPackageName());
        int moreId = ctx.getResources().getIdentifier("notif_more", "id", ctx.getPackageName());
        if (Build.VERSION.SDK_INT >= 24 && layout != 0 && bodyId != 0) {
            RemoteViews big = new RemoteViews(ctx.getPackageName(), layout);
            big.setTextViewText(bodyId, all.toString());
            if (moreId != 0 && !more.isEmpty()) { big.setTextViewText(moreId, more); big.setViewVisibility(moreId, View.VISIBLE); }
            b.setStyle(new Notification.DecoratedCustomViewStyle())
             .setCustomBigContentView(big);
        } else {
            Notification.BigTextStyle style = new Notification.BigTextStyle().bigText(all.toString());
            if (!more.isEmpty()) style.setSummaryText(more);
            b.setStyle(style);
        }
        b.setSmallIcon(small)
         .setContentTitle(title)
         .setContentText(lines.size() == 1 ? lines.get(0) : join(lines))
         .setShowWhen(true)
         .setAutoCancel(true)
         .setCategory(Notification.CATEGORY_REMINDER)
         .setContentIntent(openApp(ctx, id));
        try { nm.notify(id, b.build()); } catch (Throwable t) { /* notifications not allowed */ }
    }

    private static String join(List<String> lines) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < lines.size(); i++) { if (i > 0) b.append(" · "); b.append(lines.get(i)); }
        return b.toString();
    }

    // ---- staying allowed to run ----

    /** Android's battery saving may hold back or drop reminders for this app. */
    public static boolean batteryRestricted(Context ctx) {
        PowerManager pm = (PowerManager) ctx.getSystemService(Context.POWER_SERVICE);
        return pm != null && !pm.isIgnoringBatteryOptimizations(ctx.getPackageName());
    }

    /** Asks Android to let Streamline run in the background (one yes), or opens the battery list if it can't ask. */
    public static void askBattery(Context ctx) {
        Intent i = new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + ctx.getPackageName()));
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try { ctx.startActivity(i); return; } catch (Throwable t) { /* not on this phone */ }
        try { ctx.startActivity(new Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); } catch (Throwable t) { /* none */ }
    }

    /** Xiaomi, Redmi and POCO phones also stop apps starting on their own unless Autostart is on for them. */
    public static boolean hasAutostart() {
        String m = Build.MANUFACTURER == null ? "" : Build.MANUFACTURER.toLowerCase(Locale.ROOT);
        return m.contains("xiaomi") || m.contains("redmi") || m.contains("poco");
    }

    public static void askAutostart(Context ctx) {
        Intent i = new Intent().setClassName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity");
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try { ctx.startActivity(i); return; } catch (Throwable t) { /* moved on this version */ }
        Intent app = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + ctx.getPackageName()));
        try { ctx.startActivity(app.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); } catch (Throwable t) { /* none */ }
    }

    /** Opens the app (or brings it back) when tapped. */
    static PendingIntent openApp(Context ctx, int code) {
        Intent open = ctx.getPackageManager().getLaunchIntentForPackage(ctx.getPackageName());
        if (open == null) open = new Intent();
        open.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        return PendingIntent.getActivity(ctx, code, open, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }
}

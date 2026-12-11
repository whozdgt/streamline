package io.github.whozdgt.streamline;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.provider.MediaStore;
import androidx.core.content.FileProvider;
import java.io.File;
import android.net.Uri;
import android.provider.Settings;
import android.view.WindowManager;

// Focus mode: keeps you inside Streamline with Android's screen pinning (other apps and the notification shade can't
// be opened; holding Back and Overview together leaves, and Android can ask for the phone's PIN then), turns on
// Do Not Disturb for the session if you've allowed that, and keeps the screen on. An app can't lock the phone any
// further than this unless a school or workplace manages the phone. Emergency calls still work from the lock screen.
public class Focus {
    private static int savedFilter = -1;           // Do Not Disturb as it was before the session, to put back

    private static Activity activity(Context ctx) {
        return ctx instanceof Activity ? (Activity) ctx : null;
    }

    public static void start(Context ctx, boolean quiet) {
        final Activity a = activity(ctx);
        if (a == null) return;
        a.runOnUiThread(() -> {
            a.getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            try { a.startLockTask(); } catch (Exception e) { /* pinning turned off by the phone's maker: still a timer */ }
        });
        if (quiet) {
            NotificationManager nm = (NotificationManager) a.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null && nm.isNotificationPolicyAccessGranted()) {
                savedFilter = nm.getCurrentInterruptionFilter();
                // Priority only: your own Do Not Disturb exceptions (starred contacts, repeat callers, alarms) still come through
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY);
            }
        }
    }

    public static void stop(Context ctx) {
        final Activity a = activity(ctx);
        if (a == null) return;
        a.runOnUiThread(() -> {
            a.getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            try { a.stopLockTask(); } catch (Exception e) { /* wasn't pinned */ }
        });
        if (savedFilter != -1) {
            NotificationManager nm = (NotificationManager) a.getSystemService(Context.NOTIFICATION_SERVICE);
            try {
                if (nm != null && nm.isNotificationPolicyAccessGranted()) nm.setInterruptionFilter(savedFilter);
            } catch (Exception e) { /* access taken away meanwhile */ }
            savedFilter = -1;
        }
    }

    // Still pinned? False once someone leaves with Back and Overview.
    public static boolean pinned(Context ctx) {
        ActivityManager am = (ActivityManager) ctx.getSystemService(Context.ACTIVITY_SERVICE);
        return am != null && am.getLockTaskModeState() != ActivityManager.LOCK_TASK_MODE_NONE;
    }

    public static boolean quietAllowed(Context ctx) {
        NotificationManager nm = (NotificationManager) ctx.getSystemService(Context.NOTIFICATION_SERVICE);
        return nm != null && nm.isNotificationPolicyAccessGranted();
    }

    // The settings page where Streamline can be allowed to turn on Do Not Disturb.
    public static void askQuiet(Context ctx) {
        Intent i = new Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS);
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try { ctx.startActivity(i); } catch (Exception e) { /* no such page on this phone */ }
    }

    // Unpins first (a pinned app can't open the phone app), then opens the dialler with 112, which works across
    // Europe including the UK, and on most mobile networks elsewhere.
    public static void emergency(Context ctx) {
        stop(ctx);
        Intent i = new Intent(Intent.ACTION_DIAL, Uri.parse("tel:112"));
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try { ctx.startActivity(i); } catch (Exception e) { /* no phone app */ }
    }

    // Takes a photo for the session's notes with the phone's camera app. A pinned app can't open another app, so this
    // unpins first (Do Not Disturb stays on) and the session pins again with repin() when you come back. The photo is
    // written straight to path, inside Streamline's own files. Returns "ok", "permission" (asked for the camera
    // permission: try again once it's allowed) or "none" (no camera app).
    public static String camera(Context ctx, String path) {
        final Activity a = activity(ctx);
        if (a == null) return "none";
        if (declaresCamera(a) && a.checkSelfPermission(android.Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            a.requestPermissions(new String[] { android.Manifest.permission.CAMERA }, 4711);
            return "permission";
        }
        try {
            File f = new File(path);
            File dir = f.getParentFile();
            if (dir != null) dir.mkdirs();
            Uri uri = FileProvider.getUriForFile(a, a.getPackageName() + ".qtprovider", f);
            Intent i = new Intent(MediaStore.ACTION_IMAGE_CAPTURE);
            i.putExtra(MediaStore.EXTRA_OUTPUT, uri);
            i.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION | Intent.FLAG_GRANT_READ_URI_PERMISSION);
            a.runOnUiThread(() -> {
                try { a.stopLockTask(); } catch (Exception e) { /* wasn't pinned */ }
                try { a.startActivity(i); } catch (Exception e) { /* no camera app after all */ }
            });
            return i.resolveActivity(a.getPackageManager()) != null ? "ok" : "none";
        } catch (Exception e) {
            return "none";
        }
    }

    // Back from the camera: pin Streamline again (Android may ask once more).
    public static void repin(Context ctx) {
        final Activity a = activity(ctx);
        if (a == null) return;
        a.runOnUiThread(() -> {
            try { a.startLockTask(); } catch (Exception e) { /* pinning turned off: still a timer */ }
        });
    }

    // If the app's manifest lists the camera permission (a library can add it), the camera app may only be opened
    // once it's allowed; otherwise no permission is needed to ask the camera app for a photo.
    private static boolean declaresCamera(Context ctx) {
        try {
            PackageInfo pi = ctx.getPackageManager().getPackageInfo(ctx.getPackageName(), PackageManager.GET_PERMISSIONS);
            if (pi.requestedPermissions == null) return false;
            for (String p : pi.requestedPermissions)
                if (android.Manifest.permission.CAMERA.equals(p)) return true;
        } catch (Exception e) { /* can't tell: assume not */ }
        return false;
    }
}

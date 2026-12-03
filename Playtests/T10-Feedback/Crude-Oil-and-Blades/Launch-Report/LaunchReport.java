package com.kaleb.havenline.diagnostics;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.ApplicationExitInfo;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Bundle;
import android.widget.*;
import java.io.*;
import java.text.DateFormat;
import java.util.Date;
import java.util.List;

public final class LaunchReport extends Activity {
    private TextView report;
    private String details = "";
    private int generation;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        setTitle("Havenline launch report");
        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        int padding = (int)(18 * getResources().getDisplayMetrics().density);
        layout.setPadding(padding, padding, padding, padding);
        TextView heading = new TextView(this);
        heading.setTextSize(20);
        heading.setText("Havenline launch report");
        layout.addView(heading);
        TextView intro = new TextView(this);
        intro.setText("Tap Run game to play. If the game closes, return here and copy the report. It stays on this phone until you share it.");
        layout.addView(intro);
        Button run = new Button(this);
        run.setText("Run game");
        layout.addView(run);
        run.setOnClickListener(v -> {
            Intent game = new Intent(Intent.ACTION_MAIN);
            game.setClassName(getPackageName(), "com.godot.game.GodotApp");
            game.addCategory(Intent.CATEGORY_LAUNCHER);
            try { startActivity(game); }
            catch (RuntimeException e) { details = "Android could not start the game: " + e; report.setText(details); }
        });
        Button refresh = new Button(this);
        refresh.setText("Refresh report");
        refresh.setOnClickListener(v -> refreshReport());
        layout.addView(refresh);
        Button copy = new Button(this);
        copy.setText("Copy report");
        copy.setOnClickListener(v -> {
            ((ClipboardManager)getSystemService(CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Havenline launch report", details));
            Toast.makeText(this, "Report copied", Toast.LENGTH_SHORT).show();
        });
        layout.addView(copy);
        ScrollView scroll = new ScrollView(this);
        report = new TextView(this);
        report.setTextIsSelectable(true);
        scroll.addView(report);
        layout.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1));
        setContentView(layout);
    }
    @Override public void onResume() { super.onResume(); refreshReport(); }
    private void refreshReport() {
        final int id = ++generation;
        new Thread(() -> {
            String result = readReport();
            runOnUiThread(() -> { if (!isDestroyed() && id == generation) { details = result; report.setText(result); } });
        }, "Havenline-exit-report").start();
    }
    private String readReport() {
        StringBuilder out = new StringBuilder("Havenline");
        try {
            PackageInfo info = getPackageManager().getPackageInfo(getPackageName(), 0);
            long code = Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
            out.append(' ').append(info.versionName).append(" / build ").append(code);
        } catch (PackageManager.NameNotFoundException unavailable) {
            out.append(" / package version unavailable");
        }
        out.append('\n');
        out.append(Build.MODEL).append(" · Android ").append(Build.VERSION.RELEASE).append('\n');
        if (Build.VERSION.SDK_INT < 30) return out.append("Exit history requires Android 11 or newer.").toString();
        try {
            ActivityManager manager = (ActivityManager)getSystemService(ACTIVITY_SERVICE);
            List<ApplicationExitInfo> events = manager.getHistoricalProcessExitReasons(getPackageName(), 0, 32);
            int count = 0;
            for (ApplicationExitInfo e : events) {
                if (!getPackageName().equals(e.getProcessName())) continue;
                out.append("\n").append(DateFormat.getDateTimeInstance().format(new Date(e.getTimestamp())))
                   .append(" · ").append(reason(e.getReason())).append(" (").append(e.getReason()).append(")")
                   .append("\nStatus ").append(e.getStatus()).append(" · last sampled RSS ").append(e.getRss()/1024).append(" MiB");
                if (e.getDescription() != null) out.append("\n").append(e.getDescription());
                out.append('\n');
                if (count == 0 && Build.VERSION.SDK_INT >= 31 && e.getReason() == ApplicationExitInfo.REASON_CRASH_NATIVE) {
                    try (InputStream trace = e.getTraceInputStream()) {
                        if (trace != null) out.append(NativeExit.read(trace)).append('\n');
                    } catch (IOException | RuntimeException ignored) { out.append("Native trace unavailable.\n"); }
                }
                if (++count == 4) break;
            }
            if (count == 0) out.append("\nAndroid has no recorded game exit yet. Run the game, then refresh here.\n");
        } catch (RuntimeException e) { out.append("\nExit history unavailable: ").append(e.getClass().getSimpleName()).append('\n'); }
        // Only retain the game process's Java exception section. The app requests no log-reading permission.
        try {
            Process log = new ProcessBuilder("/system/bin/logcat", "-d", "-b", "crash", "-t", "240", "-v", "raw", "AndroidRuntime:E", "*:S").start();
            try (BufferedReader reader = new BufferedReader(new InputStreamReader(log.getInputStream()))) {
                String line; boolean ours = false; StringBuilder stack = new StringBuilder();
                while ((line = reader.readLine()) != null) {
                    if (line.startsWith("FATAL EXCEPTION")) ours = false;
                    if (line.startsWith("Process: ")) {
                        ours = line.startsWith("Process: " + getPackageName() + ",");
                        if (ours) stack.setLength(0);
                    }
                    if (ours && stack.length() < 4500) stack.append(line).append('\n');
                }
                if (stack.length() > 0) out.append("\nRecent game exception\n").append(stack);
            } finally { log.destroy(); }
        } catch (IOException | SecurityException ignored) { }
        return out.toString();
    }
    private static String reason(int code) {
        switch (code) {
            case 1: return "App exited"; case 2: return "Signal"; case 3: return "Low memory";
            case 4: return "Java crash"; case 5: return "Native crash"; case 6: return "App not responding";
            case 7: return "Initialization failure"; case 8: return "Permission change"; case 9: return "Resource use";
            case 10: return "User requested"; case 11: return "User stopped"; case 12: return "Dependency died";
            case 14: return "Freezer"; case 15: return "Package state changed"; case 16: return "Package updated";
            default: return "Other or unknown";
        }
    }
}

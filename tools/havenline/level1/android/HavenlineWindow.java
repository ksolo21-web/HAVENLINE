package com.godot.game;

import android.app.Activity;
import android.graphics.Rect;
import android.util.DisplayMetrics;
import android.view.SurfaceView;
import android.view.View;
import android.view.ViewGroup;
import androidx.annotation.Keep;
import androidx.core.util.Consumer;
import androidx.lifecycle.DefaultLifecycleObserver;
import androidx.lifecycle.LifecycleOwner;
import androidx.window.java.layout.WindowInfoTrackerCallbackAdapter;
import androidx.window.layout.DisplayFeature;
import androidx.window.layout.FoldingFeature;
import androidx.window.layout.WindowInfoTracker;
import androidx.window.layout.WindowLayoutInfo;
import java.lang.ref.WeakReference;

@Keep
public final class HavenlineWindow {
    // Gradle builds only. Never include descriptions, PIDs, or raw trace text.
    public static String previousExit(Activity activity) {
        if (android.os.Build.VERSION.SDK_INT < 30 || activity == null) return "Unavailable";
        try {
            android.app.ActivityManager manager = activity.getSystemService(android.app.ActivityManager.class);
            for (android.app.ApplicationExitInfo info :
                    manager.getHistoricalProcessExitReasons(null, 0, 5)) {
                if (!activity.getPackageName().equals(info.getProcessName())) continue;
                String cause;
                switch (info.getReason()) {
                    case android.app.ApplicationExitInfo.REASON_CRASH: cause = "Crash"; break;
                    case android.app.ApplicationExitInfo.REASON_CRASH_NATIVE: cause = "Native crash"; break;
                    case android.app.ApplicationExitInfo.REASON_ANR: cause = "ANR"; break;
                    case android.app.ApplicationExitInfo.REASON_LOW_MEMORY: cause = "Low memory"; break;
                    default: cause = "Other";
                }
                String trace = "no trace";
                try (java.io.InputStream stream = info.getTraceInputStream()) {
                    if (stream != null) trace = "trace available";
                } catch (java.io.IOException ignored) { trace = "trace unavailable"; }
                return cause + " at UTC hour " + info.getTimestamp() / 3600000L + ", " + trace;
            }
        } catch (RuntimeException ignored) { return "Unavailable"; }
        return "No previous exit recorded";
    }

    private static WeakReference<Activity> current = new WeakReference<>(null);
    private static WindowInfoTrackerCallbackAdapter tracker;
    private static Consumer<WindowLayoutInfo> listener;
    private static volatile Rect fold = new Rect();

    private static SurfaceView surface(View view) {
        if (view instanceof SurfaceView) return (SurfaceView) view;
        if (view instanceof ViewGroup) {
            ViewGroup group = (ViewGroup) view;
            for (int i = 0; i < group.getChildCount(); i++) {
                SurfaceView found = surface(group.getChildAt(i));
                if (found != null) return found;
            }
        }
        return null;
    }

    private static synchronized void attach(Activity activity) {
        if (current.get() == activity) return;
        current = new WeakReference<>(activity);
        fold = new Rect();
        activity.runOnUiThread(() -> {
            if (current.get() != activity) return;
            if (tracker != null) tracker.removeWindowLayoutInfoListener(listener);
            tracker = new WindowInfoTrackerCallbackAdapter(WindowInfoTracker.getOrCreate(activity));
            listener = info -> {
                Rect bounds = new Rect();
                for (DisplayFeature feature : info.getDisplayFeatures()) {
                    if (feature instanceof FoldingFeature) {
                        bounds.set(feature.getBounds());
                        SurfaceView render = surface(activity.getWindow().getDecorView());
                        if (render != null) {
                            int[] offset = new int[2];
                            render.getLocationInWindow(offset);
                            bounds.offset(-offset[0], -offset[1]);
                        }
                        break;
                    }
                }
                if (current.get() == activity) fold = bounds;
            };
            if (activity instanceof LifecycleOwner) {
                ((LifecycleOwner) activity).getLifecycle().addObserver(new DefaultLifecycleObserver() {
                    @Override public void onDestroy(LifecycleOwner owner) {
                        if (current.get() != activity) return;
                        tracker.removeWindowLayoutInfoListener(listener);
                        tracker = null;
                        listener = null;
                        current.clear();
                        fold = new Rect();
                    }
                });
            }
            tracker.addWindowLayoutInfoListener(activity, activity::runOnUiThread, listener);
        });
    }

    public static float[] metrics(Activity activity) {
        attach(activity);
        DisplayMetrics m = activity.getResources().getDisplayMetrics();
        Rect r = fold;
        return new float[]{Math.max(m.xdpi, m.ydpi) / 160f, r.left, r.top, r.width(), r.height(),
                activity.getResources().getConfiguration().fontScale};
    }
}

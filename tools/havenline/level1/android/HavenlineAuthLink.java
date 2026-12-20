package com.godot.game;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import androidx.annotation.Keep;

/**
 * Hands the OAuth return-to-app URI to GDScript exactly once. GodotActivity
 * stores the newest intent (cold start or onNewIntent); consume() accepts only
 * a VIEW intent on the configured scheme, host and path, then clears the data
 * so a duplicate or replayed return is ignored. The URI is never logged.
 */
@Keep
public final class HavenlineAuthLink {
    private HavenlineAuthLink() {}

    public static synchronized String consume(Activity activity, String scheme, String host, String path) {
        if (activity == null || scheme == null || host == null || path == null) return "";
        Intent intent = activity.getIntent();
        if (intent == null || !Intent.ACTION_VIEW.equals(intent.getAction())) return "";
        Uri data = intent.getData();
        if (data == null) return "";
        if (!scheme.equals(data.getScheme()) || !host.equals(data.getHost()) || !path.equals(data.getPath())) return "";
        Intent cleared = new Intent(intent);
        cleared.setAction(Intent.ACTION_MAIN);
        cleared.setData(null);
        activity.setIntent(cleared);
        return data.toString();
    }
}

// taptap.io Android build only: the "LanternNative" singleton code/bay_view.gd already looks for.
// share_image(path) hands the rendered share card PNG to the Android share sheet. No review prompt is offered:
// TapTap has no in-app review API, and the game never fakes one.
package com.laura.lanternbay.tapio;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;

import androidx.annotation.NonNull;
import androidx.core.content.FileProvider;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;

public class LanternNativePlugin extends GodotPlugin {
    public LanternNativePlugin(Godot godot) { super(godot); }

    @NonNull @Override public String getPluginName() { return "LanternNative"; }

    @UsedByGodot
    public void share_image(String path) {
        Activity activity = getActivity();
        if (activity == null || path == null) return;
        activity.runOnUiThread(() -> {
            try {
                File dir = new File(activity.getCacheDir(), "share");
                dir.mkdirs();
                File out = new File(dir, "lantern-bay.png");
                try (InputStream in = new FileInputStream(path); OutputStream os = new FileOutputStream(out)) {
                    byte[] buf = new byte[8192]; int n;
                    while ((n = in.read(buf)) > 0) os.write(buf, 0, n);
                }
                Uri uri = FileProvider.getUriForFile(activity, activity.getPackageName() + ".lanternshare", out);
                Intent send = new Intent(Intent.ACTION_SEND);
                send.setType("image/png");
                send.putExtra(Intent.EXTRA_STREAM, uri);
                send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                activity.startActivity(Intent.createChooser(send, null));
            } catch (Throwable ignored) { }
        });
    }
}

package com.redbrickdev.tidewars.update;

import android.app.Activity;

import androidx.activity.ComponentActivity;

import com.google.android.play.core.appupdate.AppUpdateManagerFactory;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Set;

/** The "AppUpdate" singleton that kit/play_updater.gd talks to. */
public class AppUpdatePlugin extends GodotPlugin implements PlayUpdates.Events {
    private static final SignalInfo UPDATE_FOUND = new SignalInfo(
            "update_found", String.class, Integer.class, Integer.class, Boolean.class, Boolean.class);
    private static final SignalInfo UPDATE_PROGRESS = new SignalInfo("update_progress", String.class);

    private PlayUpdates updates;

    public AppUpdatePlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "AppUpdate";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        return Set.of(UPDATE_FOUND, UPDATE_PROGRESS);
    }

    @UsedByGodot
    public void check() {
        runOnHostThread(() -> {
            PlayUpdates play = updates();
            if (play != null) {
                play.check();
            }
        });
    }

    @UsedByGodot
    public void start(boolean immediate) {
        runOnHostThread(() -> {
            PlayUpdates play = updates();
            Activity activity = getActivity();
            if (play != null && activity instanceof ComponentActivity) {
                play.start(((ComponentActivity) activity).getActivityResultRegistry(), immediate);
            }
        });
    }

    @UsedByGodot
    public void complete() {
        runOnHostThread(() -> {
            PlayUpdates play = updates();
            if (play != null) {
                play.complete();
            }
        });
    }

    @Override
    public void onMainDestroy() {
        if (updates != null) {
            updates.close();
            updates = null;
        }
    }

    @Override
    public void onFound(String state, int version, int priority, boolean flexible, boolean immediate) {
        emitSignal(UPDATE_FOUND, state, version, priority, flexible, immediate);
    }

    @Override
    public void onProgress(String state) {
        emitSignal(UPDATE_PROGRESS, state);
    }

    private PlayUpdates updates() {
        if (updates == null) {
            Activity activity = getActivity();
            if (activity == null || activity.isDestroyed()) {
                return null;
            }
            updates = new PlayUpdates(AppUpdateManagerFactory.create(activity.getApplicationContext()), this);
        }
        return updates;
    }
}

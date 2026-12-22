package com.redbrickdev.tidewars.update;

import android.app.Activity;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.ActivityResultRegistry;
import androidx.activity.result.IntentSenderRequest;
import androidx.activity.result.contract.ActivityResultContracts.StartIntentSenderForResult;

import com.google.android.play.core.appupdate.AppUpdateInfo;
import com.google.android.play.core.appupdate.AppUpdateManager;
import com.google.android.play.core.appupdate.AppUpdateOptions;
import com.google.android.play.core.install.InstallState;
import com.google.android.play.core.install.InstallStateUpdatedListener;
import com.google.android.play.core.install.model.AppUpdateType;
import com.google.android.play.core.install.model.InstallStatus;
import com.google.android.play.core.install.model.UpdateAvailability;

/** Runs Google Play update flows and reports them as plain states. Main thread only. */
final class PlayUpdates {
    static final String NONE = "none";
    static final String AVAILABLE = "available";
    static final String DOWNLOADING = "downloading";
    static final String READY = "ready";
    static final String CANCELLED = "cancelled";
    static final String FAILED = "failed";

    interface Events {
        void onFound(String state, int version, int priority, boolean flexible, boolean immediate);

        void onProgress(String state);
    }

    private final AppUpdateManager manager;
    private final Events events;
    private final InstallStateUpdatedListener listener = this::onInstallState;
    private boolean listening;
    private boolean closed;
    private ActivityResultLauncher<IntentSenderRequest> launcher;

    PlayUpdates(AppUpdateManager manager, Events events) {
        this.manager = manager;
        this.events = events;
    }

    /** Reports what Play knows. Stays silent when Play can't answer, such as offline or sideloaded. */
    void check() {
        manager.getAppUpdateInfo().addOnSuccessListener(info -> {
            if (closed) {
                return;
            }
            String state = stateOf(info);
            if (state.equals(DOWNLOADING)) {
                listen();
            }
            events.onFound(state, info.availableVersionCode(), info.updatePriority(),
                    info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE),
                    info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE));
        });
    }

    /** Starts an update, or resumes an immediate one. An AppUpdateInfo works once, so this fetches a new one. */
    void start(ActivityResultRegistry registry, boolean immediate) {
        manager.getAppUpdateInfo()
                .addOnSuccessListener(info -> {
                    if (!closed) {
                        launch(registry, info, immediate);
                    }
                })
                .addOnFailureListener(e -> end(FAILED));
    }

    void complete() {
        manager.completeUpdate().addOnFailureListener(e -> end(FAILED));
    }

    void close() {
        closed = true;
        stopListening();
        dropLauncher();
    }

    private void launch(ActivityResultRegistry registry, AppUpdateInfo info, boolean immediate) {
        // Play installs an immediate update itself, so only flexible ones are followed.
        if (immediate) {
            stopListening();
        } else {
            listen();
        }
        dropLauncher();
        launcher = registry.register("app_update", new StartIntentSenderForResult(), result -> onFlowResult(result.getResultCode()));
        int type = immediate ? AppUpdateType.IMMEDIATE : AppUpdateType.FLEXIBLE;
        if (!manager.startUpdateFlowForResult(info, launcher, AppUpdateOptions.newBuilder(type).build())) {
            dropLauncher();
            end(FAILED);
        }
    }

    /** The answer from Play's own dialog. An accepted flexible update goes on through the listener. */
    void onFlowResult(int resultCode) {
        dropLauncher();
        if (resultCode == Activity.RESULT_CANCELED) {
            end(CANCELLED);
        } else if (resultCode != Activity.RESULT_OK) {
            end(FAILED);
        }
    }

    private void onInstallState(InstallState state) {
        switch (state.installStatus()) {
            case InstallStatus.PENDING:
            case InstallStatus.DOWNLOADING:
                events.onProgress(DOWNLOADING);
                break;
            case InstallStatus.DOWNLOADED:
                end(READY);
                break;
            case InstallStatus.FAILED:
                end(FAILED);
                break;
            case InstallStatus.CANCELED:
                end(CANCELLED);
                break;
            case InstallStatus.INSTALLED:
                stopListening();
                break;
            default:
                break;
        }
    }

    private void end(String state) {
        stopListening();
        if (!closed) {
            events.onProgress(state);
        }
    }

    private void listen() {
        if (!listening) {
            manager.registerListener(listener);
            listening = true;
        }
    }

    private void stopListening() {
        if (listening) {
            manager.unregisterListener(listener);
            listening = false;
        }
    }

    private void dropLauncher() {
        if (launcher != null) {
            launcher.unregister();
            launcher = null;
        }
    }

    private static String stateOf(AppUpdateInfo info) {
        switch (info.installStatus()) {
            case InstallStatus.DOWNLOADED:
                return READY;
            case InstallStatus.PENDING:
            case InstallStatus.DOWNLOADING:
                return DOWNLOADING;
            default:
                break;
        }
        switch (info.updateAvailability()) {
            case UpdateAvailability.UPDATE_AVAILABLE:
            case UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS:
                return AVAILABLE;
            default:
                return NONE;
        }
    }
}

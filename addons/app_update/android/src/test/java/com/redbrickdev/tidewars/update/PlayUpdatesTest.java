package com.redbrickdev.tidewars.update;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import android.app.Activity;
import android.os.Looper;

import androidx.activity.result.ActivityResultRegistry;
import androidx.activity.result.contract.ActivityResultContract;
import androidx.core.app.ActivityOptionsCompat;

import com.google.android.play.core.appupdate.testing.FakeAppUpdateManager;
import com.google.android.play.core.install.model.ActivityResult;
import com.google.android.play.core.install.model.AppUpdateType;
import com.google.android.play.core.install.model.InstallErrorCode;

import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.RuntimeEnvironment;
import org.robolectric.Shadows;
import org.robolectric.annotation.Config;

import java.util.ArrayList;
import java.util.List;

@RunWith(RobolectricTestRunner.class)
@Config(sdk = 34)
public class PlayUpdatesTest {
    private static final int NEW_VERSION = 11500;

    private final List<String> seen = new ArrayList<>();
    private final PlayUpdates.Events events = new PlayUpdates.Events() {
        @Override
        public void onFound(String state, int version, int priority, boolean flexible, boolean immediate) {
            seen.add(state + " " + version + " p" + priority + (flexible ? " flexible" : "") + (immediate ? " immediate" : ""));
        }

        @Override
        public void onProgress(String state) {
            seen.add(state);
        }
    };
    private final ActivityResultRegistry registry = new ActivityResultRegistry() {
        @Override
        public <I, O> void onLaunch(int code, ActivityResultContract<I, O> contract, I input, ActivityOptionsCompat options) {
        }
    };
    private FakeAppUpdateManager play;
    private PlayUpdates updates;

    @Before
    public void setUp() {
        play = new FakeAppUpdateManager(RuntimeEnvironment.getApplication());
        updates = new PlayUpdates(play, events);
    }

    private void check() {
        updates.check();
        idle();
    }

    private void start(boolean immediate) {
        updates.start(registry, immediate);
        idle();
    }

    private static void idle() {
        Shadows.shadowOf(Looper.getMainLooper()).idle();
    }

    private String last() {
        return seen.get(seen.size() - 1);
    }

    @Test
    public void noUpdateIsReportedAsNone() {
        play.setUpdateNotAvailable();
        check();
        assertTrue(last(), last().startsWith("none"));
    }

    @Test
    public void availableUpdateCarriesVersionAndPriority() {
        play.setUpdateAvailable(NEW_VERSION);
        play.setUpdatePriority(2);
        check();
        assertEquals("available 11500 p2 flexible immediate", last());
    }

    @Test
    public void onlyAllowedTypesAreReported() {
        play.setUpdateAvailable(NEW_VERSION, AppUpdateType.FLEXIBLE);
        check();
        assertEquals("available 11500 p0 flexible", last());
    }

    @Test
    public void failedCheckStaysSilent() {
        play.setInstallErrorCode(InstallErrorCode.ERROR_APP_NOT_OWNED);
        check();
        assertEquals(List.of(), seen);
    }

    @Test
    public void flexibleUpdateDownloadsThenInstalls() {
        play.setUpdateAvailable(NEW_VERSION);
        start(false);
        assertTrue(play.isConfirmationDialogVisible());
        play.userAcceptsUpdate();
        play.downloadStarts();
        idle();
        assertEquals("downloading", last());
        play.downloadCompletes();
        idle();
        assertEquals("ready", last());
        updates.complete();
        idle();
        assertTrue(play.isInstallSplashScreenVisible());
    }

    @Test
    public void downloadedUpdateIsFoundOnTheNextCheck() {
        play.setUpdateAvailable(NEW_VERSION);
        start(false);
        play.userAcceptsUpdate();
        play.downloadStarts();
        play.downloadCompletes();
        check();
        assertTrue(last(), last().startsWith("ready 11500"));
    }

    @Test
    public void runningDownloadIsFollowedAfterARestart() {
        play.setUpdateAvailable(NEW_VERSION);
        start(false);
        play.userAcceptsUpdate();
        play.downloadStarts();
        updates.close();
        updates = new PlayUpdates(play, events);
        check();
        assertTrue(last(), last().startsWith("downloading 11500"));
        play.downloadCompletes();
        idle();
        assertEquals("ready", last());
    }

    @Test
    public void failedDownloadIsReported() {
        play.setUpdateAvailable(NEW_VERSION);
        start(false);
        play.userAcceptsUpdate();
        play.downloadStarts();
        play.downloadFails();
        idle();
        assertEquals("failed", last());
    }

    @Test
    public void cancelledDownloadIsReported() {
        play.setUpdateAvailable(NEW_VERSION);
        start(false);
        play.userAcceptsUpdate();
        play.downloadStarts();
        play.userCancelsDownload();
        idle();
        assertEquals("cancelled", last());
    }

    @Test
    public void immediateUpdateOpensThePlayScreen() {
        play.setUpdateAvailable(NEW_VERSION);
        play.setUpdatePriority(5);
        start(true);
        assertTrue(play.isImmediateFlowVisible());
        assertFalse(play.isConfirmationDialogVisible());
    }

    @Test
    public void closingStopsEveryReport() {
        play.setUpdateAvailable(NEW_VERSION);
        start(false);
        play.userAcceptsUpdate();
        updates.close();
        seen.clear();
        play.downloadStarts();
        play.downloadCompletes();
        idle();
        check();
        assertEquals(List.of(), seen);
    }

    @Test
    public void closingThePlayDialogCountsAsCancel() {
        play.setUpdateAvailable(NEW_VERSION);
        start(false);
        updates.onFlowResult(Activity.RESULT_CANCELED);
        assertEquals("cancelled", last());
    }

    @Test
    public void failedPlayDialogIsReported() {
        play.setUpdateAvailable(NEW_VERSION);
        start(false);
        updates.onFlowResult(ActivityResult.RESULT_IN_APP_UPDATE_FAILED);
        assertEquals("failed", last());
    }
}

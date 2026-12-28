package games.chicky.wings;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.Context;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import android.os.Build;
import android.os.Bundle;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.view.Surface;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import java.io.ByteArrayInputStream;
import java.io.IOException;

/** Full-screen shell: serves the bundled game, and adds haptics, tilt steering and the back button. */
public class MainActivity extends Activity implements SensorEventListener {
    // A private https origin gives the page persistent storage. Nothing is ever fetched from the network.
    private static final String ORIGIN = "https://chicky.wings.invalid/";
    private WebView web;
    private SensorManager sensors;
    private Vibrator vibrator;
    private boolean tilt, resumed;
    private long lastTilt;
    private float ax, ay, az;

    @SuppressLint("SetJavaScriptEnabled")
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        if (Build.VERSION.SDK_INT >= 28) {
            WindowManager.LayoutParams p = getWindow().getAttributes();
            p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            getWindow().setAttributes(p);
        }
        sensors = (SensorManager) getSystemService(Context.SENSOR_SERVICE);
        vibrator = (Vibrator) getSystemService(Context.VIBRATOR_SERVICE);
        web = new WebView(this);
        web.setBackgroundColor(0xFF3F9DF0);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setHapticFeedbackEnabled(false);
        web.setLongClickable(false);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        web.addJavascriptInterface(new Bridge(), "ChickyNative");
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                if (r.getUrl().toString().equals(ORIGIN)) {
                    try {
                        return new WebResourceResponse("text/html", "utf-8", getAssets().open("index.html"));
                    } catch (IOException e) {
                        throw new IllegalStateException("Game assets are missing: run npm run build first", e);
                    }
                }
                return new WebResourceResponse("text/plain", "utf-8", 404, "Not found", null, new ByteArrayInputStream(new byte[0]));
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                return !r.getUrl().toString().equals(ORIGIN);
            }

            @Override
            public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) {
                recreate();
                return true;
            }
        });
        setContentView(web);
        web.loadUrl(ORIGIN);
        if (Build.VERSION.SDK_INT >= 33) {
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(0, this::handleBack);
        }
    }

    private void immersive() {
        if (Build.VERSION.SDK_INT >= 30) {
            getWindow().setDecorFitsSystemWindows(false);
            WindowInsetsController c = getWindow().getInsetsController();
            if (c != null) {
                c.hide(WindowInsets.Type.systemBars());
                c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            }
        } else {
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        }
    }

    @Override
    public void onWindowFocusChanged(boolean focus) {
        super.onWindowFocusChanged(focus);
        if (focus) immersive();
    }

    private void handleBack() {
        web.evaluateJavascript("window.__back?window.__back():false", used -> {
            if (!"true".equals(used)) moveTaskToBack(true);
        });
    }

    @SuppressWarnings("deprecation")
    @Override
    public void onBackPressed() {
        handleBack();
    }

    @Override
    protected void onPause() {
        super.onPause();
        resumed = false;
        listen();
        web.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        resumed = true;
        listen();
        web.onResume();
    }

    @Override
    protected void onDestroy() {
        web.destroy();
        super.onDestroy();
    }

    private void listen() {
        sensors.unregisterListener(this);
        Sensor g = sensors.getDefaultSensor(Sensor.TYPE_GRAVITY);
        if (g == null) g = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER);
        if (tilt && resumed && g != null) sensors.registerListener(this, g, SensorManager.SENSOR_DELAY_GAME);
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onSensorChanged(SensorEvent e) {
        // Rotate device axes into landscape screen axes, then low-pass.
        boolean flip = getWindowManager().getDefaultDisplay().getRotation() == Surface.ROTATION_270;
        float x = flip ? e.values[1] : -e.values[1], y = flip ? -e.values[0] : e.values[0];
        ax += (x - ax) * 0.35f;
        ay += (y - ay) * 0.35f;
        az += (e.values[2] - az) * 0.35f;
        long now = System.currentTimeMillis();
        if (now - lastTilt < 16) return;
        lastTilt = now;
        double roll = Math.atan2(-ax, Math.hypot(ay, az)), pitch = Math.atan2(az, ay);
        web.evaluateJavascript("window.__tilt&&__tilt(" + (float) roll + "," + (float) pitch + ")", null);
    }

    @Override
    public void onAccuracyChanged(Sensor s, int a) { }

    private final class Bridge {
        @JavascriptInterface
        public void vibrate(int ms) {
            if (vibrator == null || !vibrator.hasVibrator()) return;
            int t = Math.max(1, Math.min(ms, 300));
            if (Build.VERSION.SDK_INT >= 26) {
                vibrator.vibrate(VibrationEffect.createOneShot(t, Math.min(255, 60 + t * 2)));
            } else {
                vibrator.vibrate(t);
            }
        }

        @JavascriptInterface
        public void setTilt(boolean on) {
            runOnUiThread(() -> {
                tilt = on;
                listen();
            });
        }
    }
}

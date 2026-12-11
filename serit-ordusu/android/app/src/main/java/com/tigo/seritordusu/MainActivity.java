package com.tigo.seritordusu;

import android.app.Activity;
import android.app.PendingIntent;
import android.content.Intent;
import android.content.pm.PackageInstaller;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.view.DisplayCutout;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/**
 * Shows the game (assets/index.html) full screen in a WebView and gives it a small bridge,
 * window.AndroidApp, for the menu's update button: check GitHub Releases for a newer APK,
 * download it and hand it to Android's installer.
 */
public class MainActivity extends Activity {

    private static final String RELEASES_API = "https://api.github.com/repos/TIGO124/mobile-games/releases?per_page=30";
    private static final String TAG_PREFIX = "serit-ordusu-v";
    private static final String ACTION_INSTALL = "com.tigo.seritordusu.INSTALL_STATUS";

    private WebView web;
    private final Handler ui = new Handler(Looper.getMainLooper());
    private volatile boolean busy = false;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        requestWindowFeature(Window.FEATURE_NO_TITLE);

        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(Color.rgb(0xc9, 0xd9, 0xe6));
        web = new WebView(this);
        web.setBackgroundColor(Color.rgb(0xc9, 0xd9, 0xe6));
        root.addView(web, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        setContentView(root);
        fitCutout(root);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setSupportZoom(false);
        s.setBuiltInZoomControls(false);
        s.setTextZoom(100);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setWebChromeClient(new WebChromeClient());
        web.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                Uri u = request.getUrl();
                String scheme = u.getScheme();
                if ("http".equals(scheme) || "https".equals(scheme)) {
                    openExternal(u);
                    return true;
                }
                return false;
            }
        });
        web.addJavascriptInterface(new Bridge(), "AndroidApp");
        web.loadUrl("file:///android_asset/index.html");
        immersive();
        handleInstallIntent(getIntent());
    }

    /* ---------- full screen, but keep the game clear of a camera notch ---------- */

    private void immersive() {
        Window w = getWindow();
        if (Build.VERSION.SDK_INT >= 28) {
            WindowManager.LayoutParams lp = w.getAttributes();
            lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            w.setAttributes(lp);
        }
        if (Build.VERSION.SDK_INT >= 30) {
            w.setDecorFitsSystemWindows(false);
            WindowInsetsController c = w.getInsetsController();
            if (c != null) {
                c.hide(WindowInsets.Type.systemBars());
                c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            }
        } else {
            w.getDecorView().setSystemUiVisibility(
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                            | View.SYSTEM_UI_FLAG_FULLSCREEN
                            | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                            | View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                            | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                            | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        }
    }

    private void fitCutout(View root) {
        root.setOnApplyWindowInsetsListener((v, insets) -> {
            int l = 0, t = 0, r = 0, b = 0;
            if (Build.VERSION.SDK_INT >= 28) {
                DisplayCutout dc = insets.getDisplayCutout();
                if (dc != null) {
                    l = dc.getSafeInsetLeft();
                    t = dc.getSafeInsetTop();
                    r = dc.getSafeInsetRight();
                    b = dc.getSafeInsetBottom();
                }
            }
            v.setPadding(l, t, r, b);
            return insets;
        });
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) immersive();
    }

    /* ---------- lifecycle: pause the game when the app goes to the background ---------- */

    @Override
    protected void onPause() {
        if (web != null) {
            web.evaluateJavascript("window.__appPause && window.__appPause()", null);
            web.onPause();
        }
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (web != null) web.onResume();
        immersive();
    }

    @Override
    protected void onDestroy() {
        if (web != null) {
            web.destroy();
            web = null;
        }
        super.onDestroy();
    }

    @SuppressWarnings("deprecation")
    @Override
    public void onBackPressed() {
        if (web == null) {
            finish();
            return;
        }
        web.evaluateJavascript("window.__androidBack ? window.__androidBack() : false", value -> {
            if (!"true".equals(value)) finish();
        });
    }

    private void openExternal(Uri u) {
        try {
            startActivity(new Intent(Intent.ACTION_VIEW, u));
        } catch (Exception ignored) {
        }
    }

    /* ---------- bridge for the game's update button ---------- */

    private void send(JSONObject o) {
        final String js = "window.__onUpdate && window.__onUpdate(" + o.toString() + ")";
        ui.post(() -> {
            if (web != null) web.evaluateJavascript(js, null);
        });
    }

    private void sendState(String state, String message, boolean silent) {
        try {
            JSONObject o = new JSONObject();
            o.put("state", state);
            if (message != null) o.put("message", message);
            o.put("silent", silent);
            send(o);
        } catch (Exception ignored) {
        }
    }

    private class Bridge {
        @JavascriptInterface
        public String version() {
            return BuildConfig.VERSION_NAME;
        }

        @JavascriptInterface
        public int versionCode() {
            return BuildConfig.VERSION_CODE;
        }

        @JavascriptInterface
        public void check(boolean silent) {
            if (busy) return;
            new Thread(() -> checkForUpdate(silent), "update-check").start();
        }

        @JavascriptInterface
        public void download(String url, String version) {
            ui.post(() -> startDownload(url, version));
        }

        @JavascriptInterface
        public void openUrl(String url) {
            ui.post(() -> openExternal(Uri.parse(url)));
        }
    }

    private static String readAll(InputStream in) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[16384];
        int n;
        while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
        return out.toString("UTF-8");
    }

    /** "serit-ordusu-v1.0.12" -> 12 (the build number is the APK's versionCode), or -1. */
    private static int codeOf(String tag) {
        if (tag == null || !tag.startsWith(TAG_PREFIX)) return -1;
        String v = tag.substring(TAG_PREFIX.length());
        int dot = v.lastIndexOf('.');
        try {
            return Integer.parseInt(dot >= 0 ? v.substring(dot + 1) : v);
        } catch (NumberFormatException e) {
            return -1;
        }
    }

    private void checkForUpdate(boolean silent) {
        busy = true;
        if (!silent) sendState("checking", null, false);
        HttpURLConnection c = null;
        try {
            c = (HttpURLConnection) new URL(RELEASES_API).openConnection();
            c.setConnectTimeout(10000);
            c.setReadTimeout(15000);
            c.setRequestProperty("Accept", "application/vnd.github+json");
            c.setRequestProperty("User-Agent", "SeritOrdusu-Android");
            int code = c.getResponseCode();
            if (code != 200) {
                sendState("error", code == 403 || code == 429 ? "GitHub şu an çok yoğun, biraz sonra" : "GitHub'a ulaşılamadı", silent);
                return;
            }
            JSONArray list = new JSONArray(readAll(c.getInputStream()));
            int best = -1;
            String bestName = null, bestUrl = null;
            long bestSize = 0;
            for (int i = 0; i < list.length(); i++) {
                JSONObject r = list.getJSONObject(i);
                if (r.optBoolean("draft") || r.optBoolean("prerelease")) continue;
                int vc = codeOf(r.optString("tag_name"));
                if (vc <= best) continue;
                JSONArray assets = r.optJSONArray("assets");
                if (assets == null) continue;
                for (int k = 0; k < assets.length(); k++) {
                    JSONObject a = assets.getJSONObject(k);
                    if (a.optString("name").endsWith(".apk")) {
                        best = vc;
                        bestName = r.optString("tag_name").substring(TAG_PREFIX.length());
                        bestUrl = a.optString("browser_download_url");
                        bestSize = a.optLong("size");
                        break;
                    }
                }
            }
            JSONObject o = new JSONObject();
            o.put("silent", silent);
            o.put("current", BuildConfig.VERSION_NAME);
            if (best > BuildConfig.VERSION_CODE && bestUrl != null && bestUrl.startsWith("https://github.com/TIGO124/mobile-games/releases/download/")) {
                o.put("state", "available");
                o.put("version", bestName);
                o.put("url", bestUrl);
                o.put("size", bestSize);
            } else {
                o.put("state", "latest");
            }
            send(o);
        } catch (java.net.UnknownHostException | java.net.SocketTimeoutException | java.net.ConnectException e) {
            sendState("error", "İnternet bağlantısı yok", silent);
        } catch (Exception e) {
            sendState("error", "Güncelleme bilgisi okunamadı", silent);
        } finally {
            if (c != null) c.disconnect();
            busy = false;
        }
    }

    /* ---------- download the APK straight into an install session ---------- */

    private void startDownload(String url, String version) {
        if (busy) return;
        if (url == null || !url.startsWith("https://github.com/TIGO124/mobile-games/releases/download/")) {
            sendState("error", "Güncelleme adresi geçersiz", false);
            return;
        }
        if (Build.VERSION.SDK_INT >= 26 && !getPackageManager().canRequestPackageInstalls()) {
            sendState("permission", null, false);
            try {
                startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + getPackageName())));
            } catch (Exception e) {
                openExternal(Uri.parse(url));
            }
            return;
        }
        busy = true;
        new Thread(() -> downloadAndInstall(url), "update-download").start();
    }

    private void downloadAndInstall(String url) {
        PackageInstaller installer = getPackageManager().getPackageInstaller();
        PackageInstaller.Session session = null;
        int sessionId = -1;
        HttpURLConnection c = null;
        try {
            c = (HttpURLConnection) new URL(url).openConnection();
            c.setInstanceFollowRedirects(true);
            c.setConnectTimeout(15000);
            c.setReadTimeout(30000);
            c.setRequestProperty("User-Agent", "SeritOrdusu-Android");
            if (c.getResponseCode() != 200) throw new Exception("http " + c.getResponseCode());
            long total = c.getContentLengthLong();

            PackageInstaller.SessionParams params = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
            params.setAppPackageName(getPackageName());
            sessionId = installer.createSession(params);
            session = installer.openSession(sessionId);

            try (InputStream in = c.getInputStream(); OutputStream out = session.openWrite("serit-ordusu.apk", 0, total > 0 ? total : -1)) {
                byte[] buf = new byte[65536];
                long done = 0, lastSent = 0;
                int n;
                while ((n = in.read(buf)) > 0) {
                    out.write(buf, 0, n);
                    done += n;
                    long now = System.currentTimeMillis();
                    if (now - lastSent > 250) {
                        lastSent = now;
                        JSONObject o = new JSONObject();
                        o.put("state", "downloading");
                        o.put("progress", total > 0 ? (double) done / total : 0);
                        send(o);
                    }
                }
                session.fsync(out);
            }

            Intent status = new Intent(this, MainActivity.class).setAction(ACTION_INSTALL);
            int flags = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= 31) flags |= PendingIntent.FLAG_MUTABLE;
            PendingIntent pi = PendingIntent.getActivity(this, 7, status, flags);
            session.commit(pi.getIntentSender());
            session.close();
            session = null;
            sendState("installing", null, false);
        } catch (Exception e) {
            if (session != null) session.abandon();
            else if (sessionId >= 0) {
                try {
                    installer.abandonSession(sessionId);
                } catch (Exception ignored) {
                }
            }
            sendState("error", "İndirme yarıda kaldı", false);
        } finally {
            if (c != null) c.disconnect();
            busy = false;
        }
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        handleInstallIntent(intent);
    }

    @SuppressWarnings("deprecation")
    private void handleInstallIntent(Intent intent) {
        if (intent == null || !ACTION_INSTALL.equals(intent.getAction())) return;
        int status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
        if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            Intent confirm = intent.getParcelableExtra(Intent.EXTRA_INTENT);
            if (confirm != null) {
                try {
                    startActivity(confirm);
                    sendState("installing", null, false);
                    return;
                } catch (Exception ignored) {
                }
            }
            sendState("error", "Kurulum ekranı açılamadı", false);
        } else if (status == PackageInstaller.STATUS_SUCCESS) {
            sendState("latest", null, false);
        } else if (status == PackageInstaller.STATUS_FAILURE_ABORTED) {
            sendState("error", "Kurulum iptal edildi", false);
        } else if (status == PackageInstaller.STATUS_FAILURE_CONFLICT || status == PackageInstaller.STATUS_FAILURE_INCOMPATIBLE) {
            sendState("error", "Bu sürüm eskisinin üstüne kurulamadı", false);
        } else {
            sendState("error", "Kurulum tamamlanamadı", false);
        }
    }
}

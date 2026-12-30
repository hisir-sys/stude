package __PKG__

import android.app.AppOpsManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.io.ByteArrayOutputStream
import java.util.Calendar

/** What the student chose in Settings > Focus guard. Kept on the phone. */
class GuardCfg(
    val apps: Set<String>,
    val pause: Boolean,
    val pauseSecs: Int,
    val session: Boolean,
    val exam: Boolean,
    val examAt: Long,
    val examDays: Int,
    val from: Int,
    val to: Int,
    val tx: Map<String, String>
) {
    /** Exam mode: within N days of the exam, during the chosen study hours. */
    fun examActive(now: Long): Boolean {
        if (!exam || examAt <= 0L) return false
        val day = 86400000L
        if (now < examAt - examDays.toLong() * day || now >= examAt + day) return false
        val h = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        if (from == to) return true
        return if (from < to) (h >= from && h < to) else (h >= from || h < to)
    }

    fun t(k: String, d: String): String = tx[k] ?: d
}

object Guard {
    fun hasUsage(c: Context): Boolean {
        return try {
            val ops = c.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= 29) {
                ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
            } else {
                ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
            }
            mode == AppOpsManager.MODE_ALLOWED
        } catch (e: Exception) {
            false
        }
    }

    fun hasOverlay(c: Context): Boolean = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(c)

    fun load(c: Context): GuardCfg {
        val p = c.getSharedPreferences("guard", Context.MODE_PRIVATE)
        val tx = HashMap<String, String>()
        for (e in p.all.entries) {
            val v = e.value
            if (e.key.startsWith("t_") && v is String) tx[e.key.substring(2)] = v
        }
        val apps = p.getStringSet("apps", null)
        return GuardCfg(
            if (apps == null) HashSet<String>() else HashSet<String>(apps),
            p.getBoolean("pause", false),
            p.getInt("pauseSecs", 10),
            p.getBoolean("session", true),
            p.getBoolean("exam", false),
            p.getLong("examAt", 0L),
            p.getInt("examDays", 30),
            p.getInt("from", 16),
            p.getInt("to", 21),
            tx
        )
    }

    private fun save(c: Context, args: Any?) {
        val m = args as? Map<*, *> ?: return
        val e = c.getSharedPreferences("guard", Context.MODE_PRIVATE).edit()
        e.clear()
        val apps = HashSet<String>()
        val l = m["apps"] as? List<*>
        if (l != null) for (x in l) apps.add(x.toString())
        e.putStringSet("apps", apps)
        e.putBoolean("pause", m["pause"] == true)
        e.putInt("pauseSecs", (m["pauseSecs"] as? Number)?.toInt() ?: 10)
        e.putBoolean("session", m["session"] != false)
        e.putBoolean("exam", m["exam"] == true)
        e.putLong("examAt", (m["examAt"] as? Number)?.toLong() ?: 0L)
        e.putInt("examDays", (m["examDays"] as? Number)?.toInt() ?: 30)
        e.putInt("from", (m["from"] as? Number)?.toInt() ?: 16)
        e.putInt("to", (m["to"] as? Number)?.toInt() ?: 21)
        val tx = m["tx"] as? Map<*, *>
        if (tx != null) for (en in tx.entries) e.putString("t_" + en.key.toString(), en.value.toString())
        e.apply()
    }

    /** Starts or stops the guard to match the settings. */
    fun sync(c: Context) {
        val cfg = load(c)
        val need = cfg.apps.isNotEmpty() && hasUsage(c) && hasOverlay(c) &&
            (cfg.pause || cfg.exam || (cfg.session && FocusService.running))
        try {
            if (need) {
                ContextCompat.startForegroundService(c, Intent(c, GuardService::class.java))
            } else if (GuardService.running) {
                c.stopService(Intent(c, GuardService::class.java))
            }
        } catch (e: Exception) {
        }
    }

    /** A small PNG of an app icon, for the app picker. */
    fun iconPng(d: Drawable, size: Int): ByteArray? {
        return try {
            val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val cv = Canvas(bmp)
            d.setBounds(0, 0, size, size)
            d.draw(cv)
            val os = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.PNG, 100, os)
            bmp.recycle()
            os.toByteArray()
        } catch (e: Exception) {
            null
        }
    }

    private fun apps(c: Context): List<Map<String, Any?>> {
        val pm = c.packageManager
        val i = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val seen = HashSet<String>()
        val out = ArrayList<Map<String, Any?>>()
        for (r in pm.queryIntentActivities(i, 0)) {
            val p = r.activityInfo.packageName
            if (p == c.packageName || !seen.add(p)) continue
            out.add(
                mapOf<String, Any?>(
                    "pkg" to p,
                    "name" to r.loadLabel(pm).toString(),
                    "icon" to iconPng(r.loadIcon(pm), 72)
                )
            )
        }
        out.sortBy { (it["name"] as String).lowercase() }
        return out
    }

    fun handle(c: Context, method: String, args: Any?): Any? {
        when (method) {
            "guardPerms" -> return mapOf("usage" to hasUsage(c), "overlay" to hasOverlay(c))
            "guardUsage" -> {
                c.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return null
            }
            "guardOverlay" -> {
                c.startActivity(
                    Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + c.packageName))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                return null
            }
            "guardApps" -> return apps(c)
            "guardConfig" -> {
                save(c, args)
                sync(c)
                return null
            }
        }
        return null
    }
}

/**
 * Watches which app is in front (Android "usage access", no accessibility
 * service) and covers chosen apps with a Stude screen: a hard block during a
 * focus session or exam mode, a short pause screen otherwise. Everything stays
 * on the phone. It only works while the screen is on.
 */
class GuardService : Service() {
    companion object {
        @Volatile
        var running = false
    }

    private val h = Handler(Looper.getMainLooper())
    private var lastQ = 0L
    private var cur: String? = null
    private val grace = HashMap<String, Long>()
    private var overlay: GuardOverlay? = null

    private val loop = object : Runnable {
        override fun run() {
            if (!running) return
            val next = try {
                tick()
            } catch (e: Exception) {
                3000L
            }
            h.postDelayed(this, next)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startFg()
        if (!running) {
            running = true
            lastQ = 0L
            cur = null
            h.post(loop)
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        running = false
        h.removeCallbacksAndMessages(null)
        hide()
        super.onDestroy()
    }

    private fun startFg() {
        val cfg = Guard.load(this)
        val channel = "stude_guard"
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(channel, "Focus guard", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val open = PendingIntent.getActivity(
            this, 1,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val n = NotificationCompat.Builder(this, channel)
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle(cfg.t("notif_title", "Stude focus guard"))
            .setContentText(cfg.t("notif_text", "Guarding your study time"))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(open)
            .build()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(2, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(2, n)
        }
    }

    /** Works out which app is in front from the usage events since the last look. */
    private fun poll(now: Long) {
        val um = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val from = if (lastQ == 0L) now - 30L * 60L * 1000L else maxOf(lastQ - 3000L, now - 6L * 3600L * 1000L)
        val ev = um.queryEvents(from, now)
        val e = UsageEvents.Event()
        while (ev.hasNextEvent()) {
            ev.getNextEvent(e)
            if (e.eventType == 1) {
                cur = e.packageName
            } else if (e.eventType == 2 && e.packageName == cur) {
                cur = null
            }
        }
        lastQ = now
    }

    private fun tick(): Long {
        val cfg = Guard.load(this)
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val idle = cfg.apps.isEmpty() || (!cfg.pause && !cfg.exam && !FocusService.running) ||
            !Guard.hasUsage(this) || !Guard.hasOverlay(this)
        if (idle) {
            hide()
            stopSelf()
            return 60000L
        }
        if (!pm.isInteractive) {
            hide()
            return 4000L
        }
        val now = System.currentTimeMillis()
        poll(now)
        val sess = cfg.session && FocusService.running
        val exam = cfg.examActive(now)
        val hard = sess || exam
        val pkg = cur
        if (pkg == null || !cfg.apps.contains(pkg) || !(hard || cfg.pause)) {
            hide()
            return if (hard || cfg.pause) 1200L else 3000L
        }
        if (hard) {
            if (sess) {
                show("hard", pkg, cfg.t("block_title", "Blocked while you study"), cfg.t("block_sub", "Finish your session first."), cfg, 0)
            } else {
                show("exam", pkg, cfg.t("exam_title", "Exam mode is on"), cfg.t("exam_sub", "This app is blocked during your study hours."), cfg, 0)
            }
        } else if (now >= (grace[pkg] ?: 0L)) {
            show("pause", pkg, cfg.t("pause_title", "Is this worth it right now?"), cfg.t("pause_sub", "Take a breath. Your exam is coming."), cfg, cfg.pauseSecs)
        } else {
            hide()
        }
        return 1000L
    }

    private fun show(kind: String, pkg: String, title: String, sub: String, cfg: GuardCfg, secs: Int) {
        val o = overlay
        if (o != null && o.kind == kind && o.pkg == pkg) return
        hide()
        val label = try {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
        } catch (e: Exception) {
            pkg
        }
        val n = GuardOverlay(this, kind, pkg)
        overlay = n
        n.show(
            title, sub, label,
            cfg.t("back", "Back to Stude"),
            if (kind == "pause") cfg.t("cont", "Continue") else null,
            cfg.t("wait", "Continue in {s}"),
            secs,
            { goStude() },
            {
                grace[pkg] = System.currentTimeMillis() + 5L * 60L * 1000L
                hide()
            }
        )
    }

    private fun goStude() {
        hide()
        try {
            startActivity(
                Intent(this, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            )
        } catch (e: Exception) {
        }
    }

    private fun hide() {
        overlay?.hide()
        overlay = null
    }
}

/** The full-screen Stude screen drawn over a guarded app. Plain Android views. */
class GuardOverlay(private val ctx: Context, val kind: String, val pkg: String) {
    private val wm = ctx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val h = Handler(Looper.getMainLooper())
    private var root: FrameLayout? = null

    fun show(
        title: String, sub: String, appName: String, back: String, cont: String?,
        waitFmt: String, secs: Int, onBack: () -> Unit, onCont: () -> Unit
    ) {
        val dp = ctx.resources.displayMetrics.density
        val r = object : FrameLayout(ctx) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                    if (event.action == KeyEvent.ACTION_UP) onBack()
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
        }
        r.setBackgroundColor(Color.parseColor("#FF0B0B0A"))
        r.isFocusableInTouchMode = true

        val col = LinearLayout(ctx)
        col.orientation = LinearLayout.VERTICAL
        col.gravity = Gravity.CENTER
        val pad = (32 * dp).toInt()
        col.setPadding(pad, pad, pad, pad)

        val iv = ImageView(ctx)
        var shown = false
        try {
            iv.setImageDrawable(ctx.packageManager.getApplicationIcon(pkg))
            shown = true
        } catch (e: Exception) {
        }
        if (!shown) {
            val icon = ctx.resources.getIdentifier("ic_launcher", "mipmap", ctx.packageName)
            if (icon != 0) {
                iv.setImageResource(icon)
                shown = true
            }
        }
        if (shown) col.addView(iv, LinearLayout.LayoutParams((84 * dp).toInt(), (84 * dp).toInt()))

        fun label(text: String, sp: Float, color: String, bold: Boolean, top: Int): TextView {
            val t = TextView(ctx)
            t.text = text
            t.setTextColor(Color.parseColor(color))
            t.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
            t.gravity = Gravity.CENTER
            if (bold) t.setTypeface(null, Typeface.BOLD)
            val lp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
            lp.topMargin = (top * dp).toInt()
            col.addView(t, lp)
            return t
        }
        label(title, 26f, "#FFFFFF", true, 22)
        label(appName, 16f, "#F6B72E", true, 8)
        label(sub, 15f, "#B8B2A7", false, 14)

        fun button(text: String, fill: String?, stroke: String?, fg: String): Button {
            val b = Button(ctx)
            b.text = text
            b.isAllCaps = false
            b.setTextColor(Color.parseColor(fg))
            b.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            b.setTypeface(null, Typeface.BOLD)
            val g = GradientDrawable()
            g.cornerRadius = 28 * dp
            if (fill != null) g.setColor(Color.parseColor(fill)) else g.setColor(Color.TRANSPARENT)
            if (stroke != null) g.setStroke((1.5f * dp).toInt(), Color.parseColor(stroke))
            b.background = g
            val lp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, (54 * dp).toInt())
            lp.topMargin = (14 * dp).toInt()
            col.addView(b, lp)
            return b
        }
        val spacer = android.view.View(ctx)
        col.addView(spacer, LinearLayout.LayoutParams(1, (22 * dp).toInt()))
        val bb = button(back, "#F6B72E", null, "#1A1816")
        bb.setOnClickListener { onBack() }

        if (cont != null) {
            val cb = button(waitFmt.replace("{s}", secs.toString()), null, "#55FFFFFF", "#88FFFFFF")
            cb.isEnabled = false
            var left = secs
            if (left <= 0) {
                cb.text = cont
                cb.isEnabled = true
                cb.setTextColor(Color.parseColor("#FFFFFFFF"))
            } else {
                val tick = object : Runnable {
                    override fun run() {
                        left -= 1
                        if (left <= 0) {
                            cb.text = cont
                            cb.isEnabled = true
                            cb.setTextColor(Color.parseColor("#FFFFFFFF"))
                        } else {
                            cb.text = waitFmt.replace("{s}", left.toString())
                            h.postDelayed(this, 1000L)
                        }
                    }
                }
                h.postDelayed(tick, 1000L)
            }
            cb.setOnClickListener { onCont() }
        }

        r.addView(col, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else WindowManager.LayoutParams.TYPE_PHONE
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            type,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.OPAQUE
        )
        lp.gravity = Gravity.TOP or Gravity.START
        wm.addView(r, lp)
        r.requestFocus()
        root = r
    }

    fun hide() {
        h.removeCallbacksAndMessages(null)
        val r = root ?: return
        root = null
        try {
            wm.removeView(r)
        } catch (e: Exception) {
        }
    }
}

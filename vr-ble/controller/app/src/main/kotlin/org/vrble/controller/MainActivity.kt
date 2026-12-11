package org.vrble.controller

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.BaseAdapter
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.TextView
import org.vrble.protocol.WireProtocol

class MainActivity : Activity() {
    private companion object {
        const val PERMISSION_REQUEST = 1
        const val PERMISSION_SETTINGS_REQUIRED = "settings_required"
        const val TICK_MS = 16L
        val BACKGROUND_COLOR = Color.rgb(15, 20, 22)
        val SURFACE_COLOR = Color.rgb(30, 40, 41)
        val FOREGROUND_COLOR = Color.rgb(230, 240, 236)
        val SECONDARY_COLOR = Color.rgb(157, 183, 173)
        val ACCENT_COLOR = Color.rgb(145, 204, 178)
    }

    private val main = Handler(Looper.getMainLooper())
    private val permissionPreferences by lazy { getSharedPreferences("permissions", MODE_PRIVATE) }
    private lateinit var io: AndroidControllerIo
    private lateinit var session: ControllerSession
    private lateinit var root: LinearLayout
    private lateinit var body: LinearLayout
    private lateinit var statusView: TextView
    private lateinit var changeDevice: Button
    private lateinit var nearbyAdapter: NearbyAdapter
    private var view = ControllerView(LinkStatus.STOPPED, null, emptyList())
    private var availability = AndroidControllerIo.Availability.UNAVAILABLE
    private var lastScreen: Pair<AndroidControllerIo.Availability, LinkStatus>? = null
    private var started = false

    private val tick = object : Runnable {
        override fun run() {
            if (!started) return
            session.tick()
            main.postDelayed(this, TICK_MS)
        }
    }

    private val radioChanges = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = refreshAvailability()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        io = AndroidControllerIo(this, main) { event -> session.event() }
        session = ControllerSession(io, SystemClock::elapsedRealtime) {
            view = it
            render()
        }
        nearbyAdapter = NearbyAdapter()
        setContentView(createLayout())
    }

    override fun onStart() {
        super.onStart()
        started = true
        val changes = IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED).apply {
            addAction(LocationManager.MODE_CHANGED_ACTION)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(radioChanges, changes, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(radioChanges, changes)
        }
        main.post(tick)
    }

    override fun onResume() {
        super.onResume()
        refreshAvailability()
    }

    override fun onStop() {
        started = false
        main.removeCallbacks(tick)
        session.stop()
        unregisterReceiver(radioChanges)
        super.onStop()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_REQUEST) {
            if (grantResults.isNotEmpty()) {
                val settingsRequired = grantResults.any { it == PackageManager.PERMISSION_DENIED } &&
                    permissions.none(::shouldShowRequestPermissionRationale)
                permissionPreferences.edit().putBoolean(PERMISSION_SETTINGS_REQUIRED, settingsRequired).apply()
            }
            lastScreen = null
            refreshAvailability()
        }
    }

    private fun refreshAvailability() {
        if (!started) return
        if (shouldOpenPermissionSettings() &&
            io.permissions.all { checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }
        ) {
            permissionPreferences.edit().remove(PERMISSION_SETTINGS_REQUIRED).apply()
        }
        availability = io.availability()
        if (availability == AndroidControllerIo.Availability.READY) session.start() else session.stop()
        render()
    }

    private fun permissionAction() {
        if (shouldOpenPermissionSettings()) {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
        } else {
            requestPermissions(io.permissions, PERMISSION_REQUEST)
        }
    }

    private fun shouldOpenPermissionSettings(): Boolean =
        permissionPreferences.getBoolean(PERMISSION_SETTINGS_REQUIRED, false)

    @Suppress("DEPRECATION")
    private fun createLayout(): View {
        root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(BACKGROUND_COLOR)
            setPadding(dp(22), dp(14), dp(22), dp(18))
            setOnApplyWindowInsetsListener { view, insets ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                    view.setPadding(bars.left + dp(22), bars.top + dp(14), bars.right + dp(22), bars.bottom + dp(18))
                } else {
                    view.setPadding(
                        insets.systemWindowInsetLeft + dp(22),
                        insets.systemWindowInsetTop + dp(14),
                        insets.systemWindowInsetRight + dp(22),
                        insets.systemWindowInsetBottom + dp(18),
                    )
                }
                insets
            }
        }
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val labels = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        labels.addView(TextView(this).apply {
            setText(R.string.app_name)
            textSize = 26f
            setTypeface(null, Typeface.BOLD)
            setTextColor(FOREGROUND_COLOR)
        })
        statusView = TextView(this).apply {
            id = R.id.connection_status
            textSize = 17f
            setTextColor(SECONDARY_COLOR)
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        }
        labels.addView(statusView)
        header.addView(labels, LinearLayout.LayoutParams(0, WRAP, 1f))
        changeDevice = action(R.string.change_device, R.id.change_device) { session.changeDevice() }
        header.addView(changeDevice, LinearLayout.LayoutParams(WRAP, dp(50)))
        root.addView(header, LinearLayout.LayoutParams(MATCH, WRAP))
        body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }
        root.addView(body, LinearLayout.LayoutParams(MATCH, 0, 1f).apply { topMargin = dp(18) })
        return root
    }

    private fun render() {
        if (!::body.isInitialized) return
        val ready = availability == AndroidControllerIo.Availability.READY
        changeDevice.visibility = if (ready &&
            (view.status == LinkStatus.CONNECTED || io.rememberedHeadset() != null)
        ) View.VISIBLE else View.GONE
        when (availability) {
            AndroidControllerIo.Availability.UNAVAILABLE -> statusView.setText(R.string.bluetooth_unavailable)
            AndroidControllerIo.Availability.PERMISSION_REQUIRED -> statusView.setText(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) R.string.nearby_permission
                else R.string.legacy_permission,
            )
            AndroidControllerIo.Availability.BLUETOOTH_OFF -> statusView.setText(R.string.bluetooth_off)
            AndroidControllerIo.Availability.LOCATION_OFF -> statusView.setText(R.string.location_off)
            AndroidControllerIo.Availability.READY -> renderLinkStatus()
        }
        val screen = availability to view.status
        if (screen != lastScreen) {
            lastScreen = screen
            body.removeAllViews()
            when (availability) {
                AndroidControllerIo.Availability.PERMISSION_REQUIRED -> {
                    val label = if (shouldOpenPermissionSettings()) {
                        R.string.open_app_settings
                    } else R.string.allow_bluetooth
                    body.addView(action(label, R.id.authorize_bluetooth, ::permissionAction))
                }
                AndroidControllerIo.Availability.BLUETOOTH_OFF -> body.addView(
                    action(R.string.enable_bluetooth, R.id.enable_bluetooth) {
                        startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE))
                    },
                )
                AndroidControllerIo.Availability.LOCATION_OFF -> body.addView(
                    action(R.string.enable_location, R.id.enable_bluetooth) {
                        startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                    },
                )
                AndroidControllerIo.Availability.READY -> renderControls()
                AndroidControllerIo.Availability.UNAVAILABLE -> Unit
            }
        }
        nearbyAdapter.update(view.nearby)
    }

    private fun renderLinkStatus() {
        when (view.status) {
            LinkStatus.CONNECTING, LinkStatus.DISCOVERING -> statusView.text =
                getString(R.string.connect_status, checkNotNull(view.selected).code)
            LinkStatus.CONNECTED -> statusView.text = getString(R.string.connected_status, checkNotNull(view.selected).code)
            LinkStatus.SCAN_FAILED -> statusView.setText(R.string.scan_failed)
            LinkStatus.CONNECTION_FAILED -> statusView.setText(R.string.connection_failed)
            else -> statusView.setText(R.string.scan_status)
        }
    }

    private fun renderControls() {
        when (view.status) {
            LinkStatus.SCANNING -> {
                val list = ListView(this)
                list.adapter = nearbyAdapter
                list.dividerHeight = dp(8)
                list.setOnItemClickListener { _, _, position, _ ->
                    session.chooseDevice(nearbyAdapter.getItem(position).address)
                }
                body.addView(list, LinearLayout.LayoutParams(MATCH, MATCH))
            }
            LinkStatus.CONNECTED -> {
                val controls = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                val center = action(R.string.center_view, R.id.center_view) { session.press(WireProtocol.Event.CENTER) }
                val pause = action(R.string.toggle_pause, R.id.toggle_pause) { session.press(WireProtocol.Event.TOGGLE_PAUSE) }
                for ((button, space) in listOf(center to 12, pause to 0)) {
                    button.textSize = 24f
                    controls.addView(button, LinearLayout.LayoutParams(0, dp(108), 1f).apply { marginEnd = dp(space) })
                }
                body.addView(controls, LinearLayout.LayoutParams(MATCH, WRAP))
            }
            LinkStatus.SCAN_FAILED, LinkStatus.CONNECTION_FAILED ->
                body.addView(action(R.string.retry, R.id.retry_scan, session::retry))
            else -> Unit
        }
    }

    private fun action(label: Int, buttonId: Int, invoke: () -> Unit): Button = Button(this).apply {
        id = buttonId
        setText(label)
        isAllCaps = false
        setTextColor(FOREGROUND_COLOR)
        textSize = 16f
        minimumHeight = dp(48)
        setPadding(dp(18), dp(8), dp(18), dp(8))
        background = buttonBackground()
        setOnClickListener {
            performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            invoke()
        }
    }

    private fun buttonBackground(): RippleDrawable {
        val shape = GradientDrawable().apply {
            setColor(SURFACE_COLOR)
            cornerRadius = dp(10).toFloat()
        }
        return RippleDrawable(ColorStateList.valueOf(ACCENT_COLOR and 0x44ffffff), shape, null)
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density + 0.5f).toInt()

    private inner class NearbyAdapter : BaseAdapter() {
        private var devices: List<Headset> = emptyList()

        fun update(next: List<Headset>) {
            if (devices == next) return
            devices = next
            notifyDataSetChanged()
        }

        override fun getCount(): Int = devices.size
        override fun getItem(position: Int): Headset = devices[position]
        override fun getItemId(position: Int): Long = getItem(position).address.hashCode().toLong()
        override fun hasStableIds(): Boolean = true

        override fun getView(position: Int, convertView: View?, parent: ViewGroup): View {
            val entry = convertView as? TextView ?: TextView(this@MainActivity).apply {
                setTextColor(FOREGROUND_COLOR)
                textSize = 19f
                gravity = Gravity.CENTER_VERTICAL
                minHeight = dp(58)
                setPadding(dp(16), 0, dp(16), 0)
                background = buttonBackground()
            }
            val device = getItem(position)
            entry.text = getString(R.string.device_entry, device.code, device.rssi)
            return entry
        }
    }
}

private const val MATCH = ViewGroup.LayoutParams.MATCH_PARENT
private const val WRAP = ViewGroup.LayoutParams.WRAP_CONTENT

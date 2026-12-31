package org.vrble.controller

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.ColorStateList
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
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
import android.view.MotionEvent
import android.view.Surface
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.widget.BaseAdapter
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.Switch
import android.widget.TextView
import org.vrble.protocol.WireProtocol

class MainActivity : Activity(), SensorEventListener {
    private companion object {
        const val PERMISSION_REQUEST = 1
        val BACKGROUND_COLOR = Color.rgb(15, 20, 22)
        val SURFACE_COLOR = Color.rgb(30, 40, 41)
        val FOREGROUND_COLOR = Color.rgb(230, 240, 236)
        val SECONDARY_COLOR = Color.rgb(157, 183, 173)
        val ACCENT_COLOR = Color.rgb(145, 204, 178)
    }

    private val main = Handler(Looper.getMainLooper())
    private val sensors by lazy { getSystemService(SensorManager::class.java) }
    private lateinit var io: AndroidControllerIo
    private lateinit var session: ControllerSession
    private lateinit var root: LinearLayout
    private lateinit var body: LinearLayout
    private lateinit var titleView: TextView
    private lateinit var statusView: TextView
    private lateinit var changeDevice: Button
    private lateinit var modeChoices: RadioGroup
    private lateinit var nearbyAdapter: NearbyAdapter
    private var view = ControllerView(LinkStatus.STOPPED, null, emptyList())
    private var availability = AndroidControllerIo.Availability.UNAVAILABLE
    private var lastScreen: Triple<AndroidControllerIo.Availability, LinkStatus, ControllerMode>? = null
    private var resumed = false
    private var offerPermissionSettings = false
    private var dimScreen = false
    private var tiltInput: TiltInput? = null
    private var tiltReticle: TiltReticle? = null
    private var padStatus: TextView? = null
    private val pedalViews = mutableMapOf<Pedal, TextView>()
    private var tiltUnavailable: TextView? = null
    private var parentPanel: ControllerParentPanel? = null

    private val tick = object : Runnable {
        fun restart() {
            main.removeCallbacks(this)
            run()
        }

        override fun run() {
            session.tick()?.let { main.postDelayed(this, it) }
        }
    }

    private val radioChanges = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = refreshAvailability()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        io = AndroidControllerIo(this, main, ::rotationDegrees) { event ->
            session.event()
            if (!resumed) tick.restart()
        }
        session = ControllerSession(io, SystemClock::elapsedRealtime, tiltChanged = { input ->
            tiltInput = input
            tiltReticle?.update(input)
        }) {
            val feedback = (it.padMode == PadMode.READY && view.padMode != PadMode.READY) ||
                (it.calibrationStep == 11 && view.calibrationStep != 11)
            view = it
            if (!resumed) return@ControllerSession
            render()
            syncMotion()
            if (feedback && view.mode == ControllerMode.PURE) {
                root.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
            }
        }
        nearbyAdapter = NearbyAdapter()
        setContentView(createLayout())
        enterFullscreen()
    }

    override fun onStart() {
        super.onStart()
        val changes = IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED).apply {
            addAction(LocationManager.MODE_CHANGED_ACTION)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(radioChanges, changes, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(radioChanges, changes)
        }
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        sensors?.let { manager ->
            val gravity = manager.getDefaultSensor(Sensor.TYPE_GRAVITY) ?: manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            if (gravity != null) manager.registerListener(this, gravity, SensorManager.SENSOR_DELAY_GAME)
        }
        refreshAvailability()
        syncMotion()
    }

    override fun onPause() {
        resumed = false
        sensors?.unregisterListener(this)
        if (isFinishing) session.stop() else session.pause()
        tick.restart()
        showPedals()
        super.onPause()
    }

    override fun onSensorChanged(event: SensorEvent) {
        val gravity = event.values
        if (!ControllerTilt.shouldFlip(gravity[0], gravity[1], gravity[2], rotationDegrees())) return
        val density = resources.displayMetrics.density
        session.flipPads(root.width / density, root.height / density)
        root.rotation = if (root.rotation == 0f) 180f else 0f
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (!::session.isInitialized) return
        if (hasFocus) {
            enterFullscreen()
            syncMotion()
        } else {
            session.releaseControls()
        }
        showPedals()
    }

    @Suppress("DEPRECATION")
    private fun enterFullscreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.apply {
                systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                hide(WindowInsets.Type.systemBars())
            }
        } else {
            window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                View.SYSTEM_UI_FLAG_FULLSCREEN or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
        }
    }

    override fun onStop() {
        unregisterReceiver(radioChanges)
        super.onStop()
    }

    override fun onDestroy() {
        main.removeCallbacks(tick)
        session.stop()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_REQUEST) {
            if (grantResults.isNotEmpty()) {
                offerPermissionSettings = grantResults.any { it == PackageManager.PERMISSION_DENIED } &&
                    permissions.none(::shouldShowRequestPermissionRationale)
            }
            lastScreen = null
            refreshAvailability()
        }
    }

    private fun refreshAvailability() {
        if (!resumed) return
        if (offerPermissionSettings && io.hasRequiredPermissions) offerPermissionSettings = false
        availability = io.availability()
        if (availability == AndroidControllerIo.Availability.READY) session.start() else session.stop()
        tick.restart()
        render()
    }

    @Suppress("DEPRECATION")
    private fun createLayout(): View {
        val frame = FrameLayout(this).apply {
            setBackgroundColor(BACKGROUND_COLOR)
            setOnApplyWindowInsetsListener { view, insets ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                    view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
                } else {
                    view.setPadding(
                        insets.systemWindowInsetLeft,
                        insets.systemWindowInsetTop,
                        insets.systemWindowInsetRight,
                        insets.systemWindowInsetBottom,
                    )
                }
                insets
            }
        }
        root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(22), dp(14), dp(22), dp(18))
        }
        frame.addView(root, FrameLayout.LayoutParams(MATCH, MATCH))
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val labels = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        titleView = TextView(this).apply {
            setText(R.string.app_name)
            textSize = 26f
            setTypeface(null, Typeface.BOLD)
            setTextColor(FOREGROUND_COLOR)
        }
        labels.addView(titleView)
        statusView = TextView(this).apply {
            id = R.id.connection_status
            textSize = 17f
            setTextColor(SECONDARY_COLOR)
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        }
        labels.addView(statusView)
        header.addView(labels, LinearLayout.LayoutParams(0, WRAP, 1f))
        modeChoices = RadioGroup(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(modeChoice(R.string.control_mode, R.id.control_mode))
            addView(modeChoice(R.string.options_mode, R.id.options_mode))
            addView(modeChoice(R.string.parent_mode, R.id.parent_mode))
            check(R.id.control_mode)
            visibility = View.GONE
            setOnCheckedChangeListener { _, checkedId ->
                when (checkedId) {
                    R.id.control_mode -> session.setMode(ControllerMode.PURE)
                    R.id.options_mode -> session.setMode(ControllerMode.OPTIONS)
                    R.id.parent_mode -> session.setMode(ControllerMode.PARENT)
                }
            }
        }
        header.addView(modeChoices, LinearLayout.LayoutParams(WRAP, WRAP))
        changeDevice = action(R.string.change_device, R.id.change_device) { session.changeDevice() }
        header.addView(changeDevice, LinearLayout.LayoutParams(0, WRAP, 1f))
        root.addView(header, LinearLayout.LayoutParams(MATCH, WRAP))
        body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }
        root.addView(body, LinearLayout.LayoutParams(MATCH, 0, 1f).apply { topMargin = dp(18) })
        return frame
    }

    private fun modeChoice(label: Int, viewId: Int): RadioButton = RadioButton(this).apply {
        id = viewId
        setText(label)
        setTextColor(FOREGROUND_COLOR)
        minHeight = dp(48)
        setPadding(dp(4), 0, dp(10), 0)
    }

    private fun render() {
        if (!::body.isInitialized) return
        val ready = availability == AndroidControllerIo.Availability.READY
        val connected = ready && view.status == LinkStatus.CONNECTED
        titleView.visibility = if (connected) View.GONE else View.VISIBLE
        changeDevice.visibility = when {
            connected && view.mode == ControllerMode.PURE -> View.INVISIBLE
            ready && (connected || io.rememberedHeadset() != null) -> View.VISIBLE
            else -> View.GONE
        }
        modeChoices.visibility = if (connected) View.VISIBLE else View.GONE
        modeChoices.findViewById<View>(R.id.parent_mode).visibility = if (view.parentAvailable) View.VISIBLE else View.GONE
        val activeChoice = when (view.mode) {
            ControllerMode.PURE -> R.id.control_mode
            ControllerMode.OPTIONS -> R.id.options_mode
            ControllerMode.PARENT -> R.id.parent_mode
        }
        if (modeChoices.checkedRadioButtonId != activeChoice) modeChoices.check(activeChoice)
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
        val screen = Triple(availability, view.status, view.mode)
        if (screen != lastScreen) {
            lastScreen = screen
            root.setOnTouchListener(null)
            body.removeAllViews()
            tiltReticle = null
            padStatus = null
            pedalViews.clear()
            tiltUnavailable = null
            parentPanel = null
            when (availability) {
                AndroidControllerIo.Availability.PERMISSION_REQUIRED -> {
                    body.addView(action(R.string.allow_bluetooth, R.id.authorize_bluetooth) {
                        requestPermissions(io.permissions, PERMISSION_REQUEST)
                    })
                    if (offerPermissionSettings) {
                        body.addView(action(R.string.open_app_settings, R.id.permission_settings) {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                        }, LinearLayout.LayoutParams(MATCH, WRAP).apply { topMargin = dp(8) })
                    }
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
        parentPanel?.update(view.hostState, view.controlIntervalMs)
        if (connected && view.mode != ControllerMode.PURE) {
            val center = body.findViewById<Button>(R.id.center_view)
            val label = getText(if (view.hostState?.singleView == true) R.string.reset_camera else R.string.center_view)
            if (center.text != label) center.text = label
        }
        showPedals()
        nearbyAdapter.update(view.nearby)
    }

    private fun renderLinkStatus() {
        when (view.status) {
            LinkStatus.CONNECTING -> statusView.text = getString(R.string.connect_status, checkNotNull(view.selected).code)
            LinkStatus.DISCOVERING -> statusView.text = getString(R.string.discover_status, checkNotNull(view.selected).code)
            LinkStatus.CONNECTED -> statusView.text = getString(R.string.connected_status, checkNotNull(view.selected).code)
            LinkStatus.SCAN_FAILED -> statusView.setText(R.string.scan_failed)
            LinkStatus.CONNECTION_FAILED -> statusView.setText(R.string.connection_failed)
            LinkStatus.BLUETOOTH_UNRESPONSIVE -> statusView.setText(R.string.bluetooth_unresponsive)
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
            LinkStatus.CONNECTED -> when (view.mode) {
                ControllerMode.PURE -> renderPedals()
                ControllerMode.OPTIONS -> renderOptions()
                ControllerMode.PARENT -> {
                    val panel = ControllerParentPanel(this, session::sendCommand, session::returnToSelection)
                    parentPanel = panel
                    body.addView(panel, LinearLayout.LayoutParams(MATCH, MATCH))
                }
            }
            LinkStatus.SCAN_FAILED, LinkStatus.CONNECTION_FAILED, LinkStatus.BLUETOOTH_UNRESPONSIVE ->
                body.addView(action(R.string.retry, R.id.retry_scan, session::retry))
            else -> Unit
        }
    }

    private fun renderPedals() {
        val pad = FrameLayout(this)
        val pedals = LinearLayout(this).apply { layoutDirection = View.LAYOUT_DIRECTION_LTR }
        for (pedal in Pedal.entries) {
            val label = TextView(this).apply {
                val brake = pedal == Pedal.BRAKE
                id = if (brake) R.id.brake else R.id.accelerate
                textSize = 27f
                setTypeface(null, Typeface.BOLD)
                setTextColor(if (brake) Color.rgb(245, 161, 148) else ACCENT_COLOR)
                gravity = Gravity.CENTER
                setBackgroundColor(if (brake) Color.rgb(40, 27, 29) else SURFACE_COLOR)
            }
            pedals.addView(label, LinearLayout.LayoutParams(0, MATCH, 1f))
            pedalViews[pedal] = label
        }
        pad.addView(pedals, FrameLayout.LayoutParams(MATCH, MATCH))
        val reticle = TiltReticle().apply { update(tiltInput) }
        tiltReticle = reticle
        pad.addView(reticle, FrameLayout.LayoutParams(dp(112), dp(112), Gravity.CENTER))
        padStatus = TextView(this).apply {
            textSize = 23f
            setTextColor(FOREGROUND_COLOR)
            gravity = Gravity.CENTER
        }.also { pad.addView(it, FrameLayout.LayoutParams(MATCH, WRAP, Gravity.CENTER)) }
        tiltUnavailable = TextView(this).apply {
            setText(R.string.tilt_unavailable)
            setTextColor(SECONDARY_COLOR)
            gravity = Gravity.CENTER
            visibility = View.GONE
        }.also { pad.addView(it, FrameLayout.LayoutParams(MATCH, WRAP, Gravity.BOTTOM)) }
        body.addView(pad, LinearLayout.LayoutParams(MATCH, MATCH))
        val density = resources.displayMetrics.density
        root.setOnTouchListener { surface, event ->
            if (!resumed || !hasWindowFocus() || view.padMode == PadMode.LOCKED) return@setOnTouchListener false
            val index = event.actionIndex
            val otherPointers = when (event.actionMasked) {
                MotionEvent.ACTION_POINTER_DOWN, MotionEvent.ACTION_POINTER_UP -> buildSet {
                    for (i in 0 until event.pointerCount) {
                        if (i != index) add(event.getPointerId(i))
                    }
                }
                else -> emptySet()
            }
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN, MotionEvent.ACTION_UP, MotionEvent.ACTION_POINTER_UP -> {
                    val down = event.actionMasked == MotionEvent.ACTION_DOWN || event.actionMasked == MotionEvent.ACTION_POINTER_DOWN
                    val side = if (down) Pedal.at(event.getX(index), surface.width) else null
                    session.setPedal(event.getPointerId(index), side, otherPointers, event.getX(index) / density, event.getY(index) / density)
                    if (down) surface.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                }
                MotionEvent.ACTION_MOVE -> {
                    val gear = session.gear
                    for (i in 0 until event.pointerCount) {
                        session.movePedal(event.getPointerId(i), event.getX(i) / density, event.getY(i) / density)
                    }
                    if (gear == session.gear) return@setOnTouchListener true
                    surface.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                }
                MotionEvent.ACTION_CANCEL -> session.cancelPedals()
                else -> return@setOnTouchListener true
            }
            showPedals()
            true
        }
    }

    private fun showPedals() {
        val status = padStatus ?: return
        val mode = view.padMode
        val step = view.calibrationStep
        val state = view.hostState
        status.text = when {
            step == 11 -> getText(R.string.calibrated)
            step > 0 -> getString(R.string.calibrating, (12 - step) / 2)
            mode == PadMode.CHOOSE_DRIVE -> getString(R.string.choice_index, checkNotNull(state).vehicle + 1)
            mode == PadMode.CHOOSE_FLIGHT -> getString(R.string.choice_index, checkNotNull(state).subject + 1)
            mode == PadMode.LOCKED -> when (state?.phase) {
                WireProtocol.HostPhase.COUNTDOWN -> getString(R.string.parent_phase_countdown, state.countdown)
                WireProtocol.HostPhase.PAUSE -> getText(R.string.parent_phase_pause)
                WireProtocol.HostPhase.FLIGHT -> getText(R.string.work_busy)
                else -> getText(R.string.parent_waiting_for_state)
            }
            else -> null
        }
        tiltReticle?.visibility = if (mode.steering && step == 0) View.VISIBLE else View.GONE
        val gear = session.gear
        for ((pedal, label) in pedalViews) {
            val left = pedal == Pedal.BRAKE
            val held = session.isHeld(pedal)
            label.text = when {
                step > 0 || mode == PadMode.LOCKED -> null
                mode == PadMode.CHOOSE_DRIVE -> getText(if (left) R.string.start_drive else R.string.flight)
                mode == PadMode.CHOOSE_FLIGHT -> getText(if (left) R.string.drive else R.string.start_flight)
                mode == PadMode.READY -> getText(if (left) R.string.cancel_work else R.string.operate)
                left -> getText(R.string.brake)
                mode == PadMode.TOOL -> getText(R.string.operate)
                gear == Gear.REVERSE -> getText(R.string.reverse)
                held && state?.fiveGears == true -> "D${gear.fiveSpeedNumber}"
                gear == Gear.FAST -> getText(R.string.fast)
                gear == Gear.MAX -> getText(R.string.max_speed)
                else -> getText(R.string.accelerate)
            }
            label.alpha = if (held) 1f else 0.66f
        }
    }

    private fun renderOptions() {
        val controls = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val center = action(R.string.center_view, R.id.center_view) { session.press(WireProtocol.Event.CENTER) }
        val zero = action(R.string.zero_tilt, R.id.zero_tilt) { session.setMode(ControllerMode.PURE) }
        val pause = action(R.string.toggle_pause, R.id.toggle_pause) { session.press(WireProtocol.Event.TOGGLE_PAUSE) }
        for ((button, margin) in listOf(center to 8, zero to 8, pause to 0)) {
            button.textSize = 22f
            controls.addView(button, LinearLayout.LayoutParams(0, dp(72), 1f).apply { marginEnd = dp(margin) })
        }
        body.addView(controls, LinearLayout.LayoutParams(MATCH, WRAP))

        val options = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        options.addView(option(R.string.reverse_pitch, R.id.reverse_pitch, session.invertPitch) { session.invertPitch = it })
        options.addView(option(R.string.dim_screen, R.id.dim_screen, dimScreen) { enabled ->
            dimScreen = enabled
            window.attributes = window.attributes.apply {
                screenBrightness = if (enabled) 0.14f else WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
            }
        })
        body.addView(options, LinearLayout.LayoutParams(MATCH, WRAP).apply { topMargin = dp(6) })
    }

    private fun option(label: Int, viewId: Int, enabled: Boolean, changed: (Boolean) -> Unit): Switch = Switch(this).apply {
        id = viewId
        setText(label)
        setTextColor(FOREGROUND_COLOR)
        minHeight = dp(48)
        setPadding(dp(10), 0, dp(10), 0)
        isChecked = enabled
        layoutParams = LinearLayout.LayoutParams(0, WRAP, 1f)
        setOnCheckedChangeListener { _, checked -> changed(checked) }
    }

    private fun syncMotion() {
        if (resumed && hasWindowFocus() && availability == AndroidControllerIo.Availability.READY &&
            view.status == LinkStatus.CONNECTED && view.mode == ControllerMode.PURE
        ) {
            val available = session.startMotion()
            tiltUnavailable?.visibility = if (view.padMode.steering && !available) View.VISIBLE else View.GONE
        }
    }

    @Suppress("DEPRECATION")
    private fun rotationDegrees(): Int {
        val rotation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display?.rotation ?: Surface.ROTATION_0
        } else {
            windowManager.defaultDisplay.rotation
        }
        return (rotation * 90 + root.rotation.toInt()) % 360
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

    private inner class TiltReticle : View(this@MainActivity) {
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        private var input: TiltInput? = null

        init {
            id = R.id.tilt_indicator
            contentDescription = getString(R.string.tilt_indicator)
        }

        fun update(input: TiltInput?) {
            this.input = input
            postInvalidateOnAnimation()
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val x = width * 0.5f
            val y = height * 0.5f
            val radius = minOf(width, height) * 0.38f
            paint.color = SECONDARY_COLOR
            paint.strokeWidth = dp(1).toFloat()
            paint.style = Paint.Style.STROKE
            canvas.drawCircle(x, y, radius, paint)
            canvas.drawLine(x - radius, y, x + radius, y, paint)
            canvas.drawLine(x, y - radius, x, y + radius, paint)
            val tilt = input ?: return
            paint.color = ACCENT_COLOR
            paint.style = Paint.Style.FILL
            canvas.drawCircle(
                x + radius * (tilt.steering / 32768f),
                y - radius * (tilt.pitch / 32768f),
                dp(5).toFloat(),
                paint,
            )
        }
    }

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

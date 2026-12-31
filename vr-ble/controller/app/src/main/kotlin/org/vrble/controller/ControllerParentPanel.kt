package org.vrble.controller

import android.content.Context
import android.graphics.Typeface
import android.view.Gravity
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.TextView
import org.vrble.protocol.WireProtocol.CAR
import org.vrble.protocol.WireProtocol.FlightMode
import org.vrble.protocol.WireProtocol.HostCommandCode
import org.vrble.protocol.WireProtocol.HostPhase
import org.vrble.protocol.WireProtocol.HostState
import org.vrble.protocol.WireProtocol.MAX_IPD_MM
import org.vrble.protocol.WireProtocol.MIN_IPD_MM

internal class ControllerParentPanel(
    context: Context,
    private val onCommand: (HostCommandCode, Int) -> Unit,
    onReturnToSelection: () -> Unit,
) : ScrollView(context) {
    private var hostState: HostState? = null
    private var controlIntervalMs: Long? = null
    private var adjustingIpd = false

    private val phase = TextView(context).apply {
        id = R.id.parent_phase
        textSize = 21f
        setTypeface(null, Typeface.BOLD)
        accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        setText(R.string.parent_waiting_for_state)
    }
    private val packetInterval = TextView(context).apply {
        id = R.id.parent_packet_interval
        gravity = Gravity.END
        textSize = 14f
        setText(R.string.parent_packet_interval_unavailable)
    }
    private val start = action(R.string.parent_start, R.id.parent_start, HostCommandCode.START)
    private val center = action(R.string.center_view, R.id.center_view, HostCommandCode.CENTER)
    private val pause = action(R.string.parent_pause, R.id.toggle_pause, HostCommandCode.SET_PAUSE) {
        if (hostState?.phase == HostPhase.PAUSE) 0 else 1
    }
    private val displayModes = choices(
        HostCommandCode.SET_SINGLE_VIEW,
        listOf(R.string.parent_stereo_vr, R.string.parent_single_view_choice),
        ::displayIndex,
    ).apply { visibility = View.GONE }
    private val ipdLabel = TextView(context).apply {
        textSize = 16f
        labelFor = R.id.parent_ipd
        setText(R.string.parent_ipd)
    }
    private val ipd = SeekBar(context).apply {
        id = R.id.parent_ipd
        min = MIN_IPD_MM
        max = MAX_IPD_MM
        minimumHeight = dp(48)
        isEnabled = false
        setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onStartTrackingTouch(seekBar: SeekBar) {
                adjustingIpd = true
            }

            override fun onProgressChanged(seekBar: SeekBar, progress: Int, fromUser: Boolean) {
                if (!fromUser || !seekBar.isEnabled) return
                ipdLabel.text = context.getString(R.string.parent_ipd_value, progress)
                onCommand(HostCommandCode.SET_IPD, progress)
            }

            override fun onStopTrackingTouch(seekBar: SeekBar) {
                adjustingIpd = false
                showHostIpd(seekBar)
            }
        })
    }
    private val lenses = choices(
        HostCommandCode.SET_DISTORTION,
        listOf(R.string.parent_lens_none, R.string.parent_lens_light, R.string.parent_lens_standard),
    ) { it.distortion }
    private val optics = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        addView(ipdLabel, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(12) })
        addView(ipd, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        section(this, R.string.parent_lens_distortion, lenses)
    }
    private val craft = choices(
        HostCommandCode.SET_SUBJECT,
        listOf(R.string.parent_biplane, R.string.parent_seagull, R.string.parent_pigeon, R.string.parent_eagle, R.string.parent_car),
    ) { it.subject }
    private val modes = choices(
        HostCommandCode.SET_MODE,
        listOf(R.string.parent_sightseeing, R.string.parent_head_steering, R.string.parent_remote),
    ) { it.mode.wireValue }
    private val returnToSelection = Button(context).apply {
        id = R.id.parent_return_to_selection
        setText(R.string.parent_hold_to_return)
        contentDescription = text
        isAllCaps = false
        minimumHeight = dp(48)
        isEnabled = false
        isClickable = false
        isFocusable = true
        setOnLongClickListener {
            if (isEnabled) {
                onReturnToSelection()
                true
            } else {
                false
            }
        }
    }

    init {
        id = R.id.parent_panel
        isFillViewport = true
        val settings = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 0, dp(8), dp(8))
        }
        val summary = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }
        summary.addView(phase, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
        summary.addView(packetInterval, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f).apply { marginStart = dp(8) })
        settings.addView(summary, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))

        val actions = LinearLayout(context)
        for (button in listOf(start, center, pause)) {
            actions.addView(button, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
        }
        settings.addView(actions, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(8) })
        settings.addView(displayModes, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        settings.addView(optics, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        section(settings, R.string.parent_craft, craft)
        section(settings, R.string.parent_flight_mode, modes)
        settings.addView(returnToSelection, LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply {
            topMargin = dp(12)
            gravity = Gravity.END
        })
        addView(settings, FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
    }

    fun update(state: HostState?, controlIntervalMs: Long?) {
        if (this.controlIntervalMs != controlIntervalMs) {
            this.controlIntervalMs = controlIntervalMs
            packetInterval.text = if (controlIntervalMs == null) {
                context.getText(R.string.parent_packet_interval_unavailable)
            } else {
                context.getString(R.string.parent_packet_interval, controlIntervalMs)
            }
        }
        val previous = hostState
        hostState = state
        if (state == previous) return

        val hostPhase = state?.phase
        val singleView = state?.singleView == true
        displayModes.visibility = if (state?.canSetDisplay == true) View.VISIBLE else View.GONE
        checkChoice(displayModes, state?.let(::displayIndex))
        if (state?.singleView != previous?.singleView) {
            optics.visibility = if (singleView) View.GONE else View.VISIBLE
            modes.getChildAt(FlightMode.HEAD_STEERING.wireValue).visibility = optics.visibility
        }
        if (hostPhase != previous?.phase || state?.countdown != previous?.countdown ||
            state?.subject != previous?.subject || state?.singleView != previous?.singleView
        ) {
            val description = when (hostPhase) {
                null -> context.getText(R.string.parent_waiting_for_state)
                HostPhase.GARAGE -> context.getText(R.string.parent_phase_garage)
                HostPhase.SELECTION -> context.getText(
                    if (singleView) R.string.parent_single_selection else R.string.parent_phase_selection,
                )
                HostPhase.COUNTDOWN -> context.getString(R.string.parent_phase_countdown, state.countdown)
                HostPhase.FLIGHT -> context.getText(
                    if (state.subject == CAR) R.string.parent_phase_drive else R.string.parent_phase_flight,
                )
                HostPhase.PAUSE -> context.getText(R.string.parent_phase_pause)
            }
            phase.text = if (singleView) context.getString(R.string.parent_single_view, description) else description
        }
        val inFlight = when (hostPhase) {
            HostPhase.COUNTDOWN, HostPhase.FLIGHT, HostPhase.PAUSE -> true
            HostPhase.GARAGE, HostPhase.SELECTION, null -> false
        }
        start.isEnabled = hostPhase == HostPhase.SELECTION
        center.isEnabled = inFlight
        pause.isEnabled = inFlight
        pause.setText(if (hostPhase == HostPhase.PAUSE) R.string.parent_continue else R.string.parent_pause)
        returnToSelection.isEnabled = inFlight

        ipd.isEnabled = state != null && !singleView
        if (!adjustingIpd || state == null) {
            showHostIpd(ipd)
        }
        checkChoice(lenses, state?.distortion)
        checkChoice(craft, state?.subject)
        checkChoice(modes, state?.mode?.wireValue)
    }

    private fun displayIndex(state: HostState): Int = if (state.singleView) 1 else 0

    private fun showHostIpd(slider: SeekBar) {
        val millimeters = hostState?.ipdMm
        if (millimeters == null) {
            ipdLabel.setText(R.string.parent_ipd)
        } else {
            slider.progress = millimeters
            ipdLabel.text = context.getString(R.string.parent_ipd_value, millimeters)
        }
    }

    private fun action(label: Int, viewId: Int, command: HostCommandCode, parameter: () -> Int = { 0 }): Button =
        Button(context).apply {
            id = viewId
            setText(label)
            isAllCaps = false
            minimumHeight = dp(48)
            isEnabled = false
            setOnClickListener { if (isEnabled) onCommand(command, parameter()) }
        }

    private fun choices(command: HostCommandCode, labels: List<Int>, selected: (HostState) -> Int): RadioGroup =
        RadioGroup(context).apply group@{
            orientation = LinearLayout.HORIZONTAL
            for ((index, label) in labels.withIndex()) {
                addView(RadioButton(context).apply {
                    id = View.generateViewId()
                    setText(label)
                    minimumHeight = dp(48)
                    isEnabled = false
                    setOnClickListener {
                        if (!isEnabled) return@setOnClickListener
                        checkChoice(this@group, hostState?.let(selected))
                        onCommand(command, index)
                    }
                }, RadioGroup.LayoutParams(0, WRAP_CONTENT, 1f))
            }
        }

    private fun checkChoice(group: RadioGroup, selected: Int?) {
        group.check(selected?.let { group.getChildAt(it)?.id } ?: View.NO_ID)
        val state = hostState
        for (index in 0 until group.childCount) {
            group.getChildAt(index).isEnabled = when {
                state == null -> false
                group === modes -> state.subject != CAR
                group === craft && state.phase != HostPhase.SELECTION -> state.subject != CAR && index != CAR
                else -> true
            }
        }
    }

    private fun section(settings: LinearLayout, label: Int, group: RadioGroup) {
        settings.addView(TextView(context).apply {
            setText(label)
            textSize = 16f
        }, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = dp(8) })
        settings.addView(group, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density + 0.5f).toInt()
}

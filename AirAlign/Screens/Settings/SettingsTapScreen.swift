// F5: strike your own rhythm. The saved rhythm is the alert.

import SwiftUI

struct SettingsTapScreen: View {
    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language
    @Environment(\.dismiss) private var dismiss

    /// What is on screen until Save.
    @State private var recorder = SettingsTapRecorder(showing: .twoTaps)
    @State private var sound = AlertSound.drop
    /// Counts waves, so each strike animates anew.
    @State private var waves = 0
    /// The tap lit while trying.
    @State private var litTap: Int?
    @State private var playback: Task<Void, Never>?
    @State private var isLoaded = false

    private var settings: AppSettings { services.settings }

    var body: some View {
        DuoSplit {
            ViewThatFits(in: .vertical) {
                content(padHeight: nil)
                // Large text: everything scrolls and the circle shrinks, leaving margins
                // to scroll from.
                ScrollView { content(padHeight: 250) }
            }
        } primary: { arrangement in
            pane {
                intro
                if arrangement == .stacked {
                    taps
                    soundChoice
                        .padding(.top, 14)
                    presets
                        .padding(.top, 12)
                } else {
                    soundChoice
                        .padding(.top, 14)
                    presets
                        .padding(.top, 12)
                    actions
                        .padding(.top, 14)
                }
            }
        } secondary: { arrangement in
            // The circle is struck where the hand rests: below on the table, else aside.
            pane {
                pad
                    .frame(minHeight: 200, maxHeight: .infinity)
                if arrangement == .stacked {
                    actions
                        .padding(.top, 8)
                } else {
                    taps
                }
            }
        }
        .settingsChrome(title: "")
        .onAppear {
            guard !isLoaded else { return }
            isLoaded = true
            recorder.load(settings.rhythm)
            sound = settings.sound
        }
        .onDisappear(perform: stopPlayback)
    }

    private func content(padHeight: CGFloat?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            intro
            pad
                .frame(minHeight: padHeight ?? 230, idealHeight: padHeight ?? 230, maxHeight: padHeight ?? .infinity)
                .frame(maxWidth: .infinity)
            taps
            soundChoice
                .padding(.top, 14)
            presets
                .padding(.top, 12)
            actions
                .padding(.top, 14)
        }
        .padding(.horizontal, AppMetrics.margin)
        .padding(.bottom, 12)
    }

    /// Half of a split screen. It scrolls only when its content does not fit.
    private func pane(@ViewBuilder content: () -> some View) -> some View {
        let column = VStack(alignment: .leading, spacing: 0, content: content)
            .padding(.horizontal, AppMetrics.margin)
            .padding(.bottom, 12)
        return ViewThatFits(in: .vertical) {
            column
            ScrollView { column }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder private var intro: some View {
        Text("Tap your rhythm")
            .appFont(.title)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        Text("Tap the circle with any rhythm you like. You will feel it on your iPhone and hear it in your AirPods.")
            .appFont(.sentence)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
    }

    /// The strikes so far.
    @ViewBuilder private var taps: some View {
        SettingsRhythmTimeline(offsets: recorder.offsets, litTap: litTap)
        Text(verbatim: count)
            .appFont(.caption)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
            .accessibilityIdentifier("settings.tap.count")
    }

    // MARK: The circle

    private var pad: some View {
        GeometryReader { proxy in
            // The rings reach 22 points past the circle, plus room around them.
            let side = max(0, min(300, min(proxy.size.width - 44, proxy.size.height - 68)))
            SettingsStrikePad(side: side, waves: waves)
                .overlay {
                    SettingsStrikeSurface(onStrike: strike)
                        .accessibilityHidden(true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(language.string("Tap area"))
                .accessibilityHint(language.string("Tap your rhythm here, or choose a ready-made one below."))
                .accessibilityAddTraits([.isButton, .allowsDirectInteraction])
                .accessibilityAction { strike(at: ProcessInfo.processInfo.systemUptime) }
                .accessibilityIdentifier("settings.tap.pad")
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }

    private var count: String {
        let taps = recorder.offsets.count
        return taps == 1
            ? language.string("1 tap of 6, within 2.5 seconds at most")
            : language.string("\(taps) taps of 6, within 2.5 seconds at most")
    }

    // MARK: Choices

    @ViewBuilder private var soundChoice: some View {
        if settings.soundOn {
            SettingsSegmented(
                options: AlertSound.allCases,
                selection: sound,
                title: { language.string($0.titleKey) },
                identifier: { "settings.tap.sound.\($0.rawValue)" }
            ) { choice in
                stopPlayback()
                sound = choice
                services.alertPlayer.playStrike(sound: choice)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(language.string("Sound"))
        } else {
            Text("Sound is off, so you will only feel it.")
                .appFont(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var presets: some View {
        ButtonRow {
            ForEach(AlertRhythm.Preset.allCases) { preset in
                let isSelected = recorder.rhythm == preset.rhythm
                Button {
                    recorder.load(preset.rhythm)
                    tryRhythm()
                } label: {
                    Text(verbatim: language.string(preset.titleKey))
                        .appFont(.label)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(AppColor.onGround.opacity(0.12), in: .capsule)
                        .overlay {
                            if isSelected {
                                Capsule().strokeBorder(AppColor.ref, lineWidth: 2)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(SettingsPressStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("settings.tap.preset.\(preset.rawValue)")
            }
        }
    }

    private var actions: some View {
        ButtonRow {
            AppButton("Try", kind: .secondary, action: tryRhythm)
                .accessibilityIdentifier("settings.tap.try")
            AppButton("Save", action: save)
                .accessibilityIdentifier("settings.tap.save")
        }
    }

    // MARK: Actions

    private func strike(at time: TimeInterval) {
        stopPlayback()
        recorder.strike(at: time)
        services.haptics.rhythmStrike()
        if settings.soundOn {
            services.alertPlayer.playStrike(sound: sound)
        }
        waves += 1
    }

    /// Plays the rhythm as the alert would.
    private func tryRhythm() {
        stopPlayback()
        let rhythm = recorder.rhythm
        let vibrationOn = settings.vibrationOn
        services.alertPlayer.play(rhythm: rhythm, sound: settings.soundOn ? sound : nil, vibrate: vibrationOn)
        playback = Task {
            var elapsed: TimeInterval = 0
            for (index, offset) in rhythm.offsets.enumerated() {
                try? await Task.sleep(for: .seconds(offset - elapsed))
                guard !Task.isCancelled else { return }
                elapsed = offset
                litTap = index
                waves += 1
                // On this screen the taps are felt even with vibration off.
                if !vibrationOn { services.haptics.rhythmStrike() }
            }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            litTap = nil
        }
    }

    private func stopPlayback() {
        guard playback != nil else { return }
        playback?.cancel()
        playback = nil
        litTap = nil
        services.alertPlayer.stop()
    }

    private func save() {
        stopPlayback()
        services.updateSettings {
            $0.rhythm = recorder.rhythm
            $0.sound = sound
        }
        dismiss()
    }
}

/// The big yellow circle. Each wave flashes it and sends out a ring.
private struct SettingsStrikePad: View {
    let side: CGFloat
    let waves: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The animator's closures may not read the view.
        let dip = reduceMotion ? 0.0 : 0.03
        ZStack {
            Circle()
                .fill(AppColor.ref.opacity(0.16))
                .frame(width: side + 44, height: side + 44)
            Circle()
                .fill(AppColor.ref.opacity(0.35))
                .frame(width: side + 20, height: side + 20)
            if !reduceMotion {
                Circle()
                    .stroke(AppColor.ref, lineWidth: 4)
                    .frame(width: side, height: side)
                    .keyframeAnimator(initialValue: 1.0, trigger: waves) { wave, progress in
                        wave
                            .scaleEffect(1 + 0.22 * progress)
                            .opacity(1 - progress)
                    } keyframes: { _ in
                        MoveKeyframe(0)
                        CubicKeyframe(1, duration: 0.45)
                    }
            }
            Circle()
                .fill(AppColor.ref)
                .frame(width: side, height: side)
                .keyframeAnimator(initialValue: 0.0, trigger: waves) { circle, flash in
                    circle
                        .overlay(Circle().fill(.white.opacity(flash)))
                        .scaleEffect(1 - dip * flash)
                } keyframes: { _ in
                    MoveKeyframe(1)
                    LinearKeyframe(0, duration: 0.18)
                }
            Text("Tap")
                .appFont(.numeral)
                .foregroundStyle(AppColor.tagInk)
        }
    }
}

/// The taps as dots on a line 2.5 seconds long.
private struct SettingsRhythmTimeline: View {
    let offsets: [TimeInterval]
    let litTap: Int?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottomLeading) {
                Rectangle()
                    .fill(AppColor.onGround.opacity(0.5))
                    .frame(height: 2)
                ForEach(Array(offsets.enumerated()), id: \.offset) { index, offset in
                    Circle()
                        .fill(index == litTap ? AppColor.onGround : AppColor.ref)
                        .frame(width: 14, height: 14)
                        .scaleEffect(index == litTap ? 1.4 : 1)
                        .offset(x: (proxy.size.width - 14) * offset / AlertRhythm.maximumDuration, y: 6)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 20)
        .accessibilityHidden(true)
    }
}

#Preview {
    NavigationStack { SettingsTapScreen() }.appServices(.preview)
}

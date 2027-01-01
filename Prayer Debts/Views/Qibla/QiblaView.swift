import SwiftUI

struct QiblaView: View {
    @Environment(\.themeColors) private var colors
    @Environment(\.dismiss) private var dismiss
    @State private var compass = QiblaCompass()

    var body: some View {
        NavigationStack {
            ZStack {
                WarmBackground()
                QiblaContentView(reading: compass.reading)
            }
            .navigationTitle("Qibla")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.backward")
                            .foregroundStyle(colors.primaryText)
                    }
                    .accessibilityLabel("Back")
                }
            }
        }
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
    }
}

/// Everything the Qibla screen shows for a given reading, without touching any sensors.
struct QiblaContentView: View {
    @Environment(\.themeColors) private var colors
    @Environment(\.openURL) private var openURL
    let reading: QiblaCompass.Reading

    private var isAligned: Bool {
        if case .live(_, _, _, true) = reading { true } else { false }
    }

    var body: some View {
        Group {
            switch reading {
            case .locating:
                VStack(spacing: 16) {
                    ProgressView()
                        .tint(colors.accent)
                    hint("Finding your location…")
                }
            case .denied:
                denied
            case let .bearingOnly(bearing, hasCompass):
                VStack(spacing: 56) {
                    QiblaDialView(bearing: bearing, heading: nil, isAligned: false) {
                        centerText(degrees: bearing, label: "clockwise from north")
                    }
                    if hasCompass {
                        hint("Move your phone in a figure eight to calibrate the compass")
                    } else {
                        hint("This device has no compass. Find north, then turn clockwise by this angle.")
                    }
                }
            case let .live(bearing, heading, needsCalibration, isAligned):
                VStack(spacing: 56) {
                    QiblaDialView(bearing: bearing, heading: heading, isAligned: isAligned) {
                        liveCenter(offset: Qibla.signedAngle(bearing - heading), isAligned: isAligned)
                    }
                    if needsCalibration {
                        hint("Move your phone in a figure eight to calibrate the compass")
                    } else {
                        hint("Hold your phone flat, away from metal and magnets")
                    }
                }
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: isAligned) { _, aligned in aligned }
    }

    @ViewBuilder
    private func liveCenter(offset: Double, isAligned: Bool) -> some View {
        if isAligned {
            VStack(spacing: 10) {
                Image(systemName: "checkmark")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(colors.accentGradient)
                    .accessibilityHidden(true)
                Text("You're facing the Qibla")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(colors.primaryText)
                    .multilineTextAlignment(.center)
            }
        } else {
            centerText(degrees: abs(offset), label: offset >= 0 ? "Turn right" : "Turn left")
        }
    }

    private func centerText(degrees: Double, label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: "\(Int(degrees.rounded()).formatted())°")
                .font(.system(size: 60, weight: .light))
                .monospacedDigit()
                .foregroundStyle(colors.accentGradient)
            Text(label)
                .font(.system(size: 15))
                .foregroundStyle(colors.secondaryText)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }

    private func hint(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 15))
            .foregroundStyle(colors.secondaryText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var denied: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text("Location access is off")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(colors.primaryText)
                hint("Your location is needed to find the direction of the Qibla. It never leaves your device.")
            }
            WarmButton(title: "Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
        }
    }
}

#Preview("Turn") {
    ZStack {
        WarmBackground()
        QiblaContentView(reading: .live(bearing: 119, heading: 50, needsCalibration: false, isAligned: false))
    }
    .withAppTheme()
}

#Preview("Aligned") {
    ZStack {
        WarmBackground()
        QiblaContentView(reading: .live(bearing: 119, heading: 118, needsCalibration: false, isAligned: true))
    }
    .withAppTheme()
}

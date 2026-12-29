//
//  ColorAnimationPreview.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 15.03.2025.
//
//  Description:
//  A preview component for demonstrating color animations and transitions.
//
//  Features:
//  - Real-time color interpolation preview
//  - Multiple interpolation modes (RGB, HSL, LAB)
//  - Customizable animation duration and easing
//  - Performance metrics and timer sampling
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// A preview component for demonstrating color animations and transitions
public struct ColorAnimationPreview: View {
    /// Creates the interactive preview with its default configuration.
    public init() {
        self.init(monitor: AnimationPerformanceMonitor())
    }

    // MARK: - State Properties

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    @State private var colors = ColorAnimationColors()
    @State private var animationDuration: Double = 1.0
    @State private var isAnimating = false
    @State private var selectedInterpolation: ColorInterpolation = .rgb
    @State private var showPerformanceMetrics = false
    @StateObject private var monitor: AnimationPerformanceMonitor

    init(monitor: @autoclosure @escaping () -> AnimationPerformanceMonitor) {
        _monitor = StateObject(wrappedValue: monitor())
    }

    // MARK: - Constants

    private enum ColorInterpolation: String, CaseIterable {
        case rgb = "RGB"
        case hsl = "HSL"
        case lab = "LAB"

        var description: String {
            switch self {
            case .rgb: return "Animate to the original RGB color"
            case .hsl: return "Animate to an HSL reconstruction of the end color"
            case .lab: return "Animate to a LAB reconstruction of the end color"
            }
        }
    }

    // MARK: - Body

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header
                Text("Color Animation")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                // Color Selection
                colorSelectionSection

                // Animation Preview
                animationPreviewSection

                // Animation Controls
                controlsSection

                // Timer Metrics
                if showPerformanceMetrics {
                    performanceSection
                }
            }
            .padding()
        }
        .onAppear {
            let animationState = $isAnimating
            monitor.start { animationState.wrappedValue }
        }
        .onChange(of: reduceMotion) { enabled in
            if enabled { resetAnimation() }
        }
        .onDisappear {
            resetAnimation()
            monitor.stop()
        }
    }

    // MARK: - Sections

    private var colorSelectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Colors")
                .font(.headline)

            // Note: ColorPicker is not supported in Previews, so we're using buttons to randomize the color for demonstration purposes.

            HStack(spacing: 20) {
                VStack(alignment: .leading) {
                    Text("Start Color")
                        .font(.subheadline)
                    Button {
                        randomizeColor(target: .start)
                    } label: {
                        Text("Randomize Start Color")
                            .frame(maxWidth: .infinity)
                            .padding(8)
                            .background(colors.start)
                            .foregroundColor(colors.start.isDarkColor() ? .white : .black)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading) {
                    Text("End Color")
                        .font(.subheadline)
                    Button {
                        randomizeColor(target: .end)
                    } label: {
                        Text("Randomize End Color")
                            .frame(maxWidth: .infinity)
                            .padding(8)
                            .background(colors.end)
                            .foregroundColor(colors.end.isDarkColor() ? .white : .black)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(15)
    }

    private var animationPreviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Preview")
                .font(.headline)

            RoundedRectangle(cornerRadius: 15)
                .fill(colors.current)
                .frame(height: 200)
            Text(colors.current.hexString() ?? "Hex unavailable")
                .font(.system(.title2, design: .monospaced))
                .textSelection(.enabled)
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(15)
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Animation Controls")
                .font(.headline)

            Picker("Destination Color", selection: $selectedInterpolation) {
                ForEach(ColorInterpolation.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(SegmentedPickerStyle())

            Text(selectedInterpolation.description)
                .font(.caption)
                .foregroundColor(.secondary)

            Text("Duration \(String(format: "%.1f", animationDuration)) s")
            Slider(value: $animationDuration, in: 0.1...3.0, step: 0.1) {
                Text("Duration: \(String(format: "%.1f", animationDuration))s")
            }

            if reduceMotion {
                Text("Reduce Motion is on. Repeating animation is paused.").font(.caption)
            }

            Toggle("Show Timer Metrics", isOn: $showPerformanceMetrics)

            Button(action: startAnimation) {
                Label(isAnimating ? "Stop Animation" : "Start Animation",
                      systemImage: isAnimating ? "stop.fill" : "play.fill")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(isAnimating ? Color.red : Color.accentColor)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .disabled(reduceMotion)
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(15)
    }

    private var performanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Timer Metrics")
                .font(.headline)

            HStack {
                VStack(alignment: .leading) {
                    Text("Samples/sec")
                        .font(.subheadline)
                    Text(String(format: "%.1f", monitor.fps))
                        .font(.system(.title, design: .monospaced))
                }

                Spacer()

                VStack(alignment: .leading) {
                    Text("Timer samples")
                        .font(.subheadline)
                    Text("\(monitor.frameCount)")
                        .font(.system(.title, design: .monospaced))
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(15)
    }

    // MARK: - Actions

    private func resetAnimation() {
        isAnimating = false
        colors.current = colors.start
    }

    private func startAnimation() {
        isAnimating.toggle()
        if isAnimating {
            withAnimation(
                Animation
                    .easeInOut(duration: animationDuration)
                    .repeatForever(autoreverses: true)
            ) {
                switch selectedInterpolation {
                case .rgb:
                    // Animate to the original RGB color
                    colors.current = colors.end
                case .hsl:
                    // HSL interpolation for more perceptually pleasing transitions
                    if let endHSL = colors.end.hslComponents() {
                        colors.current = Color(
                            hue: endHSL.hue,
                            saturation: endHSL.saturation,
                            lightness: endHSL.lightness
                        )
                    }
                case .lab:
                    // LAB interpolation for perceptually uniform transitions
                    if let destination = colors.labDestination() {
                        colors.current = destination
                    }
                }
            }
        } else {
            withAnimation(.easeInOut(duration: animationDuration)) {
                colors.current = colors.start
            }
        }
    }

    // MARK: - Helper Methods

    private enum Endpoint { case start, end }

    /// Generates a random color.
    /// Note: This method is used in Previews because ColorPicker is not supported.
    private func randomizeColor(target: Endpoint) {
        let newColor = Color(
            red: Double.random(in: 0...1),
            green: Double.random(in: 0...1),
            blue: Double.random(in: 0...1)
        )

        switch target {
        case .start:
            colors.selectStart(newColor, isAnimating: isAnimating)
        case .end:
            colors.end = newColor
        }
    }
}

// MARK: - Preview

#Preview {
    ColorAnimationPreview()
}

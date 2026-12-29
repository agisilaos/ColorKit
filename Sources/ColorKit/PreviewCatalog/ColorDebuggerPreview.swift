//
//  ColorDebuggerPreview.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 20.03.25.
//
//  Description:
//  Interactive preview for debugging and inspecting colors.
//
//  Features:
//  - Real-time color inspection
//  - Color space visualization
//  - Component analysis
//  - Color comparison tools
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// A preview view for debugging and inspecting colors
public struct ColorDebuggerPreview: View {
    /// Creates the interactive preview with its default configuration.
    public init() {}

    // MARK: - State

    @State private var selectedColor = Color(.sRGB, red: 0, green: 0.4, blue: 1)
    @State private var comparisonColor = Color(.sRGB, red: 1, green: 1, blue: 1)
    @State private var selectedTab = DebuggerTab.inspector

    // MARK: - Properties

    private enum DebuggerTab {
        case inspector
        case spaceAnalysis
        case comparison
    }

    // MARK: - Body

    public var body: some View {
        VStack(spacing: 20) {
            // Tab Selection
            Picker("Debug Mode", selection: $selectedTab) {
                Text("Inspector").tag(DebuggerTab.inspector)
                Text("Color Spaces").tag(DebuggerTab.spaceAnalysis)
                Text("Comparison").tag(DebuggerTab.comparison)
            }
            .pickerStyle(SegmentedPickerStyle())
            .padding(.horizontal)

            // Color Selection
            colorSelectionSection

            // Content based on selected tab
            ScrollView {
                VStack(spacing: 24) {
                    switch selectedTab {
                    case .inspector:
                        ColorInspectorView(color: selectedColor, backgroundColor: comparisonColor)
                            .padding()
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(12)

                    case .spaceAnalysis:
                        ColorSpaceInspectorView(color: selectedColor)
                            .padding()
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(12)

                    case .comparison:
                        comparisonSection
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Color Debugger")
    }

    private var colorSelectionSection: some View {
        VStack {
            ColorPicker("Primary Color", selection: $selectedColor)
            if selectedTab != .spaceAnalysis {
                ColorPicker("Background Color", selection: $comparisonColor)
            }
        }
        .padding(.horizontal)
    }

    private var comparisonSection: some View {
        VStack(spacing: 16) {
            // Color Preview
            HStack(spacing: 0) {
                Rectangle()
                    .fill(selectedColor)
                    .frame(height: 100)

                Rectangle()
                    .fill(comparisonColor)
                    .frame(height: 100)
            }
            .cornerRadius(12)
            .shadow(radius: 2)

            let result = selectedColor.comparisonResult(with: comparisonColor)
            switch result {
            case .available(let difference):
                AvailableColorComparisonView(difference: difference)
                let first = selectedColor.colorSpaceComponents().lab
                let second = comparisonColor.colorSpaceComponents().lab
                let delta = Self.labDifferences(first, second)
                Text("LAB differences relative to L* 100, a* and b* 256")
                    .font(.subheadline)
                HStack {
                    DifferenceBar(value: delta[0], label: "L*")
                    DifferenceBar(value: delta[1], label: "a*")
                    DifferenceBar(value: delta[2], label: "b*")
                }
            case .unavailable:
                if let ratio = selectedColor.contrastResult(with: comparisonColor).ratio {
                    Text("Composited contrast \(String(format: "%.2f", ratio)):1")
                    ContrastBadges(ratio: ratio)
                } else {
                    Text("Contrast unavailable")
                }
                UnavailableColorComparisonView(messages: ColorComparisonPresentation(result: result).issueMessages)
            }
        }
    }

    static func labDifferences(
        _ first: (l: Double, a: Double, b: Double),
        _ second: (l: Double, a: Double, b: Double)
    ) -> [Double] {
        [
            abs(first.l - second.l) / 100,
            abs(first.a - second.a) / 256,
            abs(first.b - second.b) / 256
        ]
    }
}

// MARK: - Preview

#Preview {
    NavigationView {
        ColorDebuggerPreview()
    }
}

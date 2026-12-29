//
//  ColorSpacePreview.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 20.03.25.
//
//  Description:
//  Interactive preview for exploring color spaces and conversions.
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// A preview view for exploring color spaces and conversions
public struct ColorSpacePreview: View {
    /// Creates the interactive preview with its default configuration.
    public init() {}

    // MARK: - State

    @State private var selectedColor = Color(.sRGB, red: 0, green: 0.4, blue: 1)
    @State private var selectedColorSpace = ColorSpace.rgb

    // MARK: - Properties

    private let colorSpaces = ColorSpace.allCases

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Color Preview Section
                colorPreviewSection

                // Color Space Selection
                colorSpaceSelection

                // Color Components
                let components = selectedColor.componentConversionResults()
                colorComponentsSection(components)

                // Color Values
                colorValuesSection(components)
            }
            .padding()
        }
        .navigationTitle("Color Spaces")
    }

    // MARK: - View Components
    private var colorPreviewSection: some View {
        VStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12)
                .fill(selectedColor)
                .frame(height: 100)
                .shadow(radius: 2)
                .accessibilityHidden(true)
            ColorPicker("Select color", selection: $selectedColor)
        }
    }

    private var colorSpaceSelection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Color Space")
                .font(.headline)

            Picker("Color Space", selection: $selectedColorSpace) {
                ForEach(colorSpaces, id: \.self) { space in
                    Text(space.name).tag(space)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
        }
    }

    private func colorComponentsSection(_ components: ColorComponentConversionResults) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Components").font(.headline)
            switch selectedColorSpace {
            case .rgb:
                componentRows(components.srgba) { rgba in
                    ColorComponentRow(label: "Red", value: rgba.red)
                    ColorComponentRow(label: "Green", value: rgba.green)
                    ColorComponentRow(label: "Blue", value: rgba.blue)
                    ColorComponentRow(label: "Alpha", value: rgba.alpha)
                }
            case .hsl:
                componentRows(components.hsl) { hsl in
                    ColorComponentRow.hue(hsl.hue)
                    ColorComponentRow(label: "Saturation", value: hsl.saturation, isPercentage: true)
                    ColorComponentRow(label: "Lightness", value: hsl.lightness, isPercentage: true)
                }
            case .lab:
                componentRows(components.lab) { lab in
                    ColorComponentRow(label: "L*", value: lab.lightness, bounded: false)
                    ColorComponentRow(label: "a*", value: lab.a, bounded: false)
                    ColorComponentRow(label: "b*", value: lab.b, bounded: false)
                }
            case .xyz:
                componentRows(components.xyz) { xyz in
                    ColorComponentRow(label: "X", value: xyz.x, bounded: false)
                    ColorComponentRow(label: "Y", value: xyz.y, bounded: false)
                    ColorComponentRow(label: "Z", value: xyz.z, bounded: false)
                }
            }
        }
    }

    @ViewBuilder
    private func componentRows<Value, Rows: View>(
        _ result: Result<Value, ColorConversionIssue>,
        @ViewBuilder content: (Value) -> Rows
    ) -> some View {
        switch result {
        case .success(let value): content(value)
        case .failure(let issue): Text(ComponentConversionRow.explanation(for: issue))
        }
    }

    private func colorValuesSection(_ components: ColorComponentConversionResults) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Color Values").font(.headline)
            if case .success(let hex) = components.hex {
                CopyableValueRow(label: "HEX", value: hex)
            }
            if case .success(let rgb) = components.srgba {
                CopyableValueRow(label: "RGB", value: String(format: "R: %.2f, G: %.2f, B: %.2f", rgb.red, rgb.green, rgb.blue))
                CopyableValueRow(label: "Alpha", value: String(format: "%.2f", rgb.alpha))
            }
            if case .success(let hsl) = components.hsl {
                CopyableValueRow(label: "HSL", value: String(format: "H: %.0f°, S: %.0f%%, L: %.0f%%", hsl.hue * 360, hsl.saturation * 100, hsl.lightness * 100))
            }
            if case .success(let lab) = components.lab {
                CopyableValueRow(label: "LAB", value: String(format: "L: %.2f, a: %.2f, b: %.2f", lab.lightness, lab.a, lab.b))
            }
            if case .success(let xyz) = components.xyz {
                CopyableValueRow(label: "XYZ", value: String(format: "X: %.2f, Y: %.2f, Z: %.2f", xyz.x, xyz.y, xyz.z))
            }
        }
    }
}

// MARK: - Supporting Types

private enum ColorSpace: String, CaseIterable {
    case rgb = "RGB"
    case hsl = "HSL"
    case lab = "LAB"
    case xyz = "XYZ"

    var name: String { rawValue }
}

// MARK: - Supporting Views

struct ColorComponentRow: View {
    let label: String
    let value: Double
    var suffix: String = ""
    var isPercentage: Bool = false
    var displayScale: Double = 1
    var bounded = true

    static func hue(_ turns: Double) -> Self {
        Self(label: "Hue", value: turns, suffix: "°", displayScale: 360)
    }

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 100, alignment: .leading)

            if bounded && (0...1).contains(value) {
                ProgressView(value: value)
            } else {
                Spacer()
            }

            Text(formattedValue)
                .font(.system(.body, design: .monospaced))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(formattedValue))
    }

    var formattedValue: String {
        if isPercentage {
            return String(format: "%.0f%%", value * 100)
        }
        return String(format: "%.2f%@", value * displayScale, suffix)
    }
}

private struct CopyableValueRow: View {
    let label: String
    let value: String
    @State private var confirmation: UUID?
    private var isCopied: Bool { confirmation != nil }

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 60, alignment: .leading)

            Text(value)
                .font(.system(.body, design: .monospaced))

            Spacer()

            Button(action: copyValue) {
                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    .foregroundColor(isCopied ? .green : .accentColor)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Copy \(label) value"))
            .accessibilityValue(Text(isCopied ? "Copied" : value))
            .onChange(of: value) { _ in confirmation = nil }
        }
        .padding(8)
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(8)
    }

    private func copyValue() {
#if os(iOS)
        UIPasteboard.general.string = value
#elseif os(macOS)
        NSPasteboard.general.clearContents()
        guard NSPasteboard.general.setString(value, forType: .string) else {
            confirmation = nil
            return
        }
#endif

        let token = UUID()
        withAnimation { confirmation = token }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard confirmation == token else { return }
            withAnimation { confirmation = nil }
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationView {
        ColorSpacePreview()
    }
}

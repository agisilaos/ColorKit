//
//  PaletteStudioPreview.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 20.03.2025.
//
//  Description:
//  A preview component for generating and exporting color palettes.
//
//  Features:
//  - Interactive palette generation from seed colors
//  - WCAG compliance options (AA/AAA)
//  - Customizable palette size and options
//  - Export to multiple formats (JSON, CSS, SVG, ASE, PNG)
//  - Clipboard export
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// A preview component for generating, customizing, and exporting color palettes
/// - Note: The preview supports clipboard export. Use PaletteExportView for file and sharing actions.
public struct PaletteStudioPreview: View {
    /// Creates the interactive preview with its default configuration.
    public init() {}

    // MARK: - State Properties

    @State private var seedColor: Color = .blue
    @State private var targetLevel: WCAGContrastLevel = .AA
    @State private var paletteSize: Int = 5
    @State private var includeBlackAndWhite: Bool = true
    @State private var selectedExportFormat: PaletteExportFormat = .json
    @State private var generatedPalette: [Color] = []
    @State private var copyResult: String?
    @State private var generatedFrom: Settings?

    private struct Settings: Equatable {
        let seed: Color
        let level: WCAGContrastLevel
        let count: Int
        let endpoints: Bool
    }

    private var settings: Settings {
        Settings(seed: seedColor, level: targetLevel, count: paletteSize, endpoints: includeBlackAndWhite)
    }

    @State private var paletteName: String = "My Palette"

    // MARK: - Body

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header
                Text("Palette Studio")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                // Color Picker Section
                seedColorSection

                // Generation Options Section
                optionsSection

                // Generated Palette Preview
                palettePreviewSection

                // Export Options Section
                exportSection
            }
            .padding()
        }
    }

    // MARK: - Sections

    private var seedColorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Seed Color")
                .font(.headline)

            ColorPicker("Seed color", selection: $seedColor, supportsOpacity: false)
            Button(action: randomizeColor) {
                Label("Randomize seed", systemImage: "shuffle")
            }

            Button(action: generatePalette) {
                Label("Generate Palette", systemImage: "wand.and.stars")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(seedColor)
                    .foregroundColor(seedColor.isDarkColor() ? .white : .black)
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(15)
    }

    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Generation Options")
                .font(.headline)

            Picker("WCAG Level", selection: $targetLevel) {
                Text("AA").tag(WCAGContrastLevel.AA)
                Text("AAA").tag(WCAGContrastLevel.AAA)
            }
            .pickerStyle(SegmentedPickerStyle())

            Stepper("Palette Size: \(paletteSize)", value: $paletteSize, in: 3...10)

            Toggle("Include Black & White", isOn: $includeBlackAndWhite)
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(15)
    }

    private var palettePreviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Generated Palette")
                .font(.headline)

            if generatedPalette.isEmpty {
                Text("Generate a palette to see the preview")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 100)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(10)
            } else {
                Text("\(generatedPalette.count) colors")
                if generatedFrom != settings {
                    Text("Settings changed. Generate again to update the palette.")
                        .font(.callout)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 15) {
                        ForEach(generatedPalette.indices, id: \.self) { index in
                            VStack {
                                Circle()
                                    .fill(generatedPalette[index])
                                    .frame(width: 60, height: 60)
                                    .overlay(Circle().stroke(Color.secondary, lineWidth: 1))

                                let hexString = generatedPalette[index].hexString() ?? "Hex unavailable"
                                Text(hexString)
                                    .font(.caption)
                            }
                        }
                    }
                    .padding(.vertical)
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(15)
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Export Options")
                .font(.headline)

            TextField("Palette Name", text: $paletteName)
                .textFieldStyle(RoundedBorderTextFieldStyle())

            Picker("Export Format", selection: $selectedExportFormat) {
                ForEach(PaletteExportFormat.allCases) { format in
                    Text(format.rawValue).tag(format)
                }
            }
            .pickerStyle(MenuPickerStyle())

            Button(action: copyToClipboard) {
                Label("Copy palette", systemImage: "doc.on.clipboard")
            }
            .disabled(generatedPalette.isEmpty)
            .onChange(of: selectedExportFormat) { _ in copyResult = nil }
            .onChange(of: paletteName) { _ in copyResult = nil }

            if let copyResult {
                Text(copyResult).font(.callout)
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(15)
    }

    // MARK: - Actions

    private func generatePalette() {
        let configuration = AccessiblePaletteGenerator.Configuration(
            targetLevel: targetLevel,
            paletteSize: paletteSize,
            includeBlackAndWhite: includeBlackAndWhite
        )

        let generator = AccessiblePaletteGenerator(configuration: configuration)
        generatedPalette = generator.generatePalette(from: seedColor)
        generatedFrom = settings
        copyResult = nil
    }

    private func copyToClipboard() {
        let entries = PaletteExporter.createPalette(from: generatedPalette)
        let success = PaletteExporter.copyToClipboard(
            palette: entries,
            format: selectedExportFormat,
            paletteName: paletteName
        )

        copyResult = success ? "Copied to clipboard" : "Failed to copy to clipboard"
    }

    private func randomizeColor() {
        seedColor = Color(
            red: Double.random(in: 0...1),
            green: Double.random(in: 0...1),
            blue: Double.random(in: 0...1)
        )
    }
}

// MARK: - Preview

#Preview {
    PaletteStudioPreview()
}

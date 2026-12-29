//
//  GradientPreview.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 20.03.25.
//
//  Description:
//  Interactive preview for creating and customizing gradients.
//
//  License:
//  MIT License. See LICENSE file for details.
//

import CoreGraphics
import SwiftUI

/// A preview view for creating and customizing gradients
public struct GradientPreview: View {
    /// Creates the interactive preview with its default configuration.
    public init() {}

    // MARK: - State

    private struct Stop: Identifiable {
        let id = UUID()
        var color: Color
    }

    @State private var stops = [Stop(color: .blue), Stop(color: .purple)]
    private var gradientColors: [Color] { stops.map(\.color) }
    @State private var gradientType: GradientType = .linear
    @State private var startPoint: UnitPoint = .leading
    @State private var endPoint: UnitPoint = .trailing
    @State private var showCode = false

    // MARK: - Properties

    private let presetPoints: [UnitPoint] = [
        .topLeading, .top, .topTrailing,
        .leading, .center, .trailing,
        .bottomLeading, .bottom, .bottomTrailing
    ]

    // MARK: - Body

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Preview
                previewSection

                // Gradient Type
                gradientTypeSection

                // Colors
                colorSection

                // Points
                if gradientType == .linear {
                    pointsSection
                }

                // Code Preview
                codePreviewSection
            }
            .padding()
        }
        .navigationTitle("Gradient Generator")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(
                    action: { showCode.toggle() },
                    label: { Label(showCode ? "Hide Code" : "Show Code", systemImage: "doc.plaintext") }
                )
            }
        }
    }

    // MARK: - View Components

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preview")
                .font(.headline)

            Group {
                switch gradientType {
                case .linear:
                    RoundedRectangle(cornerRadius: 12)
                        .fill(LinearGradient(
                            gradient: Gradient(colors: gradientColors),
                            startPoint: startPoint,
                            endPoint: endPoint
                        ))
                case .radial:
                    RoundedRectangle(cornerRadius: 12)
                        .fill(RadialGradient(
                            gradient: Gradient(colors: gradientColors),
                            center: .center,
                            startRadius: 0,
                            endRadius: 200
                        ))
                case .angular:
                    RoundedRectangle(cornerRadius: 12)
                        .fill(AngularGradient(
                            gradient: Gradient(colors: gradientColors),
                            center: .center
                        ))
                }
            }
            .frame(height: 200)
        }
    }

    private var gradientTypeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Gradient Type")
                .font(.headline)

            Picker("Gradient Type", selection: $gradientType) {
                ForEach(GradientType.allCases) { type in
                    Text(type.name).tag(type)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Colors")
                    .font(.headline)

                Spacer()

                Button(action: addColor) {
                    Label("Add Color", systemImage: "plus.circle.fill")
                }
                .disabled(stops.count >= 5)
            }

            ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                HStack {
                    ColorPicker("Color \(index + 1)", selection: binding(for: stop))
                    if stops.count > 2 {
                        Button {
                            guard stops.count > 2 else { return }
                            stops.removeAll { $0.id == stop.id }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundColor(.red)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel(Text("Remove color \(index + 1)"))
                    }
                }
            }
        }
    }

    // An open system picker can send a final write after its row disappears.
    private func binding(for stop: Stop) -> Binding<Color> {
        Binding {
            stops.first { $0.id == stop.id }?.color ?? stop.color
        } set: { color in
            guard let index = stops.firstIndex(where: { $0.id == stop.id }) else { return }
            stops[index].color = color
        }
    }

    private var pointsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Control Points")
                .font(.headline)

            PointGrid(selectedPoint: $startPoint, points: presetPoints, role: "Start")
            PointGrid(selectedPoint: $endPoint, points: presetPoints, role: "End")
        }
    }

    private var codePreviewSection: some View {
        Group {
            if showCode {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Code")
                        .font(.headline)

                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(generateCode())
                            .textSelection(.enabled)
                            .font(.system(.body, design: .monospaced))
                            .padding()
                            .background(Color.secondary.opacity(0.1))
                            .cornerRadius(8)
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func addColor() {
        guard stops.count < 5 else { return }
        stops.append(Stop(color: .gray))
    }

    private func generateCode() -> String {
        GradientCodeGenerator.source(
            colors: gradientColors, type: gradientType, startPoint: startPoint, endPoint: endPoint
        ) ?? "Code is unavailable for these colors."
    }
}

// MARK: - Supporting Types

enum GradientType: String, CaseIterable, Identifiable {
    case linear
    case radial
    case angular

    var id: String { rawValue }

    var name: String {
        switch self {
        case .linear: return "Linear"
        case .radial: return "Radial"
        case .angular: return "Angular"
        }
    }
}

// MARK: - Supporting Views

private struct PointGrid: View {
    @Binding var selectedPoint: UnitPoint
    let points: [UnitPoint]
    let role: String

    var body: some View {
        Text("\(role) Point").font(.subheadline)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
            ForEach(points, id: \.self) { point in
                Button(
                    action: { selectedPoint = point },
                    label: {
                        Circle()
                            .fill(selectedPoint == point ? Color.accentColor : Color.secondary.opacity(0.2))
                            .frame(width: 28, height: 28)
                            .overlay(Group {
                                if selectedPoint == point {
                                    Image(systemName: "checkmark").foregroundColor(.white)
                                }
                            })
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                )
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(role) point, x \(point.x), y \(point.y)"))
                .accessibilityAddTraits(selectedPoint == point ? .isSelected : [])
            }
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationView {
        GradientPreview()
    }
}

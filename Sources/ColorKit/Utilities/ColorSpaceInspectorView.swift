//
//  ColorSpaceInspectorView.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 25.03.25.
//
//  Description:
//  A view that displays detailed color information in multiple color spaces.
//
//  Features:
//  - Displays color components in RGB, HSL, HSB, CMYK, LAB, and XYZ color spaces
//  - Provides a preview of the color in a color picker
//  - Allows for easy color component inspection
//
//  License:
//  MIT License. See LICENSE file for details.

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// A view that displays detailed color information in multiple color spaces
public struct ColorSpaceInspectorView: View {
    private let color: Color
    private let hex: String?
    private let rows: [ComponentConversionRow]

    public init(color: Color) {
        self.color = color
        let components = color.componentConversionResults()
        self.hex = try? components.hex.get()
        self.rows = ComponentConversionRow.rows(for: components, includeHex: false)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            colorPreview
            Divider()
            colorComponentsScrollView
        }
        .padding()
        .background(Color.inspectorBackground)
        .cornerRadius(12)
        .shadow(radius: 2)
    }

    private var colorPreview: some View {
        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 8)
                .fill(color)
                .frame(width: 60, height: 60)
                .shadow(radius: 2)

            VStack(alignment: .leading) {
                Text("Color Space Inspector")
                    .font(.headline)

                Text(hex ?? "Hex unavailable")
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
            }
        }
    }

    private var colorComponentsScrollView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.title).font(.headline)
                        Text(row.units).font(.caption).foregroundColor(.secondary)
                        Text(row.detail)
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Presentation only: failures never enter the numeric formatter.
struct ComponentConversionRow: Identifiable {
    let title: String
    let units: String
    let detail: String
    let isAvailable: Bool
    var id: String { title }

    init<Value>(_ title: String, units: String, result: Result<Value, ColorConversionIssue>, format: (Value) -> String) {
        self.title = title
        self.units = units
        switch result {
        case .success(let value):
            detail = format(value)
            isAvailable = true
        case .failure(let issue):
            detail = Self.explanation(for: issue)
            isAvailable = false
        }
    }

    static func rows(for result: ColorComponentConversionResults, includeHex: Bool = true) -> [Self] {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 3
        func number(_ value: Double) -> String {
            formatter.string(from: NSNumber(value: value)) ?? String(value)
        }
        var rows = [
            Self("sRGBA", units: "Extended sRGB fractions; alpha 0–1", result: result.srgba) {
                "Red \(number($0.red)), green \(number($0.green)), blue \(number($0.blue)), alpha \(number($0.alpha))"
            },
            Self("HSL", units: "Hue in degrees; saturation and lightness 0–100%", result: result.hsl) {
                "Hue \(number($0.hue * 360))°, saturation \(number($0.saturation * 100))%, lightness \(number($0.lightness * 100))%"
            },
            Self("HSB", units: "Hue in degrees; saturation and brightness 0–100%", result: result.hsb) {
                "Hue \(number($0.hue * 360))°, saturation \(number($0.saturation * 100))%, brightness \(number($0.brightness * 100))%"
            },
            Self("CMYK", units: "Algebraic components shown as 0–100%", result: result.cmyk) {
                "Cyan \(number($0.cyan * 100))%, magenta \(number($0.magenta * 100))%, yellow \(number($0.yellow * 100))%, black \(number($0.key * 100))%"
            },
            Self("XYZ", units: "D65 reference white Y = 100; unbounded", result: result.xyz) {
                "X \(number($0.x)), Y \(number($0.y)), Z \(number($0.z))"
            },
            Self("LAB", units: "CIE L*a*b*, D65; extended values are unbounded", result: result.lab) {
                "L* \(number($0.lightness)), a* \(number($0.a)), b* \(number($0.b))"
            }
        ]
        if includeHex {
            rows.append(Self("Hex", units: "sRGB #RRGGBBAA; rounded 8-bit channels", result: result.hex) { $0 })
        }
        return rows
    }

    static func explanation(for issue: ColorConversionIssue) -> String {
        switch issue {
        case .unresolvedInput:
            return "No fixed components. Named or dynamic colors may need explicit appearance resolution."
        case .unsupportedColorModel:
            return "The source needs an RGB or grayscale color space."
        case .invalidComponents:
            return "Components must be finite and alpha must be between 0 and 1."
        case .colorSpaceConversionFailed:
            return "The platform could not convert this input to extended sRGB."
        case .outOfSRGBGamut:
            return "Outside sRGB: this representation would require clipping."
        case .nonfiniteResult:
            return "This conversion could not produce finite coordinates."
        }
    }
}

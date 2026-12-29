//
//  ColorDifference.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 12.03.25.
//
//  Description:
//  Provides utilities for comparing colors across different color spaces and metrics.
//
//  Features:
//  - RGB component differences
//  - HSL component differences
//  - Perceptual color difference (CIEDE2000)
//  - WCAG contrast ratio
//  - WCAG compliance level checking
//
//  License:
//  MIT License. See LICENSE file for details.
//

import fenv_h
import SwiftUI

/// The calculation represented by ``ColorDifference/perceptualDifference``.
public enum PerceptualDifferenceMetric: Sendable, Equatable {
    /// CIEDE2000 over D65 LAB values with `kL`, `kC`, and `kH` set to one.
    case ciede2000
    /// ColorKit's deprecated normalized Euclidean RGB calculation.
    ///
    /// Only the deprecated `Color.compare(with:)` compatibility adapter produces this metric.
    case legacyRGBDistance
}

extension PerceptualDifferenceMetric {
    var displayLabel: String {
        switch self {
        case .ciede2000:
            "CIEDE2000 Difference (ΔE00)"
        case .legacyRGBDistance:
            "Legacy RGB Distance"
        }
    }
}

/// A reason that one input cannot participate in an authoritative color comparison.
public enum ColorComparisonInputIssue: Sendable, Equatable {
    /// The color cannot be resolved to fixed, finite components.
    case unresolved
    /// The color is not opaque and no backing color was supplied for compositing.
    case translucent
    /// The resolved color lies outside the standard sRGB gamut and was not clamped.
    case outOfSRGBGamut
}

/// The independently diagnosed issues for both inputs to a color comparison.
public struct ColorComparisonIssues: Sendable {
    /// Issues for the color that received `comparisonResult(with:)`.
    public let firstColor: [ColorComparisonInputIssue]
    /// Issues for the color passed to `comparisonResult(with:)`.
    public let secondColor: [ColorComparisonInputIssue]
}

/// The result of an atomic comparison between two colors.
public enum ColorComparisonResult: Sendable {
    /// Every advertised comparison metric is available.
    case available(ColorDifference)
    /// No comparison metrics are available; the associated value explains why.
    case unavailable(ColorComparisonIssues)
}

/// A complete set of component, perceptual, contrast, and WCAG measurements for two colors.
///
/// Instances returned by `Color.comparisonResult(with:)` describe fixed, opaque,
/// in-gamut sRGB inputs. RGB and HSL values are component-coordinate differences;
/// only ``perceptualDifference`` with ``PerceptualDifferenceMetric/ciede2000`` is a
/// perceptual color-difference measurement.
public struct ColorDifference: Sendable {
    /// Absolute differences between normalized nonlinear sRGB components.
    public let rgbDifference: (red: Double, green: Double, blue: Double)
    /// Absolute HSL coordinate differences in degrees and percentage points.
    ///
    /// Achromatic colors use a canonical hue coordinate of zero.
    public let hslDifference: (hue: Double, saturation: Double, lightness: Double)
    /// The difference produced by ``perceptualDifferenceMetric``.
    ///
    /// Authoritative comparison results use CIEDE2000. The deprecated `compare(with:)`
    /// adapter can return the legacy RGB distance when its inputs cannot be compared.
    public let perceptualDifference: Double
    /// The calculation used for ``perceptualDifference``.
    public let perceptualDifferenceMetric: PerceptualDifferenceMetric
    /// The WCAG contrast ratio between the colors.
    public let contrastRatio: Double
    /// WCAG compliance levels that pass for this color pair.
    public let wcagComplianceLevels: [WCAGContrastLevel]

    /// A human-readable description of the color difference.
    public var description: String {
        guard fegetround() == FE_TONEAREST else { return foundationDescription() }

        // Passing levels normally form a prefix in declaration order. Use its
        // length only after verifying the exact list, including order.
        let count = wcagComplianceLevels.count
        guard count < Self.suffixes.count, Self.suffixes[count].levels == wcagComplianceLevels else {
            return foundationDescription()
        }

        let key = DescriptionKey(
            bits: SIMD8(
                rgbDifference.red.bitPattern,
                rgbDifference.green.bitPattern,
                rgbDifference.blue.bitPattern,
                hslDifference.hue.bitPattern,
                hslDifference.saturation.bitPattern,
                hslDifference.lightness.bitPattern,
                perceptualDifference.bitPattern,
                contrastRatio.bitPattern
            ),
            metric: perceptualDifferenceMetric,
            levelCount: count
        )
        if let text = Self.descriptionCache.lookup(matching: { $0 == key }) { return text }
        return cacheDescription(for: key)
    }

    private static let descriptionCache = ColorDescriptionCache<DescriptionKey>()

    // Bitwise comparison preserves signed zero and avoids retaining a caller's array.
    private struct DescriptionKey: Equatable, Sendable {
        let bits: SIMD8<UInt64>
        let metric: PerceptualDifferenceMetric
        let levelCount: Int
    }

    @inline(never)
    private func cacheDescription(for key: DescriptionKey) -> String {
        let text = formattedDescription()
        Self.descriptionCache.store(text, for: key)
        return text
    }

    private func formattedDescription() -> String {
        // The common report fits in 300 bytes. Both strings and numbers are
        // bounds-checked, with an unbounded fallback for longer reports.
        let result = String(unsafeUninitializedCapacity: 300) { buffer in
            var writer = ComponentBuffer(buffer: buffer)
            writeFields(to: &writer, suffix: Self.suffixes[wcagComplianceLevels.count].text)
            return writer.failed ? 0 : writer.offset
        }
        return result.isEmpty ? foundationDescription() : result
    }

    private func foundationDescription() -> String {
        var writer = FoundationText()
        writeFields(to: &writer, suffix: Self.suffix(for: wcagComplianceLevels))
        return writer.text
    }

    private func writeFields<Writer: ComponentWriter>(to writer: inout Writer, suffix: String) {
        writer.field("RGB Difference:\n- Red: ", rgbDifference.red)
        writer.field("\n- Green: ", rgbDifference.green)
        writer.field("\n- Blue: ", rgbDifference.blue)
        writer.field("\n\nHSL Difference:\n- Hue: ", hslDifference.hue)
        writer.field("°\n- Saturation: ", hslDifference.saturation)
        writer.field("%\n- Lightness: ", hslDifference.lightness)
        writer.append("%\n\n")
        writer.append(perceptualDifferenceMetric.displayLabel)
        writer.field(": ", perceptualDifference)
        writer.field("\nContrast Ratio: ", contrastRatio)
        writer.append(suffix)
    }

    private static let suffixes: [(levels: [WCAGContrastLevel], text: String)] = {
        let levels = WCAGContrastLevel.allCases
        return (0...levels.count).map { count in
            let prefix = Array(levels.prefix(count))
            return (prefix, suffix(for: prefix))
        }
    }()

    private static func suffix(for levels: [WCAGContrastLevel]) -> String {
        ":1\nWCAG Compliance: " + levels.map(\.rawValue).joined(separator: ", ")
    }
}

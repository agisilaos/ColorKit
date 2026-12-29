import SwiftUI

// MARK: - Public API

public extension Color {
    /// Compares two fixed, opaque, in-gamut sRGB colors.
    ///
    /// The available result derives every metric from the same resolved color snapshots and
    /// calculates perceptual difference using CIEDE2000. If either input cannot be compared,
    /// the unavailable result reports issues for both inputs without fabricating measurements.
    ///
    /// <!-- swift-example: compare-colors -->
    /// ```swift
    /// let firstColor = Color(white: 0)
    /// let secondColor = Color(white: 1)
    /// let comparison = firstColor.comparisonResult(with: secondColor)
    /// switch comparison {
    /// case .available(let difference):
    ///     print(difference.perceptualDifference)
    /// case .unavailable(let issues):
    ///     print(issues.firstColor, issues.secondColor)
    /// }
    /// ```
    ///
    /// - Parameter other: The second color in the comparison.
    /// - Returns: A complete color difference or the issues that prevent measurement.
    func comparisonResult(with other: Color) -> ColorComparisonResult {
        Self.comparisonResult(first: ResolvedSRGBA.resolve(self), second: ResolvedSRGBA.resolve(other))
    }

    /// Shares comparison validation and calculations with request-local resolved inputs.
    internal static func comparisonResult(first: ResolvedSRGBA?, second: ResolvedSRGBA?) -> ColorComparisonResult {
        guard let first, first.isComparable, let second, second.isComparable else {
            return .unavailable(ColorComparisonIssues(
                firstColor: Self.comparisonIssues(for: first),
                secondColor: Self.comparisonIssues(for: second)
            ))
        }
        return .available(ColorComparisonCalculator.difference(first: first, second: second))
    }

    /// Measures only distance, with the same eligibility as a full comparison.
    internal static func perceptualDistance(first: ResolvedSRGBA?, second: ResolvedSRGBA?) -> Double? {
        guard let first, first.isComparable, let second, second.isComparable else { return nil }
        return ColorComparisonCalculator.perceptualDistance(first: first, second: second)
    }

    internal static func comparisonLAB(_ resolved: ResolvedSRGBA?) -> LABColor? {
        guard let resolved, resolved.isComparable else { return nil }
        return ColorComparisonCalculator.lab(resolved)
    }

    private static func comparisonIssues(for resolved: ResolvedSRGBA?) -> [ColorComparisonInputIssue] {
        guard let resolved else { return [.unresolved] }

        if resolved.isInSRGBGamut { return resolved.alpha == 1 ? [] : [.translucent] }
        return resolved.alpha == 1 ? [.outOfSRGBGamut] : [.translucent, .outOfSRGBGamut]
    }

    /// Retains the legacy comparison call shape, but not its numeric results.
    ///
    /// Comparable colors return the same CIEDE2000 result as ``comparisonResult(with:)``.
    /// When an authoritative comparison is unavailable, this method preserves the legacy
    /// RGB-distance fallback and labels its value as ``PerceptualDifferenceMetric/legacyRGBDistance``.
    /// Use ``comparisonResult(with:)`` to handle failures without fabricated components.
    ///
    /// - Parameter other: The second color in the comparison.
    /// - Returns: A CIEDE2000 difference or an explicitly identified legacy fallback.
    @available(*, deprecated, message: "Use comparisonResult(with:) to handle unavailable colors explicitly.")
    func compare(with other: Color) -> ColorDifference {
        if case let .available(difference) = comparisonResult(with: other) {
            return difference
        }

        return legacyComparison(with: other)
    }

    private func legacyComparison(with other: Color) -> ColorDifference {
        let first = LegacyContrastColor(self)
        let second = LegacyContrastColor(other)
        let firstRGB = first.rgba
        let secondRGB = second.rgba
        let rgbDifference = ColorComparisonCalculator.rgbDifference(
            (firstRGB.red, firstRGB.green, firstRGB.blue), (secondRGB.red, secondRGB.green, secondRGB.blue)
        )

        let firstHSL = first.hsl ?? (hue: 0, saturation: 0, lightness: 0)
        let secondHSL = second.hsl ?? (hue: 0, saturation: 0, lightness: 0)
        let hslDifference = ColorComparisonCalculator.hslDifference(
            (Double(firstHSL.hue), Double(firstHSL.saturation), Double(firstHSL.lightness)),
            (Double(secondHSL.hue), Double(secondHSL.saturation), Double(secondHSL.lightness))
        )

        // Preserve the normalized Euclidean RGB fallback used by ColorKit 2.x.
        let legacyRGBDistance = sqrt(
            pow(rgbDifference.red * 255, 2) +
            pow(rgbDifference.green * 255, 2) +
            pow(rgbDifference.blue * 255, 2)
        ) / sqrt(3)

        let ratio = first.ratio(with: second)

        return ColorDifference(
            rgbDifference: rgbDifference,
            hslDifference: hslDifference,
            perceptualDifference: legacyRGBDistance,
            perceptualDifferenceMetric: .legacyRGBDistance,
            contrastRatio: ratio,
            wcagComplianceLevels: WCAGContrastLevel.passing(at: ratio)
        )
    }
}

// MARK: - Authoritative Calculation

enum ColorComparisonCalculator {
    static func rgbDifference(
        _ first: (red: Double, green: Double, blue: Double),
        _ second: (red: Double, green: Double, blue: Double)
    ) -> (red: Double, green: Double, blue: Double) {
        (abs(first.red - second.red), abs(first.green - second.green), abs(first.blue - second.blue))
    }

    static func hslDifference(
        _ first: (hue: Double, saturation: Double, lightness: Double),
        _ second: (hue: Double, saturation: Double, lightness: Double)
    ) -> (hue: Double, saturation: Double, lightness: Double) {
        let turns = abs(first.hue - second.hue)
        return (
            min(turns, 1 - turns) * 360,
            abs(first.saturation - second.saturation) * 100,
            abs(first.lightness - second.lightness) * 100
        )
    }

    static func difference(first: ResolvedSRGBA, second: ResolvedSRGBA) -> ColorDifference {
        if first.sameRGB(as: second) {
            return ColorDifference(
                rgbDifference: (0, 0, 0),
                hslDifference: (0, 0, 0),
                perceptualDifference: 0,
                perceptualDifferenceMetric: .ciede2000,
                contrastRatio: 1,
                wcagComplianceLevels: []
            )
        }
        let firstRGB = first.rgb
        let secondRGB = second.rgb
        let firstHSL = SRGBColorConversion.hsl(from: firstRGB)
        let secondHSL = SRGBColorConversion.hsl(from: secondRGB)
        let firstLinear = SRGBColorConversion.linearRGB(firstRGB)
        let secondLinear = SRGBColorConversion.linearRGB(secondRGB)
        let contrastRatio = SRGBColorConversion.contrastRatio(
            SRGBColorConversion.luminance(linear: firstLinear),
            SRGBColorConversion.luminance(linear: secondLinear)
        )
        return ColorDifference(
            rgbDifference: rgbDifference(firstRGB, secondRGB),
            hslDifference: hslDifference(firstHSL, secondHSL),
            perceptualDifference: CIEDE2000.difference(between: lab(linear: firstLinear), and: lab(linear: secondLinear)),
            perceptualDifferenceMetric: .ciede2000,
            contrastRatio: contrastRatio,
            wcagComplianceLevels: WCAGContrastLevel.passing(at: contrastRatio)
        )
    }

    static func perceptualDistance(first: ResolvedSRGBA, second: ResolvedSRGBA) -> Double {
        if first.sameRGB(as: second) { return 0 }
        let firstLAB = lab(first)
        let secondLAB = lab(second)
        return CIEDE2000.difference(between: firstLAB, and: secondLAB)
    }

    static func lab(_ snapshot: ResolvedSRGBA) -> LABColor {
        lab(linear: SRGBColorConversion.linearRGB(snapshot.rgb))
    }

    static func lab(linear: SRGBColorConversion.RGB) -> LABColor {
        let xyz = ResolvedSRGBA.xyzFromLinearRGB(linear.red, linear.green, linear.blue)
        let components = SRGBColorConversion.lab(from: xyz)
        return LABColor(lightness: components.l, a: components.a, b: components.b)
    }
}

extension ResolvedSRGBA {
    func sameRGB(as other: Self) -> Bool {
        red == other.red && green == other.green && blue == other.blue
    }

    var isComparable: Bool { alpha == 1 && isInSRGBGamut }
}

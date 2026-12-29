//
//  WCAGColorSuggestions.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 25.03.25.
//
//  Description:
//  Provides advanced color suggestions to achieve WCAG compliance.
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// Suggests foreground colors for a background and a WCAG contrast target.
///
/// Check each candidate against the actual background before using it. A fallback
/// can miss the target, and some inputs cannot be measured.
///
/// Example usage:
/// <!-- swift-example: suggestions -->
/// ```swift
/// let backgroundColor = Color(white: 1)
/// let textColor = Color(white: 0.6)
///
/// // Create suggestions generator
/// let suggestions = WCAGColorSuggestions(
///     baseColor: backgroundColor,
///     targetColor: textColor,
///     targetLevel: .AA
/// )
///
/// let candidates = suggestions.generateSuggestions()
/// let passing = candidates.filter {
///     $0.accessibilityResult(against: backgroundColor, targetLevel: .AA).meetsTarget
/// }
/// if let first = passing.first {
///     print("AA candidate", first)
/// } else {
///     print("No verified candidate")
/// }
/// ```
public struct WCAGColorSuggestions {
    /// Default number of steps to use when adjusting lightness.
    ///
    /// A higher number of steps provides more granular adjustments but may impact performance.
    private static let defaultLightnessSteps = 10

    /// Saturation factor for the directional endpoint attempt.
    ///
    /// The multiplier used to construct the single directional endpoint candidate.
    /// A value of 0.8 uses 80% of the original saturation.
    private static let initialSaturationFactor: CGFloat = 0.8

    /// The base color that will remain unchanged (typically the background).
    private let baseColor: Color

    /// The color that needs to be adjusted to meet accessibility requirements.
    private let targetColor: Color

    /// The WCAG compliance level to achieve.
    private let targetLevel: WCAGContrastLevel

    /// Creates a new WCAG color suggestions generator.
    ///
    /// This initializer sets up the generator with the necessary context for
    /// generating accessible color suggestions.
    ///
    /// Example:
    /// <!-- swift-example: suggestion-target -->
    /// ```swift
    /// let generator = WCAGColorSuggestions(
    ///     baseColor: .white,      // Background color
    ///     targetColor: Color(white: 0.6),     // Text color to adjust
    ///     targetLevel: .AAA       // Target for normal text
    /// )
    /// let candidates = generator.generateSuggestions()
    /// for color in candidates { print(color.accessibilityResult(against: .white, targetLevel: .AAA).status) }
    /// ```
    ///
    /// - Parameters:
    ///   - baseColor: The base color that won't be changed (typically background)
    ///   - targetColor: The color that needs to be adjusted for compliance
    ///   - targetLevel: The WCAG compliance level to aim for (defaults to AA)
    public init(baseColor: Color, targetColor: Color, targetLevel: WCAGContrastLevel = .AA) {
        self.baseColor = baseColor
        self.targetColor = targetColor
        self.targetLevel = targetLevel
    }

    /// Generates candidates for the requested contrast level.
    ///
    /// This method attempts to find accessible colors through a series of adjustments:
    /// 1. First checks if the original color is already compliant
    /// 2. If preserving hue, tries adjusting lightness only
    /// 3. If needed, attempts saturation adjustments
    /// 4. Falls back to black or white as a last resort
    ///
    /// Example:
    /// <!-- swift-example: suggestion-strategies -->
    /// ```swift
    /// let suggestions = WCAGColorSuggestions(
    ///     baseColor: .white,
    ///     targetColor: Color(.sRGB, red: 0.5, green: 0.6, blue: 0.8)
    /// )
    ///
    /// // Try changing lightness first.
    /// let preservingHue = suggestions.generateSuggestions(preserveHue: true)
    ///
    /// // Skip the lightness search.
    /// let fallback = suggestions.generateSuggestions(preserveHue: false)
    /// for color in preservingHue + fallback { print(color.contrastResult(with: .white)) }
    /// ```
    ///
    /// - Parameter preserveHue: Whether to preserve the original hue when generating suggestions.
    ///                         If true, will first try to achieve compliance by only adjusting lightness.
    ///                         If false or if lightness adjustment fails, will also adjust saturation.
    /// - Returns: The original color if it passes the legacy check or HSL conversion fails.
    ///   Otherwise returns an adjusted candidate or a black or white fallback.
    ///   Check the returned color with `accessibilityResult(against:targetLevel:)`.
    public func generateSuggestions(preserveHue: Bool = true) -> [Color] {
        // Return original if already compliant
        if isColorCompliant(targetColor) {
            return [targetColor]
        }

        // Get target color components
        guard let hsl = targetColor.hslComponents() else {
            return [targetColor]
        }

        var suggestions: [Color] = []
        let needsDarkening = shouldDarkenColor()

        // Try adjusting lightness first if preserving hue
        if preserveHue {
            suggestions = generateLightnessAdjustedSuggestions(
                from: hsl,
                needsDarkening: needsDarkening
            )
        }

        // If no suggestions found, try adjusting saturation
        if suggestions.isEmpty {
            suggestions = generateSaturationAdjustedSuggestions(
                from: hsl,
                needsDarkening: needsDarkening
            )
        }

        // Fallback to black or white if needed
        if suggestions.isEmpty {
            suggestions.append(needsDarkening ? .black : .white)
        }

        return suggestions
    }

    // MARK: - Private Helper Methods

    /// Checks if a color meets the target WCAG compliance level.
    private func isColorCompliant(_ color: Color) -> Bool {
        baseColor.wcagContrastRatio(with: color) >= targetLevel.minimumRatio
    }

    /// Determines if the color needs to be darkened based on the base color's luminance.
    private func shouldDarkenColor() -> Bool {
        baseColor.wcagRelativeLuminance() > 0.5
    }

    /// Generates suggestions by adjusting the lightness while preserving hue and saturation.
    ///
    /// This method attempts to find a compliant color by incrementally adjusting
    /// the lightness value in the HSL color space.
    private func generateLightnessAdjustedSuggestions(
        from hsl: (hue: CGFloat, saturation: CGFloat, lightness: CGFloat),
        needsDarkening: Bool
    ) -> [Color] {
        for i in 1...Self.defaultLightnessSteps {
            let progress = Double(i) / Double(Self.defaultLightnessSteps)
            let adjustedLightness = needsDarkening
                ? max(0.0, hsl.lightness - progress * hsl.lightness)
                : min(1.0, hsl.lightness + progress * (1.0 - hsl.lightness))

            let adjustedColor = Color(
                hue: hsl.hue,
                saturation: hsl.saturation,
                lightness: CGFloat(adjustedLightness)
            )

            if isColorCompliant(adjustedColor) {
                return [adjustedColor]
            }
        }
        return []
    }

    /// Generates a suggestion by adjusting both saturation and lightness.
    ///
    /// This method is used when lightness adjustments alone cannot achieve
    /// the required contrast ratio. It checks the directional lightness endpoint
    /// using the initial saturation adjustment.
    private func generateSaturationAdjustedSuggestions(
        from hsl: (hue: CGFloat, saturation: CGFloat, lightness: CGFloat),
        needsDarkening: Bool
    ) -> [Color] {
        let adjustedSaturation = hsl.saturation * Self.initialSaturationFactor
        let adjustedLightness = needsDarkening ? 0.0 : 1.0
        let adjustedColor = Color(
            hue: hsl.hue,
            saturation: adjustedSaturation,
            lightness: CGFloat(adjustedLightness)
        )

        return isColorCompliant(adjustedColor) ? [adjustedColor] : []
    }
}

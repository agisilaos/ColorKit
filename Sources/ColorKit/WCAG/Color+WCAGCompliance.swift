//
//  Color+WCAGCompliance.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 25.03.25.
//
//  Description:
//  Extension to provide WCAG compliance functionalities for colors, including RGBA components, relative luminance, and contrast ratio calculations.
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// Extension providing WCAG (Web Content Accessibility Guidelines) compliance checking
/// and color analysis functionality for SwiftUI's Color type.
///
/// This extension adds methods for:
/// - Calculating color components (RGBA)
/// - Computing relative luminance according to WCAG 2.0
/// - Determining contrast ratios between colors
/// - Checking WCAG compliance levels
/// - Suggesting accessible color alternatives
///
/// For new callers, prefer `accessibilityResult(against:targetLevel:)` and inspect `meetsTarget`.
public extension Color {
    /// Returns appearance-resolved sRGBA components with a zero-tuple compatibility fallback.
    ///
    /// Named and dynamic colors resolve through the platform color types for the appearance
    /// in effect. UIKit preserves extended sRGB channels, which can fall outside `0...1`;
    /// AppKit converts to bounded sRGB. Alpha is separate and unpremultiplied.
    /// If conversion fails, the method returns `(0, 0, 0, 0)`, indistinguishable from
    /// transparent black. The tuple carries no indication of conversion success.
    ///
    /// Example:
    /// <!-- swift-example: rgba -->
    /// ```swift
    /// let color = Color(.sRGB, red: 0.25, green: 0.5, blue: 1, opacity: 0.5)
    /// // A zero tuple alone cannot distinguish failure from transparent black.
    /// let components = color.rgbaComponents()
    /// print("Red: \(components.red)")
    /// print("Green: \(components.green)")
    /// print("Blue: \(components.blue)")
    /// print("Alpha: \(components.alpha)")
    /// ```
    ///
    /// - Returns: Red, green, blue, and alpha as `Double` values, or all zeros if conversion fails.
    func rgbaComponents() -> (red: Double, green: Double, blue: Double, alpha: Double) {
        return wcagRGBAComponents()
    }

    /// Calculates the relative luminance of a color as defined by WCAG 2.0.
    ///
    /// Relative luminance represents the perceived brightness of a color, taking into
    /// account human vision's different sensitivities to red, green, and blue light.
    ///
    /// The calculation follows the WCAG 2.0 specification:
    /// 1. Convert sRGB values to linear RGB
    /// 2. Apply luminance coefficients (0.2126R + 0.7152G + 0.0722B)
    ///
    /// Example:
    /// <!-- swift-example: wcag-luminance -->
    /// ```swift
    /// let color = Color(.sRGB, red: 1, green: 0, blue: 0)
    /// // This legacy calculation ignores opacity.
    /// let luminance = color.wcagRelativeLuminance()
    /// print("Relative luminance: \(luminance)")
    /// ```
    ///
    /// Opacity is not part of relative luminance. Composite a translucent color over its
    /// background before measuring it.
    ///
    /// - Returns: The relative luminance value between 0 (darkest) and 1 (brightest)
    func wcagRelativeLuminance() -> Double {
        // Check cache first
        if let cachedLuminance = ColorCache.shared.getCachedLuminance(for: self) {
            return cachedLuminance
        }

        let rgba = self.rgbaComponents()
        let luminance = SRGBColorConversion.wcagRelativeLuminance(
            (red: rgba.red, green: rgba.green, blue: rgba.blue)
        )

        // Cache the result
        ColorCache.shared.cacheLuminance(for: self, luminance: luminance)

        return luminance
    }

    /// Calculates the contrast ratio between this color and another color.
    ///
    /// The contrast ratio is calculated according to WCAG 2.0 formula:
    /// (L1 + 0.05) / (L2 + 0.05), where L1 is the lighter color's luminance
    /// and L2 is the darker color's luminance.
    ///
    /// The ratio ranges from 1:1 (no contrast) to 21:1 (black on white).
    ///
    /// Example:
    /// <!-- swift-example: wcag-ratio -->
    /// ```swift
    /// let textColor = Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 0.5)
    /// let background = Color.white
    /// let legacy = textColor.wcagContrastRatio(with: background)
    /// print(legacy) // 1.0 is a fallback for translucent input.
    /// let composited = textColor.contrastResult(with: background)
    /// print(composited)
    /// ```
    ///
    /// Both colors must be opaque. A translucent color's contrast depends on what shows
    /// through it, which this method is never given, so a translucent input produces a
    /// **declined contrast measurement**: the pair is not measured at all.
    ///
    /// A declined measurement is reported as `1` because this method cannot express
    /// absence in its return type. That `1` is a compatibility sentinel, not a measured
    /// 1:1 ratio, and it is indistinguishable from the genuine ratio of a color against
    /// an identical one. It satisfies no WCAG level, so `wcagCompliance(with:)` reports
    /// no passing levels for a translucent input.
    ///
    /// Use `contrastResult(with:)` or `accessibilityResult(against:targetLevel:)` to tell
    /// the two apart. Both composite a translucent foreground over an explicit opaque
    /// background and return an available measurement. They report an unavailable result
    /// when either input is unresolved or out of the sRGB gamut, or the background is translucent.
    ///
    /// - Parameter color: The color to compare against
    /// - Returns: The contrast ratio between the two colors, or the sentinel `1` when
    ///   either color is translucent.
    func wcagContrastRatio(with color: Color) -> Double {
        LegacyContrastColor(self).ratio(with: color)
    }

    /// Checks WCAG compliance between this color and another color.
    ///
    /// This method evaluates the contrast ratio between two colors and determines
    /// which WCAG compliance levels they satisfy. It checks for:
    /// - Level AA (normal text)
    /// - Level AA (large text)
    /// - Level AAA (normal text)
    /// - Level AAA (large text)
    ///
    /// Example:
    /// <!-- swift-example: compliance -->
    /// ```swift
    /// let textColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let backgroundColor = Color.white
    /// let compliance = textColor.wcagCompliance(with: backgroundColor)
    ///
    /// if compliance.passesAA {
    ///     print("Meets AA contrast for normal text")
    /// } else if compliance.passesAALarge {
    ///     print("Meets AA contrast only for qualifying large text")
    /// } else {
    ///     print("Below both AA thresholds")
    /// }
    /// ```
    ///
    /// Check a suggested replacement independently of the original pair.
    ///
    /// <!-- swift-example: wcag-overview -->
    /// ```swift
    /// let textColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let backgroundColor = Color.white
    ///
    /// // Check contrast ratio
    /// let ratio = textColor.wcagContrastRatio(with: backgroundColor)
    /// print("Contrast ratio: \(ratio):1")
    ///
    /// // Check compliance
    /// let compliance = textColor.wcagCompliance(with: backgroundColor)
    /// if compliance.passesAA {
    ///     print("Meets AA contrast for normal text")
    /// }
    ///
    /// // Get a legacy color candidate
    /// let candidate = backgroundColor.suggestedColor(for: .AA)
    /// print(candidate.accessibilityResult(against: backgroundColor, targetLevel: .AA).status)
    /// ```
    ///
    /// - Parameter color: The color to check compliance against
    /// - Returns: A ``WCAGComplianceResult`` containing detailed compliance information
    func wcagCompliance(with color: Color) -> WCAGComplianceResult {
        let ratio = self.wcagContrastRatio(with: color)

        return WCAGComplianceResult(
            contrastRatio: ratio,
            passesAA: ratio >= WCAGContrastLevel.AA.minimumRatio,
            passesAALarge: ratio >= WCAGContrastLevel.AALarge.minimumRatio,
            passesAAA: ratio >= WCAGContrastLevel.AAA.minimumRatio,
            passesAAALarge: ratio >= WCAGContrastLevel.AAALarge.minimumRatio
        )
    }

    /// Suggests a black-or-white color to pair with this color.
    ///
    /// The requested level does not affect this legacy luminance heuristic, and the candidate
    /// is not guaranteed to meet it. This heuristic differs from the stronger-endpoint
    /// selection in ``accessibleContrastingColor(for:)``. For new callers, prefer
    /// ``accessibleContrastingColorResult(for:)`` and inspect `meetsTarget` before use.
    ///
    /// Example:
    /// <!-- swift-example: suggested-color -->
    /// ```swift
    /// let backgroundColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let textColor = backgroundColor.suggestedColor(for: .AA)
    /// // Check this heuristic before using its suggestion.
    /// let result = textColor.accessibilityResult(against: backgroundColor, targetLevel: .AA)
    /// print(result.status)
    /// ```
    ///
    /// - Parameter level: The requested WCAG level, retained for compatibility and ignored.
    /// - Returns: A black-or-white candidate selected from this color's legacy luminance.
    func suggestedColor(for level: WCAGContrastLevel) -> Color {
        let luminance = self.wcagRelativeLuminance()

        // If the color is dark, suggest a lighter color, and vice versa
        if luminance < 0.5 {
            // Suggest a light color
            return .white
        } else {
            // Suggest a dark color
            return .black
        }
    }
}

// Legacy contrast resolves the current appearance and honors caller-supplied cache entries.
// Keep this snapshot local to one synchronous operation.
struct LegacyContrastColor {
    let color: Color
    let resolved: AppearanceResolvedSRGBA.Components?
    var rgba: AppearanceResolvedSRGBA.Components { resolved ?? (0, 0, 0, 0) }
    private let key: ColorCache.ColorKey?

    init(_ color: Color) {
        self.color = color
        resolved = AppearanceResolvedSRGBA.resolve(color)
        key = ColorCache.ColorKey(color)
    }

    func ratio(with other: Color) -> Double {
        ratio(with: LegacyContrastColor(other))
    }

    func ratio(with other: Self) -> Double {
        guard rgba.alpha >= 1, other.rgba.alpha >= 1 else { return 1 }
        func compute() -> Double {
            SRGBColorConversion.wcagContrastRatio(
                between: (rgba.red, rgba.green, rgba.blue),
                and: (other.rgba.red, other.rgba.green, other.rgba.blue)
            )
        }
        guard let key, let second = other.key else { return compute() }
        return ColorCache.shared.contrastRatio(between: key, and: second, compute: compute)
    }
}

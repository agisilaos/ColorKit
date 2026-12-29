//
//  Color+AccessiblePalette.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 12.03.25.
//
//  Description:
//  Extends Color with methods to generate accessible color palettes and themes.
//
//  Features:
//  - Generate candidate color palettes from any color
//  - Create themes with a high-contrast text and background pairing
//  - Find the stronger black-or-white contrasting endpoint
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// Extension providing accessible color palette and theme generation for SwiftUI's Color type.
///
/// This extension adds methods for creating palette and theme candidates around requested
/// WCAG contrast levels. Key features include:
///
/// - Generating candidate color palettes
/// - Creating themes with a high-contrast text and background pairing
/// - Finding the stronger black-or-white contrasting endpoint
///
/// For new callers, prefer `AccessiblePaletteGenerator.generateAssessedPalette(from:against:)`.
public extension Color {
    /// Generates palette candidates based on this color.
    ///
    /// For new callers, prefer `AccessiblePaletteGenerator.generateAssessedPalette(from:against:)`
    /// to retain each candidate's outcome against its intended background.
    /// Generated candidates target the requested contrast level against the base color.
    /// The base color, optional black and white entries, and fallback colors are not
    /// pairwise certified. Validate combinations in the context where they will be used.
    ///
    /// Example:
    /// <!-- swift-example: custom-palette -->
    /// ```swift
    /// let brandColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    ///
    /// // Generate a palette with custom settings
    /// let palette = brandColor.generateAccessiblePalette(
    ///     targetLevel: .AAA,      // Requested target, not a guarantee
    ///     paletteSize: 7,         // Request 7 colors
    ///     includeBlackAndWhite: true
    /// )
    ///
    /// // A palette can contain repeated colors. Identify each swatch by position.
    /// func swatches() -> some View {
    ///     ForEach(palette.indices, id: \.self) { index in
    ///         Rectangle().fill(palette[index]).frame(height: 50)
    ///     }
    /// }
    /// ```
    ///
    /// Assess the generated colors against a theme background before choosing a foreground.
    ///
    /// <!-- swift-example: palette-shortcuts -->
    /// ```swift
    /// let brandColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    ///
    /// // Generate palette candidates
    /// let palette = brandColor.generateAccessiblePalette(
    ///     targetLevel: .AA,
    ///     paletteSize: 5
    /// )
    ///
    /// // Create a theme candidate
    /// let theme = brandColor.generateAccessibleTheme(
    ///     name: "Brand Theme"
    /// )
    ///
    /// // Assess each candidate against the actual theme background.
    /// for color in palette {
    ///     print(color.accessibilityResult(against: theme.background.base, targetLevel: .AA).status)
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - targetLevel: The WCAG level to target (default: .AA)
    ///   - paletteSize: The requested size (default: 5); see ``AccessiblePaletteGenerator/Configuration/paletteSize``.
    ///   - includeBlackAndWhite: Whether to include black and white (default: true)
    /// - Returns: An array of candidates without per-entry or pairwise compliance guarantees.
    func generateAccessiblePalette(
        targetLevel: WCAGContrastLevel = .AA,
        paletteSize: Int = 5,
        includeBlackAndWhite: Bool = true
    ) -> [Color] {
        let configuration = AccessiblePaletteGenerator.Configuration(
            targetLevel: targetLevel,
            paletteSize: paletteSize,
            includeBlackAndWhite: includeBlackAndWhite
        )

        let generator = AccessiblePaletteGenerator(configuration: configuration)
        return generator.generatePalette(from: self)
    }

    /// Generates a theme with a black-and-white text/background pair based on this color.
    ///
    /// This method creates a complete color theme with a black-and-white text and
    /// background pairing. Other role combinations are not certified against the
    /// requested WCAG level. The theme includes colors for:
    /// - Primary content
    /// - Secondary content
    /// - Accents
    /// - Backgrounds
    /// - Text
    ///
    /// Example:
    /// <!-- swift-example: brand-theme -->
    /// ```swift
    /// let brandColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    ///
    /// // Create a theme targeting AAA contrast
    /// let theme = brandColor.generateAccessibleTheme(
    ///     name: "High Contrast Theme",
    ///     targetLevel: .AAA
    /// )
    ///
    /// let heading = theme.primary.base.accessibilityResult(
    ///     against: theme.background.base, targetLevel: .AAA
    /// )
    /// print(heading.status) // This primary color falls short despite the theme name.
    /// ```
    ///
    /// - Parameters:
    ///   - name: The name for the theme
    ///   - targetLevel: The WCAG level to target (default: .AA)
    /// - Returns: A theme with a black-and-white text/background pair; assess other role combinations before use.
    func generateAccessibleTheme(
        name: String,
        targetLevel: WCAGContrastLevel = .AA
    ) -> ColorTheme {
        let configuration = AccessiblePaletteGenerator.Configuration(
            targetLevel: targetLevel,
            paletteSize: 7, // Larger palette for theme generation
            includeBlackAndWhite: true
        )

        let generator = AccessiblePaletteGenerator(configuration: configuration)
        return generator.generateAccessibleTheme(from: self, name: name)
    }

    /// Returns the best available contrasting endpoint, either black or white.
    ///
    /// Compares both endpoints using `wcagContrastRatio(with:)` and returns the one
    /// with the higher ratio. Exact ties return black.
    ///
    /// For new callers, prefer ``accessibleContrastingColorResult(for:)`` and check
    /// `meetsTarget` before using the endpoint as a passing foreground.
    ///
    /// The result is independent of the requested level: the stronger endpoint is
    /// returned even when neither meets the target. In particular, AAA may be
    /// unattainable. Color resolution follows the existing WCAG calculation.
    ///
    /// Example:
    /// <!-- swift-example: contrasting-color -->
    /// ```swift
    /// let backgroundColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    ///
    /// // Get a contrasting color for text
    /// let textColor = backgroundColor.accessibleContrastingColor(
    ///     for: .AAA  // Requested level does not change selection
    /// )
    ///
    /// let assessment = textColor.accessibilityResult(against: backgroundColor, targetLevel: .AAA)
    /// print(assessment.status) // Even the stronger endpoint can miss AAA.
    /// ```
    ///
    /// - Parameter level: The desired WCAG level (default: .AA), retained for API
    ///   compatibility. Meeting this level is not guaranteed.
    /// - Returns: Black or white, whichever provides the greater WCAG contrast ratio.
    func accessibleContrastingColor(for level: WCAGContrastLevel = .AA) -> Color {
        let blackRatio = wcagContrastRatio(with: .black)
        let whiteRatio = wcagContrastRatio(with: .white)
        return blackRatio >= whiteRatio ? .black : .white
    }

    /// Returns the stronger black-or-white endpoint with its measured outcome.
    ///
    /// A measurable endpoint below the requested level is reported as best effort.
    /// If this background cannot be resolved for strict measurement, the returned
    /// color preserves ``accessibleContrastingColor(for:)`` compatibility and the
    /// result is unavailable.
    ///
    /// - Parameter level: The WCAG contrast level to assess.
    /// - Returns: The stronger endpoint and its measured outcome.
    func accessibleContrastingColorResult(
        for level: WCAGContrastLevel = .AA
    ) -> ColorAccessibilityResult {
        let background = StrictWCAGContrast.Background(ResolvedSRGBA.resolve(self))
        let black = Color.black.accessibilityResult(background: background, targetLevel: level)
        let white = Color.white.accessibilityResult(background: background, targetLevel: level)

        guard let blackRatio = black.contrastRatio,
              let whiteRatio = white.contrastRatio else {
            return ColorAccessibilityResult(
                color: accessibleContrastingColor(for: level),
                targetLevel: level,
                contrastRatio: nil
            )
        }

        return blackRatio >= whiteRatio ? black : white
    }
}

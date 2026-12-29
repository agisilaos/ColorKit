//
//  AccessiblePaletteGenerator.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 12.03.25.
//
//  Description:
//  Provides functionality to generate color palettes around requested WCAG contrast levels.
//
//  Features:
//  - Generates contrast candidates around a seed color
//  - Creates themes with a high-contrast text and background pairing
//  - Customizable palette size and accessibility requirements
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// A utility for generating color palettes around requested WCAG contrast levels.
///
/// `AccessiblePaletteGenerator` helps create color palettes and themes around a seed color.
/// Generated candidates target the configured contrast level against the seed. Included
/// and fallback colors are not pairwise certified, so callers must validate the combinations
/// they intend to use.
///
/// Key features:
/// - Generate contrast candidates from a seed color
/// - Create themes with a high-contrast text and background pairing
/// - Customize palette size and accessibility requirements
/// - Support for different WCAG compliance levels
///
/// For new callers, prefer `generateAssessedPalette(from:against:)` and inspect each outcome.
/// Legacy candidate examples:
/// <!-- swift-example: generator -->
/// ```swift
/// // Create a generator with custom configuration
/// let config = AccessiblePaletteGenerator.Configuration(
///     targetLevel: .AA,
///     paletteSize: 5,
///     includeBlackAndWhite: true
/// )
/// let generator = AccessiblePaletteGenerator(configuration: config)
///
/// // Generate a palette from a seed color
/// let seedColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
/// let palette = generator.generatePalette(from: seedColor)
///
/// // Create a theme candidate
/// let theme = generator.generateAccessibleTheme(
///     from: seedColor,
///     name: "Ocean Theme"
/// )
/// // Check the actual roles you plan to pair.
/// for swatch in palette { print(swatch.contrastResult(with: theme.background.base)) }
/// ```
public struct AccessiblePaletteGenerator {
    /// Configuration options for palette generation.
    ///
    /// This structure defines the parameters that control how color palettes
    /// are generated, including accessibility requirements and palette characteristics.
    ///
    /// Transfer these settings between tasks and construct the processor where it is used.
    ///
    /// Example:
    /// <!-- swift-example: palette-config -->
    /// ```swift
    /// let config = AccessiblePaletteGenerator.Configuration(
    ///     targetLevel: .AAA,        // Target for normal text
    ///     paletteSize: 7,           // Request 7 colors
    ///     includeBlackAndWhite: true // Include black and white
    /// )
    /// print(config.minimumContrastRatio) // 7.0
    /// ```
    public struct Configuration: Sendable {
        /// The minimum contrast ratio targeted for generated candidates.
        ///
        /// This value is derived from the target WCAG level and is used when
        /// generating contrast candidates against the seed color. Seed, explicit
        /// black and white, and fallback entries are not pairwise certified.
        public let minimumContrastRatio: Double

        /// The WCAG level to target for accessibility compliance.
        ///
        /// This determines the minimum contrast requirements:
        /// - AA: 4.5:1 for normal text
        /// - AAA: 7:1 for normal text
        public let targetLevel: WCAGContrastLevel

        /// The requested number of palette entries, normalized to at least two.
        ///
        /// Search and fallback exhaustion can return fewer entries. With
        /// `includeBlackAndWhite`, the seed, black, and white are retained even
        /// when this value is two, so the result has three entries.
        /// Use the returned array's count for the actual size.
        public let paletteSize: Int

        /// Whether to include black and white in the palette.
        ///
        /// When true, black and white will be added to the palette automatically,
        /// ensuring maximum contrast options are available.
        public let includeBlackAndWhite: Bool

        /// Creates a new configuration with the specified parameters.
        ///
        /// Example:
        /// <!-- swift-example: palette-size -->
        /// ```swift
        /// let config = AccessiblePaletteGenerator.Configuration(
        ///     paletteSize: 2, includeBlackAndWhite: true
        /// )
        /// let generator = AccessiblePaletteGenerator(configuration: config)
        /// let palette = generator.generatePalette(from: Color(white: 0.5))
        /// print(palette.count) // 3 because the seed and both endpoints are retained.
        /// ```
        ///
        /// - Parameters:
        ///   - targetLevel: The WCAG level to target (default: .AA)
        ///   - paletteSize: The requested palette size (default: 5); see ``paletteSize``.
        ///   - includeBlackAndWhite: Whether to include black and white (default: true)
        public init(
            targetLevel: WCAGContrastLevel = .AA,
            paletteSize: Int = 5,
            includeBlackAndWhite: Bool = true
        ) {
            self.targetLevel = targetLevel
            self.minimumContrastRatio = targetLevel.minimumRatio
            self.paletteSize = max(paletteSize, 2) // Minimum of 2 colors
            self.includeBlackAndWhite = includeBlackAndWhite
        }
    }

    /// The configuration controlling palette generation behavior.
    private let configuration: Configuration

    /// Creates a new palette generator with the specified configuration.
    ///
    /// Example:
    /// <!-- swift-example: generator-config -->
    /// ```swift
    /// let generator = AccessiblePaletteGenerator(configuration: .init(
    ///     targetLevel: .AAA, paletteSize: 6
    /// ))
    /// let seed = Color(white: 0.5)
    /// let entries = generator.generateAssessedPalette(from: seed, against: .white)
    /// for entry in entries { print(entry.status) }
    /// ```
    ///
    /// - Parameter configuration: The configuration to use for generating palettes
    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
    }

    /// Generates palette candidates based on a seed color.
    ///
    /// Prefer ``generateAssessedPalette(from:against:)`` for new callers that need
    /// measured outcomes against an explicit background.
    ///
    /// This method creates a palette that:
    /// - Targets the specified WCAG contrast for generated candidates against the seed
    /// - Attempts to keep entries visually distinct
    /// - Includes the seed, optional black and white, and fallback colors as configured
    ///
    /// The generation process:
    /// 1. Starts with the seed color
    /// 2. Adds black and white if configured
    /// 3. Generates additional contrasting colors
    /// 4. Falls back to default colors if needed
    ///
    /// Example:
    /// <!-- swift-example: generate-palette -->
    /// ```swift
    /// let generator = AccessiblePaletteGenerator()
    /// let seedColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    ///
    /// // Generate a palette
    /// let palette = generator.generatePalette(from: seedColor)
    ///
    /// // A palette can contain repeated colors. Identify each swatch by position.
    /// func swatches() -> some View {
    ///     ForEach(palette.indices, id: \.self) { index in
    ///         Rectangle().fill(palette[index]).frame(height: 50)
    ///     }
    /// }
    /// ```
    ///
    /// - Parameter seedColor: The color to base the palette on
    /// - Returns: An array of candidates without per-entry or pairwise compliance guarantees.
    public func generatePalette(from seedColor: Color) -> [Color] {
        var random = SystemRandomNumberGenerator()
        return generatePalette(from: seedColor, using: &random)
    }

    /// Generates palette candidates using the caller's random-number generator.
    ///
    /// Replay requires the same deterministic generator and initial state, fixed inputs,
    /// configuration, ColorKit version, platform, OS/framework versions, Swift toolchain,
    /// build settings, and appearance (including for named fallback colors). Under these
    /// conditions, replay also works across process launches. Identical output is not
    /// promised across environments or library versions.
    ///
    /// The generator advances directly, including for rejected candidates. Reusing it
    /// continues its sequence; restore its initial state to replay. Requests needing no
    /// random candidates consume no randomness. Exact draw counts are implementation details.
    /// Ordinary cache warming or clearing does not affect replay; caller-inserted contrast
    /// cache values can affect selection and are outside that guarantee.
    ///
    /// Input resolution, ordering, retries, fallbacks, and partial palettes follow
    /// ``generatePalette(from:)``. Dynamic inputs remain appearance-dependent. Reproducibility
    /// does not establish accessibility; assess candidates in their intended context.
    ///
    /// - Parameters:
    ///   - seedColor: The color to base the palette on; prefer fixed sRGB for replay.
    ///   - random: The caller-owned generator, advanced during candidate generation.
    /// - Returns: Ordered candidates without per-entry or pairwise compliance guarantees.
    public func generatePalette<R: RandomNumberGenerator>(
        from seedColor: Color,
        using random: inout R
    ) -> [Color] {
        var palette: [Color] = []

        // Add seed color to the palette
        palette.append(seedColor)

        // Add black and white if configured
        if configuration.includeBlackAndWhite {
            palette.append(.black)
            palette.append(.white)
        }

        // Generate additional colors to reach the desired palette size
        let maxAttempts = 100 // Prevent infinite loops
        var attempts = 0

        while palette.count < configuration.paletteSize && attempts < maxAttempts {
            attempts += 1

            // Generate a new color that contrasts well with the seed color
            if let newColor = generateContrastingColor(for: seedColor, using: &random) {
                // Ensure the new color is distinct from existing colors
                if !palette.contains(where: { areColorsSimilar($0, newColor) }) {
                    palette.append(newColor)
                }
            }
        }

        // If we couldn't generate enough colors, fill with some default ones
        if palette.count < configuration.paletteSize {
            let defaultColors: [Color] = [.red, .green, .blue, .orange, .purple, .yellow, .pink]

            for color in defaultColors {
                if palette.count >= configuration.paletteSize {
                    break
                }
                if !palette.contains(where: { areColorsSimilar($0, color) }) {
                    palette.append(color)
                }
            }
        }

        return palette
    }

    /// Generates the existing palette and assesses every entry against a background.
    ///
    /// Prefer this method for new callers and inspect each result's `meetsTarget` or `status`.
    /// Assessment does not adjust candidates or impose an enhancement distance budget.
    /// Ordering and candidate generation are identical to ``generatePalette(from:)``.
    /// Results are not filtered, so callers retain evidence for passing, best-effort,
    /// and unavailable entries. This method does not imply pairwise contrast between
    /// palette entries.
    ///
    /// - Parameters:
    ///   - seedColor: The color used by the existing palette-generation algorithm.
    ///   - backgroundColor: The explicit background against which every entry is assessed.
    /// - Returns: The generated palette with a measured result for each entry.
    public func generateAssessedPalette(
        from seedColor: Color,
        against backgroundColor: Color
    ) -> [ColorAccessibilityResult] {
        var random = SystemRandomNumberGenerator()
        return generateAssessedPalette(from: seedColor, against: backgroundColor, using: &random)
    }

    /// Generates candidates using the caller's randomness, then assesses every entry.
    ///
    /// Replay and state advancement follow ``generatePalette(from:using:)``: use the same
    /// deterministic generator and initial state, fixed inputs, configuration, library
    /// version, platform, OS/framework versions, toolchain, build settings, and appearance.
    /// Ordinary cache warming or clearing does not affect replay; caller-inserted contrast
    /// cache values can affect generation. Identical output is not promised across
    /// environments or library versions.
    ///
    /// Assessment consumes no randomness and preserves candidate order, including passing,
    /// best-effort, and unavailable results. It neither adjusts nor filters colors. Dynamic
    /// inputs and other unmeasurable pairs retain unavailable assessments. Equivalent
    /// generation requests leave the random generator in the same state regardless of
    /// whether assessment is requested or which assessment background is supplied.
    ///
    /// - Parameters:
    ///   - seedColor: The color to base the palette on; prefer fixed sRGB for replay.
    ///   - backgroundColor: The explicit background against which every entry is assessed.
    ///   - random: The caller-owned generator, advanced only during candidate generation.
    /// - Returns: One independent accessibility result per generated candidate.
    public func generateAssessedPalette<R: RandomNumberGenerator>(
        from seedColor: Color,
        against backgroundColor: Color,
        using random: inout R
    ) -> [ColorAccessibilityResult] {
        generatePalette(from: seedColor, using: &random).map {
            $0.accessibilityResult(
                against: backgroundColor,
                targetLevel: configuration.targetLevel
            )
        }
    }

    /// Generates a theme with a black-and-white text/background pair from a seed color.
    ///
    /// This method creates a color theme that:
    /// - Uses a black-and-white text and background pairing
    /// - Derives primary, secondary, and accent roles from the seed color
    /// - Requires callers to validate other role combinations in their intended context
    ///
    /// The theme includes:
    /// - Primary color (based on seed)
    /// - Secondary color (harmonious with primary)
    /// - Accent color (complementary to primary)
    /// - Background color (ensures contrast)
    /// - Text color (ensures readability)
    ///
    /// Example:
    /// <!-- swift-example: generate-theme -->
    /// ```swift
    /// let generator = AccessiblePaletteGenerator()
    /// let seedColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    ///
    /// let theme = generator.generateAccessibleTheme(
    ///     from: seedColor,
    ///     name: "Ocean Theme"
    /// )
    ///
    /// let pair = theme.text.base.contrastResult(with: theme.background.base)
    /// print(pair) // Assess other roles separately.
    /// ```
    ///
    /// - Parameters:
    ///   - seedColor: The primary color to base the theme on
    ///   - name: The name for the theme
    /// - Returns: A theme with a black-and-white text/background pair; assess other role combinations before use.
    public func generateAccessibleTheme(from seedColor: Color, name: String) -> ColorTheme {
        // Use simpler, more deterministic approach for theme generation

        // Find a good background color (usually white or a very light color)
        let backgroundColor = seedColor.wcagRelativeLuminance() > 0.5 ? Color.black : Color.white

        // Find a good text color that contrasts with the background
        let textColor = backgroundColor == Color.white ? Color.black : Color.white

        // Generate a complementary color for accent
        guard let hsl = seedColor.hslComponents() else {
            return ColorTheme(
                name: name,
                primary: seedColor,
                secondary: .blue,
                accent: .orange,
                background: .white,
                text: .black
            )
        }

        // Create complementary color (opposite hue)
        let accentHue = (hsl.hue + 0.5).truncatingRemainder(dividingBy: 1.0)
        let accentColor = Color(hue: accentHue, saturation: min(hsl.saturation + 0.1, 1.0), lightness: hsl.lightness)

        // Create secondary color (adjacent hue)
        let secondaryHue = (hsl.hue + 0.25).truncatingRemainder(dividingBy: 1.0)
        let secondaryColor = Color(hue: secondaryHue, saturation: hsl.saturation, lightness: hsl.lightness)

        // Create the theme
        return ColorTheme(
            name: name,
            primary: seedColor,
            secondary: secondaryColor,
            accent: accentColor,
            background: backgroundColor,
            text: textColor
        )
    }

    // MARK: - Private Helper Methods

    /// Generates a color that contrasts well with the given color.
    ///
    /// This method creates a new color by:
    /// 1. Shifting the hue significantly
    /// 2. Adjusting lightness for contrast
    /// 3. Increasing saturation for vibrancy
    /// 4. Verifying the contrast ratio
    private func generateContrastingColor<R: RandomNumberGenerator>(
        for color: Color,
        using random: inout R
    ) -> Color? {
        // Get the HSL components of the color
        guard let hsl = color.hslComponents() else {
            return nil
        }

        // Shift hue using the supplied sequence; retain the existing lightness heuristic.
        let hueShift = Double.random(in: 0.2...0.8, using: &random)
        let newHue = (hsl.hue + hueShift).truncatingRemainder(dividingBy: 1.0)

        // Make lightness adjustment more dramatic
        let lightnessShift = hsl.lightness < 0.5 ? 0.4 : -0.4
        let newLightness = max(0.1, min(0.9, hsl.lightness + lightnessShift))

        // Increase saturation slightly for more vibrant colors
        let newSaturation = min(1.0, hsl.saturation + 0.1)

        let contrastingColor = Color(hue: newHue, saturation: newSaturation, lightness: newLightness)

        // Verify the contrast ratio meets our requirements
        let ratio = color.wcagContrastRatio(with: contrastingColor)

        if ratio >= configuration.minimumContrastRatio {
            return contrastingColor
        }

        // If contrast is insufficient, create a more extreme version
        let extremeLightness = hsl.lightness < 0.5 ? 0.9 : 0.1
        return Color(hue: newHue, saturation: newSaturation, lightness: extremeLightness)
    }

    /// Determines if two colors are visually similar
    private func areColorsSimilar(_ color1: Color, _ color2: Color) -> Bool {
        guard let hsl1 = color1.hslComponents(),
              let hsl2 = color2.hslComponents() else {
            return false
        }

        // Calculate the difference in hue, saturation, and lightness
        let hueDiff = min(abs(hsl1.hue - hsl2.hue), 1 - abs(hsl1.hue - hsl2.hue))
        let saturationDiff = abs(hsl1.saturation - hsl2.saturation)
        let lightnessDiff = abs(hsl1.lightness - hsl2.lightness)

        // Define thresholds for similarity - more lenient to prevent freezing
        let hueThreshold = 0.15
        let saturationThreshold = 0.25
        let lightnessThreshold = 0.25

        return hueDiff < hueThreshold &&
               saturationDiff < saturationThreshold &&
               lightnessDiff < lightnessThreshold
    }
}

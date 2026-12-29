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
        var search = PaletteSearch(seed: seedColor, configuration: configuration)
        return search.generate(using: &random)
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
        let palette = generatePalette(from: seedColor, using: &random)
        let background = StrictWCAGContrast.Background(ResolvedSRGBA.resolve(backgroundColor))
        return palette.map {
            $0.accessibilityResult(
                background: background,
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
        let darkBackground = seedColor.wcagRelativeLuminance() > 0.5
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

        func shifted(by turns: CGFloat, saturation: CGFloat) -> Color {
            Color(
                hue: (hsl.hue + turns).truncatingRemainder(dividingBy: 1),
                saturation: saturation,
                lightness: hsl.lightness
            )
        }
        return ColorTheme(
            name: name,
            primary: seedColor,
            secondary: shifted(by: 0.25, saturation: hsl.saturation),
            accent: shifted(by: 0.5, saturation: min(hsl.saturation + 0.1, 1)),
            background: darkBackground ? .black : .white,
            text: darkBackground ? .white : .black
        )
    }
}

/// All mutable state belongs to one generation request, including the accepted
/// coordinates. Keep the caller's generator in place so rejected trials advance it.
private struct PaletteSearch {
    typealias HSL = ColorCache.HSL

    private static let attemptLimit = 100
    private static let fallbacks: [Color] = [.red, .green, .blue, .orange, .purple, .yellow, .pink]

    let seed: Color
    let configuration: AccessiblePaletteGenerator.Configuration
    private var colors: [Color] = []
    private var accepted: [HSL] = []

    init(seed: Color, configuration: AccessiblePaletteGenerator.Configuration) {
        self.seed = seed
        self.configuration = configuration
        // Bound storage even when the caller requests Int.max entries.
        let capacity = min(configuration.paletteSize, 3 + Self.attemptLimit + Self.fallbacks.count)
        colors.reserveCapacity(capacity)
        colors.append(seed)
        if configuration.includeBlackAndWhite {
            colors.append(.black)
            colors.append(.white)
        }
        if colors.count < configuration.paletteSize { accepted.reserveCapacity(capacity) }
    }

    mutating func generate<R: RandomNumberGenerator>(using random: inout R) -> [Color] {
        let size = configuration.paletteSize
        guard colors.count < size else { return colors }
        let source = seed.hslComponents()
        if let source { accepted.append(source) }
        for color in colors.dropFirst() {
            if let hsl = color.hslComponents() { accepted.append(hsl) }
        }

        if let source {
            let trials = Trials(seed: seed, source: source, minimumRatio: configuration.minimumContrastRatio)
            for _ in 0..<Self.attemptLimit {
                let shift = Double.random(in: 0.2...0.8, using: &random)
                let (color, hsl) = trials.candidate(shift: shift)
                appendDistinct(color, hsl: hsl)
                if colors.count == size { return colors }
            }
        }

        for color in Self.fallbacks {
            appendDistinct(color, hsl: color.hslComponents())
            if colors.count == size { break }
        }
        return colors
    }

    private mutating func appendDistinct(_ color: Color, hsl: HSL?) {
        if let hsl {
            for other in accepted {
                let turns = abs(other.hue - hsl.hue)
                if min(turns, 1 - turns) < 0.15,
                   abs(other.saturation - hsl.saturation) < 0.25,
                   abs(other.lightness - hsl.lightness) < 0.25 {
                    return
                }
            }
            accepted.append(hsl)
        }
        colors.append(color)
    }

    /// The hue shift is the only changing input. Resolve a fixed seed once, but
    /// let dynamic seeds follow the current appearance on every draw.
    private struct Trials {
        let seed: Color
        let key: ColorCache.ColorKey?
        let luminance: Double?
        let minimumRatio: Double
        let hue: CGFloat
        let saturation: CGFloat
        let lightness: CGFloat
        let extreme: CGFloat

        init(seed: Color, source: HSL, minimumRatio: Double) {
            self.seed = seed
            self.minimumRatio = minimumRatio
            hue = source.hue
            saturation = min(1, source.saturation + 0.1)
            let lighten = source.lightness < 0.5
            lightness = max(0.1, min(0.9, source.lightness + (lighten ? 0.4 : -0.4)))
            extreme = lighten ? 0.9 : 0.1
            key = ColorCache.ColorKey(seed)
            if key != nil, let rgba = AppearanceResolvedSRGBA.resolve(seed), rgba.alpha >= 1 {
                luminance = SRGBColorConversion.wcagRelativeLuminance((rgba.red, rgba.green, rgba.blue))
            } else {
                luminance = nil
            }
        }

        func candidate(shift: Double) -> (Color, HSL?) {
            let angle = (hue + shift).truncatingRemainder(dividingBy: 1)
            let proposal = Swatch(hue: angle, saturation: saturation, lightness: lightness)
            func fallback() -> (Color, HSL?) {
                Swatch(hue: angle, saturation: saturation, lightness: extreme).resolved()
            }

            guard let key, let proposalKey = proposal.key else {
                return seed.wcagContrastRatio(with: proposal.color) >= minimumRatio
                    ? proposal.resolved() : fallback()
            }
            guard let luminance else { return fallback() }

            // Even rejected proposals populate the public contrast cache. Only
            // the generated swatch is known to be opaque by construction.
            var channels: Swatch.Channels?
            let ratio = ColorCache.shared.contrastRatio(between: key, and: proposalKey) {
                let rgb = proposal.channels() ?? (red: 0, green: 0, blue: 0, alpha: 0)
                channels = rgb
                let other = SRGBColorConversion.wcagRelativeLuminance((rgb.red, rgb.green, rgb.blue))
                return SRGBColorConversion.contrastRatio(luminance, other)
            }
            guard ratio >= minimumRatio || lightness == extreme else { return fallback() }
            return proposal.resolved(reusing: channels)
        }
    }

    /// Reuse the proposal's resolved channels when contrast and HSL both miss.
    /// Only generated, opaque colors can use the fixed sRGB conversion.
    private struct Swatch {
        typealias Channels = AppearanceResolvedSRGBA.Components

        let color: Color
        #if os(macOS)
        // Limit this shortcut to systems checked for bitwise parity with AppKit.
        // A rounding difference can change which proposals pass the contrast threshold.
        private static let sRGB: CGColorSpace? = {
            let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
            #if arch(arm64)
            let verified = [27]
            #elseif arch(x86_64)
            let verified = [15, 26]
            #else
            let verified: [Int] = []
            #endif
            guard verified.contains(major) else { return nil }
            return ResolvedSRGBA.standardSpace
        }()

        private let source: CGColor?
        #endif
        let key: ColorCache.ColorKey?

        init(hue: CGFloat, saturation: CGFloat, lightness: CGFloat) {
            color = Color(hue: hue, saturation: saturation, lightness: lightness)
            #if os(macOS)
            source = color.cgColor
            key = ColorCache.ColorKey(cgColor: source)
            #else
            key = ColorCache.ColorKey(color)
            #endif
        }

        func channels() -> Channels? {
            #if os(macOS)
            // AppKit resolves into bounded sRGB. Reading the source components
            // directly would skip the conversion and change the rounding.
            if let source, source.colorSpace === ResolvedSRGBA.extendedSpace,
               let target = Self.sRGB,
               let rgb = source.converted(to: target, intent: .defaultIntent, options: nil)?.components,
               rgb.count == 4 {
                return (Double(rgb[0]), Double(rgb[1]), Double(rgb[2]), Double(rgb[3]))
            }
            #endif
            return AppearanceResolvedSRGBA.resolve(color)
        }

        func resolved(reusing components: Channels? = nil) -> (Color, HSL?) {
            let hsl = ColorCache.shared.hsl(for: key) {
                guard let rgba = components ?? channels() else { return nil }
                return SRGBColorConversion.appearanceHSL(rgba)
            }
            return (color, hsl)
        }
    }
}

//
//  Color+Gradient.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 11.03.25.
//
//  Description:
//  Provides utilities for generating and manipulating color gradients.
//
//  Features:
//  - Linear gradient generation between colors
//  - Color interpolation in different color spaces (RGB, HSL, LAB)
//  - Gradient palette generation with customizable steps
//  - Complementary and analogous gradient generation
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// Extension providing gradient generation and color interpolation functionality.
///
/// This extension adds sophisticated gradient generation capabilities to SwiftUI's Color type,
/// supporting multiple color spaces and gradient types:
///
/// - Linear gradients between any two colors
/// - Complementary gradients using color wheel theory
/// - Analogous gradients for harmonious transitions
/// - Triadic gradients for balanced color schemes
/// - Monochromatic gradients for subtle variations
///
/// All gradient generation methods support:
/// - Custom step counts for granular control
/// - Multiple color spaces (RGB, HSL, LAB)
/// - Caching for performance optimization
public extension Color {
    /// Creates a linear gradient between two colors with a specified number of steps.
    ///
    /// This method generates a smooth transition between two colors by interpolating
    /// in the specified color space. The resulting array includes both the start
    /// and end colors.
    ///
    /// Example:
    /// <!-- swift-example: linear -->
    /// ```swift
    /// let seed = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let gradient = seed.linearGradient(
    ///     to: Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5),
    ///     steps: 10,
    ///     in: .hsl
    /// )
    ///
    /// func linearPreview() -> some View {
    ///     LinearGradient(
    ///         gradient: Gradient(colors: gradient),
    ///         startPoint: .leading,
    ///         endPoint: .trailing
    ///     )
    /// }
    /// ```
    ///
    /// Compare a two-color ramp with related hues from a single seed.
    ///
    /// <!-- swift-example: gradient-family -->
    /// ```swift
    /// let seed = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// // Generate a simple linear gradient
    /// let colors = seed.linearGradient(to: Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5), steps: 10)
    ///
    /// // Create a complementary gradient
    /// let complementary = seed.complementaryGradient(steps: 10)
    ///
    /// // Generate an analogous color scheme
    /// let analogous = seed.analogousGradient(steps: 10, angle: 0.1)
    /// print(colors.count, complementary.count, analogous.count)
    /// ```
    ///
    /// - Parameters:
    ///   - to: The destination color to transition towards.
    ///   - steps: The number of colors to generate (minimum 2).
    ///   - colorSpace: The color space for interpolation (default: .rgb).
    /// - Returns: An array of colors representing the gradient steps.
    func linearGradient(to: Color, steps: Int, in colorSpace: GradientColorSpace = .rgb) -> [Color] {
        guard steps > 1 else { return [self] }

        var colors: [Color] = []
        colors.reserveCapacity(min(steps, 4_096))
        appendRamp(to: to, steps: steps, in: colorSpace, into: &colors)
        return colors
    }

    /// Creates a complementary gradient with a specified number of steps.
    ///
    /// Generates a gradient that transitions from the base color to its complement
    /// (opposite on the color wheel). This creates high-contrast, visually striking
    /// gradients that work well for highlighting important content.
    ///
    /// Example:
    /// <!-- swift-example: complementary -->
    /// ```swift
    /// let seed = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let gradient = seed.complementaryGradient(
    ///     steps: 10,
    ///     in: .hsl
    /// )
    ///
    /// func complementaryPreview() -> some View {
    ///     Rectangle()
    ///         .fill(
    ///             LinearGradient(
    ///                 gradient: Gradient(colors: gradient),
    ///                 startPoint: .topLeading,
    ///                 endPoint: .bottomTrailing
    ///             )
    ///         )
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - steps: The number of colors to generate (minimum 2).
    ///   - colorSpace: The color space for interpolation (default: .hsl).
    /// - Returns: An array of colors from this color to its complement.
    func complementaryGradient(steps: Int, in colorSpace: GradientColorSpace = .hsl) -> [Color] {
        guard steps > 1, let hsl = self.hslComponents() else { return [self] }

        // Create complementary color (opposite on the color wheel)
        let complementaryHue = fmod(hsl.hue + 0.5, 1.0)
        let complementaryColor = Self.companion(hue: complementaryHue, matching: hsl)

        return linearGradient(to: complementaryColor, steps: steps, in: colorSpace)
    }

    /// Creates an analogous gradient with a specified number of steps.
    ///
    /// Generates a gradient using colors that are adjacent on the color wheel.
    /// Analogous color schemes create harmonious, natural-looking transitions
    /// that are pleasing to the eye.
    ///
    /// Example:
    /// <!-- swift-example: analogous -->
    /// ```swift
    /// let seed = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let gradient = seed.analogousGradient(
    ///     steps: 10,
    ///     angle: 0.1,  // 36° total, centered on the seed
    ///     in: .hsl
    /// )
    ///
    /// func analogousPreview() -> some View {
    ///     Color.clear
    ///         .background(
    ///             LinearGradient(
    ///                 gradient: Gradient(colors: gradient),
    ///                 startPoint: .leading,
    ///                 endPoint: .trailing
    ///             )
    ///         )
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - steps: The number of colors to generate (minimum 2).
    ///   - angle: The angle on the color wheel to span (default: 30° or 0.0833).
    ///   - colorSpace: The color space for interpolation (default: .hsl).
    /// - Returns: An array of analogous colors forming a gradient.
    func analogousGradient(steps: Int, angle: CGFloat = 0.0833, in colorSpace: GradientColorSpace = .hsl) -> [Color] {
        guard steps > 1, let hsl = self.hslComponents() else { return [self] }

        // Calculate start and end hues for analogous colors
        let startHue = fmod(hsl.hue - angle / 2 + 1.0, 1.0)
        let endHue = fmod(hsl.hue + angle / 2, 1.0)

        let startColor = Self.companion(hue: startHue, matching: hsl)
        let endColor = Self.companion(hue: endHue, matching: hsl)

        return startColor.linearGradient(to: endColor, steps: steps, in: colorSpace)
    }

    /// Creates a triadic gradient with a specified number of steps.
    ///
    /// Generates a gradient using three colors evenly spaced around the color wheel
    /// (120° apart). Triadic color schemes are vibrant and balanced, even when using
    /// muted hues.
    ///
    /// Example:
    /// <!-- swift-example: triadic -->
    /// ```swift
    /// let seed = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let gradient = seed.triadicGradient(
    ///     steps: 7,  // Three segments share endpoints for 19 samples
    ///     in: .hsl
    /// )
    ///
    /// func triadicPreview() -> some View {
    ///     Circle()
    ///         .fill(
    ///             AngularGradient(
    ///                 gradient: Gradient(colors: gradient),
    ///                 center: .center
    ///             )
    ///         )
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - steps: The number of steps between each triadic color.
    ///   - colorSpace: The color space for interpolation (default: .hsl).
    /// - Returns: An array of colors forming a triadic gradient.
    func triadicGradient(steps: Int, in colorSpace: GradientColorSpace = .hsl) -> [Color] {
        guard steps > 1, let hsl = self.hslComponents() else { return [self] }

        // Create triadic colors (120° apart on the color wheel)
        let triad1Hue = fmod(hsl.hue + 1.0 / 3.0, 1.0)
        let triad2Hue = fmod(hsl.hue + 2.0 / 3.0, 1.0)

        let triad1 = Self.companion(hue: triad1Hue, matching: hsl)
        let triad2 = Self.companion(hue: triad2Hue, matching: hsl)

        return gradient(through: [self, triad1, triad2, self], steps: steps, in: colorSpace)
    }

    /// Creates a monochromatic gradient by varying the lightness.
    ///
    /// Generates a gradient by keeping the hue and saturation constant while varying
    /// the lightness. This creates subtle, professional-looking gradients perfect
    /// for backgrounds and non-distracting UI elements.
    ///
    /// Example:
    /// <!-- swift-example: monochromatic -->
    /// ```swift
    /// let seed = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let gradient = seed.monochromaticGradient(
    ///     steps: 8,
    ///     lightnessRange: 0.3...0.7  // More mid-tones
    /// )
    ///
    /// func monochromaticPreview() -> some View {
    ///     Rectangle()
    ///         .fill(
    ///             LinearGradient(
    ///                 gradient: Gradient(colors: gradient),
    ///                 startPoint: .top,
    ///                 endPoint: .bottom
    ///             )
    ///         )
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - steps: The number of colors to generate.
    ///   - lightnessRange: The range of lightness values (default: 0.1...0.9).
    /// - Returns: An array of colors forming a monochromatic gradient.
    func monochromaticGradient(steps: Int, lightnessRange: ClosedRange<CGFloat> = 0.1...0.9) -> [Color] {
        guard steps > 1, let hsl = self.hslComponents() else { return [self] }

        var colors: [Color] = []
        colors.reserveCapacity(min(steps, 4_096))
        let lightnessStep = (lightnessRange.upperBound - lightnessRange.lowerBound) / CGFloat(steps - 1)

        for step in 0..<steps {
            let lightness = lightnessRange.lowerBound + lightnessStep * CGFloat(step)
            colors.append(Color(hue: hsl.hue, saturation: hsl.saturation, lightness: lightness))
        }

        return colors
    }

    /// Creates a split-complementary gradient.
    ///
    /// Generates a gradient using a base color and two colors adjacent to its
    /// complement. This creates a high-contrast, vibrant scheme that's more
    /// balanced than a pure complementary gradient.
    ///
    /// Example:
    /// <!-- swift-example: split-complementary -->
    /// ```swift
    /// let seed = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let gradient = seed.splitComplementaryGradient(
    ///     steps: 8,
    ///     angle: 0.1  // 36° on either side of the complement
    /// )
    ///
    /// func splitPreview() -> some View {
    ///     Rectangle()
    ///         .fill(
    ///             AngularGradient(
    ///                 gradient: Gradient(colors: gradient),
    ///                 center: .center
    ///             )
    ///         )
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - steps: The number of steps between each color.
    ///   - angle: The angle of separation from the complement (default: 0.0833 or 30°).
    ///   - colorSpace: The color space for interpolation (default: .hsl).
    /// - Returns: An array of colors forming a split-complementary gradient.
    func splitComplementaryGradient(steps: Int, angle: CGFloat = 0.0833, in colorSpace: GradientColorSpace = .hsl) -> [Color] {
        guard steps > 1, let hsl = self.hslComponents() else { return [self] }

        // Calculate the complement and its adjacent colors
        let complementHue = fmod(hsl.hue + 0.5, 1.0)
        let split1Hue = fmod(complementHue - angle + 1.0, 1.0)
        let split2Hue = fmod(complementHue + angle, 1.0)

        let split1 = Self.companion(hue: split1Hue, matching: hsl)
        let split2 = Self.companion(hue: split2Hue, matching: hsl)

        return gradient(through: [self, split1, split2, self], steps: steps, in: colorSpace)
    }

    /// Creates a tetradic (double complementary) gradient.
    ///
    /// Generates a gradient using four colors arranged in two complementary
    /// pairs. This creates a rich, balanced color scheme with maximum contrast
    /// and variety.
    ///
    /// Example:
    /// <!-- swift-example: tetradic -->
    /// ```swift
    /// let seed = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let gradient = seed.tetradicGradient(
    ///     steps: 6,
    ///     angle: 0.25  // Four segments share endpoints for 21 samples
    /// )
    ///
    /// func tetradicPreview() -> some View {
    ///     Circle()
    ///         .fill(
    ///             AngularGradient(
    ///                 gradient: Gradient(colors: gradient),
    ///                 center: .center,
    ///                 startAngle: .degrees(0),
    ///                 endAngle: .degrees(360)
    ///             )
    ///         )
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - steps: The number of steps between each color.
    ///   - angle: The angle between complementary pairs (default: 0.25 or 90°).
    ///   - colorSpace: The color space for interpolation (default: .hsl).
    /// - Returns: An array of colors forming a tetradic gradient.
    func tetradicGradient(steps: Int, angle: CGFloat = 0.25, in colorSpace: GradientColorSpace = .hsl) -> [Color] {
        guard steps > 1, let hsl = self.hslComponents() else { return [self] }

        // Calculate the four tetradic colors
        let hue2 = fmod(hsl.hue + angle, 1.0)
        let hue3 = fmod(hsl.hue + 0.5, 1.0)
        let hue4 = fmod(hue2 + 0.5, 1.0)

        let color2 = Self.companion(hue: hue2, matching: hsl)
        let color3 = Self.companion(hue: hue3, matching: hsl)
        let color4 = Self.companion(hue: hue4, matching: hsl)

        return gradient(through: [self, color2, color3, color4, self], steps: steps, in: colorSpace)
    }

    private static func companion(hue: CGFloat, matching hsl: ColorCache.HSL) -> Color {
        // fmod keeps the dividend's sign. Wrap negative turns before the HSL initializer clamps them.
        Color(hue: hue < 0 ? hue + 1 : hue, saturation: hsl.saturation, lightness: hsl.lightness)
    }

    private func appendRamp(to end: Color, steps: Int, in space: GradientColorSpace, into output: inout [Color]) {
        // The previous segment already supplied the join.
        var ramp = ColorRamp(start: self, end: end, space: space)
        let first = output.isEmpty ? 0 : 1
        for step in first..<steps {
            let amount = CGFloat(step) / CGFloat(steps - 1)
            output.append(ramp.sample(amount))
        }
    }

    private func gradient(through stops: [Color], steps: Int, in colorSpace: GradientColorSpace) -> [Color] {
        var result: [Color] = []
        result.reserveCapacity(1 + (stops.count - 1) * min(steps - 1, 4_096))
        for (start, end) in zip(stops, stops.dropFirst()) {
            start.appendRamp(to: end, steps: steps, in: colorSpace, into: &result)
        }
        return result
    }
}

// MARK: - Color Interpolation
public extension Color {
    /// Interpolates between this color and another color.
    ///
    /// This method performs smooth color interpolation in the specified color space.
    /// Opacity is interpolated linearly in every color space, including the endpoints.
    /// Results are cached for performance when the same interpolation is requested multiple times.
    ///
    /// Example:
    /// <!-- swift-example: interpolation -->
    /// ```swift
    /// let start = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let end = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Get color 30% of the way from the start to the end color
    /// let interpolated = start.interpolated(
    ///     with: end,
    ///     amount: 0.3,
    ///     in: .hsl
    /// )
    /// print(interpolated.hslString() ?? "HSL unavailable")
    /// ```
    ///
    /// - Parameters:
    ///   - color: The destination color to interpolate towards.
    ///   - amount: The interpolation amount (0.0 = this color, 1.0 = destination).
    ///   - colorSpace: The color space for interpolation (default: .rgb).
    /// - Returns: The interpolated color.
    func interpolated(with color: Color, amount: CGFloat, in colorSpace: GradientColorSpace = .rgb) -> Color {
        var ramp = ColorRamp(start: self, end: color, space: colorSpace)
        return ramp.sample(max(0, min(1, amount)))
    }
}

private struct ColorRamp {
    let start: Color
    let end: Color
    let space: GradientColorSpace

    // A hit (including a caller-provided override) needs no endpoint conversions.
    private let startKey: ColorCache.ColorKey?
    private let endKey: ColorCache.ColorKey?
    private let token: String
    private lazy var interpolate = prepare()

    init(start: Color, end: Color, space: GradientColorSpace) {
        self.start = start
        self.end = end
        self.space = space
        startKey = ColorCache.ColorKey(start)
        endKey = ColorCache.ColorKey(end)
        token = space.cacheToken
    }

    mutating func sample(_ amount: CGFloat) -> Color {
        guard amount.isFinite, let startKey, let endKey else { return interpolate(amount) }
        let key = ColorCache.OperationKey(startKey, endKey, token: token, amount: Double(amount).bitPattern)
        return ColorCache.shared.interpolatedColor(for: key) { interpolate(amount) }
    }

    private func prepare() -> (CGFloat) -> Color {
        if space == .hsl, let interpolate = prepareHSL() { return interpolate }
        guard let first = ResolvedSRGBA.resolve(start), let last = ResolvedSRGBA.resolve(end) else {
            return { [start] _ in start }
        }

        let alphaSpan = last.alpha - first.alpha
        if space == .lab,
           let from = start.labComponents(resolving: first, key: startKey),
           let to = end.labComponents(resolving: last, key: endKey) {
            let span = (l: to.L - from.L, a: to.a - from.a, b: to.b - from.b)
            return { amount in
                let lightness = from.L + span.l * amount
                let a = from.a + span.a * amount
                let b = from.b + span.b * amount
                let alpha = first.alpha + alphaSpan * amount
                return Color(L: lightness, a: a, b: b).opacity(alpha)
            }
        }

        let red = last.red - first.red
        let green = last.green - first.green
        let blue = last.blue - first.blue
        return { amount in
            Color(
                .sRGB,
                red: first.red + red * amount,
                green: first.green + green * amount,
                blue: first.blue + blue * amount,
                opacity: first.alpha + alphaSpan * amount
            )
        }
    }

    private func prepareHSL() -> ((CGFloat) -> Color)? {
        guard let first = AppearanceResolvedSRGBA.resolve(start),
              let last = AppearanceResolvedSRGBA.resolve(end) else { return nil }
        let cache = ColorCache.shared
        guard let from = cache.hsl(for: startKey, compute: { SRGBColorConversion.appearanceHSL(first) }),
              let to = cache.hsl(for: endKey, compute: { SRGBColorConversion.appearanceHSL(last) }) else { return nil }
        var hue1 = from.hue
        var hue2 = to.hue
        if abs(hue2 - hue1) > 0.5 {
            if hue1 > hue2 {
                hue2 += 1
            } else {
                hue1 += 1
            }
        }
        let hueSpan = hue2 - hue1
        let saturationSpan = to.saturation - from.saturation
        let lightnessSpan = to.lightness - from.lightness
        let alphaSpan = last.alpha - first.alpha
        return { [hue1] amount in
            let hue = fmod(hue1 + hueSpan * amount, 1)
            let saturation = from.saturation + saturationSpan * amount
            let lightness = from.lightness + lightnessSpan * amount
            let alpha = first.alpha + alphaSpan * amount
            return Color(hue: hue, saturation: saturation, lightness: lightness).opacity(alpha)
        }
    }
}

/// Defines the color spaces available for gradient interpolation.
///
/// Different color spaces can produce significantly different results when
/// creating gradients:
///
/// - `rgb`: Linear RGB interpolation. Best for technical accuracy and performance.
/// - `hsl`: Interpolation in Hue, Saturation, Lightness space. Creates more
///   natural-looking transitions, especially for hue changes.
/// - `lab`: Interpolation in CIE L*a*b* space. Produces perceptually uniform
///   gradients but is more computationally intensive.
///
/// Example:
/// <!-- swift-example: gradient-spaces -->
/// ```swift
/// let color1 = Color(.sRGB, red: 1, green: 0, blue: 0)
/// let color2 = Color(.sRGB, red: 0, green: 0, blue: 1)
/// let spaces: [GradientColorSpace] = [.rgb, .hsl, .lab]
/// let midpoints = spaces.map { color1.interpolated(with: color2, amount: 0.5, in: $0) }
/// for (space, midpoint) in zip(spaces, midpoints) {
///     print(space, midpoint.hexValue() ?? "Hex unavailable")
/// }
/// ```
///
/// `allCases` lists RGB, HSL, then LAB. Existing cases retain their relative order through 3.x.
public enum GradientColorSpace: CaseIterable {
    /// Linear RGB color space interpolation
    case rgb

    /// HSL (Hue, Saturation, Lightness) color space interpolation
    case hsl

    /// CIE L*a*b* color space interpolation
    case lab
}

extension GradientColorSpace {
    var cacheToken: String {
        switch self {
        case .rgb: "rgb"
        case .hsl: "hsl"
        case .lab: "lab"
        }
    }
}

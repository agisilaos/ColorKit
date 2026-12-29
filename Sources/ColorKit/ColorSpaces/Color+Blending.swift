//
//  Color+Blending.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 11.03.25.
//
//  Description:
//  Provides color blending operations similar to those found in graphic design software.
//
//  Features:
//  - Standard blending modes: Normal, Multiply, Screen, Overlay, etc.
//  - Alpha-aware blending
//  - Supports all color blending operations as SwiftUI Color extensions
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// Extension providing professional-grade color blending operations for SwiftUI's Color type.
///
/// This extension implements color blending modes commonly found in professional design
/// software like Adobe Photoshop, Sketch, and Figma. It supports:
///
/// - 12 standard blending modes (Normal, Multiply, Screen, etc.)
/// - Variable blend strength with the amount parameter
/// - Performance optimization through caching
/// - Alpha channel awareness
///
/// Key features:
/// - Professional-grade blending algorithms
/// - Cached results for better performance
/// - Blend alpha scales the effect; base alpha is preserved
/// - Photoshop-style blend modes
public extension Color {
    /// Blends this color with another color using a specific blending mode.
    ///
    /// This legacy method underlies the color-returning convenience methods.
    /// The receiver is the base; the argument is the blend operand. The mode operates
    /// on nonlinear sRGB channels, with its effect weighted by the clamped amount
    /// and blend alpha. Newly computed results preserve base alpha; this is not
    /// source-over compositing.
    ///
    /// Nonpositive amounts return the receiver immediately. Other finite amounts
    /// are clamped to 0–1, and unavailable inputs or nonfinite arithmetic return the receiver. Full-strength
    /// calls may return a legacy cached value. Use ``blendResult(with:mode:amount:)``
    /// to distinguish a computed result from an unavailable operation.
    ///
    /// It handles:
    /// - Proper color component extraction
    /// - Alpha channel calculations
    /// - Result caching for performance
    /// - Blend strength control
    ///
    /// Example:
    /// <!-- swift-example: blend-modes -->
    /// ```swift
    /// let base = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let blend = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Full strength multiply blend
    /// let result1 = base.blended(
    ///     with: blend,
    ///     mode: .multiply
    /// )
    ///
    /// // Partial overlay blend
    /// let result2 = base.blended(
    ///     with: blend,
    ///     mode: .overlay,
    ///     amount: 0.5
    /// )
    /// print(result1.hexValue() ?? "Unavailable", result2.hexValue() ?? "Unavailable")
    /// ```
    ///
    /// Chain blend operations by using each result as the next base.
    ///
    /// <!-- swift-example: blend-chain -->
    /// ```swift
    /// let background = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let foreground = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Simple blending
    /// let overlaid = background.overlay(with: foreground)
    ///
    /// // Partial strength blend
    /// let subtle = background.multiply(with: foreground, amount: 0.5)
    ///
    /// // Complex effects
    /// let effect = background
    ///     .screen(with: Color(white: 0.75), amount: 0.7)
    ///     .overlay(with: Color(white: 0.5, opacity: 0.3))
    ///     .softLight(with: Color(white: 0.25))
    /// for sample in [overlaid, subtle, effect] { print(sample.hexValue() ?? "Hex unavailable") }
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - mode: The ``BlendMode`` determining how colors are combined
    ///   - amount: The blend strength, from 0.0 (no effect) to 1.0 (full effect)
    /// - Returns: The resulting blended color
    func blended(with color: Color, mode: BlendMode, amount: CGFloat = 1.0) -> Color {
        // If amount is 0, return the original color (no blending)
        if amount <= 0 {
            return self
        }

        let cacheMode = amount >= 1 ? mode.cacheToken : nil
        if let cacheMode,
           let cached = ColorCache.shared.getCachedBlendedColor(color1: self, with: color, blendMode: cacheMode) {
            return cached
        }

        // Resolve both colors through the resolved sRGBA snapshot. Reading raw cgColor
        // components treated a wider-gamut color as though it were sRGB and rejected
        // grayscale outright, which silently returned this color unblended.
        guard let base = ResolvedSRGBA.resolve(self),
              let blend = ResolvedSRGBA.resolve(color) else {
            return self
        }

        let mixed = mode.blend(base: (base.red, base.green, base.blue), blend: (blend.red, blend.green, blend.blue))
        let rgb = base.mixing(mixed, amount: max(0, min(1, amount)), alpha: blend.alpha)
        guard Float(rgb.r).isFinite, Float(rgb.g).isFinite, Float(rgb.b).isFinite else {
            // SwiftUI narrows channels to Float. Keep these out of the platform color cache.
            return base.extendedColor(rgb) ?? self
        }
        let resultColor = Color(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: base.alpha)

        if let cacheMode {
            ColorCache.shared.cacheBlendedColor(color1: self, with: color, blendMode: cacheMode, result: resultColor)
        }

        return resultColor
    }

    /// Moves the base RGB channels toward the blend RGB channels.
    ///
    /// The effect is weighted by blend amount and blend opacity. Newly computed
    /// results preserve base opacity; this is not source-over alpha compositing.
    /// Uses the legacy clamping, fallback, and caching behavior of ``blended(with:mode:amount:)``.
    ///
    /// Example:
    /// <!-- swift-example: normal -->
    /// ```swift
    /// let base = Color(.sRGB, red: 0, green: 0, blue: 1)
    /// let blend = Color(.sRGB, red: 1, green: 0, blue: 0, opacity: 0.5)
    ///
    /// // Half of the blend color contributes at full strength.
    /// let result1 = base.normal(with: blend)
    ///
    /// // At 70% strength, the effective contribution is 35%.
    /// let result2 = base.normal(
    ///     with: blend,
    ///     amount: 0.7
    /// )
    /// print(result1.hexValue() ?? "Unavailable", result2.hexValue() ?? "Unavailable")
    /// ```
    ///
    /// - Parameters:
    ///   - color: The blend operand applied to the base receiver
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func normal(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .normal, amount: amount)
    }

    /// Performs multiply blending, which darkens the image by multiplying color values.
    ///
    /// Multiply blending multiplies each color component, resulting in a darker color.
    /// White has no effect, and black results in black.
    ///
    /// Example:
    /// <!-- swift-example: multiply -->
    /// ```swift
    /// let background = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let shadow = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Scale each channel by the shadow.
    /// let darkened = background.multiply(with: shadow, amount: 0.5)
    /// print(darkened.hexValue() ?? "Hex unavailable") // #38508FFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func multiply(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .multiply, amount: amount)
    }

    /// Performs screen blending, which lightens by multiplying inverse values.
    ///
    /// Screen blending is the opposite of multiply - it multiplies the complements
    /// of the colors, resulting in a brighter color. Black has no effect, and
    /// white results in white.
    ///
    /// Example:
    /// <!-- swift-example: screen -->
    /// ```swift
    /// let background = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let highlight = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Screen lifts the darker channels.
    /// let lightened = background.screen(with: highlight, amount: 0.5)
    /// print(lightened.hexValue() ?? "Hex unavailable") // #878FCFFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func screen(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .screen, amount: amount)
    }

    /// Performs overlay blending, which combines multiply and screen effects.
    ///
    /// Overlay blending combines multiply and screen modes. Light base colors become
    /// lighter, and dark base colors become darker. This creates high contrast while
    /// preserving highlights and shadows.
    ///
    /// Example:
    /// <!-- swift-example: overlay -->
    /// ```swift
    /// let photo = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let contrast = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Overlay branches on the base channel.
    /// let enhanced = photo.overlay(with: contrast, amount: 0.5)
    /// print(enhanced.hexValue() ?? "Hex unavailable") // #5060BFFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func overlay(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .overlay, amount: amount)
    }

    /// Performs darken blending, which keeps the darker value for each channel.
    ///
    /// Darken blending compares each component of the base and blend colors,
    /// keeping whichever is darker. White has no effect.
    ///
    /// Example:
    /// <!-- swift-example: darken -->
    /// ```swift
    /// let image = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let shadow = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Keep the smaller value in each channel.
    /// let darkened = image.darken(with: shadow, amount: 0.5)
    /// print(darkened.hexValue() ?? "Hex unavailable") // #40609FFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func darken(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .darken, amount: amount)
    }

    /// Performs lighten blending, which keeps the lighter value for each channel.
    ///
    /// Lighten blending compares each component of the base and blend colors,
    /// keeping whichever is lighter. Black has no effect.
    ///
    /// Example:
    /// <!-- swift-example: lighten -->
    /// ```swift
    /// let image = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let highlight = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Keep the larger value in each channel.
    /// let lightened = image.lighten(with: highlight, amount: 0.5)
    /// print(lightened.hexValue() ?? "Hex unavailable") // #8080BFFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func lighten(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .lighten, amount: amount)
    }

    /// Performs color dodge blending, which brightens the base color by decreasing contrast.
    ///
    /// Color dodge divides the base color by the inverse of the blend color.
    /// This brightens the base color while preserving blacks. The effect is
    /// similar to photographically "dodging" an image.
    /// A zero base channel remains zero even when the blend channel is one.
    ///
    /// Example:
    /// <!-- swift-example: dodge -->
    /// ```swift
    /// let photo = Color(.sRGB, red: 0, green: 0.5, blue: 0.75)
    /// let light = Color.white
    ///
    /// // A zero base channel stays zero even with white.
    /// let dodged = photo.colorDodge(with: light, amount: 0.5)
    /// print(dodged.hexValue() ?? "Hex unavailable") // #00BFDFFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func colorDodge(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .colorDodge, amount: amount)
    }

    /// Performs color burn blending, which darkens the base color by increasing contrast.
    ///
    /// Color burn inverts the base color, divides by the blend color, and inverts
    /// the result. This darkens the base color while preserving whites. The effect
    /// is similar to photographically "burning" an image.
    /// A base channel of one remains one even when the blend channel is zero.
    ///
    /// Example:
    /// <!-- swift-example: burn -->
    /// ```swift
    /// let photo = Color(.sRGB, red: 0.25, green: 0.5, blue: 1)
    /// let dark = Color.black
    ///
    /// // A full base channel stays full even with black.
    /// let burned = photo.colorBurn(with: dark, amount: 0.5)
    /// print(burned.hexValue() ?? "Hex unavailable") // #2040FFFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func colorBurn(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .colorBurn, amount: amount)
    }

    /// Performs hard light blending, similar to overlay but with the layers swapped.
    ///
    /// Hard light is similar to overlay, but with the blend and base colors swapped.
    /// Light blend colors make the result lighter, dark blend colors make it darker.
    /// The effect is similar to shining a harsh spotlight on the base color.
    ///
    /// Example:
    /// <!-- swift-example: hard-light -->
    /// ```swift
    /// let image = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let light = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Hard light branches on the lighting color.
    /// let lit = image.hardLight(with: light, amount: 0.5)
    /// print(lit.hexValue() ?? "Hex unavailable") // #7060BFFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func hardLight(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .hardLight, amount: amount)
    }

    /// Performs soft light blending, a softer version of hard light.
    ///
    /// Soft light is similar to hard light but produces a more subtle effect.
    /// The result is similar to shining a diffused spotlight on the base color.
    /// It's useful for gentle lighting adjustments.
    ///
    /// Example:
    /// <!-- swift-example: soft-light -->
    /// ```swift
    /// let image = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let light = Color.white
    ///
    /// // Soft light lifts midtones more gently than hard light.
    /// let lit = image.softLight(with: light, amount: 0.5)
    /// print(lit.hexValue() ?? "Hex unavailable") // #609ACEFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func softLight(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .softLight, amount: amount)
    }

    /// Performs difference blending, which subtracts the darker from the lighter value.
    ///
    /// Difference blending subtracts the blend color from the base color (or vice versa)
    /// and takes the absolute value. Blending with white inverts the base color,
    /// while blending with black has no effect.
    ///
    /// Example:
    /// <!-- swift-example: difference -->
    /// ```swift
    /// let color1 = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let color2 = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Take the absolute channel differences.
    /// let diff = color1.difference(with: color2, amount: 0.5)
    /// print(diff.hexValue() ?? "Hex unavailable") // #606080FF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func difference(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .difference, amount: amount)
    }

    /// Performs exclusion blending, similar to difference but with lower contrast.
    ///
    /// Exclusion is similar to difference but produces a lower contrast result.
    /// Like difference, blending with white inverts the base color, and blending
    /// with black has no effect.
    ///
    /// Example:
    /// <!-- swift-example: exclusion -->
    /// ```swift
    /// let color1 = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
    /// let color2 = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
    ///
    /// // Exclusion produces a softer inversion than difference.
    /// let excluded = color1.exclusion(with: color2, amount: 0.5)
    /// print(excluded.hexValue() ?? "Hex unavailable") // #70809FFF
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to blend with this color
    ///   - amount: The blend strength (0.0 to 1.0); blend alpha further scales the effect
    /// - Returns: The blended color
    func exclusion(with color: Color, amount: CGFloat = 1.0) -> Color {
        return blended(with: color, mode: .exclusion, amount: amount)
    }
}

/// An unambiguous name for ColorKit's color blending modes.
///
/// Use this spelling for explicit client types when importing both SwiftUI and ColorKit.
/// It aliases ``BlendMode``; existing cases, signatures, and behavior are unchanged.
public typealias ColorBlendMode = BlendMode

/// Defines the available color blending modes in ColorKit.
///
/// `ColorBlendMode` provides a comprehensive set of blending operations similar to
/// those found in professional design software. Each mode defines how colors
/// are combined mathematically.
///
/// The available modes are:
/// - `normal`: Moves base RGB toward blend RGB; the blend operation preserves base alpha
/// - `multiply`: Darkens by multiplying values
/// - `screen`: Lightens by multiplying inverse values
/// - `overlay`: Combines multiply and screen
/// - `darken`: Keeps darker values
/// - `lighten`: Keeps lighter values
/// - `colorDodge`: Brightens by decreasing contrast
/// - `colorBurn`: Darkens by increasing contrast
/// - `hardLight`: Similar to overlay but with layers swapped
/// - `softLight`: Softer version of hard light
/// - `difference`: Subtracts darker from lighter
/// - `exclusion`: Similar to difference but lower contrast
///
/// Example usage:
/// <!-- swift-example: blend-list -->
/// ```swift
/// let background = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
/// let foreground = Color(.sRGB, red: 0.75, green: 0.25, blue: 0.5)
///
/// let effects: [ColorBlendMode] = [.multiply, .screen, .overlay]
/// let swatches = effects.map { background.blended(with: foreground, mode: $0) }
/// for (mode, swatch) in zip(effects, swatches) {
///     print(mode, swatch.hexValue() ?? "Hex unavailable")
/// }
/// ```
public enum BlendMode {
    /// Uses the blend RGB channels as the mode target.
    /// Blend operations weight this target by amount and blend alpha, preserving base alpha.
    /// This is not source-over alpha compositing.
    case normal

    /// Multiply blending (darkens by multiplying values).
    case multiply

    /// Screen blending (lightens by multiplying inverse values).
    case screen

    /// Overlay blending (combines multiply and screen).
    case overlay

    /// Darken blending (keeps the darker value for each channel).
    case darken

    /// Lighten blending (keeps the lighter value for each channel).
    case lighten

    /// Color dodge blending (brightens by decreasing contrast).
    case colorDodge

    /// Color burn blending (darkens by increasing contrast).
    case colorBurn

    /// Hard light blending (similar to overlay but with layers swapped).
    case hardLight

    /// Soft light blending (softer version of hard light).
    case softLight

    /// Difference blending (subtracts darker from lighter).
    case difference

    /// Exclusion blending (similar to difference but with lower contrast).
    case exclusion

    /// Applies the blend mode to a base color and a blend color.
    ///
    /// This method implements the mathematical operations for each blend mode.
    /// It works with individual RGB components to create the blended result.
    ///
    /// Example:
    /// ```swift
    /// let mode = ColorBlendMode.overlay
    /// let base = (r: 0.5, g: 0.2, b: 0.8)
    /// let blend = (r: 0.3, g: 0.9, b: 0.1)
    ///
    /// let result = mode.blend(base: base, blend: blend)
    /// print("R: \(result.r), G: \(result.g), B: \(result.b)")
    /// ```
    ///
    /// - Parameters:
    ///   - base: A tuple containing the base color's RGB components
    ///   - blend: A tuple containing the blend color's RGB components
    /// - Returns: A tuple containing the resulting RGB components
    func blend(base: (r: CGFloat, g: CGFloat, b: CGFloat), blend: (r: CGFloat, g: CGFloat, b: CGFloat)) -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        switch self {
        case .normal:
            return blend

        case .multiply:
            return (
                r: base.r * blend.r,
                g: base.g * blend.g,
                b: base.b * blend.b
            )

        case .screen:
            return (
                r: 1 - (1 - base.r) * (1 - blend.r),
                g: 1 - (1 - base.g) * (1 - blend.g),
                b: 1 - (1 - base.b) * (1 - blend.b)
            )

        case .overlay:
            return (
                r: overlayComponent(base: base.r, blend: blend.r),
                g: overlayComponent(base: base.g, blend: blend.g),
                b: overlayComponent(base: base.b, blend: blend.b)
            )

        case .darken:
            return (
                r: min(base.r, blend.r),
                g: min(base.g, blend.g),
                b: min(base.b, blend.b)
            )

        case .lighten:
            return (
                r: max(base.r, blend.r),
                g: max(base.g, blend.g),
                b: max(base.b, blend.b)
            )

        case .colorDodge:
            return (
                r: colorDodgeComponent(base: base.r, blend: blend.r),
                g: colorDodgeComponent(base: base.g, blend: blend.g),
                b: colorDodgeComponent(base: base.b, blend: blend.b)
            )

        case .colorBurn:
            return (
                r: colorBurnComponent(base: base.r, blend: blend.r),
                g: colorBurnComponent(base: base.g, blend: blend.g),
                b: colorBurnComponent(base: base.b, blend: blend.b)
            )

        case .hardLight:
            return (
                r: hardLightComponent(base: base.r, blend: blend.r),
                g: hardLightComponent(base: base.g, blend: blend.g),
                b: hardLightComponent(base: base.b, blend: blend.b)
            )

        case .softLight:
            return (
                r: softLightComponent(base: base.r, blend: blend.r),
                g: softLightComponent(base: base.g, blend: blend.g),
                b: softLightComponent(base: base.b, blend: blend.b)
            )

        case .difference:
            return (
                r: abs(base.r - blend.r),
                g: abs(base.g - blend.g),
                b: abs(base.b - blend.b)
            )

        case .exclusion:
            return (
                r: base.r + blend.r - 2 * base.r * blend.r,
                g: base.g + blend.g - 2 * base.g * blend.g,
                b: base.b + blend.b - 2 * base.b * blend.b
            )
        }
    }

    // MARK: - Helper Functions

    /// Helper function for overlay and hard light blending
    private func overlayComponent(base: CGFloat, blend: CGFloat) -> CGFloat {
        if base < 0.5 {
            return 2 * base * blend
        } else {
            return 1 - 2 * (1 - base) * (1 - blend)
        }
    }

    /// Helper function for hard light blending
    private func hardLightComponent(base: CGFloat, blend: CGFloat) -> CGFloat {
        return overlayComponent(base: blend, blend: base)
    }

    /// Helper function for soft light blending
    private func softLightComponent(base: CGFloat, blend: CGFloat) -> CGFloat {
        if blend < 0.5 {
            return base - (1 - 2 * blend) * base * (1 - base)
        } else {
            let d = base <= 0.25 ? ((16 * base - 12) * base + 4) * base : sqrt(base)
            return base + (2 * blend - 1) * (d - base)
        }
    }

    /// Helper function for color dodge blending
    private func colorDodgeComponent(base: CGFloat, blend: CGFloat) -> CGFloat {
        if base == 0 {
            return 0
        } else if blend >= 1 {
            return 1
        } else if blend <= 0 {
            return base
        } else {
            return min(1, base / (1 - blend))
        }
    }

    /// Helper function for color burn blending
    private func colorBurnComponent(base: CGFloat, blend: CGFloat) -> CGFloat {
        if base == 1 {
            return 1
        } else if blend <= 0 {
            return 0
        } else if blend >= 1 {
            return base
        } else {
            return 1 - min(1, (1 - base) / blend)
        }
    }
}

extension BlendMode {
    var cacheToken: String {
        switch self {
        case .normal: "normal"
        case .multiply: "multiply"
        case .screen: "screen"
        case .overlay: "overlay"
        case .darken: "darken"
        case .lighten: "lighten"
        case .colorDodge: "colorDodge"
        case .colorBurn: "colorBurn"
        case .hardLight: "hardLight"
        case .softLight: "softLight"
        case .difference: "difference"
        case .exclusion: "exclusion"
        }
    }
}

extension ResolvedSRGBA {
    typealias BlendChannels = (r: CGFloat, g: CGFloat, b: CGFloat)

    func mixing(_ channels: BlendChannels, amount: CGFloat, alpha: CGFloat) -> BlendChannels {
        (
            red + (channels.r - red) * amount * alpha,
            green + (channels.g - green) * amount * alpha,
            blue + (channels.b - blue) * amount * alpha
        )
    }
}

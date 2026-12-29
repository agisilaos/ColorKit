//
//  ColorSpaceConverter.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 25.03.25.
//
//  Description:
//  A utility for converting colors between different color spaces.
//
//  Features:
//  - Convert colors between RGB, HSL, HSB, CMYK, LAB, and XYZ color spaces
//
//  License:
//  MIT License. See LICENSE file for details.

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// A utility for converting colors between different color spaces.
///
/// `ColorSpaceConverter` provides methods to convert colors between various color spaces including:
/// - RGB (Red, Green, Blue)
/// - HSL (Hue, Saturation, Lightness)
/// - HSB (Hue, Saturation, Brightness)
/// - CMYK (Cyan, Magenta, Yellow, Key)
/// - LAB (Lightness, a*, b*)
/// - XYZ (CIE XYZ)
///
/// Example usage:
/// <!-- swift-example: converter-lab -->
/// ```swift
/// let color = Color(.sRGB, red: 1, green: 0, blue: 0)
/// let converter = ColorSpaceConverter(color: color)
/// let components = converter.getAllColorComponents()
///
/// // Read the D65 coordinates for fixed red.
/// let lab = components.lab
/// print("L: \(lab.l), a: \(lab.a), b: \(lab.b)")
/// ```
public struct ColorSpaceConverter {
    private let color: Color

    /// Creates a new color space converter for a specific color.
    /// - Parameter color: The color to convert between different color spaces.
    public init(color: Color) {
        self.color = color
    }

    /// Returns aggregate color components, including compatibility substitutions.
    ///
    /// This method converts the color to all supported color spaces and returns their components
    /// in a single structure. This is useful when you need to analyze or compare a color across
    /// different color spaces.
    /// RGB uses `Color.rgbaComponents()`, including appearance resolution, platform gamut
    /// handling, and the all-zero failure tuple. Failed HSL and CMYK conversions each
    /// substitute zero tuples. HSB uses platform hue extraction into zero-initialized
    /// components without exposing conversion success.
    ///
    /// LAB and XYZ are derived from the RGB tuple, even when that tuple is a fallback;
    /// they do not call the optional `Color.labComponents()`. They share its D65 formula,
    /// but not its resolution or failure policy. XYZ uses reference-white Y = 100.
    /// No field identifies substitutions. Use individual optional conversions when
    /// their availability matters; a zero coordinate alone is not evidence of success.
    ///
    /// Example:
    /// <!-- swift-example: aggregate-components -->
    /// ```swift
    /// let converter = ColorSpaceConverter(color: Color(white: 1))
    /// let components = converter.getAllColorComponents()
    ///
    /// // RGB channels use 0...1.
    /// print("R: \(components.rgb.red), G: \(components.rgb.green), B: \(components.rgb.blue)")
    ///
    /// // XYZ uses Y = 100 for reference white.
    /// print("Y", components.xyz.y)
    ///
    /// // LAB uses L* = 100 for reference white.
    /// print("L: \(components.lab.l), a: \(components.lab.a), b: \(components.lab.b)")
    /// ```
    ///
    /// - Returns: A ``ColorComponents`` structure containing all color space representations
    public func getAllColorComponents() -> ColorComponents {
        let platform = AppearanceResolvedSRGBA.platformColor(color)
        let resolved = platform.flatMap { AppearanceResolvedSRGBA.components(of: $0) }
        let rgb = resolved ?? (red: 0, green: 0, blue: 0, alpha: 0)
        let hsl = color.hslComponents(resolving: resolved) ?? (hue: 0, saturation: 0, lightness: 0)

        // Get HSB
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0

        platform?.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)

        let hsb = (hue: Double(hue), saturation: Double(saturation), brightness: Double(brightness))

        // Get CMYK
        let cmykComponents = color.cmykComponents() ?? (cyan: 0, magenta: 0, yellow: 0, key: 0)
        let cmyk = (
            cyan: Double(cmykComponents.cyan),
            magenta: Double(cmykComponents.magenta),
            yellow: Double(cmykComponents.yellow),
            key: Double(cmykComponents.key)
        )

        let xyz = SRGBColorConversion.xyz(from: (rgb.red, rgb.green, rgb.blue))
        let lab = SRGBColorConversion.lab(from: xyz)

        return ColorComponents(
            rgb: rgb,
            hsl: (Double(hsl.hue), Double(hsl.saturation), Double(hsl.lightness)),
            hsb: hsb,
            cmyk: cmyk,
            lab: lab,
            xyz: (x: xyz.x * 100, y: xyz.y * 100, z: xyz.z * 100)
        )
    }
}

/// Pure sRGB/D65 conversions. Internal XYZ uses reference-white Y = 1.
enum SRGBColorConversion {
    typealias RGB = (red: Double, green: Double, blue: Double)
    static let d65 = (x: 0.95047, y: 1.0, z: 1.08883)

    static func encoded(_ value: CGFloat) -> CGFloat {
        value > 0.0031308 ? 1.055 * pow(value, 1 / 2.4) - 0.055 : 12.92 * value
    }

    static func hsl(
        from rgb: (red: Double, green: Double, blue: Double)
    ) -> (hue: Double, saturation: Double, lightness: Double) {
        let maximum = max(rgb.red, rgb.green, rgb.blue)
        let minimum = min(rgb.red, rgb.green, rgb.blue)
        let chroma = maximum - minimum
        let lightness = (maximum + minimum) / 2

        guard chroma != 0 else { return (hue: 0, saturation: 0, lightness: lightness) }

        let saturation = lightness > 0.5
            ? chroma / (2 - maximum - minimum)
            : chroma / (maximum + minimum)
        let hue = ResolvedSRGBA.hue(of: rgb, maximum: maximum, chroma: chroma)
        return (hue: hue, saturation: saturation, lightness: lightness)
    }

    static func xyz(from rgb: (red: Double, green: Double, blue: Double)) -> (x: Double, y: Double, z: Double) {
        let linear = linearRGB(rgb)
        return ResolvedSRGBA.xyzFromLinearRGB(linear.red, linear.green, linear.blue)
    }

    static func linearRGB(_ rgb: RGB) -> RGB {
        (wcagLinearized(rgb.red), wcagLinearized(rgb.green), wcagLinearized(rgb.blue))
    }

    static func lab(from xyz: (x: Double, y: Double, z: Double)) -> (l: Double, a: Double, b: Double) {
        // Keep the existing LAB threshold and slope, also used by the inverse.
        func transform(_ value: Double) -> Double {
            value > 0.008856 ? pow(value, 1.0 / 3.0) : 7.787 * value + 16.0 / 116.0
        }

        let fx = transform(xyz.x / d65.x)
        let fy = transform(xyz.y)
        let fz = transform(xyz.z / d65.z)

        return (l: 116 * fy - 16, a: 500 * (fx - fy), b: 200 * (fy - fz))
    }

    static func wcagContrastRatio(
        between first: (red: Double, green: Double, blue: Double),
        and second: (red: Double, green: Double, blue: Double)
    ) -> Double {
        contrastRatio(wcagRelativeLuminance(first), wcagRelativeLuminance(second))
    }

    static func contrastRatio(_ firstLuminance: Double, _ secondLuminance: Double) -> Double {
        let lighter = max(firstLuminance, secondLuminance)
        let darker = min(firstLuminance, secondLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    static func wcagRelativeLuminance(
        _ rgb: (red: Double, green: Double, blue: Double)
    ) -> Double {
        luminance(linear: linearRGB(rgb))
    }

    static func luminance(linear: RGB) -> Double {
        0.2126 * linear.red + 0.7152 * linear.green + 0.0722 * linear.blue
    }

    static func wcagLinearized(_ component: Double) -> Double {
        component <= 0.04045
            ? component / 12.92
            : pow((component + 0.055) / 1.055, 2.4)
    }
}

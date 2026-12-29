//
//  ColorComponents.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 25.03.25.
//
//  Description:
//  Provides a structure to represent color components in various color spaces.
//
//  Features:
//  - RGB color components
//  - HSL color components
//  - HSB color components
//  - CMYK color components
//  - LAB color components
//  - XYZ color components
//
//  License:
//  MIT License. See LICENSE file for details.

import fenv_h

/// Aggregate color representations without per-conversion availability.
///
/// Values from ``ColorSpaceConverter/getAllColorComponents()`` may contain compatibility
/// substitutions. Zero components do not establish that conversion succeeded.
public struct ColorComponents: Sendable {
    /// RGB color components
    public let rgb: (red: Double, green: Double, blue: Double, alpha: Double)
    /// HSL color components
    public let hsl: (hue: Double, saturation: Double, lightness: Double)
    /// HSB color components
    public let hsb: (hue: Double, saturation: Double, brightness: Double)
    /// CMYK color components
    public let cmyk: (cyan: Double, magenta: Double, yellow: Double, key: Double)
    /// LAB color components
    public let lab: (l: Double, a: Double, b: Double)
    /// XYZ color components
    public let xyz: (x: Double, y: Double, z: Double)

    /// A human-readable description of the color components
    public var description: String {
        // Foundation observes the thread's rounding mode. Only reuse nearest-mode results.
        guard fegetround() == FE_TONEAREST else { return foundationDescription() }
        if let text = Self.descriptionCache.lookup(matching: matches) { return text }
        return cacheDescription()
    }

    private static let descriptionCache = ColorDescriptionCache<Self>()

    @inline(never)
    private func cacheDescription() -> String {
        let text = formattedDescription()
        Self.descriptionCache.store(text, for: self)
        return text
    }

    // Numeric equality would conflate 0.00 and -0.00. Compare the unscaled inputs.
    private func matches(_ other: ColorComponents) -> Bool {
        rgb.red.bitPattern == other.rgb.red.bitPattern &&
        rgb.green.bitPattern == other.rgb.green.bitPattern &&
        rgb.blue.bitPattern == other.rgb.blue.bitPattern &&
        rgb.alpha.bitPattern == other.rgb.alpha.bitPattern &&
        hsl.hue.bitPattern == other.hsl.hue.bitPattern &&
        hsl.saturation.bitPattern == other.hsl.saturation.bitPattern &&
        hsl.lightness.bitPattern == other.hsl.lightness.bitPattern &&
        hsb.hue.bitPattern == other.hsb.hue.bitPattern &&
        hsb.saturation.bitPattern == other.hsb.saturation.bitPattern &&
        hsb.brightness.bitPattern == other.hsb.brightness.bitPattern &&
        cmyk.cyan.bitPattern == other.cmyk.cyan.bitPattern &&
        cmyk.magenta.bitPattern == other.cmyk.magenta.bitPattern &&
        cmyk.yellow.bitPattern == other.cmyk.yellow.bitPattern &&
        cmyk.key.bitPattern == other.cmyk.key.bitPattern &&
        lab.l.bitPattern == other.lab.l.bitPattern &&
        lab.a.bitPattern == other.lab.a.bitPattern &&
        lab.b.bitPattern == other.lab.b.bitPattern &&
        xyz.x.bitPattern == other.xyz.x.bitPattern &&
        xyz.y.bitPattern == other.xyz.y.bitPattern &&
        xyz.z.bitPattern == other.xyz.z.bitPattern
    }

    private func formattedDescription() -> String {
        // 244 literal bytes plus room to store eight bytes at each of 23 fields.
        // Every write checks capacity, so future template growth safely falls back.
        let result = String(unsafeUninitializedCapacity: 244 + 23 * 8) { buffer in
            var writer = ComponentBuffer(buffer: buffer)
            writeFields(to: &writer)
            return writer.failed ? 0 : writer.offset
        }
        return result.isEmpty ? foundationDescription() : result
    }

    private func foundationDescription() -> String {
        var writer = FoundationText()
        writeFields(to: &writer)
        return writer.text
    }

    private func writeFields<Writer: ComponentWriter>(to writer: inout Writer) {
        writer.field("RGB:\n- Red: ", rgb.red * 255)
        writer.field(" (", rgb.red)
        writer.field(")\n- Green: ", rgb.green * 255)
        writer.field(" (", rgb.green)
        writer.field(")\n- Blue: ", rgb.blue * 255)
        writer.field(" (", rgb.blue)
        writer.field(")\n- Alpha: ", rgb.alpha)
        writer.field("\n\nHSL:\n- Hue: ", hsl.hue * 360)
        writer.field("°\n- Saturation: ", hsl.saturation * 100)
        writer.field("%\n- Lightness: ", hsl.lightness * 100)
        writer.field("%\n\nHSB:\n- Hue: ", hsb.hue * 360)
        writer.field("°\n- Saturation: ", hsb.saturation * 100)
        writer.field("%\n- Brightness: ", hsb.brightness * 100)
        writer.field("%\n\nCMYK:\n- Cyan: ", cmyk.cyan * 100)
        writer.field("%\n- Magenta: ", cmyk.magenta * 100)
        writer.field("%\n- Yellow: ", cmyk.yellow * 100)
        writer.field("%\n- Key: ", cmyk.key * 100)
        writer.field("%\n\nLAB:\n- L: ", lab.l)
        writer.field("\n- a: ", lab.a)
        writer.field("\n- b: ", lab.b)
        writer.field("\n\nXYZ:\n- X: ", xyz.x)
        writer.field("\n- Y: ", xyz.y)
        writer.field("\n- Z: ", xyz.z)
    }
}

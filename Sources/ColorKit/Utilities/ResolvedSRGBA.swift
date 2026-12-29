import CoreGraphics
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// A finite, nonlinear sRGB snapshot with unpremultiplied alpha.
/// RGB may extend beyond 0–1; consumers decide whether that range is representable.
struct ResolvedSRGBA {
    static let standardSpace = CGColorSpace(name: CGColorSpace.sRGB)
    static let extendedSpace = CGColorSpace(name: CGColorSpace.extendedSRGB)

    let red: CGFloat
    let green: CGFloat
    let blue: CGFloat
    let alpha: CGFloat

    var isInSRGBGamut: Bool {
        (0...1).contains(red) && (0...1).contains(green) && (0...1).contains(blue)
    }

    init?(sRGBComponents components: [CGFloat]) {
        guard components.count == 4,
              components.allSatisfy({ $0.isFinite }),
              (0...1).contains(components[3]) else { return nil }
        red = components[0]
        green = components[1]
        blue = components[2]
        alpha = components[3]
    }

    /// Resolves fixed RGB or grayscale inputs without consulting appearance or caches.
    static func resolve(_ color: Color) -> Self? {
        guard case let .success(snapshot) = resolveResult(color) else { return nil }
        return snapshot
    }

    /// Uses the same fixed resolution policy while retaining its first observable blocker.
    static func bounded(_ color: Color) -> Self? {
        guard let value = resolve(color), value.isInSRGBGamut else { return nil }
        return value
    }

    static func resolveResult(_ color: Color) -> Result<Self, ColorConversionIssue> {
        guard let source = color.cgColor else { return .failure(.unresolvedInput) }
        guard let space = source.colorSpace,
              space.model == .rgb || space.model == .monochrome else {
            return .failure(.unsupportedColorModel)
        }
        guard let components = source.components,
              components.count == space.numberOfComponents + 1 else { return .failure(.invalidComponents) }
        if let sRGB = standardSpace, let extendedSRGB = extendedSpace,
           CFEqual(space, sRGB) || CFEqual(space, extendedSRGB) {
            guard let snapshot = Self(sRGBComponents: components) else { return .failure(.invalidComponents) }
            return .success(snapshot)
        }

        guard components.allSatisfy({ $0.isFinite }),
              let alpha = components.last,
              (0...1).contains(alpha) else { return .failure(.invalidComponents) }
        guard let extendedSRGB = extendedSpace,
              let converted = source.converted(to: extendedSRGB, intent: .relativeColorimetric, options: nil),
              let resolved = converted.components,
              let snapshot = Self(sRGBComponents: resolved) else {
            return .failure(.colorSpaceConversionFailed)
        }
        return .success(snapshot)
    }
}

/// sRGBA components resolved through the platform color types for the current appearance.
///
/// This is the lenient policy recorded in
/// [ADR 0010](../../../docs/adr/0010-resolve-legacy-luminance-leniently.md), used by the
/// accessors that must answer for colors ``ResolvedSRGBA`` cannot represent. It differs
/// from that strict snapshot in two ways:
///
/// - It resolves named SwiftUI colors, which carry no `cgColor`, and dynamic colors,
///   reporting whatever the appearance in effect produces.
/// - Gamut handling follows the platform: UIKit preserves extended sRGB components,
///   while AppKit converts to bounded sRGB. Consumers such as HSL clamp as needed.
///
/// Prefer ``ResolvedSRGBA`` wherever a measurement must be reproducible from its inputs.
enum AppearanceResolvedSRGBA {
    typealias Components = (red: Double, green: Double, blue: Double, alpha: Double)

    #if canImport(UIKit)
    typealias PlatformColor = UIColor
    #elseif canImport(AppKit)
    typealias PlatformColor = NSColor
    #endif

    static func platformColor(_ color: Color) -> PlatformColor? {
        #if canImport(UIKit)
        UIColor(color)
        #elseif canImport(AppKit)
        NSColor(color).usingColorSpace(.sRGB)
        #endif
    }

    /// Resolves a color to unpremultiplied sRGBA components, which may extend beyond 0-1 on UIKit.
    ///
    /// - Returns: The components, or `nil` when the platform color cannot produce them,
    ///   as for a pattern color.
    static func resolve(_ color: Color) -> Components? {
        guard let platform = platformColor(color) else { return nil }
        return components(of: platform)
    }

    static func components(of platform: PlatformColor) -> Components? {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0

        #if canImport(UIKit)
        guard platform.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        #elseif canImport(AppKit)
        platform.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        #endif

        return (Double(red), Double(green), Double(blue), Double(alpha))
    }
}

extension ResolvedSRGBA {
    static func linearized(_ component: Double) -> Double {
        component <= 0.04045
            ? component / 12.92
            : pow((component + 0.055) / 1.055, 2.4)
    }

    static func percentages(_ xyz: (x: Double, y: Double, z: Double)) -> (x: Double, y: Double, z: Double) {
        (xyz.x * 100, xyz.y * 100, xyz.z * 100)
    }

    static func xyzFromLinearRGB(_ r: Double, _ g: Double, _ b: Double) -> (x: Double, y: Double, z: Double) {
        (
            x: r * 0.4124564 + g * 0.3575761 + b * 0.1804375,
            y: r * 0.2126729 + g * 0.7151522 + b * 0.0721750,
            z: r * 0.0193339 + g * 0.1191920 + b * 0.9503041
        )
    }
}

extension ResolvedSRGBA {
    var rgb: (red: Double, green: Double, blue: Double) {
        (Double(red), Double(green), Double(blue))
    }

    // All 256 pairs are small ASCII strings, shared by component and full hex output.
    private static let hexPairs: [String] = {
        let digits = Array("0123456789ABCDEF".utf8)
        return (0...255).map { value in
            // swiftlint:disable:next optional_data_string_conversion
            String(decoding: [digits[value >> 4], digits[value & 15]], as: UTF8.self)
        }
    }()

    // Callers check gamut before quantizing. Alpha is validated during resolution.
    var hexComponents: (red: String, green: String, blue: String, alpha: String) {
        func pair(_ component: CGFloat) -> String {
            Self.hexPairs[Int((component * 255).rounded())]
        }
        return (pair(red), pair(green), pair(blue), pair(alpha))
    }

    var hexValue: String {
        let hex = hexComponents
        return "#\(hex.red)\(hex.green)\(hex.blue)\(hex.alpha)"
    }

    static func hue(
        of rgb: (red: Double, green: Double, blue: Double), maximum: Double, chroma: Double
    ) -> Double {
        guard chroma != 0 else { return 0 }
        if maximum == rgb.red {
            return ((rgb.green - rgb.blue) / chroma + (rgb.green < rgb.blue ? 6 : 0)) / 6
        }
        if maximum == rgb.green {
            return ((rgb.blue - rgb.red) / chroma + 2) / 6
        }
        return ((rgb.red - rgb.green) / chroma + 4) / 6
    }
}

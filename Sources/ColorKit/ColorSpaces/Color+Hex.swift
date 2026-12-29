//
//  Color+Hex.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 10.03.25.
//
//  Description:
//  Implements HEX <-> RGB conversion for ColorKit.
//
//  Features:
//  - Converts HEX strings (`#RRGGBB` or `#RRGGBBAA`) into `Color` instances.
//  - Converts `Color` instances back to HEX representation.
//
//  License:
//  MIT License. See LICENSE file for details.
//
import SwiftUI

/// Extension providing hexadecimal color support for SwiftUI's Color type.
///
/// Hexadecimal color representation is widely used in web development and design tools.
/// This extension supports both RGB (#RRGGBB) and RGBA (#RRGGBBAA) formats, where:
/// - RR: Red component (00-FF)
/// - GG: Green component (00-FF)
/// - BB: Blue component (00-FF)
/// - AA: Alpha component (00-FF, optional)
///
/// Key features:
/// - Create colors from hex strings
/// - Convert colors to hex strings
/// - Access individual hex components
/// - Support for opacity/alpha channel
public extension Color {
    /// Creates a `Color` from a hexadecimal string.
    ///
    /// This initializer supports both 6-character (RGB) and 8-character (RGBA)
    /// hexadecimal strings, with or without the leading '#' character.
    ///
    /// The conversion process:
    /// 1. Trims surrounding whitespace/newlines and removes '#' characters
    /// 2. Validates the string length (must be 6 or 8 characters)
    /// 3. Parses the hex values into RGB(A) components
    /// 4. Creates a new color with the parsed values
    ///
    /// Example:
    /// <!-- swift-example: hex-init -->
    /// ```swift
    /// let inputs = ["#FF0000", "00FF00", "#0000FF80", "FFFF0040", "#F00"]
    /// for input in inputs {
    ///     if let color = Color(hex: input) {
    ///         print(input, color.hexString() ?? "Hex unavailable")
    ///     } else {
    ///         print("Invalid hex", input) // Three-digit shorthand is unsupported.
    ///     }
    /// }
    /// ```
    ///
    /// - Parameter hex: A hexadecimal string representation of the color.
    ///                 Supports `#RRGGBB` and `#RRGGBBAA` formats.
    ///                 Invalid digits or incomplete hexadecimal input return `nil`.
    ///
    init?(hex: String) {
        var packed: UInt32 = 0
        var digits = 0
        for byte in hex.trimmingCharacters(in: .whitespacesAndNewlines).utf8 {
            if byte == 35 { continue } // Preserve removal of '#' anywhere in the input.
            guard digits < 8, let value = Self.hexDigit(byte) else { return nil }
            packed = (packed << 4) | value
            digits += 1
        }
        if digits == 6 {
            packed = (packed << 8) | 0xFF
        } else if digits != 8 {
            return nil
        }

        self.init(
            red: Double(packed >> 24) / 255,
            green: Double((packed >> 16) & 0xFF) / 255,
            blue: Double((packed >> 8) & 0xFF) / 255,
            opacity: Double(packed & 0xFF) / 255
        )
    }

    private static func hexDigit(_ byte: UInt8) -> UInt32? {
        switch byte {
        case 48...57: return UInt32(byte - 48)
        case 65...70: return UInt32(byte - 65 + 10)
        case 97...102: return UInt32(byte - 97 + 10)
        default: return nil
        }
    }

    /// Returns the hexadecimal representation of the color.
    ///
    /// This method converts the color's RGB(A) components to a hexadecimal string
    /// in the format #RRGGBBAA. The alpha channel is always included for consistency.
    /// Fixed RGB and grayscale colors are converted to nonlinear sRGB first.
    /// Unresolved colors, failed conversions, invalid alpha, and RGB outside 0–1
    /// return `nil`; values are not clipped or composited against a background.
    ///
    /// Example:
    /// <!-- swift-example: hex-value -->
    /// ```swift
    /// let color = Color(.sRGB, red: 0, green: 0, blue: 1)
    /// if let hex = color.hexValue() {
    ///     print("background-color: \(hex);") // background-color: #0000FFFF;
    /// } else {
    ///     print("Skip export until the color can be represented in sRGB.")
    /// }
    /// ```
    ///
    /// - Returns: A hexadecimal string in the format `#RRGGBBAA` representing
    ///           the color, or `nil` if conversion fails.
    func hexValue() -> String? {
        guard let rgba = ResolvedSRGBA.resolve(self), rgba.isInSRGBGamut else { return nil }
        return rgba.hexValue
    }

    /// Returns the hexadecimal representation of the color.
    ///
    /// This is an alias for `hexValue()` that provides a more consistent naming
    /// convention with other color space conversions in ColorKit.
    ///
    /// Example:
    /// <!-- swift-example: hex-string -->
    /// ```swift
    /// let colors = [Color(white: 0), Color(.displayP3, red: 1, green: 0, blue: 0)]
    ///
    /// // Handle each conversion independently. P3 red has no sRGB hex value.
    /// colors.forEach { color in
    ///     print("HSL: \(color.hslString() ?? "N/A")")
    ///     print("CMYK: \(color.cmykString() ?? "N/A")")
    ///     print("Hex: \(color.hexString() ?? "N/A")")
    /// }
    /// ```
    ///
    /// Compare the normalized output of RGB and RGBA inputs.
    ///
    /// <!-- swift-example: hex-roundtrip -->
    /// ```swift
    /// // Six digits imply full opacity. Eight put alpha last.
    /// let blue = Color(hex: "#0000FF")
    /// let translucentRed = Color(hex: "#FF000080")
    /// print(blue?.hexString() ?? "Unavailable") // #0000FFFF
    /// print(translucentRed?.hexString() ?? "Unavailable") // #FF000080
    /// ```
    ///
    /// - Returns: A hexadecimal string in the format `#RRGGBBAA` representing
    ///           the color, or `nil` if conversion fails.
    func hexString() -> String? {
        return hexValue()
    }

    /// Returns the RGBA components of the color as hexadecimal values.
    ///
    /// Uses the same fixed-color resolution and failure policy as `hexValue()`.
    /// Each channel is rounded to the nearest byte; alpha does not alter RGB.
    ///
    /// This method provides access to individual color components in hexadecimal
    /// format, useful for:
    /// - Color manipulation
    /// - Component-wise comparison
    /// - Custom color string formatting
    /// - Debugging color values
    ///
    /// Example:
    /// <!-- swift-example: hex-components -->
    /// ```swift
    /// let color = Color(.sRGB, red: 1, green: 0, blue: 0, opacity: 0.5)
    /// if let hex = color.hexComponents() {
    ///     let rgb = "#\(hex.red)\(hex.green)\(hex.blue)"
    ///     print("RGB without opacity", rgb)
    ///     print("Alpha byte", hex.alpha) // 80
    /// } else {
    ///     print("Hex components unavailable")
    /// }
    /// ```
    ///
    /// - Returns: A tuple containing the red, green, blue, and alpha components
    ///           as hexadecimal values, or `nil` if conversion fails.
    func hexComponents() -> (red: String, green: String, blue: String, alpha: String)? {
        guard let rgba = ResolvedSRGBA.resolve(self), rgba.isInSRGBGamut else { return nil }

        let bytes = rgba.hexUTF8
        guard let red = String(bytes: bytes[1...2], encoding: .utf8),
              let green = String(bytes: bytes[3...4], encoding: .utf8),
              let blue = String(bytes: bytes[5...6], encoding: .utf8),
              let alpha = String(bytes: bytes[7...8], encoding: .utf8) else { return nil }
        return (red, green, blue, alpha)
    }
}

//
//  PaletteExporter.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 13.03.25.
//
//  Description:
//  Provides functionality to export color palettes in various formats.
//
//  Features:
//  - Export palettes to JSON, CSS, SVG, and Adobe ASE formats
//  - Copy palette data to clipboard in different formats
//  - Generate shareable images of palettes
//
//  License:
//  MIT License. See LICENSE file for details.
//

import Foundation
import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Supported formats for exporting color palettes
public enum PaletteExportFormat: String, CaseIterable, Identifiable {
    case json = "JSON"
    case css = "CSS"
    case svg = "SVG"
    case ase = "Adobe ASE"
    case png = "PNG Image"

    public var id: String { rawValue }

    /// File extension for the export format
    public var fileExtension: String {
        switch self {
        case .json: return "json"
        case .css: return "css"
        case .svg: return "svg"
        case .ase: return "ase"
        case .png: return "png"
        }
    }

    /// MIME type for the export format
    public var mimeType: String {
        switch self {
        case .json: return "application/json"
        case .css: return "text/css"
        case .svg: return "image/svg+xml"
        case .ase: return "application/octet-stream"
        case .png: return "image/png"
        }
    }
}

/// A utility for exporting color palettes in various formats
public struct PaletteExporter {
    private static let invalidFilenameCharacters = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: ":\\"))
    private static let width = 800
    private static let height = 400

    static func filename(_ name: String, format: PaletteExportFormat) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let stem = trimmed.rangeOfCharacter(from: invalidFilenameCharacters) == nil
            ? trimmed : trimmed.components(separatedBy: invalidFilenameCharacters).joined(separator: "-")
        return "\(stem.isEmpty ? "Palette" : stem).\(format.fileExtension)"
    }

    /// A color palette entry with name and color
    public struct PaletteEntry: Identifiable, Equatable, Hashable {
        public let id = UUID()
        public let name: String
        public let color: Color

        public init(name: String, color: Color) {
            self.name = name
            self.color = color
        }
    }

    /// Export a color palette to a specific format
    ///
    /// SVG preserves names as XML text and returns `nil` for characters XML 1.0
    /// cannot represent. CSS lowercases entry names, replaces spaces with hyphens,
    /// and escapes identifier punctuation. Duplicate CSS names use the last entry.
    /// Empty CSS entry names return `nil`; null characters become U+FFFD in CSS.
    /// ASE returns `nil` for entry names exceeding 65,534 UTF-16 code units.
    /// - Parameters:
    ///   - palette: The array of colors to export
    ///   - format: The format to export to
    ///   - paletteName: The name of the palette
    /// - Returns: Data representing the exported palette, or `nil` if serialization fails
    public static func export(
        palette: [PaletteEntry],
        to format: PaletteExportFormat,
        paletteName: String
    ) -> Data? {
        switch format {
        case .json:
            return exportToJSON(palette: palette, paletteName: paletteName)
        case .css:
            return exportToCSS(palette: palette, paletteName: paletteName)
        case .svg:
            return exportToSVG(palette: palette, paletteName: paletteName)
        case .ase:
            return exportToASE(palette: palette)
        case .png:
            return exportToPNG(palette: palette, paletteName: paletteName)
        }
    }

    /// Export a color palette to JSON format
    /// - Parameters:
    ///   - palette: The array of colors to export
    ///   - paletteName: The name of the palette
    /// - Returns: JSON data representing the palette, or `nil` if a resolved
    ///   color component is nonfinite
    private static func exportToJSON(palette: [PaletteEntry], paletteName: String) -> Data? {
        var colorsArray: [[String: Any]] = []
        colorsArray.reserveCapacity(palette.count)

        for entry in palette {
            let rgba = entry.color.rgbaComponents()
            guard rgba.alpha.isFinite,
                  let red = Int(exactly: (rgba.red * 255).rounded(.towardZero)),
                  let green = Int(exactly: (rgba.green * 255).rounded(.towardZero)),
                  let blue = Int(exactly: (rgba.blue * 255).rounded(.towardZero)) else { return nil }

            let colorDict: [String: Any] = [
                "name": entry.name,
                "hex": entry.color.hexString() ?? "#000000",
                "rgb": [
                    "r": red,
                    "g": green,
                    "b": blue
                ],
                "alpha": rgba.alpha
            ]

            colorsArray.append(colorDict)
        }

        let jsonObject: [String: Any] = ["name": paletteName, "colors": colorsArray]

        return try? JSONSerialization.data(withJSONObject: jsonObject, options: [.prettyPrinted, .sortedKeys])
    }

    /// Export a color palette to CSS format
    /// - Parameters:
    ///   - palette: The array of colors to export
    ///   - paletteName: The name of the palette
    /// - Returns: CSS data representing the palette
    private static func exportToCSS(palette: [PaletteEntry], paletteName: String) -> Data? {
        let commentName = paletteName.utf8.contains(47)
            ? paletteName.replacingOccurrences(of: "*/", with: "* /") : paletteName
        var css = Data("/* \(commentName) Color Palette */\n:root {\n".utf8)
        css.reserveCapacity(css.count + min(palette.count, 4_096) * 32)
        for entry in palette {
            guard !entry.name.isEmpty else { return nil }
            css.append(contentsOf: "  --".utf8)
            appendCSSIdentifier(entry.name, to: &css)
            css.append(contentsOf: ": ".utf8)
            css.append(contentsOf: (entry.color.hexString() ?? "#000000").utf8)
            css.append(contentsOf: ";\n".utf8)
        }
        css.append(contentsOf: "}\n".utf8)
        return css
    }

    // Only ASCII punctuation needs escaping. Copy the UTF-8 bytes of non-ASCII
    // scalars verbatim after Unicode lowercasing and space normalization.
    private static func appendCSSIdentifier(_ name: String, to css: inout Data) {
        let lower = name.lowercased()
        let normalized = lower.utf8.contains(32) ? lower.replacingOccurrences(of: " ", with: "-") : lower
        let bytes = normalized.utf8
        var start = bytes.startIndex
        for index in bytes.indices {
            let byte = bytes[index]
            switch byte {
            case 45, 48...57, 95, 97...122, 128...255: continue
            default:
                css.append(contentsOf: bytes[start..<index])
                if byte == 0 {
                    css.append(contentsOf: "\u{FFFD}".utf8)
                } else {
                    // Terminate the escape even when a hex digit follows.
                    css.append(92)
                    css.append(contentsOf: String(byte, radix: 16).utf8)
                    css.append(32)
                }
                start = bytes.index(after: index)
            }
        }
        css.append(contentsOf: bytes[start...])
    }

    /// Export a color palette to SVG format
    /// - Parameters:
    ///   - palette: The array of colors to export
    ///   - paletteName: The name of the palette
    /// - Returns: SVG data representing the palette
    private static func exportToSVG(palette: [PaletteEntry], paletteName: String) -> Data? {
        guard let title = xmlText(paletteName) else { return nil }
        let swatchWidth = Double(width) / Double(max(palette.count, 1))
        let widthText = String(swatchWidth)
        let swatchHeight = height

        var svg = Data("""
        <svg width="\(width)" height="\(height)" viewBox="0 0 \(width) \(height)" xmlns="http://www.w3.org/2000/svg">
          <title>\(title)</title>

        """.utf8)

        svg.reserveCapacity(svg.count + min(palette.count, 4_096) * 480)
        for (index, entry) in palette.enumerated() {
            guard let name = xmlText(entry.name) else { return nil }
            let x = Double(index) * swatchWidth
            let center = String(x + swatchWidth / 2)
            let hexString = entry.color.hexString() ?? "#000000"

            svg.append(contentsOf: """
              <rect x="\(x)" y="0" width="\(widthText)" height="\(swatchHeight)" fill="\(hexString)" shape-rendering="crispEdges" />
              <text x="\(center)" y="\(swatchHeight - 20)" font-family="Arial" font-size="14" fill="white" text-anchor="middle" stroke="black" stroke-width="0.5">\(name)</text>
              <text x="\(center)" y="\(swatchHeight - 40)" font-family="Arial" font-size="12" fill="white" text-anchor="middle" stroke="black" stroke-width="0.5">\(hexString)</text>

            """.utf8)
        }
        svg.append(contentsOf: "</svg>".utf8)
        return svg
    }

    private static func xmlText(_ text: String) -> String? {
        let scalars = text.unicodeScalars
        var start = scalars.startIndex
        var escaped = ""
        for index in scalars.indices {
            let replacement: String
            switch scalars[index].value {
            case 38: replacement = "&amp;"
            case 60: replacement = "&lt;"
            case 62: replacement = "&gt;"
            case 13: replacement = "&#13;" // Preserve carriage returns through XML line-end normalization.
            case 9, 10, 0x20...0xD7FF, 0xE000...0xFFFD, 0x10000...0x10FFFF:
                continue
            default:
                return nil // XML 1.0 forbids these characters even in character references.
            }
            escaped.unicodeScalars.append(contentsOf: scalars[start..<index])
            escaped += replacement
            start = scalars.index(after: index)
        }
        if start == scalars.startIndex { return text }
        escaped.unicodeScalars.append(contentsOf: scalars[start...])
        return escaped
    }

    /// Export a color palette to Adobe ASE format
    /// - Parameters:
    ///   - palette: The array of colors to export
    /// - Returns: ASE data representing the palette
    private static func exportToASE(palette: [PaletteEntry]) -> Data? {
        guard let count = UInt32(exactly: palette.count) else { return nil }
        // Twelve-byte header followed by at least 28 bytes per color block.
        var data = Data(capacity: 12 + min(palette.count, 4_096) * 28)
        data.append(contentsOf: "ASEF".utf8)
        appendBigEndian(UInt16(1), to: &data)
        appendBigEndian(UInt16(0), to: &data)
        appendBigEndian(count, to: &data)

        for entry in palette {
            // The length field counts UTF-16 code units including the terminator.
            let units = entry.name.utf16.prefix(Int(UInt16.max)).count
            guard let nameLength = UInt16(exactly: units + 1),
                  let nameData = entry.name.data(using: .utf16BigEndian) else { return nil }

            let rgba = entry.color.rgbaComponents()
            appendBigEndian(UInt16(1), to: &data) // Color block
            // Name length and terminator, model, three floats and color type.
            appendBigEndian(UInt32(nameData.count + 2 + 2 + 4 + 12 + 2), to: &data)
            appendBigEndian(nameLength, to: &data)

            // Color name as UTF-16BE with null terminator
            data.append(nameData)
            appendBigEndian(UInt16(0), to: &data)

            // Color model ("RGB ")
            data.append(contentsOf: "RGB ".utf8)

            // RGB values as 32-bit floats
            guard appendChannel(rgba.red, to: &data),
                  appendChannel(rgba.green, to: &data),
                  appendChannel(rgba.blue, to: &data) else { return nil }

            // Color type (0 = global)
            appendBigEndian(UInt16(0), to: &data)
        }

        return data
    }

    private static func appendBigEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        withUnsafeBytes(of: value.bigEndian) { data.append(contentsOf: $0) }
    }

    private static func appendChannel(_ value: Double, to data: inout Data) -> Bool {
        let channel = Float(value)
        guard channel.isFinite else { return false }
        appendBigEndian(channel.bitPattern, to: &data)
        return true
    }

    /// Export a color palette to PNG image
    /// - Parameters:
    ///   - palette: The array of colors to export
    ///   - paletteName: The name of the palette
    /// - Returns: PNG data representing the palette
    private static func exportToPNG(palette: [PaletteEntry], paletteName: String) -> Data? {
        let swatchWidth = CGFloat(width) / CGFloat(max(palette.count, 1))

        #if canImport(UIKit)
        typealias Font = UIFont
        typealias Ink = UIColor
        UIGraphicsBeginImageContextWithOptions(CGSize(width: width, height: height), true, 2.0)
        defer { UIGraphicsEndImageContext() }
        guard let context = UIGraphicsGetCurrentContext() else { return nil }
        #elseif canImport(AppKit)
        typealias Font = NSFont
        typealias Ink = NSColor
        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        #endif

        #if canImport(UIKit) || canImport(AppKit)
        let nameAttributes: [NSAttributedString.Key: Any] = [
            .font: Font.systemFont(ofSize: 14, weight: .bold),
            .foregroundColor: Ink.white,
            .strokeColor: Ink.black,
            .strokeWidth: -1.0
        ]

        let hexAttributes: [NSAttributedString.Key: Any] = [
            .font: Font.systemFont(ofSize: 12),
            .foregroundColor: Ink.white,
            .strokeColor: Ink.black,
            .strokeWidth: -1.0
        ]

        // Draw each color swatch
        for (index, entry) in palette.enumerated() {
            let rect = CGRect(x: CGFloat(index) * swatchWidth, y: 0, width: swatchWidth, height: CGFloat(height))

            let rgba = entry.color.rgbaComponents()
            #if canImport(UIKit)
            context.saveGState()
            context.setShouldAntialias(false)
            context.setFillColor(red: CGFloat(rgba.red), green: CGFloat(rgba.green), blue: CGFloat(rgba.blue), alpha: CGFloat(rgba.alpha))
            context.fill(rect)
            context.restoreGState()
            #elseif canImport(AppKit)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current?.shouldAntialias = false
            NSColor(red: CGFloat(rgba.red), green: CGFloat(rgba.green), blue: CGFloat(rgba.blue), alpha: CGFloat(rgba.alpha)).setFill()
            rect.fill()
            NSGraphicsContext.restoreGraphicsState()
            #endif
            // Draw color name and hex value
            let hexString = entry.color.hexString() ?? "#000000"
            let nameLabel = entry.name as NSString
            let hexLabel = hexString as NSString
            let nameSize = nameLabel.size(withAttributes: nameAttributes)
            let hexSize = hexLabel.size(withAttributes: hexAttributes)

            let nameX = rect.origin.x + (swatchWidth - nameSize.width) / 2
            let hexX = rect.origin.x + (swatchWidth - hexSize.width) / 2

            nameLabel.draw(at: CGPoint(x: nameX, y: CGFloat(height - 40)), withAttributes: nameAttributes)
            hexLabel.draw(at: CGPoint(x: hexX, y: CGFloat(height - 20)), withAttributes: hexAttributes)
        }

        // Add title
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: Font.systemFont(ofSize: 18, weight: .bold),
            .foregroundColor: Ink.white,
            .strokeColor: Ink.black,
            .strokeWidth: -2.0
        ]

        let title = paletteName as NSString
        let titleSize = title.size(withAttributes: titleAttributes)
        let titleX = (CGFloat(width) - titleSize.width) / 2
        title.draw(at: CGPoint(x: titleX, y: 20), withAttributes: titleAttributes)

        #endif
        #if canImport(UIKit)
        return UIGraphicsGetImageFromCurrentImageContext()?.pngData()
        #elseif canImport(AppKit)
        image.unlockFocus()

        guard let tiffData = image.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapImage.representation(using: .png, properties: [:]) else {
            return nil
        }

        return pngData
        #else
        return nil
        #endif
    }

    /// Copy palette data to clipboard in a specific format
    /// - Parameters:
    ///   - palette: The array of colors to export
    ///   - format: The format to export to
    ///   - paletteName: The name of the palette
    /// - Returns: Whether the copy operation was successful
    @MainActor
    public static func copyToClipboard(
        palette: [PaletteEntry],
        format: PaletteExportFormat,
        paletteName: String
    ) -> Bool {
        guard let data = export(palette: palette, to: format, paletteName: paletteName) else {
            return false
        }

        let text: String
        switch format {
        case .json, .css, .svg:
            guard let string = String(data: data, encoding: .utf8) else { return false }
            text = string
        case .ase:
            text = data.base64EncodedString()
        case .png:
            #if canImport(UIKit)
            guard let image = UIImage(data: data) else { return false }
            UIPasteboard.general.image = image
            return true
            #elseif canImport(AppKit)
            guard let image = NSImage(data: data) else { return false }
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            return pasteboard.writeObjects([image])
            #else
            return false
            #endif
        }

        #if canImport(UIKit)
        UIPasteboard.general.string = text
        return true
        #elseif canImport(AppKit)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string)
        #else
        return false
        #endif
    }

    /// Create a palette from an array of colors
    /// - Parameters:
    ///   - colors: The array of colors
    ///   - namePrefix: Optional prefix for color names
    /// - Returns: An array of palette entries
    public static func createPalette(from colors: [Color], namePrefix: String = "Color") -> [PaletteEntry] {
        return colors.enumerated().map { index, color in
            PaletteEntry(name: "\(namePrefix) \(index + 1)", color: color)
        }
    }

    /// Create a palette from a theme
    /// - Parameter theme: The color theme
    /// - Returns: An array of palette entries
    public static func createPalette(from theme: ColorTheme) -> [PaletteEntry] {
        var palette: [PaletteEntry] = []
        palette.reserveCapacity(18)
        func append(_ name: String, _ variants: ThemeColorSet) {
            palette.append(PaletteEntry(name: name, color: variants.base))
            palette.append(PaletteEntry(name: "\(name) Light", color: variants.light))
            palette.append(PaletteEntry(name: "\(name) Dark", color: variants.dark))
        }
        append("Primary", theme.primary)
        append("Secondary", theme.secondary)
        append("Accent", theme.accent)
        append("Background", theme.background)
        append("Text", theme.text)
        palette.append(PaletteEntry(name: "Success", color: theme.status.success))
        palette.append(PaletteEntry(name: "Warning", color: theme.status.warning))
        palette.append(PaletteEntry(name: "Error", color: theme.status.error))

        return palette
    }
}

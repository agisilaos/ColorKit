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
import Foundation
import os.lock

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
        return Self.descriptionCache.description(for: self)
    }

    private static let descriptionCache = DescriptionCache()

    // Keep at most one result. The lock protects the entry, never the formatting work.
    private final class DescriptionCache: @unchecked Sendable {
        // The unfair lock needs a stable address, including on iOS 14 and macOS 12.
        private let lock = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)
        private var entry: (components: ColorComponents, text: String)?

        init() {
            lock.initialize(to: os_unfair_lock())
        }

        deinit {
            lock.deinitialize(count: 1)
            lock.deallocate()
        }

        func description(for components: ColorComponents) -> String {
            os_unfair_lock_lock(lock)
            if let entry, entry.components.matches(components) {
                let text = entry.text
                os_unfair_lock_unlock(lock)
                return text
            }
            os_unfair_lock_unlock(lock)
            return miss(components)
        }

        @inline(never)
        private func miss(_ components: ColorComponents) -> String {
            let text = components.formattedDescription()
            os_unfair_lock_lock(lock)
            entry = (components, text)
            os_unfair_lock_unlock(lock)
            return text
        }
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

private protocol ComponentWriter {
    mutating func field(_ prefix: StaticString, _ value: Double)
}

private struct FoundationText: ComponentWriter {
    var text = ""

    mutating func field(_ prefix: StaticString, _ value: Double) {
        text += prefix.description
        text += String(format: "%.2f", value)
    }
}

private struct ComponentBuffer: ComponentWriter {
    let buffer: UnsafeMutableBufferPointer<UInt8>
    private(set) var offset = 0
    private(set) var failed = false

    // Resolve the shared tables once per description.
    private let whole = ComponentBuffer.wholeDigits
    private let fraction = ComponentBuffer.fractionDigits

    init(buffer: UnsafeMutableBufferPointer<UInt8>) {
        self.buffer = buffer
    }

    // Pack the unsigned length in byte 0, right-align "-123." in bytes 1...5
    // and leave bytes 6...7 for the fraction. A shorter shift includes the sign.
    private static let wholeDigits: [UInt64] = (0..<1_000).map { number in
        let width = number < 10 ? 1 : (number < 100 ? 2 : 3)
        var word = UInt64(width + 3) | (UInt64(UInt8(ascii: ".")) << 40)
        var remaining = number
        for index in 0..<width {
            word |= UInt64(48 + remaining % 10) << (32 - index * 8)
            remaining /= 10
        }
        return word | (UInt64(UInt8(ascii: "-")) << (32 - width * 8))
    }

    private static let fractionDigits: [UInt64] = (0..<100).map { number in
        let tenths = UInt64(48 + number / 10)
        let hundredths = UInt64(48 + number % 10)
        return (tenths << 48) | (hundredths << 56)
    }

    @inline(__always)
    mutating func field(_ prefix: StaticString, _ value: Double) {
        let count = prefix.utf8CodeUnitCount
        guard offset + count + 8 <= buffer.count, abs(value) < 999.99 else {
            failed = true
            return
        }
        let start = buffer.baseAddress! + offset
        start.initialize(from: prefix.utf8Start, count: count)
        offset += count

        let scaled = abs(value) * 100
        let rounded = scaled.rounded(.toNearestOrEven)
        // The largest ULP below 100,000 is under 1.5e-11. Near a tie,
        // let Foundation round the original Double before scaling can affect it.
        guard abs(scaled - rounded) < 0.5 - 1e-10 else {
            writeBoundary(value)
            return
        }

        let hundredths = Int(rounded)
        let integer = whole[hundredths / 100]
        let length = Int(integer & 0xff) + Int(value.bitPattern >> 63)
        let packed = integer | fraction[hundredths % 100]
        let digits = packed &>> ((8 - length) * 8)
        // The next prefix replaces any padding. Only the logical length is returned.
        withUnsafeBytes(of: digits.littleEndian) { bytes in
            UnsafeMutableRawPointer(start + count).copyMemory(from: bytes.baseAddress!, byteCount: 8)
        }
        offset += length
    }

    @inline(never)
    private mutating func writeBoundary(_ value: Double) {
        let text = String(format: "%.2f", value)
        guard text.utf8.count <= 8 else {
            failed = true
            return
        }
        for byte in text.utf8 {
            buffer[offset] = byte
            offset += 1
        }
    }
}

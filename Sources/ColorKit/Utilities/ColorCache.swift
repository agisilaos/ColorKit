//
//  ColorCache.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 12.03.25.
//
//  Description:
//  Provides caching for expensive color operations to improve performance.
//
//  Features:
//  - Thread-safe caching for color conversions
//  - Automatic cache invalidation
//  - Support for different color spaces
//
//  License:
//  MIT License. See LICENSE file for details.
//

import Foundation
import SwiftUI

/// A thread-safe cache for expensive color operations.
///
/// Colors without an exact identity in a supported color space bypass caching.
/// Cache keys preserve component values and operation parameters without rounding.
public final class ColorCache: @unchecked Sendable {
    /// The shared instance for app-wide caching
    public static let shared = ColorCache()

    /// Default entry limit for caches.
    private let maxCacheSize = 100

    private final class Components<Value: Sendable>: Sendable {
        let value: Value

        init(_ value: Value) {
            self.value = value
        }
    }

    private let labCache = NSCache<NSString, Components<(L: CGFloat, a: CGFloat, b: CGFloat)>>()
    private let hslCache = NSCache<ColorKey, Components<HSL>>()

    /// Cache for WCAG luminance values
    private let luminanceCache = NSCache<NSString, NSNumber>()

    /// Cache for WCAG contrast ratios
    private let contrastRatioCache = NSCache<ContrastKey, NSNumber>()

    #if canImport(AppKit)
    private typealias PlatformColor = NSColor
    #elseif canImport(UIKit)
    private typealias PlatformColor = UIColor
    #endif
    private let blendedColorCache = NSCache<NSString, PlatformColor>()
    private let interpolatedColorCache = NSCache<NSString, PlatformColor>()

    /// Creates an independent cache for internal use and tests.
    init() {
        // Set cache limits
        labCache.countLimit = maxCacheSize
        // One palette search can visit three initial colors, 100 trials and seven fallbacks.
        hslCache.countLimit = 110
        luminanceCache.countLimit = maxCacheSize
        contrastRatioCache.countLimit = maxCacheSize
        blendedColorCache.countLimit = maxCacheSize
        interpolatedColorCache.countLimit = maxCacheSize
    }

    // MARK: - LAB Caching

    /// Gets cached LAB components for a color, or nil if not cached
    func getCachedLABComponents(for color: Color) -> (L: CGFloat, a: CGFloat, b: CGFloat)? {
        guard let key = cacheKey(for: color) else { return nil }
        return labCache.object(forKey: key)?.value
    }

    /// Caches LAB components for a color
    func cacheLABComponents(for color: Color, L: CGFloat, a: CGFloat, b: CGFloat) {
        guard let key = cacheKey(for: color) else { return }
        labCache.setObject(Components((L, a, b)), forKey: key)
    }

    // MARK: - HSL Caching

    /// Gets cached HSL components for a color, or nil if not cached
    func getCachedHSLComponents(for color: Color) -> (hue: CGFloat, saturation: CGFloat, lightness: CGFloat)? {
        guard let key = ColorKey(color) else { return nil }
        return hslCache.object(forKey: key)?.value
    }

    /// Caches HSL components for a color
    func cacheHSLComponents(for color: Color, hue: CGFloat, saturation: CGFloat, lightness: CGFloat) {
        guard let key = ColorKey(color) else { return }
        hslCache.setObject(Components((hue, saturation, lightness)), forKey: key)
    }

    typealias HSL = (hue: CGFloat, saturation: CGFloat, lightness: CGFloat)

    func hsl(for key: ColorKey?, compute: () -> HSL?) -> HSL? {
        guard let key else { return compute() }
        if let cached = hslCache.object(forKey: key) { return cached.value }
        guard let value = compute() else { return nil }
        hslCache.setObject(Components(value), forKey: key)
        return value
    }

    func contrastRatio(between first: ColorKey, and second: ColorKey, compute: () -> Double) -> Double {
        let key = ContrastKey(first, second)
        if let cached = contrastRatioCache.object(forKey: key) { return cached.doubleValue }
        let value = compute()
        contrastRatioCache.setObject(NSNumber(value: value), forKey: key)
        return value
    }

    // MARK: - WCAG Caching

    /// Get cached luminance for a color
    /// - Parameter color: The color to get cached luminance for
    /// - Returns: The cached luminance value if available, nil otherwise
    public func getCachedLuminance(for color: Color) -> Double? {
        guard let key = cacheKey(for: color) else { return nil }
        if let cachedValue = luminanceCache.object(forKey: key) {
            return cachedValue.doubleValue
        }
        return nil
    }

    /// Cache luminance for a color
    /// - Parameters:
    ///   - color: The color to cache luminance for
    ///   - luminance: The luminance value to cache
    public func cacheLuminance(for color: Color, luminance: Double) {
        guard let key = cacheKey(for: color) else { return }
        luminanceCache.setObject(NSNumber(value: luminance), forKey: key)
    }

    /// Get cached contrast ratio between two colors
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    /// - Returns: The cached contrast ratio if available, nil otherwise
    public func getCachedContrastRatio(for color1: Color, with color2: Color) -> Double? {
        guard let key = contrastCacheKey(for: color1, with: color2) else { return nil }
        if let cachedValue = contrastRatioCache.object(forKey: key) {
            return cachedValue.doubleValue
        }
        return nil
    }

    /// Cache contrast ratio between two colors
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    ///   - ratio: The contrast ratio to cache
    public func cacheContrastRatio(for color1: Color, with color2: Color, ratio: Double) {
        guard let key = contrastCacheKey(for: color1, with: color2) else { return }
        contrastRatioCache.setObject(NSNumber(value: ratio), forKey: key)
    }

    /// Clears all caches
    public func clearCache() {
        labCache.removeAllObjects()
        hslCache.removeAllObjects()
        luminanceCache.removeAllObjects()
        contrastRatioCache.removeAllObjects()
        blendedColorCache.removeAllObjects()
        interpolatedColorCache.removeAllObjects()
    }

    /// Clears the LAB components cache
    public func clearLABCache() {
        labCache.removeAllObjects()
    }

    /// Clears the HSL components cache
    public func clearHSLCache() {
        hslCache.removeAllObjects()
    }

    /// Clears the luminance cache
    public func clearLuminanceCache() {
        luminanceCache.removeAllObjects()
    }

    /// Clears the contrast ratio cache
    public func clearContrastCache() {
        contrastRatioCache.removeAllObjects()
    }

    // MARK: - Color Blending Caching

    /// Get cached blended color
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    ///   - blendMode: The blend mode used
    /// - Returns: The cached blended color if available, nil otherwise
    public func getCachedBlendedColor(color1: Color, with color2: Color, blendMode: String) -> Color? {
        guard let key = blendCacheKey(for: color1, with: color2, blendMode: blendMode) else { return nil }

        return blendedColorCache.object(forKey: key).map { Color($0) }
    }

    /// Cache blended color
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    ///   - blendMode: The blend mode used
    ///   - result: The resulting blended color
    public func cacheBlendedColor(color1: Color, with color2: Color, blendMode: String, result: Color) {
        guard let key = blendCacheKey(for: color1, with: color2, blendMode: blendMode) else { return }
        cacheColor(result, in: blendedColorCache, forKey: key)
    }

    private func cacheColor(_ color: Color, in cache: NSCache<NSString, PlatformColor>, forKey key: NSString) {
        guard let cgColor = color.cgColor else { return }

        #if canImport(AppKit)
        if let nsColor = NSColor(cgColor: cgColor) {
            cache.setObject(nsColor, forKey: key)
        }
        #elseif canImport(UIKit)
        cache.setObject(UIColor(cgColor: cgColor), forKey: key)
        #endif
    }

    /// Clear all cached blended colors
    public func clearBlendedColorCache() {
        blendedColorCache.removeAllObjects()
    }

    // MARK: - Interpolation Caching

    /// Get cached interpolated color
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    ///   - amount: The interpolation amount
    ///   - colorSpace: The color space used for interpolation
    /// - Returns: The cached interpolated color if available, nil otherwise
    public func getCachedInterpolatedColor(color1: Color, with color2: Color, amount: CGFloat, colorSpace: String) -> Color? {
        guard let key = interpolationCacheKey(for: color1, with: color2, amount: amount, colorSpace: colorSpace) else { return nil }

        return interpolatedColorCache.object(forKey: key).map { Color($0) }
    }

    /// Cache interpolated color
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    ///   - amount: The interpolation amount
    ///   - colorSpace: The color space used for interpolation
    ///   - result: The resulting interpolated color
    public func cacheInterpolatedColor(color1: Color, with color2: Color, amount: CGFloat, colorSpace: String, result: Color) {
        guard let key = interpolationCacheKey(for: color1, with: color2, amount: amount, colorSpace: colorSpace) else { return }
        cacheColor(result, in: interpolatedColorCache, forKey: key)
    }

    /// Clear all cached interpolated colors
    public func clearInterpolatedColorCache() {
        interpolatedColorCache.removeAllObjects()
    }

    // MARK: - Helper Methods

    private static let supportedSpaces: [String: CGColorSpace] = {
        let names = [
            CGColorSpace.sRGB, CGColorSpace.linearSRGB, CGColorSpace.extendedSRGB,
            CGColorSpace.extendedLinearSRGB, CGColorSpace.displayP3, CGColorSpace.genericGrayGamma2_2,
            CGColorSpace.linearGray, CGColorSpace.extendedGray, CGColorSpace.extendedLinearGray
        ]
        var spaces: [String: CGColorSpace] = [:]
        for name in names {
            spaces[name as String] = CGColorSpace(name: name)
        }
        return spaces
    }()

    private static let extendedSRGB = supportedSpaces[CGColorSpace.extendedSRGB as String]

    private static func identity(of cgColor: CGColor?) -> (space: CGColorSpace, components: [CGFloat])? {
        guard let cgColor, let space = cgColor.colorSpace,
              let components = cgColor.components,
              components.allSatisfy({ $0.isFinite }) else { return nil }
        if space === extendedSRGB, components.count == 4 { return (space, components) }
        guard let name = space.name,
              let supportedSpace = supportedSpaces[name as String],
              CFEqual(space, supportedSpace),
              components.count == supportedSpace.numberOfComponents + 1 else { return nil }
        return (supportedSpace, components)
    }

    private func cacheKey(for color: Color) -> NSString? {
        guard let (space, components) = Self.identity(of: color.cgColor), let name = space.name else { return nil }
        let componentBits = components.map { String(Double($0).bitPattern, radix: 16) }
        return "\(name):\(componentBits.joined(separator: ","))" as NSString
    }

    // HSL and contrast share one exact identity per trial color. Use the canonical
    // supported space and raw channel bits, including alpha and signed zero.
    final class ColorKey: NSObject {
        private let space: ObjectIdentifier
        private let bits: SIMD4<UInt64>
        private let cachedHash: Int

        convenience init?(_ color: Color) {
            self.init(cgColor: color.cgColor)
        }

        init?(cgColor: CGColor?) {
            guard let (canonical, channels) = ColorCache.identity(of: cgColor),
                  channels.count <= SIMD4<UInt64>.scalarCount else { return nil }
            space = ObjectIdentifier(canonical)
            var values = SIMD4<UInt64>()
            for index in channels.indices {
                values[index] = Double(channels[index]).bitPattern
            }
            bits = values
            // Combine the four fixed lanes directly, avoiding generic SIMD hashing.
            var hasher = Hasher()
            hasher.combine(values.x)
            hasher.combine(values.y)
            hasher.combine(values.z)
            hasher.combine(values.w)
            cachedHash = hasher.finalize()
        }

        override var hash: Int { cachedHash }

        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? ColorKey else { return false }
            return matches(other)
        }

        func matches(_ other: ColorKey) -> Bool {
            space == other.space && bits == other.bits
        }
    }

    private final class ContrastKey: NSObject {
        let first: ColorKey
        let second: ColorKey

        init(_ first: ColorKey, _ second: ColorKey) {
            self.first = first
            self.second = second
        }

        override var hash: Int { first.hash ^ second.hash }

        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? ContrastKey else { return false }
            return (first.matches(other.first) && second.matches(other.second))
                || (first.matches(other.second) && second.matches(other.first))
        }
    }

    private func contrastCacheKey(for color1: Color, with color2: Color) -> ContrastKey? {
        guard let first = ColorKey(color1), let second = ColorKey(color2) else { return nil }
        return ContrastKey(first, second)
    }

    private func blendCacheKey(for color1: Color, with color2: Color, blendMode: String) -> NSString? {
        guard let key1 = cacheKey(for: color1),
              let key2 = cacheKey(for: color2) else { return nil }
        return "\(key1)|\(key2)|\(blendMode)" as NSString
    }

    private func interpolationCacheKey(for color1: Color, with color2: Color, amount: CGFloat, colorSpace: String) -> NSString? {
        guard amount.isFinite,
              let key1 = cacheKey(for: color1),
              let key2 = cacheKey(for: color2) else { return nil }
        let amountBits = String(Double(amount).bitPattern, radix: 16)
        return "\(key1)|\(key2)|\(amountBits)|\(colorSpace)" as NSString
    }
}

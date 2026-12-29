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

    private let labCache = NSCache<ColorKey, Components<LAB>>()
    private let hslCache = NSCache<ColorKey, Components<HSL>>()

    private func boxedMeasurement(_ value: Double) -> Components<Double> {
        // Preserve NSNumber's platform-specific NaN normalization for public cache seeds.
        Components(value.isNaN ? NSNumber(value: value).doubleValue : value)
    }

    /// Cache for WCAG luminance values
    private let luminanceCache = NSCache<ColorKey, Components<Double>>()

    /// Cache for WCAG contrast ratios
    private let contrastRatioCache = NSCache<ContrastKey, Components<Double>>()

    #if canImport(AppKit)
    private typealias PlatformColor = NSColor
    #elseif canImport(UIKit)
    private typealias PlatformColor = UIColor
    #endif
    private let blendedColorCache = NSCache<OperationKey, PlatformColor>()
    private let interpolatedColorCache = NSCache<OperationKey, PlatformColor>()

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
        guard let key = ColorKey(color) else { return nil }
        return labCache.object(forKey: key)?.value
    }

    /// Caches LAB components for a color
    func cacheLABComponents(for color: Color, L: CGFloat, a: CGFloat, b: CGFloat) {
        guard let key = ColorKey(color) else { return }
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
        components(in: hslCache, for: key, compute: compute)
    }

    typealias LAB = (L: CGFloat, a: CGFloat, b: CGFloat)

    func lab(for key: ColorKey?, compute: () -> LAB?) -> LAB? {
        components(in: labCache, for: key, compute: compute)
    }

    private func components<Value>(
        in cache: NSCache<ColorKey, Components<Value>>, for key: ColorKey?, compute: () -> Value?
    ) -> Value? {
        guard let key else { return compute() }
        if let cached = cache.object(forKey: key) { return cached.value }
        guard let value = compute() else { return nil }
        cache.setObject(Components(value), forKey: key)
        return value
    }

    func contrastRatio(between first: ColorKey, and second: ColorKey, compute: () -> Double) -> Double {
        let key = ContrastKey(first, second)
        if let cached = contrastRatioCache.object(forKey: key) { return cached.value }
        let value = compute()
        contrastRatioCache.setObject(boxedMeasurement(value), forKey: key)
        return value
    }

    func luminance(for color: Color, compute: () -> Double) -> Double {
        guard let key = ColorKey(color) else { return compute() }
        if let cached = luminanceCache.object(forKey: key) { return cached.value }
        let value = compute()
        luminanceCache.setObject(boxedMeasurement(value), forKey: key)
        return value
    }

    // MARK: - WCAG Caching

    /// Get cached luminance for a color
    /// - Parameter color: The color to get cached luminance for
    /// - Returns: The cached luminance value if available, nil otherwise
    public func getCachedLuminance(for color: Color) -> Double? {
        guard let key = ColorKey(color) else { return nil }
        return luminanceCache.object(forKey: key)?.value
    }

    /// Cache luminance for a color
    /// - Parameters:
    ///   - color: The color to cache luminance for
    ///   - luminance: The luminance value to cache
    public func cacheLuminance(for color: Color, luminance: Double) {
        guard let key = ColorKey(color) else { return }
        luminanceCache.setObject(boxedMeasurement(luminance), forKey: key)
    }

    /// Get cached contrast ratio between two colors
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    /// - Returns: The cached contrast ratio if available, nil otherwise
    public func getCachedContrastRatio(for color1: Color, with color2: Color) -> Double? {
        guard let key = contrastCacheKey(for: color1, with: color2) else { return nil }
        return contrastRatioCache.object(forKey: key)?.value
    }

    /// Cache contrast ratio between two colors
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    ///   - ratio: The contrast ratio to cache
    public func cacheContrastRatio(for color1: Color, with color2: Color, ratio: Double) {
        guard let key = contrastCacheKey(for: color1, with: color2) else { return }
        contrastRatioCache.setObject(boxedMeasurement(ratio), forKey: key)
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

        return blendedColor(for: key)
    }

    /// Cache blended color
    /// - Parameters:
    ///   - color1: The first color
    ///   - color2: The second color
    ///   - blendMode: The blend mode used
    ///   - result: The resulting blended color
    public func cacheBlendedColor(color1: Color, with color2: Color, blendMode: String, result: Color) {
        guard let key = blendCacheKey(for: color1, with: color2, blendMode: blendMode) else { return }
        storeBlend(result, for: key)
    }

    private func cacheColor(_ color: Color, in cache: NSCache<OperationKey, PlatformColor>, forKey key: OperationKey) {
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

    // All caches use one exact identity per color. Use the canonical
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
            hasher.combine(space)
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

        override var hash: Int {
            // Order-independent, without collapsing every self-pair to zero.
            first.hash &+ second.hash
        }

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

    // Unlike contrast, these operations depend on endpoint order. Keep the
    // exact UTF-8 spelling of caller-supplied tokens (NSString key semantics).
    final class OperationKey: NSObject {
        let start: ColorKey
        let end: ColorKey
        let token: String
        let amount: UInt64?
        private let cachedHash: Int
        override var hash: Int { cachedHash }

        init(_ start: ColorKey, _ end: ColorKey, token: String, amount: UInt64? = nil) {
            self.start = start
            self.end = end
            self.token = token
            self.amount = amount
            var hasher = Hasher()
            hasher.combine(start.hash)
            hasher.combine(end.hash)
            hasher.combine(token)
            hasher.combine(amount)
            cachedHash = hasher.finalize()
        }

        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? OperationKey else { return false }
            return amount == other.amount && start.matches(other.start) && end.matches(other.end)
                && token.utf8.elementsEqual(other.token.utf8)
        }
    }

    func blendCacheKey(for color1: Color, with color2: Color, blendMode: String) -> OperationKey? {
        guard let first = ColorKey(color1), let second = ColorKey(color2) else { return nil }
        return OperationKey(first, second, token: blendMode)
    }

    func blendedColor(for key: OperationKey) -> Color? {
        blendedColorCache.object(forKey: key).map { Color($0) }
    }

    func storeBlend(_ result: Color, for key: OperationKey) {
        cacheColor(result, in: blendedColorCache, forKey: key)
    }

    private func interpolationCacheKey(for color1: Color, with color2: Color, amount: CGFloat, colorSpace: String) -> OperationKey? {
        guard amount.isFinite, let first = ColorKey(color1), let second = ColorKey(color2) else { return nil }
        return OperationKey(first, second, token: colorSpace, amount: Double(amount).bitPattern)
    }

    func interpolatedColor(for key: OperationKey, compute: () -> Color) -> Color {
        if let cached = interpolatedColorCache.object(forKey: key) { return Color(cached) }
        let result = compute()
        cacheColor(result, in: interpolatedColorCache, forKey: key)
        return result
    }
}

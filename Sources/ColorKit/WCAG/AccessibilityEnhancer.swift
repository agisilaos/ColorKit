//
//  AccessibilityEnhancer.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 13.03.25.
//
//  Description:
//  Provides intelligent color adjustments for accessibility while preserving brand identity.
//
//  Features:
//  - Smart color adjustments that maintain brand identity
//  - Perceptually uniform adjustments using LAB color space
//  - Multiple adjustment strategies (preserve hue, preserve saturation, etc.)
//  - Harmony-preserving color suggestions
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// Defines strategies for adjusting colors to meet accessibility requirements.
///
/// Strategies are search preferences, not preservation guarantees. Fallbacks may
/// change the named characteristic, but result-bearing APIs never exceed their distance budget.
///
/// - ``preserveHue``: Keeps the color's basic identity
/// - ``preserveSaturation``: Maintains the color's intensity
/// - ``preserveLightness``: Keeps the perceived brightness
/// - ``minimumChange``: Prefers the smallest examined perceptual adjustment
///
/// Example:
/// <!-- swift-example: strategy -->
/// ```swift
/// // Surface each strategy as a preference to the caller.
/// for strategy in AdjustmentStrategy.allCases {
///     print(strategy.description)
/// }
/// ```
public enum AdjustmentStrategy: String, CaseIterable, Identifiable, Sendable {
    /// Prefers preserving hue while adjusting saturation and lightness.
    ///
    /// This strategy is best when maintaining brand colors is important.
    /// It adjusts the color's intensity and brightness while keeping its
    /// basic identity (e.g., "blue" stays "blue").
    case preserveHue

    /// Prefers preserving saturation while adjusting hue and lightness.
    ///
    /// This strategy maintains the color's intensity while allowing its
    /// hue to shift. Useful when the vibrancy of the color is more
    /// important than its specific hue.
    case preserveSaturation

    /// Prefers preserving lightness while adjusting hue and saturation.
    ///
    /// This strategy maintains the perceived brightness of the color
    /// while allowing other properties to change. Useful for maintaining
    /// the visual hierarchy of interface elements.
    case preserveLightness

    /// Prefers the smallest examined change across LAB and hue-fallback candidates.
    ///
    /// Result-bearing enhancement orders eligible candidates by CIEDE2000 distance.
    /// It does not promise a globally optimal color across the continuous color space.
    case minimumChange

    /// Unique identifier for the strategy.
    public var id: String { rawValue }

    var displayName: String {
        switch self {
        case .preserveHue: "Preserve hue"
        case .preserveSaturation: "Preserve saturation"
        case .preserveLightness: "Preserve lightness"
        case .minimumChange: "Minimum change"
        }
    }

    /// A human-readable description of the adjustment strategy.
    ///
    /// This property provides a clear explanation of how the strategy
    /// modifies colors to achieve accessibility requirements.
    public var description: String {
        switch self {
        case .preserveHue:
            return "Prefers preserving hue while adjusting saturation and lightness"
        case .preserveSaturation:
            return "Prefers preserving saturation while adjusting hue and lightness"
        case .preserveLightness:
            return "Prefers preserving lightness while adjusting hue and saturation"
        case .minimumChange:
            return "Prefers the smallest examined perceptual change that meets the target"
        }
    }
}

/// A utility for enhancing colors to meet accessibility requirements while preserving visual identity.
///
/// `AccessibilityEnhancer` provides intelligent color adjustments that balance accessibility
/// needs with brand identity and aesthetic considerations. It offers multiple strategies
/// for color adjustment and can suggest alternative colors that maintain harmony with
/// the original design.
///
/// For new callers, prefer `enhanceColorResult(_:against:)` and inspect `meetsTarget`.
/// Example with a measured outcome:
/// <!-- swift-example: enhancer -->
/// ```swift
/// let enhancer = AccessibilityEnhancer(configuration: .init(
///     targetLevel: .AA, strategy: .preserveHue
/// ))
/// let text = Color(white: 0.6)
/// let result = enhancer.enhanceColorResult(text, against: .white)
/// if result.meetsTarget {
///     print("AA candidate", result.color)
/// } else {
///     print(result.status)
/// }
/// ```
public class AccessibilityEnhancer {
    /// Configuration options for the accessibility enhancement process.
    ///
    /// This structure defines how the enhancer should approach color adjustments,
    /// including the target accessibility level and preferred adjustment strategies.
    ///
    /// Transfer these settings between tasks and construct the processor where it is used.
    ///
    /// Example:
    /// <!-- swift-example: enhancement-config -->
    /// ```swift
    /// let config = AccessibilityEnhancer.Configuration(
    ///     targetLevel: .AA,
    ///     strategy: .preserveHue,
    ///     maxPerceptualDistance: 25,
    ///     preferDarker: true
    /// )
    /// let enhancer = AccessibilityEnhancer(configuration: config)
    /// let result = enhancer.enhanceColorResult(Color(white: 0.55), against: .white)
    /// print(result.status, result.isWithinPerceptualDistanceBudget == true)
    /// ```
    public struct Configuration: Sendable {
        /// The WCAG contrast level to achieve.
        public let targetLevel: WCAGContrastLevel

        /// The strategy to use when adjusting colors.
        public let strategy: AdjustmentStrategy

        /// The inclusive CIEDE2000 Delta E 00 budget from the original foreground.
        ///
        /// Result-bearing enhancement requires a finite value in `0...100` and
        /// measures D65 LAB with reference weights equal to one. Equality is eligible;
        /// zero preserves the original. If no in-budget candidate passes, the highest-
        /// contrast examined candidate is best effort, never an over-budget fallback.
        ///
        /// Invalid values are stored unchanged and reported as `invalidConfiguration`
        /// by result-bearing APIs. Legacy color-returning APIs continue ignoring this value.
        public let maxPerceptualDistance: Double

        /// Whether to prefer darker adjustments when possible.
        public let preferDarker: Bool

        /// Creates a new configuration for the accessibility enhancer.
        ///
        /// - Parameters:
        ///   - targetLevel: The WCAG level to target (default: .AA)
        ///   - strategy: The adjustment strategy to use (default: .preserveHue)
        ///   - maxPerceptualDistance: The inclusive Delta E 00 limit enforced by result-bearing
        ///     enhancement, finite and in `0...100` (default: 30). Invalid values do not trap or clamp.
        ///   - preferDarker: Whether to prioritize darker adjustments (default: false)
        public init(
            targetLevel: WCAGContrastLevel = .AA,
            strategy: AdjustmentStrategy = .preserveHue,
            maxPerceptualDistance: Double = 30,
            preferDarker: Bool = false
        ) {
            self.targetLevel = targetLevel
            self.strategy = strategy
            self.maxPerceptualDistance = maxPerceptualDistance
            self.preferDarker = preferDarker
        }

        static func isValidDistanceBudget(_ budget: Double) -> Bool {
            budget.isFinite && (0...100).contains(budget)
        }
    }

    /// The configuration controlling the enhancement behavior.
    public let configuration: Configuration

    /// Creates a new accessibility enhancer with the specified configuration.
    ///
    /// - Parameter configuration: The configuration to use for color enhancements.
    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
    }

    /// Attempts to enhance a color for a requested accessibility target.
    ///
    /// This compatibility method does not guarantee the requested target and ignores the distance budget.
    /// Use ``enhanceColorResult(_:against:)`` when the caller needs to distinguish
    /// a passing candidate from best effort or unavailable measurement.
    ///
    /// Example:
    /// <!-- swift-example: legacy-enhance -->
    /// ```swift
    /// let enhancer = AccessibilityEnhancer()
    /// let textColor = Color(white: 0.6)
    /// let backgroundColor = Color.white
    ///
    /// // Get a legacy candidate without a target or budget guarantee
    /// let candidate = enhancer.enhanceColor(
    ///     textColor,
    ///     against: backgroundColor
    /// )
    /// let assessment = candidate.accessibilityResult(against: backgroundColor, targetLevel: .AA)
    /// print(assessment.status)
    /// ```
    ///
    /// - Parameters:
    ///   - color: The color to enhance
    ///   - backgroundColor: The background color to check against
    /// - Returns: The selected enhanced color candidate.
    public func enhanceColor(_ color: Color, against backgroundColor: Color) -> Color {
        let background = LegacyContrastColor(backgroundColor)
        if LegacyContrastColor(color).ratio(with: background) >= configuration.targetLevel.minimumRatio { return color }
        return adjusted(color, against: background, using: configuration)
    }

    private func adjusted(_ color: Color, against background: LegacyContrastColor, using config: Configuration) -> Color {
        let luminance = background.luminance
        let minimum = config.targetLevel.minimumRatio
        return EnhancementCandidateSearch(configuration: config).candidate(for: color, against: background.color) {
            LegacyContrastColor($0).ratio(with: background, secondLuminance: luminance) >= minimum
        }
    }

    /// Enhances and assesses a color against the configured WCAG target.
    ///
    /// Prefer this result-bearing method for new callers; check `meetsTarget` before using
    /// the candidate as a passing color.
    ///
    /// Enforces the inclusive configured Delta E 00 budget. The original is examined
    /// first, then the first passing eligible strategy candidate wins. Minimum-change
    /// candidates are ordered by distance; other strategies retain their existing order.
    /// If none passes, select highest measured contrast, then smallest distance, then
    /// stable examination order. This is best examined effort, not a global optimum.
    ///
    /// The original must be fixed, opaque, and in sRGB gamut; the background must support
    /// strict contrast measurement. Invalid budgets and unavailable measurements return
    /// the original with diagnostic contrast when available, without reporting success.
    ///
    /// - Parameters:
    ///   - color: The foreground color to enhance.
    ///   - backgroundColor: The background against which the candidate is assessed.
    /// - Returns: The selected candidate and its measured outcome.
    public func enhanceColorResult(
        _ color: Color,
        against backgroundColor: Color
    ) -> ColorAccessibilityResult {
        let search = BudgetedEnhancement(color, against: backgroundColor, configuration: configuration)
        return search.selection(using: configuration)?.result ?? search.initial
    }

    /// Suggests multiple color variants that target the configured contrast level.
    ///
    /// This compatibility method neither guarantees the requested target nor enforces
    /// the configured distance budget. Use
    /// ``suggestAccessibleVariantResults(for:against:count:)`` to inspect the measured
    /// outcome for each candidate.
    ///
    /// Example:
    /// <!-- swift-example: legacy-variants -->
    /// ```swift
    /// let enhancer = AccessibilityEnhancer()
    /// let brandColor = Color(.sRGB, red: 0.4, green: 0.6, blue: 0.8)
    /// let backgroundColor = Color.white
    ///
    /// // Request up to three legacy candidates
    /// let variants = enhancer.suggestAccessibleVariants(
    ///     for: brandColor,
    ///     against: backgroundColor,
    ///     count: 3
    /// )
    ///
    /// // Verify candidates against the background used for display.
    /// let passing = variants.filter {
    ///     $0.accessibilityResult(against: backgroundColor, targetLevel: .AA).meetsTarget
    /// }
    /// print(passing.count, "of", variants.count, "meet AA")
    /// ```
    ///
    /// - Parameters:
    ///   - color: The original color to base variants on
    ///   - backgroundColor: The background color to check against
    ///   - requestedCount: The maximum number of variants to generate. Nonpositive values
    ///     request no variants (default: 3)
    /// - Returns: Up to `count` color candidates targeting the configured level.
    public func suggestAccessibleVariants(
        for color: Color,
        against backgroundColor: Color,
        count requestedCount: Int = 3
    ) -> [Color] {
        guard requestedCount > 0 else { return [] }

        let background = LegacyContrastColor(backgroundColor)
        let meetsTarget = LegacyContrastColor(color).ratio(with: background) >= configuration.targetLevel.minimumRatio
        // A passing color repeats for every strategy. Respect the legacy
        // behavior of keeping duplicates when LAB is unavailable.
        if meetsTarget, requestedCount == 1 || color.labComponents() != nil { return [color] }
        var variants: [Color] = []
        var accepted: [LegacyLAB] = []
        let configs = variantConfigurations
        let capacity = min(requestedCount, configs.count)
        if capacity > 1 {
            variants.reserveCapacity(capacity)
            accepted.reserveCapacity(capacity)
        }
        for config in configs {
            let variant = meetsTarget ? color : adjusted(color, against: background, using: config)
            if requestedCount == 1 { return [variant] }
            if let lab = variant.labComponents() {
                if accepted.contains(where: { legacyDistance($0, lab) < 5 }) { continue }
                accepted.append(lab)
            }
            variants.append(variant)
            if variants.count == requestedCount { break }
        }
        return variants
    }

    private static let strategies = AdjustmentStrategy.allCases

    private var variantConfigurations: some Collection<Configuration> {
        let strategies = Self.strategies
        return (0...strategies.count).lazy.map { [configuration] index in
            let last = index == strategies.count
            return Configuration(
                targetLevel: configuration.targetLevel,
                strategy: last ? configuration.strategy : strategies[index],
                maxPerceptualDistance: configuration.maxPerceptualDistance,
                preferDarker: last ? !configuration.preferDarker : configuration.preferDarker
            )
        }
    }

    /// Suggests in-budget variants with measured outcomes, retaining best-effort entries.
    ///
    /// Order is hue, saturation, lightness, minimum change, then the configured strategy
    /// with the opposite preference when needed. Pairwise Delta E 00 below 5 is a duplicate;
    /// equality is distinct. Each budget is measured from the original, not another variant.
    /// A positive request with invalid configuration or unavailable inputs returns one
    /// diagnostic result. Nonpositive counts return no results before validating configuration.
    ///
    /// - Parameters:
    ///   - color: The original color on which to base the variants.
    ///   - backgroundColor: The background against which every variant is assessed.
    ///   - requestedCount: The maximum number of variants to return.
    /// - Returns: Up to `requestedCount` candidates with their measured outcomes.
    public func suggestAccessibleVariantResults(
        for color: Color,
        against backgroundColor: Color,
        count requestedCount: Int = 3
    ) -> [ColorAccessibilityResult] {
        guard requestedCount > 0 else { return [] }
        let search = BudgetedEnhancement(color, against: backgroundColor, configuration: configuration)
        var variants: [ColorAccessibilityResult] = []
        var accepted: [LABColor] = []
        let configs = variantConfigurations
        let capacity = min(requestedCount, configs.count)
        if capacity > 1 {
            variants.reserveCapacity(capacity)
            accepted.reserveCapacity(capacity)
        }
        for config in configs {
            guard let selection = search.selection(using: config) else { return [search.initial] }
            if requestedCount == 1 { return [selection.result] }
            let lab = selection.lab
            guard accepted.allSatisfy({ CIEDE2000.difference(between: $0, and: lab) >= 5 }) else { continue }
            accepted.append(lab)
            variants.append(selection.result)
            if variants.count == requestedCount { break }
        }
        return variants
    }
}

// MARK: - Color Extensions

public extension Color {
    /// Enhances and assesses this foreground against a background and WCAG target.
    ///
    /// Prefer this method for new callers. Check `meetsTarget` or `status` before using
    /// `color` as a passing candidate; diagnostic contrast alone does not establish success.
    ///
    /// - Parameters:
    ///   - backgroundColor: The background against which the candidate is assessed.
    ///   - targetLevel: The WCAG contrast level to target.
    ///   - strategy: The adjustment strategy used to select a candidate.
    ///   - maxPerceptualDistance: The inclusive Delta E 00 budget, finite in `0...100` (default: 30).
    /// - Returns: The selected candidate and its measured outcome.
    func enhancementResult(
        with backgroundColor: Color,
        targetLevel: WCAGContrastLevel = .AA,
        strategy: AdjustmentStrategy = .preserveHue,
        maxPerceptualDistance: Double = 30
    ) -> ColorAccessibilityResult {
        let enhancer = AccessibilityEnhancer(configuration: AccessibilityEnhancer.Configuration(
            targetLevel: targetLevel,
            strategy: strategy,
            maxPerceptualDistance: maxPerceptualDistance
        ))
        return enhancer.enhanceColorResult(self, against: backgroundColor)
    }

    /// Attempts to enhance this color for a requested accessibility target.
    ///
    /// This legacy method neither guarantees the target nor enforces an enhancement
    /// distance budget. Prefer ``enhancementResult(with:targetLevel:strategy:maxPerceptualDistance:)``.
    ///
    /// - Parameters:
    ///   - backgroundColor: The background color to check against
    ///   - targetLevel: The WCAG level to target (default: .AA)
    ///   - strategy: The adjustment strategy to use (default: .preserveHue)
    /// - Returns: The selected enhanced color candidate. Use ``enhancementResult(with:targetLevel:strategy:maxPerceptualDistance:)``
    ///   when the measured outcome is required.
    func enhanced(
        with backgroundColor: Color,
        targetLevel: WCAGContrastLevel = .AA,
        strategy: AdjustmentStrategy = .preserveHue
    ) -> Color {
        let enhancer = AccessibilityEnhancer(configuration: AccessibilityEnhancer.Configuration(
            targetLevel: targetLevel,
            strategy: strategy
        ))
        return enhancer.enhanceColor(self, against: backgroundColor)
    }

    /// Suggests color candidates for a requested contrast level.
    ///
    /// This legacy method neither guarantees the target nor enforces an enhancement budget.
    /// Prefer ``suggestAccessibleVariantResults(with:targetLevel:count:maxPerceptualDistance:)``.
    ///
    /// - Parameters:
    ///   - backgroundColor: The background color to check against
    ///   - targetLevel: The WCAG level to target (default: .AA)
    ///   - count: The maximum number of variants to suggest. Nonpositive values
    ///     request no variants (default: 3)
    /// - Returns: Up to `count` color candidates. Use
    ///   ``suggestAccessibleVariantResults(with:targetLevel:count:maxPerceptualDistance:)`` for measured outcomes.
    func suggestAccessibleVariants(
        with backgroundColor: Color,
        targetLevel: WCAGContrastLevel = .AA,
        count: Int = 3
    ) -> [Color] {
        let enhancer = AccessibilityEnhancer(configuration: AccessibilityEnhancer.Configuration(
            targetLevel: targetLevel
        ))
        return enhancer.suggestAccessibleVariants(for: self, against: backgroundColor, count: count)
    }

    /// Suggests color variants with measured outcomes for the requested WCAG target.
    ///
    /// - Parameters:
    ///   - backgroundColor: The background against which every variant is assessed.
    ///   - targetLevel: The WCAG contrast level to target.
    ///   - count: The maximum number of variants to return.
    ///   - maxPerceptualDistance: The inclusive Delta E 00 budget from this color (default: 30).
    /// - Returns: Up to `count` candidates with their measured outcomes.
    func suggestAccessibleVariantResults(
        with backgroundColor: Color,
        targetLevel: WCAGContrastLevel = .AA,
        count: Int = 3,
        maxPerceptualDistance: Double = 30
    ) -> [ColorAccessibilityResult] {
        let enhancer = AccessibilityEnhancer(configuration: AccessibilityEnhancer.Configuration(
            targetLevel: targetLevel,
            maxPerceptualDistance: maxPerceptualDistance
        ))
        return enhancer.suggestAccessibleVariantResults(
            for: self,
            against: backgroundColor,
            count: count
        )
    }

    /// Returns whether the CIE76 distance between two D65 LAB colors is strictly below a threshold.
    ///
    /// Uses Euclidean LAB distance (`Delta E ab`) from `labComponents()`. Alpha does not
    /// affect the coordinates and no background compositing occurs. Finite extended-sRGB
    /// channels can participate; unresolved inputs or unavailable LAB conversions return `false`.
    /// Equality with the threshold returns `false`, including identical colors at threshold zero.
    ///
    /// This is not CIEDE2000. Use `comparisonResult(with:)` for Delta E 00 and explicit
    /// unavailable-input diagnostics; that API additionally requires opaque, in-gamut inputs.
    /// Thresholds are not interchangeable between the two metrics.
    ///
    /// - Parameters:
    ///   - color: The color whose LAB coordinates are compared with this color's.
    ///   - threshold: The exclusive CIE76 distance limit (default: 10), used without clamping or validation.
    /// - Returns: `true` only when both LAB conversions succeed and `distance < threshold`.
    func isPerceptuallySimilar(to color: Color, threshold: Double = 10) -> Bool {
        guard threshold > 0, let first = labComponents(), let second = color.labComponents() else { return false }
        return legacyDistance(first, second) < threshold
    }
}

private typealias LegacyLAB = (L: CGFloat, a: CGFloat, b: CGFloat)

// Preserve CIE76 and the exclusive threshold used by legacy similarity checks.
private func legacyDistance(_ first: LegacyLAB, _ second: LegacyLAB) -> Double {
    let lightness = first.L - second.L
    let a = first.a - second.a
    let b = first.b - second.b
    return Double(sqrt(lightness * lightness + a * a + b * b))
}

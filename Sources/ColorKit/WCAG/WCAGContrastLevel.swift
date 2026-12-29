//
//  WCAGContrastLevel.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 11.03.25.
//
//  Description:
//  Defines the WCAG contrast ratio levels for accessibility.
//
//  License:
//  MIT License. See LICENSE file for details.
//

/// Represents the WCAG (Web Content Accessibility Guidelines) contrast ratio levels.
///
/// WCAG defines different levels of contrast requirements to ensure text and interactive
/// elements are readable by users with various visual abilities:
///
/// - AA: The minimum level for most web content
/// - AAA: The highest level of contrast accessibility
///
/// Each level has two variants:
/// - Standard: For normal text (below 18pt)
/// - Large: For large text (18pt and above)
///
/// Example usage:
/// <!-- swift-example: contrast-levels -->
/// ```swift
/// // Check if colors meet AA standard
/// let textColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
/// let backgroundColor = Color.white
/// if let ratio = textColor.contrastResult(with: backgroundColor).ratio,
///    ratio >= WCAGContrastLevel.AA.minimumRatio {
///     print("Meets AA contrast for normal text")
/// }
///
/// // Get required ratio for large text
/// let largeTextRatio = WCAGContrastLevel.AALarge.minimumRatio
/// print("Need \(largeTextRatio):1 for AA contrast on qualifying large text")
/// ```
public enum WCAGContrastLevel: String, CaseIterable, Identifiable, Sendable {
    /// Level AA for large text (18pt or 14pt bold and above).
    /// Requires a minimum contrast ratio of 3:1.
    case AALarge = "AA Large"

    /// Level AA for normal text.
    /// Requires a minimum contrast ratio of 4.5:1.
    case AA = "AA"

    /// Level AAA for large text (18pt or 14pt bold and above).
    /// Requires a minimum contrast ratio of 4.5:1.
    case AAALarge = "AAA Large"

    /// Level AAA for normal text.
    /// Requires a minimum contrast ratio of 7:1.
    case AAA = "AAA"

    /// Unique identifier for the contrast level.
    public var id: String { rawValue }

    /// The minimum contrast ratio required for this level.
    ///
    /// WCAG contrast ratios are expressed as a ratio of luminance values
    /// between foreground and background colors. The ratio ranges from 1:1
    /// (no contrast) to 21:1 (maximum contrast, black on white).
    ///
    /// The minimum ratios are:
    /// - 3.0:1 for AA Large
    /// - 4.5:1 for AA and AAA Large
    /// - 7.0:1 for AAA
    ///
    /// Example:
    /// <!-- swift-example: minimum-ratio -->
    /// ```swift
    /// // Compare the unrounded measurement even when the display rounds to 4.50.
    /// let ratio = 4.499
    /// let level = WCAGContrastLevel.AA
    /// let passes = ratio >= level.minimumRatio
    /// print(passes) // false
    /// ```
    public var minimumRatio: Double {
        switch self {
        case .AALarge:
            return 3.0
        case .AA, .AAALarge:
            return 4.5
        case .AAA:
            return 7.0
        }
    }

    /// A human-readable description of the WCAG level.
    ///
    /// This property provides a clear explanation of what the level represents,
    /// including whether it applies to normal or large text.
    ///
    /// Example:
    /// <!-- swift-example: level-description -->
    /// ```swift
    /// // Include the numeric target alongside the built-in label.
    /// for level in WCAGContrastLevel.allCases {
    ///     print(level.description, level.minimumRatio)
    /// }
    /// ```
    public var description: String {
        switch self {
        case .AALarge:
            return "AA level for large text (18pt+)"
        case .AA:
            return "AA level for normal text"
        case .AAALarge:
            return "AAA level for large text (18pt+)"
        case .AAA:
            return "AAA level for normal text"
        }
    }
}

extension WCAGContrastLevel {
    // Declaration order is ascending by threshold. Equal thresholds pass together.
    static let prefixes: [[Self]] = {
        let levels = allCases
        return (0...levels.count).map { Array(levels.prefix($0)) }
    }()

    static func passing(at ratio: Double) -> [Self] {
        for levels in prefixes.reversed() {
            if let highest = levels.last, ratio >= highest.minimumRatio { return levels }
        }
        return []
    }
}

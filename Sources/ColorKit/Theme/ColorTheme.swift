//
//  ColorTheme.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 11.03.25.
//
//  Description:
//  Defines the core theme structure for ColorKit's theming system.
//
//  Features:
//  - Defines a complete color theme with semantic color roles
//  - Provides color sets for different UI elements
//  - Supports auto-generation of color variants
//
//  License:
//  MIT License. See LICENSE file for details.
//

import SwiftUI

/// A complete color theme that defines semantic colors for an application.
///
/// `ColorTheme` provides a structured way to define and manage colors across an application.
/// It organizes colors into semantic roles (primary, secondary, accent, etc.) and ensures
/// consistent color usage throughout the UI.
///
/// Each color role includes multiple variants through `ThemeColorSet`, allowing for:
/// - Base colors for standard usage
/// - Light variants for subtle elements
/// - Dark variants for emphasis
///
/// Example usage:
/// <!-- swift-example: theme-roles -->
/// ```swift
/// let oceanTheme = ColorTheme(
///     name: "Ocean", primary: Color(white: 0.1), secondary: .blue,
///     accent: .purple, background: .white, text: .black
/// )
/// func title() -> some View {
///     Text("Ocean")
///         .themedColor(.text)
///         .themedBackground(.base)
///         .applyTheme(oceanTheme)
/// }
/// ```
public struct ColorTheme: Equatable, Hashable, Sendable {
    /// The theme's name for identification and display purposes.
    public let name: String

    /// Primary colors used for main UI elements.
    ///
    /// These colors should be used for:
    /// - Main call-to-action buttons
    /// - Key interactive elements
    /// - Primary branding elements
    public let primary: ThemeColorSet

    /// Secondary colors for supporting UI elements.
    ///
    /// These colors should be used for:
    /// - Secondary buttons
    /// - Supporting interface elements
    /// - Alternative interactive elements
    public let secondary: ThemeColorSet

    /// Accent colors for highlights and emphasis.
    ///
    /// These colors should be used for:
    /// - Highlighting selected items
    /// - Drawing attention to specific elements
    /// - Decorative elements
    public let accent: ThemeColorSet

    /// Background colors for different UI layers.
    ///
    /// These colors should be used for:
    /// - Main view backgrounds
    /// - Card backgrounds
    /// - Modal backgrounds
    public let background: ThemeColorSet

    /// Text colors for various content types.
    ///
    /// These colors should be used for:
    /// - Body text
    /// - Headings
    /// - Labels and captions
    public let text: ThemeColorSet

    /// Status colors for feedback and system states.
    ///
    /// These colors provide visual feedback for:
    /// - Success messages and confirmations
    /// - Warning alerts and notifications
    /// - Error states and critical messages
    public let status: StatusColorSet

    /// Creates a new color theme with fully customized color sets.
    ///
    /// This initializer allows complete control over all color variants
    /// in each color set. Use this when you need precise control over
    /// every color in the theme.
    ///
    /// Example:
    /// <!-- swift-example: theme-explicit -->
    /// ```swift
    /// let theme = ColorTheme(
    ///     name: "Custom Theme",
    ///     primary: ThemeColorSet(
    ///         base: .blue,
    ///         light: Color(red: 0.5, green: 0.75, blue: 1),
    ///         dark: Color(red: 0, green: 0.125, blue: 0.375)
    ///     ),
    ///     secondary: ThemeColorSet(
    ///         base: .gray,
    ///         light: Color(white: 0.8),
    ///         dark: Color(white: 0.2)
    ///     ),
    ///     accent: ThemeColorSet(
    ///         base: .purple,
    ///         light: Color(red: 0.8, green: 0.6, blue: 1),
    ///         dark: Color(red: 0.25, green: 0, blue: 0.4)
    ///     ),
    ///     background: ThemeColorSet(
    ///         base: Color(white: 0.9),
    ///         light: .white,
    ///         dark: Color(white: 0.8)
    ///     ),
    ///     text: ThemeColorSet(
    ///         base: .black,
    ///         light: .gray,
    ///         dark: .black
    ///     ),
    ///     status: StatusColorSet(
    ///         success: .green,
    ///         warning: .yellow,
    ///         error: .red
    ///     )
    /// )
    /// print(theme.text.base.contrastResult(with: theme.background.base))
    /// ```
    ///
    /// - Parameters:
    ///   - name: The name of the theme
    ///   - primary: Primary color set
    ///   - secondary: Secondary color set
    ///   - accent: Accent color set
    ///   - background: Background color set
    ///   - text: Text color set
    ///   - status: Status color set
    public init(
        name: String,
        primary: ThemeColorSet,
        secondary: ThemeColorSet,
        accent: ThemeColorSet,
        background: ThemeColorSet,
        text: ThemeColorSet,
        status: StatusColorSet
    ) {
        self.name = name
        self.primary = primary
        self.secondary = secondary
        self.accent = accent
        self.background = background
        self.text = text
        self.status = status
    }

    /// Creates a new color theme with automatic variant generation.
    ///
    /// This convenience initializer takes base colors and automatically
    /// generates light and dark variants for each color set. It's ideal
    /// when you want to quickly create a theme without manually specifying
    /// every variant.
    ///
    /// Example:
    /// <!-- swift-example: theme-automatic -->
    /// ```swift
    /// // Create a theme with just base colors
    /// let quickTheme = ColorTheme(
    ///     name: "Quick Theme",
    ///     primary: Color(hue: 0.6, saturation: 0.5, lightness: 0.5),
    ///     secondary: .gray,
    ///     accent: .purple,
    ///     background: .white,
    ///     text: .black
    /// )
    ///
    /// // Access auto-generated variants
    /// let lightPrimary = quickTheme.primary.light
    /// let darkPrimary = quickTheme.primary.dark
    /// for variant in [lightPrimary, darkPrimary] { print(variant.hslString() ?? "Unavailable") }
    /// ```
    ///
    /// - Parameters:
    ///   - name: The name of the theme
    ///   - primary: Primary base color
    ///   - secondary: Secondary base color
    ///   - accent: Accent base color
    ///   - background: Background base color
    ///   - text: Text base color
    ///   - success: Success status color (defaults to green)
    ///   - warning: Warning status color (defaults to yellow)
    ///   - error: Error status color (defaults to red)
    public init(
        name: String,
        primary: Color,
        secondary: Color,
        accent: Color,
        background: Color,
        text: Color,
        success: Color = .green,
        warning: Color = .yellow,
        error: Color = .red
    ) {
        self.name = name
        self.primary = ThemeColorSet.from(base: primary)
        self.secondary = ThemeColorSet.from(base: secondary)
        self.accent = ThemeColorSet.from(base: accent)
        self.background = ThemeColorSet.from(base: background)
        self.text = ThemeColorSet.from(base: text)
        self.status = StatusColorSet(success: success, warning: warning, error: error)
    }
}

/// A set of related colors with different intensities for UI hierarchy.
///
/// `ThemeColorSet` provides a base color along with light and dark variants,
/// allowing for consistent color usage across different emphasis levels in
/// the UI. The variants are designed to work together while maintaining
/// visual harmony.
///
/// Example usage:
/// <!-- swift-example: variant-sets -->
/// ```swift
/// // Create manually
/// let blueSet = ThemeColorSet(
///     base: .blue,
///     light: Color(red: 0.5, green: 0.75, blue: 1),
///     dark: Color(red: 0, green: 0.125, blue: 0.375)
/// )
///
/// // Or auto-generate variants
/// let autoSet = ThemeColorSet.from(base: .blue)
///
/// // Compare the explicit and generated variants on the same background.
/// for ink in [blueSet.dark, autoSet.dark] {
///     print(ink.contrastResult(with: .white))
/// }
/// ```
public struct ThemeColorSet: Equatable, Hashable, Sendable {
    /// The main color for standard usage.
    ///
    /// This color should be used for the default state of UI elements.
    public let base: Color

    /// A lighter variant for subtle or secondary elements.
    ///
    /// This color should be used for:
    /// - Secondary text
    /// - Disabled states
    /// - Background elements
    public let light: Color

    /// A darker variant for emphasis or hover states.
    ///
    /// This color should be used for:
    /// - Hover states
    /// - Active states
    /// - Strong emphasis
    public let dark: Color

    /// Creates a new theme color set with explicit variants.
    ///
    /// Example:
    /// <!-- swift-example: explicit-variants -->
    /// ```swift
    /// let primaryColors = ThemeColorSet(
    ///     base: .blue,
    ///     light: Color(red: 0.5, green: 0.75, blue: 1),
    ///     dark: Color(red: 0, green: 0.125, blue: 0.375)
    /// )
    /// print(primaryColors.dark.hexString() ?? "Hex unavailable")
    /// ```
    ///
    /// - Parameters:
    ///   - base: The main color
    ///   - light: A lighter variant
    ///   - dark: A darker variant
    public init(base: Color, light: Color, dark: Color) {
        self.base = base
        self.light = light
        self.dark = dark
    }

    /// Creates a theme color set by auto-generating variants from a base color.
    ///
    /// This method automatically creates light and dark variants by adjusting
    /// the HSL components of the base color. The variants are designed to
    /// maintain the color's character while providing clear visual hierarchy.
    ///
    /// Example:
    /// <!-- swift-example: generated-variants -->
    /// ```swift
    /// // Near white, the lighter variant stops at the lightness limit.
    /// let base = Color(hue: 0.6, saturation: 0.5, lightness: 0.95)
    /// let variants = ThemeColorSet.from(base: base)
    /// print(variants.light.hexValue() ?? "Unavailable") // #FFFFFFFF
    /// ```
    ///
    /// - Parameter base: The base color to generate variants from
    /// - Returns: A complete theme color set with auto-generated variants
    public static func from(base: Color) -> ThemeColorSet {
        // Extract HSL components
        guard let hsl = base.hslComponents() else {
            // Fallback if HSL conversion fails
            return ThemeColorSet(base: base, light: base.opacity(0.7), dark: base.opacity(1.3))
        }

        // Create lighter variant (increase lightness)
        let lightVariant = Color(
            hue: hsl.hue,
            saturation: max(hsl.saturation - 0.1, 0),
            lightness: min(hsl.lightness + 0.15, 1)
        )

        // Create darker variant (decrease lightness)
        let darkVariant = Color(
            hue: hsl.hue,
            saturation: min(hsl.saturation + 0.1, 1),
            lightness: max(hsl.lightness - 0.15, 0)
        )

        return ThemeColorSet(base: base, light: lightVariant, dark: darkVariant)
    }
}

/// A collection of colors for different status states in the UI.
///
/// `StatusColorSet` provides a consistent set of colors for communicating
/// system status, feedback, and alerts to users. Each color is semantically
/// linked to a specific type of message or state.
///
/// Example usage:
/// <!-- swift-example: status-view -->
/// ```swift
/// struct StatusMessage: View {
///     enum Status { case success, warning, error }
///     let status: Status
///     let colors: StatusColorSet
///
///     var body: some View {
///         switch status {
///         case .success: Text("Saved").foregroundColor(colors.success)
///         case .warning: Text("Low storage").foregroundColor(colors.warning)
///         case .error: Text("Save failed").foregroundColor(colors.error)
///         }
///     }
/// }
/// ```
public struct StatusColorSet: Equatable, Hashable, Sendable {
    /// Color for success states and positive feedback.
    ///
    /// Use this color for:
    /// - Successful operations
    /// - Completed tasks
    /// - Positive confirmations
    public let success: Color

    /// Color for warning states and cautionary messages.
    ///
    /// Use this color for:
    /// - Warning messages
    /// - Required attention
    /// - Potential issues
    public let warning: Color

    /// Color for error states and critical messages.
    ///
    /// Use this color for:
    /// - Error messages
    /// - Failed operations
    /// - Critical alerts
    public let error: Color

    /// Creates a new status color set.
    ///
    /// Example:
    /// <!-- swift-example: status-colors -->
    /// ```swift
    /// let statusColors = StatusColorSet(
    ///     success: .green,
    ///     warning: Color(red: 0.5, green: 0.25, blue: 0),
    ///     error: .red
    /// )
    /// print(statusColors.warning.accessibilityResult(against: .white, targetLevel: .AA).status)
    /// ```
    ///
    /// - Parameters:
    ///   - success: Color for success states
    ///   - warning: Color for warning states
    ///   - error: Color for error states
    public init(success: Color, warning: Color, error: Color) {
        self.success = success
        self.warning = warning
        self.error = error
    }
}

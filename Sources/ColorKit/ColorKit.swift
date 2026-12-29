// The Swift Programming Language
// https://docs.swift.org/swift-book

import SwiftUI

/// ColorKit is a comprehensive color utility library for SwiftUI.
///
/// ColorKit provides a rich set of tools for working with colors in SwiftUI applications,
/// including:
///
/// - WCAG accessibility compliance checking and enhancement
/// - Professional-grade color blending operations
/// - Color space conversions (RGB, HSL, LAB, CMYK)
/// - Accessible color palette generation
/// - Live color inspection and analysis
/// - Theme management and generation
/// - Gradient creation and manipulation
///
/// Measure a fixed foreground/background pair and handle unavailable contrast explicitly:
/// <!-- swift-example: introductory-contrast -->
/// ```swift
/// let foreground = Color(.sRGB, red: 0, green: 0, blue: 0)
/// let background = Color(.sRGB, red: 1, green: 1, blue: 1)
/// let contrast = foreground.contrastResult(with: background)
/// switch contrast {
/// case .available(let measurement):
///     print("Contrast: \(measurement.ratio):1")
///     print("Meets AA: \(measurement.ratio >= WCAGContrastLevel.AA.minimumRatio)")
/// case .unavailable(let issues):
///     print("Contrast unavailable: \(issues)")
/// }
/// ```
///
/// Convert a fixed color without substituting fallback components on failure:
/// <!-- swift-example: introductory-components -->
/// ```swift
/// let color = Color(.sRGB, red: 0, green: 1, blue: 0)
/// let conversions = color.componentConversionResults()
/// switch conversions.srgba {
/// case .success(let components):
///     print("Green: \(components.green), alpha: \(components.alpha)")
/// case .failure(let issue):
///     print("sRGBA unavailable: \(issue)")
/// }
/// // Each representation has its own outcome; inspect conversions.lab or conversions.hex separately.
/// ```
public enum ColorKit {
    /// The current version of ColorKit.
    ///
    /// This version number follows semantic versioning (MAJOR.MINOR.PATCH):
    /// - MAJOR version for incompatible API changes
    /// - MINOR version for added functionality in a backward compatible manner
    /// - PATCH version for backward compatible bug fixes
    public static let version = "3.2.2"

    /// WCAG Compliance Checker namespace.
    ///
    /// This namespace contains tools for checking and ensuring WCAG accessibility
    /// compliance in your color combinations.
    ///
    /// Example:
    /// ```swift
    /// // Show the WCAG demo view
    /// ColorKit.WCAG.demoView()
    /// ```
    public struct WCAG {
        /// Returns a demo view for the WCAG compliance checker.
        ///
        /// This view demonstrates the WCAG compliance checking capabilities
        /// of ColorKit, allowing you to:
        /// - Test color combinations for accessibility
        /// - View contrast ratios
        /// - Check compliance levels (AA, AAA)
        /// - Get suggestions for accessible alternatives
        ///
        /// Example:
        /// ```swift
        /// struct ContentView: View {
        ///     var body: some View {
        ///         ColorKit.WCAG.demoView()
        ///     }
        /// }
        /// ```
        @MainActor
        public static func demoView() -> some View {
            return WCAGDemoView()
        }
    }

    /// Live Color Inspector namespace.
    ///
    /// This namespace provides tools for real-time color inspection,
    /// analysis, and palette generation.
    ///
    /// Example:
    /// ```swift
    /// // Show the color inspector
    /// ColorKit.ColorInspector.demoView()
    ///
    /// // Generate an accessible palette
    /// let palette = ColorKit.ColorInspector.generateAccessiblePalette(
    ///     from: .blue
    /// )
    /// ```
    public struct ColorInspector {
        /// Returns a demo view for the color inspector.
        ///
        /// This view provides a comprehensive color inspection interface that allows you to:
        /// - View color in different color spaces
        /// - Analyze color properties
        /// - Test accessibility
        /// - Generate variations
        ///
        /// Example:
        /// ```swift
        /// struct ContentView: View {
        ///     var body: some View {
        ///         ColorKit.ColorInspector.demoView()
        ///     }
        /// }
        /// ```
        @MainActor
        public static func demoView() -> some View {
            return ColorInspectorDemoView()
        }

        /// Returns a demo view for the accessible palette generator.
        ///
        /// This view demonstrates the palette generation capabilities of ColorKit,
        /// allowing you to:
        /// - Generate accessible color combinations
        /// - Preview palettes in context
        /// - Export palettes for use in your app
        ///
        /// Example:
        /// ```swift
        /// struct ContentView: View {
        ///     var body: some View {
        ///         ColorKit.ColorInspector.accessiblePaletteDemoView()
        ///     }
        /// }
        /// ```
        @MainActor
        public static func accessiblePaletteDemoView() -> some View {
            AccessiblePaletteDemoView()
        }

        /// Generates an accessible color palette based on a seed color.
        ///
        /// This method creates a harmonious color palette around a requested WCAG
        /// contrast level. Generated candidates target the requested
        /// contrast level against the seed color while remaining visually distinct.
        /// The seed color, optional black and white entries, and fallback colors are
        /// included without a pairwise contrast guarantee, so validate combinations
        /// in the context where they will be used.
        ///
        /// Example:
        /// <!-- swift-example: inspector-palette -->
        /// ```swift
        /// let brandColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
        /// let palette = ColorKit.ColorInspector.generateAccessiblePalette(
        ///     from: brandColor,
        ///     targetLevel: .AAA,
        ///     paletteSize: 7,
        ///     includeBlackAndWhite: true
        /// )
        ///
        /// // A palette can contain repeated colors. Identify each swatch by position.
        /// func swatches() -> some View {
        ///     ForEach(palette.indices, id: \.self) { index in
        ///         Rectangle().fill(palette[index]).frame(height: 50)
        ///     }
        /// }
        /// ```
        ///
        /// - Parameters:
        ///   - seedColor: The color to base the palette on
        ///   - targetLevel: The WCAG level to target (default: .AA)
        ///   - paletteSize: The requested size (default: 5); see ``AccessiblePaletteGenerator/Configuration/paletteSize``.
        ///   - includeBlackAndWhite: Whether to include black and white (default: true)
        /// - Returns: An array of colors that form an accessible palette
        public static func generateAccessiblePalette(
            from seedColor: Color,
            targetLevel: WCAGContrastLevel = .AA,
            paletteSize: Int = 5,
            includeBlackAndWhite: Bool = true
        ) -> [Color] {
            seedColor.generateAccessiblePalette(
                targetLevel: targetLevel,
                paletteSize: paletteSize,
                includeBlackAndWhite: includeBlackAndWhite
            )
        }

        /// Generates an accessible theme based on a seed color.
        ///
        /// This method creates a complete color theme around a requested WCAG
        /// contrast level. The generated theme includes:
        /// - Primary and secondary colors
        /// - Background colors
        /// - Text colors
        /// - Accent colors
        ///
        /// The generated text and background colors use a black-and-white pairing.
        /// Other role combinations are not certified against the requested WCAG
        /// level and should be checked in their intended context.
        ///
        /// Example:
        /// <!-- swift-example: inspector-theme -->
        /// ```swift
        /// let brandColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75)
        /// let theme = ColorKit.ColorInspector.generateAccessibleTheme(
        ///     from: brandColor,
        ///     name: "Ocean",
        ///     targetLevel: .AAA
        /// )
        ///
        /// // Supply the local theme to a view that reads its text role.
        /// func heading() -> some View {
        ///     Text("Ocean").themedColor(.text).applyTheme(theme)
        /// }
        /// ```
        ///
        /// - Parameters:
        ///   - seedColor: The color to base the theme on
        ///   - name: The name for the theme
        ///   - targetLevel: The WCAG level to target (default: .AA)
        /// - Returns: A ColorTheme with accessible color combinations
        public static func generateAccessibleTheme(
            from seedColor: Color,
            name: String,
            targetLevel: WCAGContrastLevel = .AA
        ) -> ColorTheme {
            seedColor.generateAccessibleTheme(
                name: name,
                targetLevel: targetLevel
            )
        }
    }
}

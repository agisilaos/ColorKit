//
//  ThemeManager.swift
//  ColorKit
//
//  Created by Agisilaos Tsaraboulidis on 11.03.25.
//
//  Description:
//  Manages themes and provides the current theme to the application.
//
//  Features:
//  - Singleton manager for app-wide theme management
//  - Supports registering and switching between multiple themes
//  - Observable object for SwiftUI integration
//
//  License:
//  MIT License. See LICENSE file for details.
//

import Combine
import SwiftUI

/// Manages themes and provides the current theme to the application.
///
/// `ThemeManager` is a singleton class that handles theme management across your
/// application. It provides functionality for:
/// - Registering new themes
/// - Switching between themes
/// - Maintaining a list of available themes
/// - Providing the current theme to SwiftUI views
///
/// The manager is designed to work seamlessly with SwiftUI's environment system
/// and supports dynamic theme switching.
/// All state access and registration or selection operations are isolated to the
/// main actor. Call from `@MainActor` code or use `await` from another actor.
///
/// Example usage:
/// <!-- swift-example: manager-lifecycle -->
/// ```swift
/// // Access the shared instance
/// let manager = ThemeManager.shared
///
/// // Register a custom theme
/// let customTheme = ColorTheme(
///     name: "Custom",
///     primary: .blue,
///     secondary: .gray,
///     accent: .purple,
///     background: .white,
///     text: .black
/// )
/// if manager.register(theme: customTheme) {
///     manager.switchToTheme(named: customTheme.name)
/// } else {
///     print("A theme already uses this name")
/// }
///
/// // Use in SwiftUI
/// struct ThemedView: View {
///     @ObservedObject var themeManager = ThemeManager.shared
///
///     var body: some View {
///         Text("Themed Text")
///             .foregroundColor(themeManager.currentTheme.text.base)
///             .background(themeManager.currentTheme.background.base)
///     }
/// }
/// ```
@MainActor
public class ThemeManager: ObservableObject {
    /// The shared instance for app-wide theme management.
    ///
    /// This singleton instance should be used throughout your application to
    /// ensure consistent theme management. The entire manager is isolated to
    /// `MainActor`, including instances passed to other code.
    ///
    /// Example:
    /// <!-- swift-example: shared-manager -->
    /// ```swift
    /// @MainActor
    /// func selectedThemeName() -> String {
    ///     ThemeManager.shared.currentTheme.name
    /// }
    /// print(selectedThemeName()) // A snapshot of the global selection.
    /// ```
    public static let shared = ThemeManager()

    /// The manager's selected theme, independent of view-local overrides.
    ///
    /// This property is marked with `@Published` to enable automatic SwiftUI
    /// view updates when the theme changes. Observe this property to react
    /// to theme changes in your views.
    /// Use `withThemeManager(_:)` to supply this selection to a view hierarchy's
    /// `colorTheme` environment, where descendants can override it with `applyTheme(_:)`.
    ///
    /// Example:
    /// <!-- swift-example: current-theme -->
    /// ```swift
    /// struct ThemeAwareView: View {
    ///     @ObservedObject var themeManager: ThemeManager
    ///
    ///     var body: some View {
    ///         Text("Manager selection: \(themeManager.currentTheme.name)")
    ///     }
    /// }
    /// func currentSelection() -> some View {
    ///     ThemeAwareView(themeManager: .shared)
    /// }
    /// ```
    @Published public private(set) var currentTheme: ColorTheme

    /// All available themes registered with the manager.
    ///
    /// This array contains all themes that can be switched to. The default
    /// implementation includes a light and dark theme, but you can register
    /// additional themes as needed. Successful registration publishes the
    /// updated list without changing the current theme. Duplicate names do not
    /// change or publish the list.
    ///
    /// Example:
    /// <!-- swift-example: available-themes -->
    /// ```swift
    /// let manager = ThemeManager.shared
    /// for theme in manager.availableThemes {
    ///     let selected = theme.name == manager.currentTheme.name
    ///     print(theme.name, selected ? "Selected" : "Available")
    /// }
    /// ```
    @Published public private(set) var availableThemes: [ColorTheme] = []

    /// Creates a new theme manager with default themes.
    ///
    /// This initializer sets up the manager with two default themes:
    /// - A light theme with white background and dark text
    /// - A dark theme with black background and light text
    ///
    /// Both themes use blue as the primary color and purple as the accent color.
    private init() {
        // Create default light theme
        let lightTheme = ColorTheme(
            name: "Default Light",
            primary: Color.blue,
            secondary: Color.purple.opacity(0.8),
            accent: Color.purple,
            background: Color.white,
            text: Color.black
        )

        // Create default dark theme
        let darkTheme = ColorTheme(
            name: "Default Dark",
            primary: lightTheme.primary,
            secondary: lightTheme.secondary,
            accent: lightTheme.accent,
            background: lightTheme.text,
            text: lightTheme.background,
            status: lightTheme.status
        )

        self.availableThemes = [lightTheme, darkTheme]
        self.currentTheme = lightTheme
    }

    /// Registers a new theme with the manager.
    ///
    /// This method adds a new theme to the available themes list. If a theme
    /// with the same name already exists, the registration will fail.
    ///
    /// Example:
    /// <!-- swift-example: register-theme -->
    /// ```swift
    /// let manager = ThemeManager.shared
    /// let customTheme = ColorTheme(
    ///     name: "Custom",
    ///     primary: .blue,
    ///     secondary: .gray,
    ///     accent: .purple,
    ///     background: .white,
    ///     text: .black
    /// )
    ///
    /// if manager.register(theme: customTheme) {
    ///     print("Registered. The current selection is unchanged.")
    /// } else {
    ///     print("Theme with this name already exists")
    /// }
    /// ```
    ///
    /// - Parameter theme: The theme to register
    /// - Returns: `true` if the theme was added successfully, `false` if a theme
    ///           with the same name already exists
    @discardableResult
    public func register(theme: ColorTheme) -> Bool {
        // Check if a theme with this name already exists
        if availableThemes.contains(where: { $0.name == theme.name }) {
            return false
        }

        availableThemes.append(theme)
        return true
    }

    /// Switches to a theme by its name.
    ///
    /// This method attempts to find and activate a theme with the specified name.
    /// If no matching theme is found, the current theme remains unchanged.
    ///
    /// Example:
    /// <!-- swift-example: switch-named -->
    /// ```swift
    /// let manager = ThemeManager.shared
    /// // A missing name leaves the current selection unchanged.
    /// if manager.switchToTheme(named: "Dark Mode") {
    ///     print("Theme switched successfully")
    /// } else {
    ///     print("Theme not found")
    /// }
    ///
    /// // Use the registered names for the built-in themes.
    /// let isDarkMode = true
    /// manager.switchToTheme(named: isDarkMode ? "Default Dark" : "Default Light")
    /// ```
    ///
    /// - Parameter name: The name of the theme to switch to
    /// - Returns: `true` if the theme was found and applied, `false` otherwise
    @discardableResult
    public func switchToTheme(named name: String) -> Bool {
        guard let theme = availableThemes.first(where: { $0.name == name }) else {
            return false
        }

        currentTheme = theme
        return true
    }

    /// Switches to the registered theme identified by a theme instance.
    ///
    /// This method uses the provided theme's name to find and activate the
    /// registered theme. The provided value does not replace the registered
    /// value, even when its colors differ. If no matching name is registered,
    /// the current theme remains unchanged.
    ///
    /// Example:
    /// <!-- swift-example: switch-theme -->
    /// ```swift
    /// let manager = ThemeManager.shared
    /// let theme = ColorTheme(
    ///     name: "Custom",
    ///     primary: .blue,
    ///     secondary: .gray,
    ///     accent: .purple,
    ///     background: .white,
    ///     text: .black
    /// )
    ///
    /// // Selection uses the registered name. Avoid activating a different theme on collision.
    /// if manager.register(theme: theme), manager.switchTo(theme: theme) {
    ///     print("Theme activated")
    /// } else {
    ///     print("Could not register and select this theme")
    /// }
    /// ```
    ///
    /// - Parameter theme: A theme whose name identifies the registered theme to select
    /// - Returns: `true` if a registered theme was found and applied, `false` otherwise
    @discardableResult
    public func switchTo(theme: ColorTheme) -> Bool {
        switchToTheme(named: theme.name)
    }
}

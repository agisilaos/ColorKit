# Changelog

All notable changes to ColorKit will be documented in this file.

## [Unreleased]

## [3.2.2] - 2026-12-29

### Breaking change

**ColorKit 3.2.2 requires iOS 15.** This patch makes a one-time exception to the 3.x compatibility policy. Apps supporting iOS 14 must pin ColorKit to exactly 3.2.1. Swift 6 and macOS 12 requirements are unchanged. See the [migration guide](MIGRATION.md#colorkit-322).

### Fixed
- Wrap negative hue offsets in analogous, split-complementary and tetradic gradients. For example, the first companion in a tetradic gradient from red is now violet at `angle: -0.25`.
- Preserve finite extended-sRGB blend channels beyond Float range. Legacy blending returns the base color if arithmetic overflows. Use `blendResult(with:mode:amount:)` to distinguish arithmetic failure from an unchanged color.
- Preserve all four channels in the deprecated identity color matrix.
- Report unavailable measurements and conversion issues in the inspectors and debugger. The color space inspector now labels extended sRGB fractions and shows alpha.
- Use the same text-size thresholds for Accessibility Lab assessments, enhancements and suggestions. Bold samples qualify as large text at 14 points. Measure translucent text against its background.
- Keep gradient stops associated with their pickers during removal and preserve custom points in generated SwiftUI code.
- Validate numeric palette export values and use atomic file saves. Blank export names default to Palette.
- Preserve the finite mode target at full-strength `blendResult` with an opaque blend, avoiding cancellation or spurious interpolation overflow for extreme extended-sRGB inputs while retaining base opacity.
- Preserve black base channels in color dodge and white base channels in color burn, including opposite blend endpoints, across explicit and legacy blend methods.
- Draw accessibility-enhancer comparison and variant text directly over its assessed background. Remove the same-colored inner swatch that hid opaque text and applied translucent foreground opacity twice.
- Assess the WCAG demo's regular-weight sample using the 18-point large-text boundary. Mark inapplicable large-text levels explicitly, exclude them from the highest-compliance summary, and show one assessment for the displayed color pair and selected text size.
- Make WCAG previews report strict composited contrast, or an unavailable measurement without badges. Dynamic colors no longer display measurements from a different appearance; the demo starts with fixed sRGB selections. Legacy compliance calculation methods are unchanged.
- Preserve the selected color with the default zero `adaptiveColor` brightness adjustment, and retain its opacity for nonzero adjustments.
- Resolve the animation preview's named destination for LAB mode so its default blue-to-red example runs.
- Update the stopped animation preview immediately when its start color is randomized.
- Show zero LAB component differences for identical colors in Color Debugger.
- Display Color Spaces hue values in degrees while retaining normalized slider coordinates.
- Generate compilable SwiftUI gradient code using fixed sRGB components and opacity instead of color debug descriptions.
- Use the current WCAG sRGB transfer breakpoint (0.04045) in the shared WCAG luminance and contrast calculations. Floating-point colors near the former breakpoint can receive slightly different measurements and threshold classifications; ordinary 8-bit sRGB colors and the color inspector's legacy calculation are unchanged.
- Return `nil` for ASE entry names exceeding the format's 65,534 UTF-16 code-unit limit instead of crashing during serialization.
- Fill the full SVG and PNG palette canvas with fractional swatch widths, including palette sizes that do not divide 800 evenly and sizes above 800.
- Reject malformed hexadecimal color strings instead of converting a valid prefix into an unrelated color. Valid RGB/RGBA strings and existing surrounding-whitespace handling are unchanged.
- Preserve endpoint opacity and interpolate alpha in HSL and LAB gradients, matching RGB interpolation. Translucent gradient output is no longer forced opaque.
- Identify whether the foreground, background or both prevent Accessibility Lab from measuring contrast.
- Keep existing palette share files intact if another export requests the same directory or supplies an invalid filename.

### Performance
- Reuse color conversions and cache keys during gradient interpolation and palette generation.
- Avoid repeated contrast measurements and redundant endpoint checks during WCAG enhancement.
- Reduce temporary allocations when formatting color descriptions and exporting palettes.

### Tooling
- Verify 107 public examples and compile generated theme code.
- Run CI with Xcode 27.3 and the iOS 27.2 simulator and check clients at iOS 15 and macOS 12.

## [3.2.1] - 2026-10-04

### Fixed
- Escape palette and entry names in SVG and CSS exports so punctuation cannot break markup or introduce CSS rules. Preserve Unicode and CSS's existing name normalization and duplicate-name cascade. SVG now returns `nil` for characters forbidden by XML 1.0, and CSS for empty entry names. Export formats, public declarations, color conversion, and cache behavior are unchanged.
- Improve blending preview control and result-label text contrast, with rendered regression coverage.
- Correct unavailable endpoint-assessment guidance and link the existing component/contrast explanation recipe from the usage guides, DocC, and contrast-pair report.
- Clarify requested palette sizes, including partial output and the three initial entries retained when requesting two with black and white enabled. Generation behavior is unchanged.

### Changed
- Clarify global theme lookup versus environment-scoped theme selection and local overrides; share semantic role mapping and protect the existing behavior with integration tests.
- Lead the DocC landing page with result-bearing color workflows while retaining themes and legacy APIs in the catalog.
- Clarify automatic cache reuse, caller insertion, eviction, and concurrent clearing. Retain the current cache implementation and preserve the ownership investigation and measurement evidence.
- Remove unused private palette helpers and an unnecessary debugger forwarding helper without changing public behavior.

### Tooling
- Measure reproducible assessed-palette requests with caller-owned randomness in empty and primed cache modes, and retain workload-specific evidence without claiming a production speedup.
- Notify colorkit.dev when a release is published, so the website opens a draft PR documenting it.

## [3.2.0] - 2026-09-25

### Fixed
- Correct legacy normal-blending documentation: blend alpha weights the RGB effect while base alpha is preserved; this is not source-over compositing. Blend mathematics and legacy APIs are unchanged.
- Enforce the documented translucent-input decline before reading cached WCAG contrast. Caller-injected ratios no longer make translucent pairs report passing compliance; opaque cache hits and direct cache storage/retrieval remain unchanged.

### Added
- Add caller-owned randomness through `generatePalette(from:using:)` and `generateAssessedPalette(from:against:using:)` for same-environment replay. Preserve random defaults, candidate search, and independent assessment; output is not guaranteed identical across versions or environments.
- Add `ColorBlendMode` as an unambiguous alias for explicit client types when importing SwiftUI and ColorKit. Existing `BlendMode`, method signatures, and blend behavior remain unchanged.
- Make gradient color spaces and directions enumerable in documented declaration order, and make `AdjustmentStrategy`, accessibility enhancement configurations, and palette-generation configurations safely transferable with checked `Sendable` conformances.
- Add `Color.blendResult(with:mode:amount:)` with explicit success and typed failures for invalid amounts, independent operand conversion issues, and nonfinite results. Preserve base alpha and finite extended-sRGB output without consulting caches. Existing blending methods remain unchanged.

### Changed
- Make the blending preview use fixed Base/Blend picker selections and explicit blend outcomes. Show success (including unchanged results) or readable per-input failures, clear stale output, and display transparency over a neutral checkerboard. Add an accessible selected-mode indicator and remove the misleading Render Time panel. These are intentional preview presentation changes.
- Introduce explicit contrast and component-conversion outcomes in the library overview, and compile and verify those source-documentation examples.

### Tooling
- Allow the Release benchmark package to build from checkouts whose directory is not named `ColorKit`.

## [3.1.1] - 2026-09-18

### Changed
- Avoid computing unused comparison metrics during budgeted enhancement distance checks, preserving eligibility, selected results, and distance budgets. No public API or documented behavior changes.
- Add a bilingual API selection map, explicit package-product setup guidance, complete bounded-enhancement examples, and recipes for explaining unavailable component and contrast results without discarding successful conversions.
- Consolidate utility, export, inspector, and accessibility guides in DocC, retain links from the old paths, and compile the consolidated examples.
- Simplify enhancement candidate selection to retain two request-local results instead of collecting and sorting candidates, preserving selection order, ties, budgets, and observable outcomes.
- Shorten the English and Spanish READMEs and usage guides while preserving checked examples; align contributor guidance with current CI and documentation coverage.

### Tooling
- Exercise first-use adoption with an ordinary-import consumer fixture, and extend documentation compilation and runtime checks for enhancement and unavailable-result recipes.
- Remove the obsolete standalone benchmark example; use the maintained Release runner in `Benchmarks` for reference measurements.
- Add a standalone macOS contrast-pair report with explicit targets, per-pair outcomes, and focused tests run in CI. No new library API is introduced.
- Preserve the released 3.1.0 component-conversion client alongside the 3.0.0 compatibility baseline.

## [3.1.0] - 2026-09-09

### Added
- Add `Color.componentConversionResults()` with independent results for sRGBA, HSL, HSB, CMYK, XYZ, LAB, and Hex from one fixed color. Preserve extended sRGBA and finite D65 XYZ/LAB; report unavailable bounded representations without clipping. Include typed diagnostics, explicit alpha/appearance limits, and signed extended-sRGB decoding with exact LAB constants. Existing conversion APIs and legacy calculations remain unchanged, with no deprecations.
- Add a Component Results catalog example showing genuine zeros, partial availability, and unavailable fixed components with per-representation explanations.

### Tooling
- Add independent public-client conversion checks, a separate macOS consumer fixture, and a representative aggregate-conversion Release benchmark with retained validation evidence.

## [3.0.1] - 2026-09-07

### Added
- Protect released clients with preserved 3.0.0 public-source fixtures and release API comparisons on iOS and macOS. Run compatibility and behavioral gates in PR CI and release preflight, and retain explicit legacy comparison and variant-ordering assertions.
- Add a repository-local macOS Release benchmark runner with explicit conversion, comparison, enhancement, and assessed-palette fixtures, cache preparation, raw repeated samples, and machine/toolchain metadata. Replace unsupported historical speedup claims with reproducible measurement guidance.

### Fixed
- Avoid repeated original-color resolution during budgeted enhancement while preserving selected outcomes, candidate ordering, and distance limits.
- Clarify existing accessibility, palette assessment, component conversion, similarity, and contrast-role contracts in API comments and documentation. Lead new callers to measured outcomes and compile the revised examples; no signatures or runtime behavior change.
- Measure real HSL/LAB conversion in the performance preview, consume every request's result, and label gradient timings as value construction. Preview measurements remain exploratory with uncontrolled cache state; no color API or conversion behavior changes.

### Tooling
- Keep review screenshots in PR attachments instead of the repository; retain images used by published documentation.
- Remove the SwiftLint package dependency and build-tool plugins from consumer builds. Contributors run standalone strict lint, which remains enforced in CI.

## [3.0.0] - 2026-09-04

### Breaking changes
- Add `ColorAccessibilityResult.Status.invalidConfiguration`; update exhaustive switches when upgrading from 2.1.0.
- Add the defaulted `maxPerceptualDistance` parameter to `enhancementResult` and `suggestAccessibleVariantResults`. Ordinary calls remain valid, but references to their old full method names require an updated function type or a wrapper closure. See [method-reference migration](MIGRATION.md#enhancement-method-references).
- Enforce enhancement budgets and correct color measurement behavior as detailed below. Existing numeric thresholds, generated colors, and CVD previews may change; follow the [3.0.0 migration guide](MIGRATION.md#colorkit-300).

### Added
- Add fixed-color CVD simulation with `ColorVisionDeficiency` and `Color.simulated(for:)` for protanopia, deuteranopia, and tritanopia. The full-severity Machado model operates in linear sRGB, preserves alpha, and returns `nil` for unsupported inputs.
- Expose enhancement distance and budget evidence in accessibility results, including an explicit `invalidConfiguration` status.
- Add an atomic color-comparison result that reports per-input resolution, translucency, and sRGB-gamut issues.
- Add CIEDE2000 comparison to the preview catalog's performance benchmark.
- Add `contrastResult(with:)`, which reports a measured contrast ratio with its relative luminance values and passing WCAG levels, or an unavailable result with independent per-input issues.
- Add `relativeLuminanceValue()`, which returns `nil` for an unresolvable color instead of the zero that `relativeLuminance()` reports.

### Changed
- Deprecate `colorBlindnessPreview(type:)`; it now leaves arbitrary view content unchanged instead of presenting hue shifts as CVD simulation. Apply the new simulation to individual colors; see [CVD migration guidance](MIGRATION.md#color-vision-deficiency-simulation).
- Enforce `maxPerceptualDistance` as an inclusive CIEDE2000 hard budget in enhancement and variant result APIs. Keep the default at 30; legacy color-returning APIs still ignore the budget but inherit corrected measurements and conversions. Result calls may now report best effort instead of an over-budget pass. Result variants use Delta E 00 for distinctness. See [the migration guide](MIGRATION.md#enhancement-distance-budgets).
- Deprecate `compare(with:)` in favor of explicit unavailable-result handling. Eligible inputs now return CIEDE2000; other inputs use the labeled legacy RGB-distance fallback. Existing numeric results are not preserved. See [comparison migration](MIGRATION.md#color-comparison-metrics).
- Show CIEDE2000 as a raw Delta E 00 value and replace unavailable comparison metrics with actionable per-color messages.

### Fixed
- Resolve `hslComponents()` through the platform color types, so named SwiftUI colors such as `Color.orange` and grayscale colors report HSL instead of no value. `adjustedForMode(isDarkMode:)` and `adjustedForAccessibility(with:minimumRatio:)` return their input when HSL is unavailable, so both were silent no-ops for every named and grayscale color. See [the migration guide](MIGRATION.md#hsl-resolution).
- Resolve fixed RGB and grayscale colors to nonlinear sRGB before LAB conversion, including linear RGB and Display P3. Preserve finite extended-range channels rather than clipping; return `nil` when resolution or conversion is unavailable. See [LAB migration guidance](MIGRATION.md#lab-color-resolution).
- Make the advertised preview catalog views publicly constructible and generate compilable fixed sRGB theme literals, including alpha, instead of debug descriptions and nonexistent adaptive APIs.
- Repair public examples in DocC, performance documentation, and both READMEs, including exhaustive accessibility-status handling and Spanish enhancement-budget contracts.
- Measure named SwiftUI colors such as `Color.blue` and `Color.orange` in `relativeLuminance()`, `contrastRatio(with:)`, and `isDarkColor()`. They carry no `cgColor`, so they previously measured as black, reported 1:1 against black and 21:1 against white, and made the black-or-white contrast fallback select the weaker endpoint.
- Report a WCAG contrast ratio of 1 when either color is translucent, instead of measuring it as though it were opaque. Black at ten percent opacity on white reported 21:1 and passed AAA against its true composited 1.25:1; `Color.primary`, which resolves to black at 84.7% opacity, did the same. Use `contrastResult(with:)` or `accessibilityResult(against:targetLevel:)` to measure a translucent foreground over an explicit opaque background. See [the migration guide](MIGRATION.md#translucent-contrast-measurement).
- Resolve blending and RGB interpolation operands through the resolved sRGBA snapshot. A grayscale color previously failed the component check and both operations silently returned the receiver unchanged, so multiplying a gray by black returned the gray; a Display P3 color was read as though its components were sRGB.
- Replace the normalized Euclidean RGB calculation labeled as CIEDE2000 with a reference-validated CIEDE2000 implementation over resolved D65 LAB values.
- Calculate `relativeLuminance()` according to WCAG 2.1 by linearizing sRGB components before weighting them. The previous calculation weighted gamma-encoded components directly and under-reported contrast for mid-tone colors; `#595959` on white now measures 7.00:1 rather than 2.63:1. `contrastRatio(with:)`, `adjustedForAccessibility(with:minimumRatio:)`, and `highContrastColor` all inherit the correction. See [the migration guide](MIGRATION.md#wcag-relative-luminance).
- Classify `isDarkColor()` at the luminance where black and white contrast equally (approximately 0.1791) instead of at 0.5, so the black-or-white fallback is always the stronger contrasting endpoint.
- Resolve strict `relativeLuminanceValue()` inputs through the resolved sRGBA snapshot, so a wider-gamut color is reported as unavailable instead of read as though its components were sRGB. Keep `relativeLuminance()` lenient by resolving through `UIColor` or `NSColor` for the current appearance.

### Tooling
- Limit the CI dependency cache to SwiftPM sources and downloaded artifacts, excluding Xcode build products and test results.
- Retain both stdout and stderr in test-runner logs, including failed Xcode invocations.
- Use one local/CI test matrix with the pinned iPhone 17 / iOS 26.5 destination, isolated build storage, unique raw logs and result bundles, and serialized shared-state suites.
- Compile marked public documentation examples and actual generated theme code in CI; execute HSL, CMYK, and LAB README examples in both languages and verify their results. Test the runner's CLI contract and fail when required example coverage disappears.

## [2.1.0] - 2026-09-02

### Added
- Add assessed accessibility results that distinguish a measured pass, best effort below the target, and unavailable measurement.
- Add result-returning enhancement, contrasting-endpoint, variant, and palette APIs while retaining existing color-returning behavior.

### Changed
- Show measured accessibility outcomes in the enhancement demos and document the strict sRGB, alpha, and background requirements.
- Correct legacy API documentation that implied every generated candidate was guaranteed to meet its requested WCAG level.

### Tooling
- Fall back to raw `xcodebuild` output when `xcpretty` is not installed.
- Add a release preflight that verifies the release version, changelog, branch, synchronization, and tag state.

## [2.0.1] - 2026-09-02

### Fixed
- Report the current 2.0.1 release from `ColorKit.version`.
- Correct documentation examples that referenced unavailable APIs and clarify the palette generator's contrast guarantees.

### Tooling
- Build DocC documentation with warnings treated as errors in pull-request CI.

## [2.0.0] - 2026-09-02

### Added
- Add a Spanish README translation and language links from the main README.

### Changed
- Isolate `ThemeManager` and `withThemeManager(_:)` to `MainActor`. Nonisolated callers must adopt actor-aware access; see [the migration guide](MIGRATION.md#theme-ownership).
- Make `switchTo(theme:)` select the canonical registered theme with the supplied name instead of installing a same-name replacement payload; see [the migration guide](MIGRATION.md#canonical-theme-selection).
- Resolve Hex and CMYK values through a fallible sRGB snapshot. Fixed grayscale, linear RGB, and Display P3 colors are converted to sRGB; unavailable, nonfinite, or out-of-range values return `nil`.
- Present only platform-supported palette export actions: Copy and Share on iOS, and Copy and Export on macOS.
- Derive color-inspector output from its current color and background inputs so reused views cannot display stale conversion or accessibility results.
- Give each animation preview its own cancellable performance-monitoring session, and keep benchmark CPU work off the main actor.
- Use exact, color-space-aware cache identities and bypass caching when a stable identity cannot be formed.
- Use one RGB-to-XYZ conversion path for LAB conversion and public color-space conversion.

### Fixed
- Preserve already-compliant colors, including opacity, in `adjustedForAccessibility` and `highContrastColor` instead of replacing them with black or white.
- Choose the stronger black-or-white contrast endpoint when neither endpoint meets the requested WCAG level.
- Return no accessible variants for nonpositive counts and avoid repeating identical fallback adjustments when distinct candidates are exhausted.
- Round RGB and alpha channels to the nearest byte when generating hexadecimal colors, preserving round trips such as `#232323FF`.
- Prepare accessible-palette export artifacts once before presentation, retain the presented payload through redraws and dismissal, and create a fresh file for each later share.
- Return `nil` from JSON palette export when a resolved RGBA component is nonfinite instead of raising a Foundation exception.
- Publish successful theme registrations and refresh the environment theme on selection changes without requiring parent observation, while preserving nested overrides.
- Cancel obsolete animation-monitor callbacks so a previous preview session cannot update current metrics.

### Tooling
- Centralize iOS and macOS test execution in `scripts/run_tests.sh`, preserve result bundles and logs on failures, and serialize shared cache and theme-manager integration tests.

## [1.6.0] - 2025-04-01

### Added
- **DocC documentation integration:** Comprehensive DocC documentation integration
  - Main documentation article with overview and features
  - Color Spaces article detailing RGB, HSL, CMYK, and LAB color spaces
  - Accessibility article covering WCAG compliance and tools
  - Theming article explaining the theme system and components
  - Utilities article documenting caching, export, gradients, and blending
- Enhanced inline documentation for all public APIs
- Code examples and usage guides for all major features
- Cross-referenced documentation between related components
- **SwiftUI Preview Catalog**: Comprehensive interactive preview components for exploring ColorKit features.
  - `MainCatalogView`: Central navigation hub with searchable feature list
  - `BlendingPreview`: Interactive color blending with custom blend modes and performance metrics
  - `GradientPreview`: Visual gradient builder with code generation
  - `ThemePreview`: Theme builder with light/dark mode preview
  - `PerformanceBenchmark`: Performance testing tool for color operations
  - `ColorDebuggerPreview`: Advanced color inspection and comparison tool with:
    - Real-time color space visualization
    - Component analysis across RGB, HSL, and LAB
    - Visual color comparison with difference metrics
    - WCAG contrast ratio calculation and compliance badges
  - `PaletteStudioPreview`: Interactive palette generation and export tool with:
    - Accessible palette generation from seed colors
    - WCAG compliance options (AA/AAA)
    - Customizable palette size and options
    - Export to multiple formats (JSON, CSS, SVG, ASE, PNG)
    - One-click copying and sharing
  - `ColorAnimationPreview`: Dynamic color animation and transition tool with:
    - Real-time color interpolation preview
    - Multiple interpolation modes (RGB, HSL, LAB)
    - Customizable animation duration and easing
    - Performance metrics and FPS monitoring
  - `AccessibilityLabPreview`: Comprehensive accessibility testing suite with:
    - Interactive contrast ratio checker
    - WCAG 2.1 compliance testing (AA/AAA)
    - Best practices and guidelines reference
  - Accessibility-focused UI with proper contrast and SwiftUI best practices
  - Real-time code generation for gradients and themes
  - Performance monitoring for blend operations
- **Color Debugging Utilities**: Comprehensive tools for inspecting and comparing colors across different color spaces.
  - `ColorSpaceConverter`: Converts colors between RGB, HSL, HSB, CMYK, LAB, and XYZ.
  - `ColorComponents`: Structured representation of color components.
  - `colorSpaceComponents()`: Extension on Color for easy access to all color space components.
  - `ColorSpaceInspectorView`: SwiftUI view for visual inspection of color properties.
- **Color Comparison Tool**: Analyze differences between colors with perceptual difference calculations and WCAG contrast ratio analysis.
  - `ColorDifference`: Structure representing differences between colors.
  - `compare(with:)`: Method to analyze color differences.
  - `ColorComparisonView`: Visual comparison view.
- **Enhanced WCAG Compliance Debugging**: Advanced color suggestion algorithms that preserve brand identity.
  - `WCAGColorSuggestions`: Generate accessible color alternatives.
  - `suggestedAccessibleColors()`: Improved method with hue preservation option.
- **Documentation**: Detailed documentation with examples for all new features.
- **SwiftLint Integration**: Added SwiftLint for consistent code style and quality.
  - Enforces consistent code formatting and best practices
  - Helps catch potential issues early in development
  - Improves code readability and maintainability
  - Integrated with GitHub Actions for automated checks
  - Custom configuration to balance strictness with practicality

### Fixed
- Platform-specific test issues for proper macOS compatibility.

## [1.5.0] - 2025-03-14

### Added
- Palette export and sharing functionality
- Support for exporting palettes in JSON, CSS, SVG, Adobe ASE, and PNG formats
- UI components for exporting and sharing palettes
- Integration with system share sheet
- Clipboard support for quick copying
- View modifiers for adding export functionality to any view
- Documentation for palette export feature
- AccessibilityEnhancer for intelligent color adjustments that preserve brand identity
- Multiple adjustment strategies (preserve hue, preserve saturation, preserve lightness, minimum change)
- Perceptually uniform color adjustments using LAB color space
- Accessible color variant suggestions that maintain harmony with original colors
- Interactive demo view for testing accessibility enhancements
- Added comprehensive migration guide for users updating to version 1.5.0
- Added detailed documentation for parameter naming conventions

### Changed
- Improved type usage consistency:
  - Using `CGFloat` for UI components and SwiftUI interfaces
  - Using `Double` for color space calculations and WCAG compliance
- Enhanced documentation clarity and examples
- Standardized parameter naming across the library for better consistency:
  - Changed `adjustedForAccessibility(against:minimumRatio:)` to `adjustedForAccessibility(with:minimumRatio:)`
  - Changed `enhanced(against:targetLevel:strategy:)` to `enhanced(with:targetLevel:strategy:)`
  - Changed `suggestAccessibleVariants(against:targetLevel:count:)` to `suggestAccessibleVariants(with:targetLevel:count:)`
  - Changed `ColorCache.getCachedContrastRatio(for:and:)` to `ColorCache.getCachedContrastRatio(for:with:)`
  - Changed `ColorCache.cacheContrastRatio(for:and:ratio:)` to `ColorCache.cacheContrastRatio(for:with:ratio:)`
  - Changed `ColorCache.getCachedBlendedColor(color1:and:)` to `ColorCache.getCachedBlendedColor(color1:with:)`
  - Changed `ColorCache.cacheBlendedColor(color1:and:)` to `ColorCache.cacheBlendedColor(color1:with:)`
  - Changed `ColorCache.getCachedInterpolatedColor(color1:and:)` to `ColorCache.getCachedInterpolatedColor(color1:with:)`
  - Changed `ColorCache.cacheInterpolatedColor(color1:and:)` to `ColorCache.cacheInterpolatedColor(color1:with:)`
  - Standardized all blending and interpolation methods to use `amount` parameter consistently
  - Standardized all gradient methods to use `amount` parameter consistently

### Documentation
- Updated all method documentation to reflect parameter name changes
- Added more comprehensive examples in README
- Improved parameter descriptions for clarity

## [1.4.3] - 2025-03-14

### Fixed
- Added proper availability check for SF Symbols on macOS to fix compilation issues
- Despite having macOS 11.0 as minimum deployment target, explicit availability checks are required for certain APIs

### Compatibility
- Requires iOS 14.0 or later
- Requires macOS 11.0 or later

## [1.4.2] - 2025-03-13

### Fixed
- Critical issue where the Accessible Palette Generator would freeze the app
- Performance issues in color palette generation algorithms

### Added
- Loading indicators during palette generation for better user feedback
- Timeout mechanisms to prevent potential infinite loops
- Fallback mechanisms to ensure palette generation always completes

### Changed
- Moved palette and theme generation to background threads
- Optimized color generation to be more efficient and deterministic
- Made color similarity detection more lenient to improve palette variety
- Simplified theme generation for better performance

## [1.4.1] - 2025-03-15

### Changed
- Improved thread safety in ColorCache by changing NSCache variable declarations to constants
- Enhanced documentation regarding thread safety

## [1.4.0] - 2025-03-12

### Added
- High-performance caching system for expensive color operations
- Caching for LAB and HSL color components
- Caching for WCAG luminance and contrast ratios
- Caching for color blending operations
- Caching for gradient interpolation
- Performance benchmark example
- Documentation for performance optimizations

### Changed
- Optimized LAB color conversion with caching
- Optimized HSL color conversion with caching
- Optimized WCAG calculations with caching
- Optimized color blending with caching
- Optimized gradient interpolation with caching

## [1.3.0] - 2025-03-10

### Added
- Improved API documentation
- String representation methods for all color types
- Enhanced parameter validation
- Better error handling

### Changed
- Standardized naming conventions across the library
- Updated test cases to reflect new API methods
- Fixed hex conversion issues

## [1.2.0] - 2025-03-05

### Added
- Color blending modes (Normal, Multiply, Screen, Overlay, etc.)
- Gradient generation utilities
- Comprehensive theming system
- Auto-generate accessible color palettes

### Changed
- Improved WCAG contrast checking
- Enhanced adaptive colors for Light/Dark mode

## [1.1.0] - 2025-02-20

### Added
- HSL color support
- CMYK color support
- LAB color support
- WCAG contrast checking for accessibility
- SwiftUI modifiers for dynamic colors

### Changed
- Enhanced HEX <-> RGB conversion
- Improved color component extraction

## [1.0.0] - 2025-02-01

### Added
- Initial release
- Basic color manipulation
- HEX <-> RGB conversion
- Adaptive colors (Light/Dark mode)

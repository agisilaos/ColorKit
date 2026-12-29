# Migration Guide

## ColorKit 3.2.2

### Minimum iOS version

**ColorKit 3.2.2 drops iOS 14 support.** This is an exception to the 3.x
compatibility policy. An automatic patch update can break builds that still
target iOS 14.

- To adopt 3.2.2, set the minimum deployment target of every iOS target that
  depends on ColorKit to iOS 15 or later. Existing API calls need no changes.
- To keep iOS 14 support, choose **Exact Version** in Xcode and enter **3.2.1**.
  In a Swift package, use `.package(url: "https://github.com/agisilaos/ColorKit.git", exact: "3.2.1")`.

The minimum macOS version remains 12. Swift tools 6.0 is still required.

If you compare rendered snapshots, store contrast
assessments or compare exported files byte for byte, review the changes below.

### Gradient hue offsets

Analogous, split-complementary and tetradic gradients now wrap negative hue
offsets around the color wheel. For example, with a fixed sRGB red seed,
`tetradicGradient(steps: 2, angle: -0.25, in: .rgb)` now produces violet
at index 1. Previously that companion was red.

### Extended-sRGB blending

Finite channels beyond the range of `Float` now survive blending. If the
arithmetic itself overflows, legacy blend methods return the base color.
Use `blendResult(with:mode:amount:)` to distinguish failure from an unchanged color.

### Palette export failures

JSON export returns `nil` for nonfinite alpha or RGB values that cannot be
represented as integers after scaling. ASE export returns `nil` for RGB values
that cannot be represented as finite `Float` values. Check the optional result
before saving or sharing a palette.

### Accessibility Lab

Assessment, enhancement and suggestions now use large-text thresholds from
14 points for bold text and 18 points for regular text. A bold 14-point sample
at 4:1 already passes AA and needs no adjustment. Translucent text is assessed
over its background. When contrast is unavailable, the lab identifies
which input needs attention.

### Full-strength blend endpoints

`blendResult(with:mode:amount:)` now uses a finite mode target directly when the
amount is one and the blend is opaque. Full-strength normal blends reach the
blend RGB channels even with extreme finite extended-sRGB inputs, retaining base
opacity. Previously incorrect channels or interpolation-overflow failures can
therefore become finite successes; existing calls need no source migration.

### Dodge and burn endpoints

Color dodge now keeps zero base channels at zero even against a white blend
channel, and color burn keeps base channels of one at one even against black.
This deliberately corrects the inherited endpoint arithmetic in `blendResult`,
`blended`, `colorDodge`, and `colorBurn` to match their documented preservation
rules. Amount weighting, opacity handling, and legacy cache behavior remain;
call sites need no source migration.

### Accessibility enhancer samples

Comparison cards and suggested variants now draw their foreground text directly
over the selected background. The same-colored inner rectangle is removed so the
visible pair matches the reported assessment, including a single composition of
translucent foregrounds. Enhancement selection, result values, and public calls
are unchanged; no source migration is required.

### WCAG demo text size

The demo renders regular-weight text, so its large-text levels apply only at
18 points or larger. At smaller sizes those rows are marked not applicable, and
the highest-compliance summary considers normal-text levels only. The preview
hides duplicate size-independent badges; Compliance Details supplies the sample's
assessment of the displayed pair, including simulated colors when enabled. If
simulation is unavailable, no contrast is reported. Existing calls
and contrast calculations are unchanged; no source migration is required.

### WCAG preview measurements

`View.wcagCompliance(foreground:background:showDetails:)` and the WCAG demo now
show the strict contrast result. A translucent foreground is measured over an
opaque background. Dynamic colors, out-of-gamut colors, and translucent backgrounds
show “Contrast unavailable” without a ratio or pass/fail badges. Supply fixed colors
resolved for the intended appearance when measurement is needed. The demo starts
with fixed sRGB selections; existing initializers and the legacy
`Color.wcagCompliance(with:)` and `wcagContrastRatio(with:)` contracts are unchanged.

### Adaptive color opacity

`adaptiveColor(light:dark:brightnessAdjustment:)` now retains the selected color
unchanged when adjustment is zero, including opacity and appearance-dependent
rendering. Nonzero adjustments retain opacity while changing HSL lightness.
Translucent inputs therefore remain translucent; existing calls need no migration.

### LAB animation

The animation preview captures named destination colors in the current platform
appearance before LAB conversion, so the default LAB demonstration runs. Public
LAB conversion still requires fixed inputs.

### Animation start color

Randomizing an animation start color while stopped also updates its visible starting
color. Changing a future start color during playback does not interrupt that playback.

### LAB differences

Color Debugger shows normalized LAB distances without adding a coordinate offset,
so identical colors now show three zero differences.

### Hue display units

Color Spaces now labels hue in degrees consistently with its copyable HSL value.

### Gradient preview code

No source migration is required. Gradient Generator now emits fixed sRGB literals
with opacity, capturing named selections in the current platform appearance. If a
selection cannot be converted, it reports that code is unavailable.

### WCAG transfer breakpoint

Existing calls need no source migration. Shared WCAG luminance and contrast now use
the [current WCAG sRGB breakpoint](https://www.w3.org/TR/WCAG21/#dfn-relative-luminance),
0.04045 instead of 0.03928. Measurements involving floating-point channels between
those values can change slightly, including pass/fail decisions very near a WCAG
threshold. Ordinary 8-bit sRGB values do not occupy this interval. Recalculate
stored assessments when exact threshold decisions matter. The color inspector's
legacy calculation is unchanged.

### ASE name limits

ASE export now returns `nil` when an entry name exceeds 65,534 UTF-16 code units,
instead of terminating the process. Handle the existing optional result or shorten
the name; supplementary Unicode characters such as many emoji use two code units.
Names at the limit remain supported without truncation.

### Palette layout

SVG and PNG exports now divide the full canvas into fractional-width swatches.
Palettes whose sizes do not divide 800 evenly no longer leave an empty right edge,
and palettes above 800 entries no longer collapse to zero-width swatches. Exported
geometry and image bytes can change; existing calls need no source migration.

### Hexadecimal input validation

`Color(hex:)` now returns `nil` when the sanitized input contains invalid hex
digits, embedded whitespace, or a `0x` prefix. Previously some malformed strings
were accepted after parsing only their valid prefix. Valid six- and eight-digit
inputs, optional `#`, and surrounding whitespace need no migration.

### Gradient opacity

HSL and LAB interpolation now retain endpoint opacity and interpolate alpha
linearly, matching RGB interpolation. Existing calls need no source migration,
but gradients made from translucent inputs now remain translucent. If an opaque
gradient is intended, supply opaque endpoint colors explicitly.

## ColorKit 3.2.1

Existing declarations and ordinary calls need no source migration. SVG and CSS
exports now escape palette and entry names instead of allowing punctuation to
produce malformed documents. Exported bytes can therefore change for those names.
SVG returns `nil` for characters forbidden by XML 1.0; CSS returns `nil` for empty
entry names. Handle the existing optional export result, or correct the supplied
names before retrying. CSS name normalization and duplicate-name cascade behavior
are preserved; formats, color conversion, and cache behavior are unchanged. See
the [export guidance](Sources/ColorKit/Documentation.docc/Utilities-article.md#palette-export).

## ColorKit 3.2.0

The new blend outcomes, blend-mode alias, option/concurrency conformances, and
caller-controlled palette randomness are additive; existing calls need no migration.
The cache-opacity correction and intentional preview changes are described below.

### Cached contrast and translucent inputs

`wcagContrastRatio(with:)` now checks opacity before reading a cached ratio.
If either input is translucent, it returns the documented sentinel `1`, and
`wcagCompliance(with:)` reports no passing levels, even when a caller has inserted
a higher ratio into `ColorCache.shared`. This restores the documented opacity
rule; callers can no longer use cache injection to bypass it.

Opaque cache hits and direct cache storage/retrieval are unchanged. A stored
translucent entry remains retrievable, but it does not establish WCAG compliance.
To measure a translucent foreground, use `contrastResult(with:)` with an explicit
opaque background so the foreground is composited before measurement. See
[translucent contrast measurement](#translucent-contrast-measurement).

### Explicit blending outcomes

`blendResult(with:mode:amount:)` is additive; existing calls need no migration.
Adopt it to distinguish a successful unchanged blend from an unavailable result.
It requires two fixed inputs even at zero amount, rejects nonfinite or out-of-range
amounts instead of clamping, and returns both operand conversion issues when relevant.
It preserves base alpha rather than performing source-over compositing, retains finite
extended-sRGB output, and bypasses the publicly writable legacy cache. Existing
`blended` and per-mode helpers keep their receiver fallback, clamping, and cache behavior.
See the [blending contract](Sources/ColorKit/Documentation.docc/Utilities-article.md#color-blending)
and [caller example](docs/Usage.md#blend-with-explicit-outcomes).

### Explicit blend-mode types

`ColorBlendMode` is an additive alias for ColorKit's existing `BlendMode`, recommended
when naming the type in client code. Existing signatures, cases, and behavior remain
unchanged, with no deprecation or required migration. See the
[blend-mode naming guidance](Sources/ColorKit/Documentation.docc/Utilities-article.md#color-blending)
for importing both SwiftUI and ColorKit.

### Blending preview

`BlendingPreview()` keeps its public initializer, but its presentation changes
intentionally. The first picker is now **Base color**, the second **Blend color**;
operand order is unchanged. Fixed sRGB defaults and Core Graphics picker selections
replace context-dependent named defaults. Results appear over a neutral transparency
checkerboard with an explicit success status, or are replaced by readable failure
messages. The result is no longer drawn over the second operand. The misleading
Render Time panel is removed, and selected modes have a checkmark and accessibility
selection trait. Legacy blend calculations and APIs are unchanged.

## ColorKit 3.1.0

### Component conversion results

`Color.componentConversionResults()` is additive; no existing calls need migration
and nothing is deprecated. Adopt it when each representation's availability matters.
It returns per-field Swift `Result` values, rather than the zero substitutions of
`colorSpaceComponents()` and `ColorSpaceConverter.getAllColorComponents()`.

The new API requires a fixed RGB or grayscale color. Resolve named/dynamic colors
explicitly before calling it; even `.blue` can lack fixed components. All fields
derive from one extended-sRGBA snapshot, with valid alpha and no compositing.
Out-of-sRGB-gamut inputs retain sRGBA and finite XYZ/LAB but report unavailable
HSL/HSB/CMYK/Hex, including tiny endpoint overshoots. This differs deliberately from
legacy HSL clipping and ambient appearance resolution.

Signed decoding corrects negative extended-sRGB channels in the new XYZ/LAB path,
and exact LAB constants replace rounded constants in that path only. New values can
differ from legacy results for negative channels or near the LAB breakpoint. Existing
calculations, caches, formatters, nil/zero fallbacks, and deployment targets remain
unchanged. Do not treat the new method as a numerically identical wrapper around
every old accessor; see the [component contract](Sources/ColorKit/Documentation.docc/Color-Spaces-article.md#component-conversion-results).

## ColorKit 3.0.0

Upgrading from 2.1.0 requires handling the new accessibility status case and updating
stored method references where applicable. Measurement and enhancement results also
change. Swift tools 6.0, iOS 14, and macOS 12 minimum requirements remain unchanged.

### Enhancement method references

`enhancementResult(with:targetLevel:strategy:)` and
`suggestAccessibleVariantResults(with:targetLevel:count:)` now include a final
`maxPerceptualDistance` parameter with a default of 30. Ordinary calls can omit it,
but references to the old full method names no longer compile. Default arguments
do not preserve the old function type.

Adopt the new four-argument method reference or use a closure to retain a
three-argument callable while explicitly choosing its budget:

<!-- swift-example: enhancement-references -->
```swift
let foreground = Color(.sRGB, red: 0.8, green: 0.8, blue: 0.8)
let enhance: (Color, WCAGContrastLevel, AdjustmentStrategy) -> ColorAccessibilityResult = {
    background, level, strategy in
    foreground.enhancementResult(
        with: background, targetLevel: level, strategy: strategy,
        maxPerceptualDistance: 30
    )
}
let variants: (Color, WCAGContrastLevel, Int) -> [ColorAccessibilityResult] = {
    background, level, count in
    foreground.suggestAccessibleVariantResults(
        with: background, targetLevel: level, count: count,
        maxPerceptualDistance: 30
    )
}
let result = enhance(.white, .AA, .preserveHue)
let suggestions = variants(.white, .AA, 3)
```

These closures preserve the call shape, not the former unbudgeted results. See
[enhancement distance budgets](#enhancement-distance-budgets) for status handling.

### Color comparison metrics

In 2.1.0, `compare(with:)` reported a normalized Euclidean RGB distance under the
CIEDE2000 label. In 3.0.0, eligible fixed, opaque, in-gamut sRGB inputs produce real
CIEDE2000 Delta E 00 values. Existing thresholds and stored expectations must be
recalibrated; there is no general conversion from the old score to Delta E 00.

Prefer `comparisonResult(with:)`, which explicitly reports unavailable inputs:

<!-- swift-example: comparison -->
```swift
let first = Color(.sRGB, red: 0.8, green: 0.2, blue: 0.3)
let second = Color(.sRGB, red: 0.2, green: 0.5, blue: 0.8)
switch first.comparisonResult(with: second) {
case .available(let difference):
    print("Delta E 00:", difference.perceptualDifference)
case .unavailable(let issues):
    print("Cannot compare:", issues.firstColor, issues.secondColor)
}
```

The deprecated `compare(with:)` remains callable. It returns CIEDE2000 for eligible
inputs and a legacy RGB-distance fallback otherwise. Inspect
`perceptualDifferenceMetric` before interpreting its score; do not compare values
from the two metrics using one threshold. Its other components and contrast results
also inherit the corrected conversions and measurements. The human-readable
`description` label changes with the metric; use typed properties instead of parsing it.

Dynamic/unresolved colors, translucent inputs without an explicit backing color,
and out-of-sRGB-gamut colors are unavailable to the new comparison API. Resolve or
composite inputs explicitly when appropriate; an unavailable comparison is not zero
difference or evidence of similarity.

### HSL resolution

`hslComponents()` now resolves through the platform color types for the current
appearance, instead of reading raw `cgColor` components. Colors that previously
reported no value now convert:

| Input | Before | Now |
| --- | --- | --- |
| `.blue`, `.orange`, `.green`, `.red`, `.gray` | no value | resolved for the current appearance |
| grayscale `CGColor` | no value | resolved through its color space |
| `Color.primary` and other dynamic colors | no value | resolved for the current appearance |
| a pattern color | no value | no value |

**What changes for callers.** `adjustedForMode(isDarkMode:)` and
`adjustedForAccessibility(with:minimumRatio:)` return their input unchanged when HSL is
unavailable. Both were therefore silent no-ops for every named and grayscale color, and
both now perform the adjustment. If you relied on a named color passing through
untouched, bypass the adjustment call and use the original color directly.

Dynamic colors are affected the same way: `adjustedForAccessibility(.primary, …)` now
adjusts rather than returning `.primary`, which freezes it to a fixed color for the
appearance in effect. `contrastRatio(with:)` already resolved `.primary` this way.

Wider-gamut colors are converted to sRGB and clamped before HSL conversion. Display P3
red still reports `H: 0°, S: 100%, L: 50%`, but other wider-gamut colors can change because
their components are now converted rather than read as sRGB. Colors already in the
sRGB gamut convert exactly as before.

### Color vision deficiency simulation

`colorBlindnessPreview(type:)` is deprecated and now leaves its view unchanged.
The former hue/saturation adjustments were not a valid CVD simulation. There is
no replacement that transforms an arbitrary view, image, or rendered hierarchy.

Simulate each known color with `simulated(for:)`, then apply the returned color
to the appropriate view. The new `ColorVisionDeficiency` enum supports
`protanopia`, `deuteranopia`, and `tritanopia` at full severity using the Machado
model in linear sRGB. It preserves alpha and clips transformed RGB to the sRGB gamut.

<!-- swift-example: cvd -->
```swift
let original = Color(.sRGB, red: 0.8, green: 0.3, blue: 0.2, opacity: 0.8)
if let simulated = original.simulated(for: .deuteranopia) {
    Rectangle().fill(simulated)
} else {
    Text("Simulation unavailable for this color")
}
```

Inputs must resolve to finite, in-gamut sRGB components. Dynamic/semantic colors,
including named SwiftUI colors without fixed components, unsupported models,
nonfinite values, invalid alpha, and out-of-gamut inputs return `nil`. Resolve
appearance-dependent colors explicitly before simulation; do not treat a fallback
color as a successful simulation. Legacy `ColorBlindnessType.normal` and
`.achromatopsia` remain source-compatible symbols, but have no new simulation case.
Use the original color for normal vision. Simulation is a design aid, not a WCAG
contrast assessment or a guarantee of an individual's perception.

### LAB color resolution

`labComponents()` now uses the resolved sRGBA snapshot before D65 LAB conversion.
Fixed grayscale, linear RGB, and Display P3 inputs are converted correctly instead
of being rejected or having their raw components interpreted as nonlinear sRGB.
Previously calibrated values for those inputs may change; re-check stored expected
values and any thresholds derived from them.

Finite RGB channels outside `0...1` are preserved for LAB, not clipped. Alpha does
not affect LAB coordinates and no background compositing occurs. Unresolved
appearance-dependent colors, unsupported models, failed conversion, and nonfinite
values return `nil`; handle that case instead of substituting zero LAB coordinates.
This does not expand the stricter in-gamut requirements of Hex, CMYK, CVD, or
comparison APIs, and does not change the aggregate `ColorSpaceConverter` API.

### Enhancement distance budgets

`enhanceColorResult`, `enhancementResult`, and both result-bearing variant APIs now
enforce `maxPerceptualDistance`. The default remains 30, so an existing result call
may now return `bestEffort` instead of an over-budget passing color. Legacy
color-returning enhancement and variant methods still ignore the setting.

The budget is an inclusive CIEDE2000 Delta E 00 distance from the original foreground,
using D65 LAB with reference weights of one. It must be finite and in `0...100`.
Zero returns the unchanged original; exact equality is allowed without an overshoot
tolerance. If no examined in-budget candidate passes, best effort selects the highest
contrast, then smallest distance, then stable strategy order. This is not a global
optimality or impossibility guarantee. Strategies remain preferences, not preservation
constraints; even their fallbacks must fit the budget.

Handle the new `ColorAccessibilityResult.Status.invalidConfiguration` case in
exhaustive switches. Invalid values are not clamped or trapped: the result retains
the original and any measurable diagnostic contrast but never reports `meetsTarget`.
An `unavailable` enhancement can likewise retain contrast when its standalone
perceptual distance cannot be measured, such as with a translucent foreground.
Use `status` or `meetsTarget`, not a diagnostic ratio alone, for enhancement success.

<!-- swift-example: enhancement-budget -->
```swift
let foreground = Color(.sRGB, red: 0.8, green: 0.8, blue: 0.8)
let result = foreground.enhancementResult(with: .white, maxPerceptualDistance: 15)
switch result.status {
case .meetsTarget:
    print("Pass within budget")
case .bestEffort:
    print("No examined in-budget candidate passed")
case .unavailable:
    print("Contrast or perceptual distance could not be established")
case .invalidConfiguration:
    print("Supply a finite budget from 0 through 100")
}
```

Budgeted results expose optional `perceptualDistance`, `maximumPerceptualDistance`,
and `isWithinPerceptualDistanceBudget`. Ordinary assessments leave these nil; the
budget check is also nil for invalid budgets or unavailable distance. The requested
maximum is retained verbatim for diagnostics, including invalid values.

Result-bearing variants keep stable strategy order and best-effort entries but use
Delta E 00 for pairwise deduplication: below 5 is a duplicate and exactly 5 is distinct.
This is separate from each variant's budget against the original. Positive-count
invalid or unavailable requests return one diagnostic result; nonpositive counts
return an empty array. Legacy variant arrays retain their CIE76 rule.

### Translucent contrast measurement

`wcagContrastRatio(with:)` now reports 1 when either color is translucent, rather
than measuring its components as though it were opaque. `wcagCompliance(with:)`
forwards to it, so a translucent color no longer passes any WCAG level.

Previously opacity was dropped entirely, which failed open:

| Foreground on white | Before | Now |
| --- | --- | --- |
| black at 10% opacity | 21.00:1, passes AAA | 1.00:1, passes nothing |
| `Color.primary` | 21.00:1, passes AAA | 1.00:1, passes nothing |

`Color.primary` is affected because it resolves to black at 84.7% opacity rather
than to an opaque black.

**What to change.** To measure a translucent foreground, supply the background it
sits on and use one of the result APIs, which composite before measuring:

```swift
switch foreground.contrastResult(with: opaqueBackground) {
case .available(let measurement):
    print(measurement.ratio, measurement.passingLevels)
case .unavailable(let issues):
    print(issues.foreground, issues.background)
}

// or, to assess a level directly
let result = foreground.accessibilityResult(against: opaqueBackground, targetLevel: .AA)
```

Ratios between opaque colors are unchanged, including every system color that
resolves through `UIColor`/`NSColor` such as `Color.blue` and `Color.orange`.

### Grayscale and wide-gamut blending

`blended(with:mode:amount:)` and `interpolated(with:amount:)` now resolve their
operands through the resolved sRGBA snapshot.

Grayscale colors previously failed an internal component check, and both
operations returned the receiver unchanged. Multiplying a gray by black returned
the gray rather than black. They now blend and interpolate normally.

Display P3 operands were read as though their components were sRGB, so P3 red and
sRGB red produced identical results. They are now converted, which means a
wide-gamut operand can produce components outside 0–1 in extended sRGB. Blending
two colors that were already sRGB is unchanged.

Operands with no fixed components, such as dynamic colors, still return the
receiver unchanged.


### WCAG relative luminance

`relativeLuminance()` now follows WCAG 2.1. It linearizes each nonlinear sRGB
component before applying the 0.2126, 0.7152, and 0.0722 weights. The previous
implementation applied those weights to gamma-encoded components, which
under-reported the luminance of every color except pure black and pure white.

`contrastRatio(with:)`, `isDarkColor()`, `adjustedForAccessibility(with:minimumRatio:)`,
and the `highContrastColor` modifier are all built on that luminance, so their
results change as well. Ratios were previously understated for mid-tone colors:

| Foreground on white | Before | Now (WCAG) |
| --- | --- | --- |
| `#595959` | 2.63:1 | 7.00:1 |
| `#767676` | 2.05:1 | 4.54:1 |
| `#008000` | 2.57:1 | 5.14:1 |

**What to change.** If you calibrated a `minimumRatio` against the old numbers,
re-check it against the WCAG scale. A threshold chosen to compensate for the old
understatement will now be stricter than you intended. Colors that already met
their target no longer get adjusted: `#595959` on white passes AAA and is now
returned unchanged, where it was previously replaced by the black-or-white fallback.

Values from `wcagContrastRatio(with:)` and `accessibilityResult(against:targetLevel:)`
did not change. `contrastRatio(with:)` now agrees with them for any color that
resolves to finite, in-gamut sRGB components.

### Dark color classification

`isDarkColor()` now compares relative luminance against approximately 0.1791, the
luminance at which black and white contrast equally against a color, instead of
against 0.5. This makes the black-or-white contrast fallback always the stronger
contrasting endpoint. Colors between the two thresholds change classification;
mid gray `#808080` is now classified light rather than dark.

### Unavailable measurements

`relativeLuminance()` still returns `0` for a color it cannot resolve, which is
indistinguishable from a measured black. Two additions report that case honestly:

```swift
// nil rather than 0 when the color cannot be resolved
let luminance: Double? = color.relativeLuminanceValue()

switch foreground.contrastResult(with: background) {
case .available(let measurement):
    print(measurement.ratio, measurement.passingLevels)
case .unavailable(let issues):
    print(issues.foreground, issues.background)
}
```

`contrastResult(with:)` composites a translucent foreground over an opaque
background, and reports a translucent background, an unresolvable color, or a
wider-gamut color as an issue rather than measuring it anyway.

## ColorKit 2.0.0

ColorKit 2.0.0 makes theme ownership explicit at compile time and tightens
selection of registered themes. Most color conversion, accessibility, export,
and preview fixes in this release require no caller changes.

### Theme ownership

`ThemeManager` is now isolated to `MainActor` as a whole. Previously only
`ThemeManager.shared` required main-actor access; code holding a manager reference
could read or mutate its state without isolation. That synchronous access from
nonisolated code is now a source compatibility break.

Mark synchronous callers that read `currentTheme` or `availableThemes`, subscribe
to their publishers, register themes, or switch themes as `@MainActor`. The
`withThemeManager(_:)` view modifier also requires a main-actor context. SwiftUI
view bodies already provide that context; separately declared helpers may need
an annotation.

```swift
@MainActor
func configureTheme(_ theme: ColorTheme) {
    let manager = ThemeManager.shared
    manager.register(theme: theme)
    manager.switchTo(theme: theme)
}

// From asynchronous code on another actor:
func selectTheme(named name: String, manager: ThemeManager) async -> Bool {
    await manager.switchToTheme(named: name)
}
```

Use `await MainActor.run { ... }` when several synchronous manager operations
must happen together from asynchronous code. Merely running on the main thread
does not replace the compiler's actor-isolation requirement. The unchecked
`Sendable` conformance is removed; main-actor isolation protects the manager's
state instead. No synchronous API silently schedules work for later.

`ObservableObject`, `@Published currentTheme`, the singleton's private initializer,
and the iOS 14 / macOS 12 deployment targets are unchanged. `availableThemes` now
publishes successful registrations. `withThemeManager(_:)` observes the manager
itself, so parents no longer need to observe it just to refresh the environment.
Local `applyTheme(_:)` overrides retain their normal subtree precedence.

Before ColorKit 2.0.0, registration rejected
duplicate names, switching by name selected the registered value, and switching
by instance selected the supplied value if its name was registered. ColorKit
2.0.0 changes those instance-selection semantics; see
[Canonical theme selection](#canonical-theme-selection).

### Canonical theme selection

`switchTo(theme:)` now treats its argument as a selection request identified by
name. When that name is registered, the manager selects the canonical registered
theme rather than installing the supplied value.

Previously, a caller could pass altered colors under an existing registered name
and make that unregistered value current. Code relying on that behavior must give
the variant a unique name, register it, and then select it:

```swift
let variant = ColorTheme(
    name: "Custom Variant",
    primary: .red,
    secondary: .gray,
    accent: .orange,
    background: .white,
    text: .black
)

manager.register(theme: variant)
manager.switchTo(theme: variant)
```

The public method signatures and return values are unchanged. Both selection
overloads return `false` and preserve the current theme when the requested name
is not registered. ColorKit 2.0.0 does not add replacement semantics for
registered themes.

## ColorKit 1.5.0

This guide helps you migrate your code from ColorKit 1.4.x to version 1.5.0. The main changes in this version focus on standardizing parameter naming across the library for better consistency and intuitiveness.

## Breaking Changes

### Parameter Naming Standardization

#### Accessibility Methods
```swift
// Old
color.adjustedForAccessibility(against: background, minimumRatio: 4.5)
color.enhanced(against: background, targetLevel: .AA)
color.suggestAccessibleVariants(against: background, count: 3)
color.wcagContrastRatio(against: background)
color.wcagRelativeLuminance(against: background)

// New
color.adjustedForAccessibility(with: background, minimumRatio: 4.5)
color.enhanced(with: background, targetLevel: .AA)
color.suggestAccessibleVariants(with: background, count: 3)
color.wcagContrastRatio(with: background)
color.wcagRelativeLuminance(with: background)
```

#### Color Cache Methods
```swift
// Old
ColorCache.shared.getCachedContrastRatio(for: color1, and: color2)
ColorCache.shared.cacheContrastRatio(for: color1, and: color2, ratio: 4.5)
ColorCache.shared.getCachedBlendedColor(color1: color1, and: color2, blendMode: mode)
ColorCache.shared.cacheBlendedColor(color1: color1, and: color2, blendMode: mode)
ColorCache.shared.getCachedInterpolatedColor(color1: color1, and: color2, amount: 0.5)
ColorCache.shared.cacheInterpolatedColor(color1: color1, and: color2, amount: 0.5)

// New
ColorCache.shared.getCachedContrastRatio(for: color1, with: color2)
ColorCache.shared.cacheContrastRatio(for: color1, with: color2, ratio: 4.5)
ColorCache.shared.getCachedBlendedColor(color1: color1, with: color2, blendMode: mode)
ColorCache.shared.cacheBlendedColor(color1: color1, with: color2, blendMode: mode)
ColorCache.shared.getCachedInterpolatedColor(color1: color1, with: color2, amount: 0.5)
ColorCache.shared.cacheInterpolatedColor(color1: color1, with: color2, amount: 0.5)
```

#### Blending and Interpolation Methods
```swift
// Old
color1.blend(color2, mode: .normal, alpha: 0.5)
color1.interpolate(to: color2, fraction: 0.5)
color1.blended(color2, mode: .normal, alpha: 0.5)

// New
color1.blend(color2, mode: .normal, amount: 0.5)
color1.interpolate(to: color2, amount: 0.5)
color1.blended(with: color2, mode: .normal, amount: 0.5)
```

#### Gradient Methods
```swift
// Old
color.linearGradient(to: otherColor, fraction: 0.5)
color.monochromaticGradient(fraction: 0.5)

// New
color.linearGradient(to: otherColor, amount: 0.5)
color.monochromaticGradient(amount: 0.5)
```

## Migration Steps

1. **Update Package Dependency**
   ```swift
   // In your Package.swift
   dependencies: [
       .package(url: "https://github.com/agisilaos/ColorKit.git", from: "1.5.0")
   ]
   ```

2. **Search and Replace**
   - Search for `against:` and replace with `with:`
   - Search for `and:` and replace with `with:`
   - Search for `alpha:` and replace with `amount:`
   - Search for `fraction:` and replace with `amount:`
   - Search for `blended(color:` and replace with `blended(with:`

3. **Update Documentation**
   - Update any internal documentation or comments that reference the old parameter names
   - Update any code examples in your project's documentation

4. **Run Tests**
   - Run your test suite to catch any missed parameter name updates
   - Pay special attention to tests involving:
     - Color accessibility checks
     - Color caching operations
     - Color blending and interpolation
     - Gradient generation

## Benefits

- More consistent and intuitive parameter naming across the library
- Better alignment with Swift's standard library naming conventions
- Improved code readability and maintainability
- Clearer intent in method signatures

## Support

If you encounter any issues during migration:
1. Check the documentation included with the ColorKit package in Xcode
2. Open an issue on the [GitHub repository](https://github.com/agisilaos/ColorKit/issues)
3. Contact the maintainers through the project's communication channels

## Next Steps

After completing the migration:
1. Review your codebase for any other potential improvements
2. Consider updating to the latest Swift version if you haven't already
3. Test your app thoroughly, especially color-related features
4. Update your CI/CD pipelines if necessary

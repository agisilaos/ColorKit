#!/usr/bin/env python3
"""Compile public documentation examples and verify selected results."""

import argparse
from pathlib import Path
import re
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
DOCC = "Sources/ColorKit/Documentation.docc/"
# Explicit inventory makes deleting a marker a failure, not a silent coverage loss.
README_EXAMPLES = {"accessible-palette", "enhancement", "catalog", "previews", "comparison", "budget",
                   "hsl", "cmyk", "lab", "component-results", "blend-result"}
EXAMPLES = {
    "Sources/ColorKit/ColorKit.swift": {"introductory-contrast", "introductory-components"},
    "README.md": {"contrast", "catalog"},
    "README.es-ES.md": {"contrast", "catalog"},
    "docs/recipes/unavailable-results.md": {"unavailable-results"},
    "docs/recipes/unavailable-results.es-ES.md": {"unavailable-results"},
    "docs/Usage.md": README_EXAMPLES,
    "docs/Usage.es-ES.md": README_EXAMPLES,
    DOCC + "Color-Spaces-article.md": {"rgb", "hsl", "lab", "component-results"},
    DOCC + "Theming-article.md": {"dynamic-theme", "theme-selection", "global-theme-lookup"},
    DOCC + "Accessibility-article.md": {"contrast", "enhancement", "assessed-palette",
                                         "palette-configuration", "palette-replay", "compliance-tools"},
    DOCC + "Utilities-article.md": {"similarity", "comparison", "cache", "palette-export",
                                     "inspection", "gradients", "blending"},
    "PERFORMANCE_IMPROVEMENTS.md": {"cache", "benchmark"},
    "MIGRATION.md": {"cvd", "enhancement-budget", "enhancement-references", "comparison"},
}
# Compile each public symbol example in isolation. Optional Swift expressions verify
# the actual snippet's outputs. Keep shared manager mutations compile-only.
SYMBOL_EXAMPLES = {
    "Sources/ColorKit/AdaptiveColorModifier.swift": {
        "adaptive-color": None,
        "high-contrast-color": None,
    },
    "Sources/ColorKit/Color+Adaptive.swift": {
        "relative-luminance": 'abs(luminance - 0.7152) < 0.0001',
        "dark-color": 'ink == .white',
        "contrast-ratio": 'ratio > 4 && ratio < 4.5',
        "adjusted-color": None,
    },
    "Sources/ColorKit/Color+Gradient.swift": {
        "gradient-family": '[colors, complementary, analogous].allSatisfy { $0.count == 10 }',
        "linear": 'gradient.count == 10',
        "complementary": 'gradient.count == 10',
        "analogous": 'gradient.count == 10',
        "triadic": 'gradient.count == 19',
        "monochromatic": 'gradient.count == 8',
        "split-complementary": 'gradient.count == 22',
        "tetradic": 'gradient.count == 21',
        "interpolation": 'abs((interpolated.hslComponents()?.hue ?? -1) - 0.683333) < 0.001',
        "gradient-spaces": 'midpoints.prefix(2).compactMap { $0.hexValue() } == ["#800080FF", "#FF00FFFF"]',
    },
    "Sources/ColorKit/ColorKit.swift": {
        "inspector-palette": 'palette.first == brandColor && Array(palette.dropFirst().prefix(2)) == [.black, .white]',
        "inspector-theme": 'theme.name == "Ocean" && theme.primary.base == brandColor',
    },
    "Sources/ColorKit/ColorSpaces/Color+Blending.swift": {
        "blend-chain": 'overlaid.hexValue() == "#6040BFFF" && subtle != effect',
        "blend-modes": 'result1.hexValue() == "#302060FF" && result2.hexValue() == "#5060BFFF"',
        "normal": 'result1.hexValue() == "#800080FF" && result2.hexValue() == "#5900A6FF"',
        "multiply": 'darkened.hexValue() == "#38508FFF"',
        "screen": 'lightened.hexValue() == "#878FCFFF"',
        "overlay": 'enhanced.hexValue() == "#5060BFFF"',
        "darken": 'darkened.hexValue() == "#40609FFF"',
        "lighten": 'lightened.hexValue() == "#8080BFFF"',
        "dodge": 'dodged.hexValue() == "#00BFDFFF"',
        "burn": 'burned.hexValue() == "#2040FFFF"',
        "hard-light": 'lit.hexValue() == "#7060BFFF"',
        "soft-light": 'lit.hexValue() == "#609ACEFF"',
        "difference": 'diff.hexValue() == "#606080FF"',
        "exclusion": 'excluded.hexValue() == "#70809FFF"',
        "blend-list": 'swatches.compactMap { $0.hexValue() } == ["#302060FF", "#CF9FDFFF", "#6040BFFF"]',
    },
    "Sources/ColorKit/ColorSpaces/Color+CMYK.swift": {
        "cmyk-roundtrip": 'color.cmykString() == "cmyk(100%, 0%, 0%, 0%)"',
        "cmyk-components": 'color.cmykString() == "cmyk(75%, 50%, 0%, 0%)"',
        "cmyk-init": 'processCyan.hexValue() == "#00FFFFFF" && black.hexValue() == "#000000FF"',
        "cmyk-string": 'processColors.compactMap { $0.cmykString() } == ["cmyk(100%, 0%, 0%, 0%)", "cmyk(0%, 100%, 0%, 0%)", "cmyk(0%, 0%, 100%, 0%)"]',
    },
    "Sources/ColorKit/ColorSpaces/Color+HSL.swift": {
        "hsl-roundtrip": 'abs((color.hslComponents()?.hue ?? -1) - 0.6) < 0.001',
        "hsl-components": 'abs((color.hslComponents()?.saturation ?? -1) - 0.5) < 0.001',
        "hsl-init": 'gray.hexValue() == "#808080FF" && pastelBlue != deepPurple',
        "hsl-string": 'color.hslString() == "hsl(120, 50%, 75%)"',
    },
    "Sources/ColorKit/ColorSpaces/Color+Hex.swift": {
        "hex-roundtrip": 'blue?.hexString() == "#0000FFFF" && translucentRed?.hexString() == "#FF000080"',
        "hex-init": 'inputs.map { Color(hex: $0) != nil } == [true, true, true, true, false]',
        "hex-value": 'color.hexValue() == "#0000FFFF"',
        "hex-string": 'colors.map { $0.hexString() } == ["#000000FF", nil]',
        "hex-components": 'color.hexComponents()?.alpha == "80"',
    },
    "Sources/ColorKit/ColorSpaces/Color+LAB.swift": {
        "lab-roundtrip": 'abs((color.labComponents()?.L ?? -1) - 50) < 0.01',
        "lab-components": 'abs((color.labComponents()?.b ?? 0) + 10) < 0.01',
        "lab-init": '(color.labComponents()?.a ?? 0) > 0 && (darkBlue.labComponents()?.b ?? 0) < 0',
        "lab-string": 'label == "lab(50.0, 30.0, -20.0)"',
    },
    "Sources/ColorKit/Theme/ColorTheme.swift": {
        "theme-roles": 'oceanTheme.text.base == .black && oceanTheme.background.base == .white',
        "theme-explicit": 'theme.text.base.accessibilityResult(against: theme.background.base, targetLevel: .AAA).meetsTarget',
        "theme-automatic": '(lightPrimary.hslComponents()?.lightness ?? 0) > 0.5 && (darkPrimary.hslComponents()?.lightness ?? 1) < 0.5',
        "variant-sets": 'blueSet.base == autoSet.base && blueSet.dark.hexValue() != nil',
        "explicit-variants": 'primaryColors.dark.hexString() == "#002060FF"',
        "generated-variants": 'variants.light.hexValue() == "#FFFFFFFF"',
        "status-view": None,
        "status-colors": 'statusColors.warning.accessibilityResult(against: .white, targetLevel: .AA).meetsTarget',
    },
    "Sources/ColorKit/Theme/ThemeManager.swift": {
        "manager-lifecycle": None,
        "shared-manager": None,
        "current-theme": None,
        "available-themes": None,
        "register-theme": None,
        "switch-named": None,
        "switch-theme": None,
    },
    "Sources/ColorKit/Utilities/ColorComparison.swift": {
        "compare-colors": '{ if case .available(let d) = comparison { return abs(d.perceptualDifference - 100) < 0.01 }; return false }()',
    },
    "Sources/ColorKit/Utilities/ColorComponentConversionResults.swift": {
        "component-availability": 'conversions.hex == .failure(.outOfSRGBGamut) && (try? conversions.lab.get()) != nil',
    },
    "Sources/ColorKit/Utilities/ColorSpaceConverter.swift": {
        "converter-lab": 'abs(lab.l - 53.24) < 0.01 && abs(lab.a - 80.09) < 0.01',
        "aggregate-components": 'abs(components.xyz.y - 100) < 0.01 && abs(components.lab.l - 100) < 0.01',
    },
    "Sources/ColorKit/WCAG/AccessibilityEnhancer.swift": {
        "strategy": 'AdjustmentStrategy.allCases.allSatisfy { !$0.description.isEmpty }',
        "enhancer": 'result.isWithinPerceptualDistanceBudget == true && result.targetLevel == .AA',
        "enhancement-config": 'result.maximumPerceptualDistance == 25 && result.isWithinPerceptualDistanceBudget == true',
        "legacy-enhance": 'assessment.contrastRatio != nil',
        "legacy-variants": '!variants.isEmpty && variants.count <= 3 && passing.allSatisfy { ($0.contrastResult(with: backgroundColor).ratio ?? 0) >= 4.5 }',
    },
    "Sources/ColorKit/WCAG/AccessiblePaletteGenerator.swift": {
        "generator": 'palette.first == seedColor && theme.primary.base == seedColor',
        "palette-config": 'config.minimumContrastRatio == 7',
        "palette-size": 'palette.count == 3 && palette[1] == .black && palette[2] == .white',
        "generator-config": 'entries.first?.status == .bestEffort && entries.allSatisfy { $0.targetLevel == .AAA }',
        "generate-palette": 'palette.first == seedColor && Array(palette.dropFirst().prefix(2)) == [.black, .white]',
        "generate-theme": 'abs((pair.ratio ?? 0) - 21) < 0.001',
    },
    "Sources/ColorKit/WCAG/Color+AccessiblePalette.swift": {
        "palette-shortcuts": 'theme.name == "Brand Theme" && palette.first == theme.primary.base',
        "custom-palette": 'palette.first == brandColor && Array(palette.dropFirst().prefix(2)) == [.black, .white]',
        "brand-theme": 'heading.status == .bestEffort && heading.contrastRatio != nil',
        "contrasting-color": 'assessment.status == .bestEffort && textColor == .black',
    },
    "Sources/ColorKit/WCAG/Color+WCAGCompliance.swift": {
        "wcag-overview": 'ratio == compliance.contrastRatio && !compliance.passesAA && compliance.passesAALarge',
        "rgba": 'abs(components.alpha - 0.5) < 0.001 && abs(components.red - 0.25) < 0.001',
        "wcag-luminance": 'abs(luminance - 0.2126) < 0.0001',
        "wcag-ratio": 'legacy == 1 && abs((composited.ratio ?? 0) - 3.97665) < 0.001',
        "compliance": 'compliance.passesAALarge && !compliance.passesAA',
        "suggested-color": 'result.status == .bestEffort && textColor == .white',
    },
    "Sources/ColorKit/WCAG/ColorContrastResult.swift": {
        "strict-luminance": 'abs((luminance ?? 0) - 0.0722) < 0.0001',
        "contrast-result": 'contrast.ratio == nil',
    },
    "Sources/ColorKit/WCAG/WCAGColorSuggestions.swift": {
        "suggestions": '!passing.isEmpty && passing.first != textColor',
        "suggestion-target": '!candidates.isEmpty && candidates.allSatisfy { ($0.contrastResult(with: .white).ratio ?? 0) >= 7 }',
        "suggestion-strategies": '!preservingHue.isEmpty && !fallback.isEmpty && preservingHue != fallback',
    },
    "Sources/ColorKit/WCAG/WCAGComplianceResult.swift": {
        "compliance-result": 'result.highestLevel == .AALarge',
        "passing-levels": 'Set(result.passes) == [.AALarge, .AA, .AAALarge]',
    },
    "Sources/ColorKit/WCAG/WCAGContrastLevel.swift": {
        "contrast-levels": 'largeTextRatio == 3 && WCAGContrastLevel.AA.minimumRatio == 4.5',
        "minimum-ratio": '!passes',
        "level-description": 'WCAGContrastLevel.allCases.allSatisfy { !$0.description.isEmpty && $0.minimumRatio >= 3 }',
    },
}
for relative, examples in SYMBOL_EXAMPLES.items():
    EXAMPLES.setdefault(relative, set()).update(examples)

MARKER = re.compile(r"<!-- swift-example: ([a-z0-9-]+) -->")
# Postconditions use the actual usage-guide variables, not copied implementations.
# Renaming a variable requires updating its check; removing a result cannot pass silently.
README_CHECKS = {
    "blend-result": """
checkExample(canExport && blendError == nil, "Ordinary success enables export")
guard case .success(let color) = result,
      case .success(let rgb) = color.componentConversionResults().srgba else {
    failExample("Expected a computed blend")
}
checkExample(rgb.red == 0.125 && rgb.green == 0.25 && rgb.blue == 0.375,
    "Expected componentwise multiply")
guard case .success(let same) = unchanged else { failExample("Unchanged is success") }
checkExample(same.componentConversionResults().srgba == base.componentConversionResults().srgba,
    "Multiplying by white preserves resolved components")
checkExample(unavailable == .failure(.unavailableInputs(base: nil, blend: .unresolvedInput)),
    "Unresolved blend input must not masquerade as success")
""",
    "enhancement": """
checkExample(result.status == .meetsTarget || result.status == .bestEffort,
    "Fixed opaque inputs with a valid budget must yield a verifiable candidate")
checkExample(result.maximumPerceptualDistance == 30 && result.isWithinPerceptualDistanceBudget == true,
    "The example must request and respect its explicit distance budget")
guard case .available(let difference) = originalColor.comparisonResult(with: result.color) else {
    failExample("Expected a comparable enhancement candidate")
}
checkExample(difference.perceptualDifference <= 30, "Candidate exceeds the example's distance budget")
checkExample(result.meetsTarget == result.color.accessibilityResult(
    against: backgroundColor, targetLevel: targetLevel).meetsTarget, "Candidate must match its reported outcome")
""",
    "component-results": """
guard case .success(let coordinates) = conversions.lab else { failExample("P3 red must retain LAB") }
checkExample(coordinates.lightness.isFinite && coordinates.a.isFinite && coordinates.b.isFinite,
    "Expected finite D65 LAB")
guard case .failure(.outOfSRGBGamut) = conversions.hex else { failExample("P3 red must decline Hex") }
""",
    "hsl": """
guard let hsl else { failExample("Named red must resolve to HSL") }
checkExample([hsl.hue, hsl.saturation, hsl.lightness].allSatisfy {
    $0.isFinite && (0...1).contains($0)
}, "Expected finite normalized HSL for the current appearance")
""",
    "cmyk": """
guard let cmyk else { failExample("Fixed red must resolve to CMYK") }
checkExample(abs(cmyk.cyan) < 0.001 && abs(cmyk.magenta - 1) < 0.001
    && abs(cmyk.yellow - 1) < 0.001 && abs(cmyk.key) < 0.001,
    "Expected red CMYK (0, 1, 1, 0)")
""",
    "lab": """
guard let lab else { failExample("Fixed red must resolve to LAB") }
checkExample(abs(lab.L - 53.24) < 0.01 && abs(lab.a - 80.09) < 0.01
    && abs(lab.b - 67.20) < 0.01, "Expected red D65 LAB (53.24, 80.09, 67.20)")
""",
}


INTRODUCTORY_CHECKS = {
    "introductory-contrast": """
guard case .available(let measurement) = contrast else { failExample("Fixed black/white must be measurable") }
checkExample(abs(measurement.ratio - 21) < 1e-9, "Black on white must measure 21:1")
""",
    "introductory-components": """
guard case .success(let rgb) = conversions.srgba else { failExample("Fixed green must resolve") }
checkExample(rgb.red == 0 && rgb.green == 1 && rgb.blue == 0 && rgb.alpha == 1,
    "Fixed green must retain its components")
""",
}


RECIPE_CHECKS = {
    "unavailable-results": """
guard case .success(let lab) = conversions.lab,
      case .failure(.outOfSRGBGamut) = conversions.hex else {
    failExample("The documented P3 sample must preserve LAB and decline Hex")
}
checkExample([lab.lightness, lab.a, lab.b].allSatisfy { $0.isFinite }, "LAB must remain finite")
checkExample(labText.hasPrefix("LAB (D65): L*=") && hexText.contains("available LAB result"),
    "Retain the successful representation and condition its suggestion on availability")
let zeroText = componentText("sRGBA red", result:
    Color(.sRGB, red: 0, green: 0, blue: 0).componentConversionResults().srgba) { String($0.red) }
checkExample(zeroText == "sRGBA red: 0.0", "A successful zero must not be labeled unavailable")
for issue: ColorConversionIssue in [.unresolvedInput, .unsupportedColorModel,
    .colorSpaceConversionFailed, .outOfSRGBGamut, .nonfiniteResult] {
    let explanation = conversionExplanation(issue)
    checkExample(!explanation.reason.isEmpty && explanation.nextStep == nil,
        "Do not guess a repair or an available alternative from a conversion issue alone")
}
checkExample(conversionExplanation(.invalidComponents).nextStep != nil,
    "Invalid source components justify inspection")
checkExample(contrastExplanation(.unresolved).nextStep == nil,
    "Unresolved contrast must not promise an appearance fix")
let unavailableText = contrastText(contrast, target: .AA)
checkExample(unavailableText.hasPrefix("Contrast unavailable.")
    && unavailableText.contains("Foreground: The input is outside")
    && unavailableText.contains("Background: The background is translucent")
    && !unavailableText.contains(":1") && !unavailableText.contains("Below target"),
    "Preserve independent input issues without inventing a measurement")
let multiple = foreground.contrastResult(
    with: Color(.displayP3, red: 1, green: 0, blue: 0, opacity: 0.5))
let multipleText = contrastText(multiple, target: .AA)
checkExample(multipleText.contains("Background: The input is outside")
    && multipleText.contains("Background: The background is translucent"),
    "Retain every issue for the same background")
let black = Color(.sRGB, red: 0, green: 0, blue: 0)
let white = Color(.sRGB, red: 1, green: 1, blue: 1)
checkExample(contrastText(black.contrastResult(with: white), target: .AA).hasPrefix("Meets target:"),
    "A measured pass must remain distinct")
checkExample(contrastText(white.contrastResult(with: white), target: .AA).hasPrefix("Below target:"),
    "A real measured shortfall must remain distinct from unavailability")
let luminance = 1.05 / 4.499 - 0.05
let gray = 1.055 * pow(luminance, 1 / 2.4) - 0.055
let nearTarget = Color(.sRGB, red: gray, green: gray, blue: gray).contrastResult(with: white)
checkExample(contrastText(nearTarget, target: .AA).hasPrefix("Below target:"),
    "A ratio rounding to 4.50 must still be classified using its unrounded value")
checkExample(inputText("Foreground", issues: []) == "Foreground: No issues reported.",
    "An empty input issue list is not a contrast pass")
""",
}


PALETTE_REPLAY_CHECKS = r"""
func components(_ entries: [ColorAccessibilityResult]) -> [[UInt64]] {
    entries.map { entry in
        guard case .success(let rgba) = entry.color.componentConversionResults().srgba else {
            failExample("Expected fixed replay components")
        }
        return [rgba.red, rgba.green, rgba.blue, rgba.alpha].map(\.bitPattern)
    }
}
checkExample(!results.isEmpty && random.state != 42, "Exercise random search")
checkExample(components(results) == components(repeated), "Replay ordered components")
checkExample(results.map(\.status) == repeated.map(\.status), "Replay assessment outcomes")
checkExample(results.map(\.contrastRatio) == repeated.map(\.contrastRatio), "Replay measurements")
checkExample(random.state == replay.state && random.state == unavailableRandom.state,
    "Assessment background must not change random consumption")
checkExample(components(results) == components(unavailable), "Retain unavailable candidates")
checkExample(unavailable.allSatisfy { $0.status == .unavailable && $0.contrastRatio == nil },
    "Translucent background must remain unavailable")
print(components(results), results.map { $0.contrastRatio?.bitPattern }, random.state)
"""


def extract_examples(path, expected):
    """Fail closed on missing, duplicated, unknown, or malformed marked fences."""
    lines = path.read_text().splitlines()
    if path.suffix == ".swift":
        # Preserve source line numbers while exposing Markdown inside documentation comments.
        lines = [re.sub(r"^\s*/// ?", "", line) if line.lstrip().startswith("///") else "" for line in lines]
    examples = {}
    for index, line in enumerate(lines):
        match = MARKER.fullmatch(line)
        if not match:
            if "<!-- swift-example:" in line:
                raise ValueError(f"{path}:{index + 1}: malformed example marker")
            continue
        name = match[1]
        if name in examples or name not in expected:
            raise ValueError(f"{path}:{index + 1}: duplicate or unknown example {name}")
        if index + 1 >= len(lines) or lines[index + 1] != "```swift":
            raise ValueError(f"{path}:{index + 1}: marker must precede a Swift fence")
        end = index + 2
        while end < len(lines) and lines[end] != "```":
            end += 1
        if end == len(lines):
            raise ValueError(f"{path}:{index + 1}: unterminated Swift fence")
        code = "\n".join(lines[index + 2:end])
        if not code.strip():
            raise ValueError(f"{path}:{index + 1}: empty example")
        examples[name] = (index + 3, code)
    if examples.keys() != expected:
        raise ValueError(f"{path}: missing examples: {sorted(expected - examples.keys())}")
    return examples


def run(*arguments):
    subprocess.run([str(argument) for argument in arguments], cwd=ROOT, check=True)


def example_source(path, index, line, code, checks=""):
    """Wrap the published code without rewriting it; append optional postconditions."""
    location = str(path).replace("\\", "\\\\").replace('"', '\\"')
    return ("import SwiftUI\nimport ColorKit\n"
            f"@MainActor func example_{index}() {{\n"
            f'#sourceLocation(file: "{location}", line: {line})\n{code}\n'
            f"#sourceLocation()\n{checks}\n}}\n")


def symbol_check(path, name):
    """Append a postcondition only for the specified source file and example."""
    condition = SYMBOL_EXAMPLES.get(str(path.relative_to(ROOT)), {}).get(name)
    if condition is None:
        return ""
    return f'checkExample({condition}, "{path.name} / {name} result")'


def check(derived_data):
    sources = []
    for relative, expected in EXAMPLES.items():
        path = ROOT / relative
        for name, (line, code) in extract_examples(path, expected).items():
            # Imports belong at file scope, not inside the example's isolation function.
            code = re.sub(r"^import (SwiftUI|ColorKit)$", "", code, flags=re.MULTILINE)
            sources.append((path, name, line, code))

    run("xcodebuild", "build", "-scheme", "ColorKit", "-destination", "generic/platform=macOS",
        "-derivedDataPath", derived_data, "-skipMacroValidation")
    sdk = subprocess.check_output(["xcrun", "--sdk", "macosx", "--show-sdk-path"], text=True).strip()
    architecture = subprocess.check_output(["uname", "-m"], text=True).strip()
    compiler = ["xcrun", "swiftc", "-swift-version", "6", "-sdk", sdk,
                "-target", f"{architecture}-apple-macosx12.0"]
    modules = derived_data / "Build/Products/Debug"
    run(*compiler, "-typecheck", "-I", modules, ROOT / "scripts/fixtures/component_results.swift")
    with tempfile.TemporaryDirectory(prefix="colorkit-examples-") as temporary:
        scratch = Path(temporary)
        files = []
        runtime_files = []
        runtime_calls = []
        replay_runtime = None
        for index, (path, name, line, code) in enumerate(sources):
            source = scratch / f"example_{index}.swift"
            source.write_text(example_source(path, index, line, code))
            files.append(source)
            checks = ""
            if path.suffix == ".swift":
                checks = symbol_check(path, name)
                if path == ROOT / "Sources/ColorKit/ColorKit.swift" and name in INTRODUCTORY_CHECKS:
                    checks = INTRODUCTORY_CHECKS[name]
            elif path.name in ("Usage.md", "Usage.es-ES.md"):
                checks = README_CHECKS.get(name, "")
            elif path.parent == ROOT / "docs/recipes":
                checks = RECIPE_CHECKS.get(name, "")
            elif name == "global-theme-lookup":
                checks = """
let manager = ThemeManager.shared
guard let light = manager.availableThemes.first(where: { $0.name == "Default Light" }),
      let dark = manager.availableThemes.first(where: { $0.name == "Default Dark" }) else {
    failExample("Expected the manager's registered default themes")
}
checkExample(colors.saved == light.text.base, "Stored global lookup retains its selected theme")
checkExample(colors.fresh == dark.text.base, "A fresh global lookup reads the new selection")
checkExample(colors.saved != colors.fresh, "Exercise distinct theme colors")
"""
            elif path.name == "Accessibility-article.md" and name == "palette-replay":
                checks = PALETTE_REPLAY_CHECKS
            if checks:
                runtime = scratch / f"runtime_{index}.swift"
                runtime.write_text(example_source(path, index, line, code, checks))
                runtime_files.append(runtime)
                if path.name == "Accessibility-article.md" and name == "palette-replay":
                    replay_runtime = (runtime, f"example_{index}()")
                runtime_calls.append(f'print("Checking {path.name}: {name}"); example_{index}()')
        # Keep each snippet in its own file but avoid one frontend invocation per file.
        batch_compiler = [*compiler, "-whole-module-optimization"]
        run(*batch_compiler, "-typecheck", "-I", modules, *files)
        print(f"Compiled {len(files)} public examples (including both README languages).", flush=True)
        entry = scratch / "run_examples.swift"
        entry.write_text(
            "import Darwin\n"
            "func failExample(_ message: String) -> Never {\n"
            '    print("Documentation behavior failed: \\(message)"); exit(1)\n}\n'
            "func checkExample(_ condition: Bool, _ message: String) {\n"
            "    if !condition { failExample(message) }\n}\n"
            "@main struct RunExamples {\n    @MainActor static func main() {\n"
            + "\n".join(runtime_calls) + "\n    }\n}\n"
        )
        executable = scratch / "check-example-results"
        # Xcode's package object can carry coverage instrumentation. Link its runtime
        # explicitly and keep the standalone executable's profile in the scratch directory.
        run(*batch_compiler, "-profile-generate", "-parse-as-library", "-I", modules, *runtime_files, entry,
            modules / "ColorKit.o", "-o", executable)
        run("env", f"LLVM_PROFILE_FILE={scratch / 'examples.profraw'}", executable)
        print(f"Verified results of {len(runtime_files)} actual public examples.", flush=True)
        # Run the actual published replay example twice, in independent processes.
        replay_source, replay_call = replay_runtime
        entry.write_text(entry.read_text().replace("\n".join(runtime_calls), replay_call))
        run(*compiler, "-profile-generate", "-parse-as-library", "-I", modules,
            replay_source, entry, modules / "ColorKit.o", "-o", executable)
        command = ["env", f"LLVM_PROFILE_FILE={scratch / 'replay.profraw'}", str(executable)]
        first = subprocess.check_output(command, text=True)
        second = subprocess.check_output(command, text=True)
        if first != second:
            raise ValueError("Palette replay differs across process launches")
        print("Verified palette replay across two process launches.", flush=True)
        emitter = scratch / "emit-theme"
        run(*compiler, "-parse-as-library",
            ROOT / "Sources/ColorKit/PreviewCatalog/ThemeCodeGenerator.swift",
            ROOT / "Sources/ColorKit/Utilities/ResolvedSRGBA.swift",
            ROOT / "Sources/ColorKit/Utilities/ColorComponentConversionResults.swift",
            ROOT / "scripts/fixtures/emit_theme.swift", "-o", emitter)
        for fixture in ("named", "fixed"):
            generated = scratch / f"theme_{fixture}.swift"
            generated.write_text(subprocess.check_output([str(emitter), fixture], text=True))
            run(*compiler, "-typecheck", generated)
        print("Compiled actual theme-generator output for named, translucent, P3, and grayscale colors.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--derived-data", type=Path, default=ROOT / ".build/xcode")
    args = parser.parse_args()
    try:
        check(args.derived_data.resolve())
    except (ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Documentation check failed: {error}\n")

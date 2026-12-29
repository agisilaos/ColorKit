"""Regression coverage for the Markdown coverage boundary."""

import importlib.util
from pathlib import Path
import tempfile
import unittest


SPEC = importlib.util.spec_from_file_location(
    "check_documentation", Path(__file__).resolve().parents[1] / "check_documentation.py"
)
DOCS = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(DOCS)


class DocumentationContract(unittest.TestCase):
    def extract(self, text, expected=frozenset({"sample"}), suffix=".md"):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / ("example" + suffix)
            path.write_text(text)
            return DOCS.extract_examples(path, expected)

    def test_extracts_actual_code_and_original_line_number(self):
        self.assertEqual(self.extract("Title\n<!-- swift-example: sample -->\n```swift\nlet color = Color.red\n```"),
                         {"sample": (4, "let color = Color.red")})

    def test_swift_documentation_keeps_code_and_source_lines(self):
        text = ("import SwiftUI\n"
                "/// <!-- swift-example: sample -->\n"
                "/// ```swift\n"
                "/// let color = Color.red\n"
                "/// // Keep this comment.\n"
                "/// ```\n"
                "let implementation = 1\n")
        self.assertEqual(self.extract(text, suffix=".swift"),
                         {"sample": (4, "let color = Color.red\n// Keep this comment.")})
        with self.assertRaises(ValueError):
            self.extract(text.replace("/// <!-- swift-example: sample -->", "// <!-- swift-example: sample -->"),
                         suffix=".swift")
        with self.assertRaises(ValueError):
            self.extract(text.replace("/// ```\n", ""), suffix=".swift")

    def test_introduction_has_compiler_and_behavior_coverage(self):
        relative = "Sources/ColorKit/ColorKit.swift"
        self.assertEqual(set(DOCS.INTRODUCTORY_CHECKS), {"introductory-contrast", "introductory-components"})
        self.assertEqual(DOCS.EXAMPLES[relative], set(DOCS.INTRODUCTORY_CHECKS) | {"inspector-palette", "inspector-theme"})
        DOCS.extract_examples(DOCS.ROOT / relative, DOCS.EXAMPLES[relative])

    def test_symbol_checks_use_the_published_example_and_preserve_compile_only_cases(self):
        path = DOCS.ROOT / "Sources/ColorKit/ColorSpaces/Color+Blending.swift"
        check = DOCS.symbol_check(path, "multiply")
        self.assertIn("darkened.hexValue()", check)
        self.assertIn("Color+Blending.swift / multiply", check)
        manager = DOCS.ROOT / "Sources/ColorKit/Theme/ThemeManager.swift"
        self.assertEqual(DOCS.symbol_check(manager, "register-theme"), "")
        self.assertEqual(DOCS.symbol_check(DOCS.ROOT / "README.md", "multiply"), "")

    def test_missing_duplicate_unknown_empty_and_unclosed_examples_fail(self):
        valid = "<!-- swift-example: sample -->\n```swift\nlet value = 1\n```\n"
        for text in ("", valid + valid, valid.replace("sample", "unknown"),
                     valid.replace("let value = 1", ""), valid.removesuffix("```\n"),
                     valid.replace("```swift", "```text")):
            with self.subTest(text=text), self.assertRaises(ValueError):
                self.extract(text)

    def test_behavior_checks_are_required_in_both_usage_guide_inventories(self):
        self.assertEqual(set(DOCS.README_CHECKS), {"hsl", "cmyk", "lab", "component-results", "enhancement", "blend-result"})
        for path in ("docs/Usage.md", "docs/Usage.es-ES.md"):
            self.assertLessEqual(DOCS.README_CHECKS.keys(), DOCS.EXAMPLES[path])

    def test_unavailable_recipe_is_checked_in_both_languages(self):
        snippets = []
        for filename in ("unavailable-results.md", "unavailable-results.es-ES.md"):
            relative = "docs/recipes/" + filename
            self.assertEqual(DOCS.EXAMPLES[relative], set(DOCS.RECIPE_CHECKS))
            examples = DOCS.extract_examples(DOCS.ROOT / relative, DOCS.EXAMPLES[relative])
            snippets.append(examples["unavailable-results"][1])
        # Developer-facing code is intentionally identical; prose owns translation.
        self.assertEqual(*snippets)

    def test_quick_starts_and_relocated_examples_remain_required(self):
        for path in ("README.md", "README.es-ES.md"):
            self.assertEqual(DOCS.EXAMPLES[path], {"contrast", "catalog"})
        for path in ("docs/Usage.md", "docs/Usage.es-ES.md"):
            self.assertEqual(DOCS.EXAMPLES[path], DOCS.README_EXAMPLES)
        for path, expected in DOCS.EXAMPLES.items():
            DOCS.extract_examples(DOCS.ROOT / path, expected)

    def test_runtime_checks_follow_the_unmodified_published_code(self):
        code = "let cmyk = Color.red.cmykComponents()"
        source = DOCS.example_source(Path('a"b.md'), 3, 12, code, DOCS.README_CHECKS["cmyk"])
        self.assertIn('import ColorKit\n@MainActor func example_3()', source)
        self.assertIn('#sourceLocation(file: "a\\"b.md", line: 12)\n' + code, source)
        self.assertIn(code + "\n#sourceLocation()\n" + DOCS.README_CHECKS["cmyk"], source)


if __name__ == "__main__":
    unittest.main()

import fenv_h
import SwiftUI
import XCTest

@testable import ColorKit

final class ColorDifferenceDescriptionTests: XCTestCase {
    func testDescriptionMatchesFoundationForComparedColors() {
        for index in 0..<128 {
            let color = Color(
                .sRGB,
                red: Double(index) / 127,
                green: Double(index * 31 % 128) / 127,
                blue: Double(index * 59 % 128) / 127
            )
            guard case let .available(difference) = color.comparisonResult(with: Color(white: 1)) else {
                return XCTFail("Expected an opaque sRGB comparison")
            }
            check(difference)
        }
    }

    func testEveryNumberDistinguishesSignedZero() {
        for index in 0..<8 {
            check(sample())
            check(sample(negativeZeroAt: index))
        }
    }

    func testMetricAndOrderedLevelsDistinguishOtherwiseIdenticalResults() {
        let levels = WCAGContrastLevel.allCases
        let prefixes = (0...levels.count).map { Array(levels.prefix($0)) }
        for list in prefixes + [[.AA, .AAA], [.AAA, .AA], [.AA, .AA], Array(repeating: .AAA, count: 40)] {
            check(sample(levels: list))
            check(sample(metric: .legacyRGBDistance, levels: list))
        }
        check(sample(levels: [.AA, .AAA]))
        check(sample(levels: [.AAA, .AA]))
    }

    func testRoundingBoundariesAndExceptionalValues() {
        for tie in [0.005, 0.125, 1.005, 2.675, 9.995, 99.995, 999.995] {
            for value in [tie.nextDown, tie, tie.nextUp] {
                check(sample(value))
                check(sample(-value))
            }
        }
        for value: Double in [.leastNonzeroMagnitude, .greatestFiniteMagnitude, .infinity, -.infinity, .nan] {
            check(sample(value))
        }
    }

    func testChangingRoundingModeAfterCacheHit() {
        let original = fegetround()
        defer { fesetround(original) }
        let value = sample(0.125)
        for mode: Int32 in [FE_TONEAREST, FE_UPWARD, FE_DOWNWARD, FE_TOWARDZERO, FE_TONEAREST] {
            XCTAssertEqual(fesetround(mode), 0)
            check(value)
        }
    }

    func testConcurrentReadsOfDifferentValues() {
        let values = [sample(0.125), sample(-0.0), sample(0.45, metric: .legacyRGBDistance, levels: [.AALarge])]
        let expected = values.map { $0.foundationDescription }
        DispatchQueue.concurrentPerform(iterations: 512) { index in
            let slot = index % values.count
            XCTAssertEqual(values[slot].description, expected[slot])
        }
    }

    private func check(_ value: ColorDifference, file: StaticString = #filePath, line: UInt = #line) {
        let expected = value.foundationDescription
        for _ in 0..<2 {
            XCTAssertTrue(value.description.utf8.elementsEqual(expected.utf8), file: file, line: line)
        }
    }

    private func sample(
        _ number: Double = 0,
        negativeZeroAt index: Int? = nil,
        metric: PerceptualDifferenceMetric = .ciede2000,
        levels: [WCAGContrastLevel] = []
    ) -> ColorDifference {
        var values = Array(repeating: number, count: 8)
        if let index { values[index] = -0.0 }
        return ColorDifference(
            rgbDifference: (values[0], values[1], values[2]),
            hslDifference: (values[3], values[4], values[5]),
            perceptualDifference: values[6],
            perceptualDifferenceMetric: metric,
            contrastRatio: values[7],
            wcagComplianceLevels: levels
        )
    }
}

// Keep the original format and labels independent of the optimized writer.
private extension ColorDifference {
    var foundationDescription: String {
        String(
            format: """
            RGB Difference:
            - Red: %.2f
            - Green: %.2f
            - Blue: %.2f

            HSL Difference:
            - Hue: %.2f°
            - Saturation: %.2f%%
            - Lightness: %.2f%%

            %@: %.2f
            Contrast Ratio: %.2f:1
            WCAG Compliance: %@
            """,
            rgbDifference.red,
            rgbDifference.green,
            rgbDifference.blue,
            hslDifference.hue,
            hslDifference.saturation,
            hslDifference.lightness,
            perceptualDifferenceMetric == .ciede2000 ? "CIEDE2000 Difference (ΔE00)" : "Legacy RGB Distance",
            perceptualDifference,
            contrastRatio,
            wcagComplianceLevels.map { $0.rawValue }.joined(separator: ", ")
        )
    }
}

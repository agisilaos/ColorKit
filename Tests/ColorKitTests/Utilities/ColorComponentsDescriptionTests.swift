import fenv_h
import SwiftUI
import XCTest

@testable import ColorKit

final class ColorComponentsDescriptionTests: XCTestCase {
    func testDescriptionMatchesFoundationForConvertedColors() {
        for index in 0..<128 {
            let color = Color(
                .sRGB,
                red: Double(index) / 127,
                green: Double(index * 31 % 128) / 127,
                blue: Double(index * 59 % 128) / 127,
                opacity: Double(index % 11) / 10
            )
            checkDescription(color.colorSpaceComponents())
        }
    }

    func testRoundingBoundariesAndExceptionalValues() {
        for value in [0.005, 0.125, 1.005, 2.675, 9.995, 99.995, 999.995] {
            for nearby in [value.nextDown, value, value.nextUp] {
                checkDescription(components(repeating: nearby))
                checkDescription(components(repeating: -nearby))
            }
        }
        for value: Double in [0, -0.0, .leastNonzeroMagnitude, .greatestFiniteMagnitude, .infinity, -.infinity, .nan] {
            checkDescription(components(repeating: value))
        }
    }

    func testAllDigitGroupsWithVaryingWidthsAndSigns() {
        for whole in 0..<1_000 {
            let value = Double(whole) + Double(whole % 100) / 100
            checkDescription(ColorComponents(
                rgb: (0.25, 0.5, 0.75, 1),
                hsl: (0.2, 0.4, 0.6),
                hsb: (0.1, 0.3, 0.5),
                cmyk: (0.7, 0.5, 0.3, 0.1),
                lab: (value, -value, 0.125),
                xyz: (-value, value, -value)
            ))
        }
    }

    func testLongFinalFieldFallsBackWithoutTruncation() {
        checkDescription(ColorComponents(
            rgb: (0, 0, 0, 1),
            hsl: (0, 0, 0),
            hsb: (0, 0, 0),
            cmyk: (0, 0, 0, 1),
            lab: (0, 0, 0),
            xyz: (0, 0, -.greatestFiniteMagnitude)
        ))
    }

    func testEveryFieldDistinguishesSignedZero() {
        let zeros = components(repeating: 0)
        for index in 0..<20 {
            checkDescription(zeros)
            checkDescription(components(repeating: 0, negativeZeroAt: index))
        }
    }

    func testDescriptionRespectsCurrentRoundingModeAfterCacheHit() {
        let original = fegetround()
        defer { fesetround(original) }
        let value = components(repeating: 0.125)
        for mode: Int32 in [FE_TONEAREST, FE_UPWARD, FE_DOWNWARD, FE_TOWARDZERO, FE_TONEAREST] {
            XCTAssertEqual(fesetround(mode), 0)
            checkDescription(value)
        }
    }

    func testConcurrentReadsOfDifferentValues() {
        let values = [components(repeating: 0.125), components(repeating: -0.0), components(repeating: 0.45)]
        let expected = values.map { $0.foundationDescription }
        DispatchQueue.concurrentPerform(iterations: 256) { index in
            let slot = index % values.count
            XCTAssertEqual(values[slot].description, expected[slot])
        }
    }

    private func checkDescription(_ value: ColorComponents, file: StaticString = #filePath, line: UInt = #line) {
        let expected = value.foundationDescription
        for _ in 0..<2 {
            XCTAssertTrue(value.description.utf8.elementsEqual(expected.utf8), file: file, line: line)
        }
    }

    private func components(repeating value: Double, negativeZeroAt index: Int? = nil) -> ColorComponents {
        var v = Array(repeating: value, count: 20)
        if let index { v[index] = -0.0 }
        return ColorComponents(
            rgb: (v[0], v[1], v[2], v[3]),
            hsl: (v[4], v[5], v[6]),
            hsb: (v[7], v[8], v[9]),
            cmyk: (v[10], v[11], v[12], v[13]),
            lab: (v[14], v[15], v[16]),
            xyz: (v[17], v[18], v[19])
        )
    }
}

// Preserve the original format as an independent reference, including spacing and units.
private extension ColorComponents {
    var foundationDescription: String {
        """
        RGB:
        - Red: \(String(format: "%.2f", rgb.red * 255)) (\(String(format: "%.2f", rgb.red)))
        - Green: \(String(format: "%.2f", rgb.green * 255)) (\(String(format: "%.2f", rgb.green)))
        - Blue: \(String(format: "%.2f", rgb.blue * 255)) (\(String(format: "%.2f", rgb.blue)))
        - Alpha: \(String(format: "%.2f", rgb.alpha))

        HSL:
        - Hue: \(String(format: "%.2f", hsl.hue * 360))°
        - Saturation: \(String(format: "%.2f", hsl.saturation * 100))%
        - Lightness: \(String(format: "%.2f", hsl.lightness * 100))%

        HSB:
        - Hue: \(String(format: "%.2f", hsb.hue * 360))°
        - Saturation: \(String(format: "%.2f", hsb.saturation * 100))%
        - Brightness: \(String(format: "%.2f", hsb.brightness * 100))%

        CMYK:
        - Cyan: \(String(format: "%.2f", cmyk.cyan * 100))%
        - Magenta: \(String(format: "%.2f", cmyk.magenta * 100))%
        - Yellow: \(String(format: "%.2f", cmyk.yellow * 100))%
        - Key: \(String(format: "%.2f", cmyk.key * 100))%

        LAB:
        - L: \(String(format: "%.2f", lab.l))
        - a: \(String(format: "%.2f", lab.a))
        - b: \(String(format: "%.2f", lab.b))

        XYZ:
        - X: \(String(format: "%.2f", xyz.x))
        - Y: \(String(format: "%.2f", xyz.y))
        - Z: \(String(format: "%.2f", xyz.z))
        """
    }
}

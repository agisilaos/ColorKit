import SwiftUI
import XCTest

@testable import ColorKit

final class CorePathParityTests: XCTestCase {
    func testEveryHexByteSurvivesBothOutputPaths() throws {
        for byte in 0...255 {
            let pair = String(format: "%02X", byte)
            let literal = "#" + String(repeating: pair, count: 4)
            let color = try XCTUnwrap(Color(hex: literal))
            let channels = try XCTUnwrap(color.hexComponents())
            XCTAssertEqual([channels.red, channels.green, channels.blue, channels.alpha], Array(repeating: pair, count: 4))
            XCTAssertEqual(color.hexValue(), literal)
        }
    }

    func testHexParserPreservesTrimmingAndEmbeddedHashes() {
        for text in ["#ab#cDEF", "\u{2003}ABCDEF\u{2028}", "  #aBcDeF\t"] {
            XCTAssertEqual(Color(hex: text)?.hexValue(), "#ABCDEFFF")
        }
        XCTAssertNil(Color(hex: "#abc def"))
        XCTAssertNil(Color(hex: "ab＃cdef"))
    }

    func testLinearizationAcrossTransferThreshold() {
        let edge = 0.04045
        for channel in [0.039, 0.03928, edge.nextDown, edge, edge.nextUp, 0.041] {
            let expected = channel <= edge ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
            let linear = SRGBColorConversion.linearRGB((channel, channel, channel))
            XCTAssertEqual(linear.red, expected)
            XCTAssertEqual(linear.green, expected)
            XCTAssertEqual(linear.blue, expected)
        }
    }

    func testLevelListsAtBothSidesOfEveryBoundary() {
        let levels = WCAGContrastLevel.allCases
        let edges = levels.flatMap { [$0.minimumRatio.nextDown, $0.minimumRatio, $0.minimumRatio.nextUp] }
        for ratio in edges + [.nan, -.infinity, .infinity] {
            XCTAssertEqual(WCAGContrastLevel.passing(at: ratio), levels.filter { ratio >= $0.minimumRatio })
        }
    }

    func testRepeatedInputStillRequiresTwoComparableColors() {
        let translucent = Color(.sRGB, red: 0.1, green: 0.2, blue: 0.4, opacity: 0.4)
        guard case let .unavailable(issues) = translucent.comparisonResult(with: translucent) else {
            return XCTFail("Translucent inputs are unavailable")
        }
        XCTAssertEqual(issues.firstColor, [.translucent])
        XCTAssertEqual(issues.secondColor, [.translucent])
        let color = Color(white: 0.7)
        guard case let .available(result) = color.comparisonResult(with: color) else {
            return XCTFail("Expected comparable inputs")
        }
        XCTAssertEqual(result.contrastRatio, 1)
        XCTAssertEqual(result.perceptualDifference, 0)
        XCTAssertTrue(result.wcagComplianceLevels.isEmpty)
    }

    func testNeutralDistanceUsesOnlyLightness() {
        let a = LABColor(lightness: 35, a: 0, b: -0.0)
        let b = LABColor(lightness: 55, a: -0.0, b: 0)
        let expected = 20 / (1 + 0.015 * 25 / sqrt(45.0))
        XCTAssertEqual(CIEDE2000.difference(between: a, and: b), expected, accuracy: 1e-12)
        XCTAssertEqual(CIEDE2000.difference(between: b, and: a), expected, accuracy: 1e-12)
    }

    func testExactOperationTokensAndNegativeZero() {
        let cache = ColorCache()
        let a = Color(white: 0.2)
        let b = Color(white: 0.8)
        let token = "a|é\u{0}b"
        let alternate = "a|e\u{301}\u{0}b"
        cache.cacheBlendedColor(color1: a, with: b, blendMode: token, result: a)
        XCTAssertNotNil(cache.getCachedBlendedColor(color1: a, with: b, blendMode: token))
        XCTAssertNil(cache.getCachedBlendedColor(color1: a, with: b, blendMode: alternate))
        cache.cacheInterpolatedColor(color1: a, with: b, amount: -0.0, colorSpace: token, result: b)
        XCTAssertNotNil(cache.getCachedInterpolatedColor(color1: a, with: b, amount: -0.0, colorSpace: token))
        XCTAssertNil(cache.getCachedInterpolatedColor(color1: a, with: b, amount: 0.0, colorSpace: token))
        XCTAssertNil(cache.getCachedInterpolatedColor(color1: a, with: b, amount: -0.0, colorSpace: alternate))
    }
}

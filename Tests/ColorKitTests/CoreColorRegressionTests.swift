@testable import ColorKit
import SwiftUI
import Testing

struct CoreColorRegressionTests {
    @Test
    func negativeHarmonyTurnsWrap() {
        let red = Color(.sRGB, red: 1, green: 0, blue: 0)
        let violet = Color(hue: 0.75, saturation: 1, lightness: 0.5).hexValue()
        #expect(red.tetradicGradient(steps: 2, angle: -0.25, in: .rgb)[1].hexValue() == violet)
        #expect(red.analogousGradient(steps: 2, angle: -0.5, in: .rgb)[1].hexValue() == violet)
        #expect(red.splitComplementaryGradient(steps: 2, angle: -0.75, in: .rgb)[2].hexValue() == violet)
    }

    @Test
    func blendOverflowFallsBackToBase() throws {
        let huge = try fixedTestColor(space: CGColorSpace.extendedSRGB, components: [1e200, 0, 0, 1])
        let result = huge.blended(with: huge, mode: .multiply, amount: 0.5)
        #expect(result == huge)
        let white = Color(.sRGB, red: 1, green: 1, blue: 1)
        let finite = huge.blended(with: white, mode: .multiply, amount: 0.5)
        #expect(finite.cgColor?.components?.first == 1e200)
    }

    @Test
    func transparentInputsPreserveBudgetDiagnostics() {
        let color = Color(.sRGB, red: 0, green: 0, blue: 0, opacity: 0.95)
        let results = color.suggestAccessibleVariantResults(with: .white, count: 5)
        #expect(results.count == 1)
        #expect(results.first?.status == .unavailable)
        #expect(results.first?.perceptualDistance == nil)
        #expect((results.first?.contrastRatio ?? 0) > 7)
    }

    @Test
    func publicCacheTokensRemainCompatible() {
        let modes: [ColorBlendMode] = [
            .normal, .multiply, .screen, .overlay, .darken, .lighten,
            .colorDodge, .colorBurn, .hardLight, .softLight, .difference, .exclusion
        ]
        for mode in modes {
            #expect(mode.cacheToken == String(describing: mode))
        }
        for space in GradientColorSpace.allCases {
            #expect(space.cacheToken == String(describing: space))
        }
    }

    @Test
    func hexParsingAndByteOrdering() {
        #expect(Color(hex: "\n 0#0#fFa0  ")?.hexValue() == "#00FFA0FF")
        #expect(Color(hex: "12345678")?.hexValue() == "#12345678")
        for invalid in ["+12345", "123456789", "1234567", "1234é0", "00 0000", "0x0000", "abcd\u{0}f"] {
            #expect(Color(hex: invalid) == nil)
        }
        for byte in 0...255 {
            let channel = String(format: "%02X", byte)
            let hex = "#\(channel)F012\(channel)"
            let color = Color(hex: hex)
            #expect(color?.hexValue() == hex)
            #expect(color?.hexComponents()?.alpha == channel)
            #expect(color?.componentConversionResults().hex == .success(hex))
        }
    }
}

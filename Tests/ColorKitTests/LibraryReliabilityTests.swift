@testable import ColorKit
import SwiftUI
import Testing

@MainActor
struct LibraryReliabilityTests {
    @Test
    func gradientSourceRetainsCustomPointsAndSupportsIOS14() throws {
        let source = try #require(GradientCodeGenerator.source(
            colors: [.black, .white],
            type: .linear,
            startPoint: UnitPoint(x: 0.125, y: 0.75),
            endPoint: .trailing
        ))
        #expect(source.contains("UnitPoint(x: 0.125, y: 0.75)"))
        #expect(source.contains("gradient: Gradient(colors:"))
    }

    @Test
    func invalidGradientCoordinatesDoNotProduceBogusSource() {
        let source = GradientCodeGenerator.source(
            colors: [.black, .white],
            type: .linear,
            startPoint: UnitPoint(x: .infinity, y: 0),
            endPoint: .bottom
        )
        #expect(source == nil)
    }

    @Test
    func inspectorSuppressesNonfiniteChannels() {
        let input = Color(.sRGB, red: 0.5, green: 0.2, blue: 0.75)
        let background = Color(.sRGB, red: .nan, green: 0, blue: 0)
        let result = ColorInspectorPresentation(color: input, backgroundColor: background, showContrastInfo: true)
        #expect(result.contrast == .unavailable)
    }

    @Test
    func timerIgnoresNonpositiveIntervals() async throws {
        let monitor = AnimationPerformanceMonitor(now: { Date(timeIntervalSince1970: 1) })
        monitor.start { true }
        defer { monitor.stop() }
        let session = try #require(monitor.sessionID)
        await monitor.enqueueTick(for: session, isAnimating: { true }).value
        #expect(monitor.fps == 0)
    }

    @Test
    func largeTextThresholdAccountsForWeight() {
        #expect(AccessibilityLabPreview.levels(fontSize: 13, bold: true) == [.AA, .AAA])
        #expect(AccessibilityLabPreview.levels(fontSize: 14, bold: true) == [.AALarge, .AAALarge])
        #expect(AccessibilityLabPreview.levels(fontSize: 17, bold: false) == [.AA, .AAA])
        #expect(AccessibilityLabPreview.levels(fontSize: 18, bold: false) == [.AALarge, .AAALarge])
    }

    @Test
    func enhancementUsesTheDisplayedTextThreshold() {
        let gray = Color(.sRGB, red: 0.5, green: 0.5, blue: 0.5)
        let white = Color(.sRGB, red: 1, green: 1, blue: 1)
        let target = AccessibilityLabPreview.effectiveTarget(.AA, fontSize: 14, bold: true)
        let result = gray.enhancementResult(with: white, targetLevel: target, strategy: .preserveHue)
        #expect(result.color == gray)
        #expect(target == .AALarge)
        #expect(AccessibilityLabPreview.effectiveTarget(.AAA, fontSize: 14, bold: true) == .AAALarge)
        #expect(AccessibilityLabPreview.effectiveTarget(.AAA, fontSize: 14, bold: false) == .AAA)
        #expect(AccessibilityLabPreview.effectiveTarget(.AA, fontSize: 18, bold: false) == .AALarge)
    }

    @Test
    func complianceUsesTheSameRatioAsSuggestions() {
        for color in [Color.black, Color.white.opacity(0.4), Color(.displayP3, red: 1, green: 0, blue: 0)] {
            let ratio = color.wcagContrastRatio(with: .white)
            let result = color.wcagCompliance(with: .white)
            #expect(result.contrastRatio == ratio)
            for level in WCAGContrastLevel.allCases {
                #expect(result.passes.contains(level) == (ratio >= level.minimumRatio))
            }
        }
    }
}

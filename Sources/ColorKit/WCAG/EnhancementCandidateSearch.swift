import SwiftUI

/// The shared, bounded candidate paths. The acceptance rule belongs to the caller:
/// legacy enhancement stops on its contrast threshold; budgeted enhancement examines
/// eligible candidates until the first pass, or the full path for minimum change.
struct EnhancementCandidateSearch {
    let configuration: AccessibilityEnhancer.Configuration

    func candidate(
        for color: Color,
        against backgroundColor: Color,
        accepting isAccepted: (Color) -> Bool
    ) -> Color {
        switch configuration.strategy {
        case .preserveHue:
            return enhancePreservingHue(color, against: backgroundColor, accepting: isAccepted)
        case .preserveSaturation:
            return enhancePreservingSaturation(color, against: backgroundColor, accepting: isAccepted)
        case .preserveLightness:
            return enhancePreservingLightness(color, against: backgroundColor, accepting: isAccepted)
        case .minimumChange:
            return enhanceWithMinimumChange(color, against: backgroundColor, accepting: isAccepted)
        }
    }

    private static let hslStepLimit = 20

    private func rotate(_ hue: CGFloat) -> CGFloat {
        fmod(hue + 0.02, 1.0)
    }

    private func nextLightness(_ value: CGFloat, darker: Bool) -> CGFloat {
        darker ? max(0, value - 0.05) : min(1, value + 0.05)
    }

    private func enhancePreservingHue(
        _ color: Color,
        components: ColorCache.HSL? = nil,
        against backgroundColor: Color,
        accepting isAccepted: (Color) -> Bool
    ) -> Color {
        guard let hsl = components ?? color.hslComponents() else { return color }

        // Start with the original color's HSL values
        let hue = hsl.hue
        var saturation = hsl.saturation
        var lightness = hsl.lightness

        // Determine if we need to make the color lighter or darker
        let needDarker = backgroundColor.needsDarkerForeground
        let endpoint: CGFloat = needDarker ? 0 : 1

        // If we prefer the opposite of what's needed, adjust saturation more
        let adjustLightness = needDarker == configuration.preferDarker

        // Adjust lightness and saturation in small steps

        for _ in 0..<Self.hslStepLimit {
            if adjustLightness {
                // Adjust lightness
                lightness = nextLightness(lightness, darker: needDarker)
            } else {
                // Adjust saturation
                saturation = min(1, saturation + 0.05)
            }

            // Create the adjusted color
            let currentColor = Color(hue: hue, saturation: saturation, lightness: lightness)

            // Check if it meets the contrast requirements
            if isAccepted(currentColor) {
                return currentColor
            }
            // Later hue and saturation changes cannot change this endpoint.
            if lightness == endpoint { break }

            // If we've adjusted saturation a lot and still not meeting requirements, adjust lightness too
            if saturation > 0.9 && !adjustLightness {
                lightness = nextLightness(lightness, darker: needDarker)
            }
        }

        // If we couldn't find a suitable color, fall back to black or white
        return needDarker ? Color.black : Color.white
    }

    private func enhancePreservingSaturation(
        _ color: Color,
        against backgroundColor: Color,
        accepting isAccepted: (Color) -> Bool
    ) -> Color {
        guard let hsl = color.hslComponents() else { return color }

        // Start with the original color's HSL values
        var hue = hsl.hue
        let saturation = hsl.saturation
        var lightness = hsl.lightness

        // Determine if we need to make the color lighter or darker
        let needDarker = backgroundColor.needsDarkerForeground
        let endpoint: CGFloat = needDarker ? 0 : 1

        // Adjust hue and lightness in small steps

        for _ in 0..<Self.hslStepLimit {
            // Adjust lightness
            lightness = nextLightness(lightness, darker: needDarker)

            // Adjust hue slightly
            hue = rotate(hue)

            // Create the adjusted color
            let currentColor = Color(hue: hue, saturation: saturation, lightness: lightness)

            // Check if it meets the contrast requirements
            if isAccepted(currentColor) {
                return currentColor
            }
            // Later hue and saturation changes cannot change this endpoint.
            if lightness == endpoint { break }
        }

        // If we couldn't find a suitable color, fall back to black or white
        return needDarker ? Color.black : Color.white
    }

    private func enhancePreservingLightness(
        _ color: Color,
        against backgroundColor: Color,
        accepting isAccepted: (Color) -> Bool
    ) -> Color {
        guard let hsl = color.hslComponents() else { return color }

        // Start with the original color's HSL values
        var hue = hsl.hue
        var saturation = hsl.saturation
        let lightness = hsl.lightness

        // Adjust hue and saturation in small steps

        for _ in 0..<Self.hslStepLimit {
            // Adjust saturation
            saturation = min(1, saturation + 0.05)

            // Adjust hue slightly
            hue = rotate(hue)

            // Create the adjusted color
            let currentColor = Color(hue: hue, saturation: saturation, lightness: lightness)

            // Check if it meets the contrast requirements
            if isAccepted(currentColor) {
                return currentColor
            }
        }

        // If we couldn't find a suitable color with preserved lightness,
        // we need to adjust lightness as a last resort
        return enhancePreservingHue(color, components: hsl, against: backgroundColor, accepting: isAccepted)
    }

    private func enhanceWithMinimumChange(
        _ color: Color,
        against backgroundColor: Color,
        accepting isAccepted: (Color) -> Bool
    ) -> Color {
        guard let lab = color.labComponents() else { return color }

        // Start with the original color's LAB values
        let originalL = lab.L
        let originalA = lab.a
        let originalB = lab.b

        // Determine if we need to make the color lighter or darker
        let needDarker = backgroundColor.needsDarkerForeground

        // Adjust LAB values in small steps
        for offset in Self.offsets {
            let newL = needDarker
                ? max(0, originalL - offset.lightness)
                : min(100, originalL + offset.lightness)
            let newA = originalA + offset.a
            let newB = originalB + offset.b

            let currentColor = Color(L: newL, a: newA, b: newB)

            // Check if it meets the contrast requirements
            if isAccepted(currentColor) {
                return currentColor
            }
        }

        // If we couldn't find a suitable color with minimum change,
        // fall back to a more aggressive strategy
        return enhancePreservingHue(color, against: backgroundColor, accepting: isAccepted)
    }

    private static let offsets: [(lightness: CGFloat, a: CGFloat, b: CGFloat)] = (0..<30).map { step in
        let angle = Double(step) * 0.2
        let shift = CGFloat(step) * (step > 10 ? 4 : 2)
        return (shift, CGFloat(sin(angle) * 2), CGFloat(cos(angle) * 2))
    }
}

extension Color {
    // Preserve the historical direction heuristic, including injected luminance values.
    var needsDarkerForeground: Bool { wcagRelativeLuminance() > 0.5 }
}

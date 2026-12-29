import SwiftUI

/// The inspector's conversion results for one set of current inputs.
struct ColorInspectorPresentation {
    enum Contrast: Equatable {
        case hidden
        case unavailable
        case available(ratio: Double)

        var ratio: Double? {
            guard case let .available(ratio) = self else { return nil }
            return ratio
        }

        var ratioText: String {
            guard let ratio else { return "Ratio: Unavailable" }
            return "Ratio: \(String(format: "%.2f", ratio))"
        }
    }

    let hexValue: String?
    let rgbValues: (r: Int, g: Int, b: Int)?
    let hslValues: (hue: CGFloat, saturation: CGFloat, lightness: CGFloat)?
    let contrast: Contrast

    init(color: Color, backgroundColor: Color, showContrastInfo: Bool) {
        hexValue = color.hexValue()
        hslValues = color.hslComponents()

        let components = color.cgColor?.components
        if let components, components.count >= 3,
           let red = Int(exactly: (components[0] * 255).rounded(.towardZero)),
           let green = Int(exactly: (components[1] * 255).rounded(.towardZero)),
           let blue = Int(exactly: (components[2] * 255).rounded(.towardZero)) {
            rgbValues = (red, green, blue)
        } else {
            rgbValues = nil
        }

        if !showContrastInfo {
            contrast = .hidden
        } else if let components, components.count >= 3,
                  let backgroundComponents = backgroundColor.cgColor?.components, backgroundComponents.count >= 3 {
            let luminance = Self.luminance(components)
            let backgroundLuminance = Self.luminance(backgroundComponents)
            guard luminance.isFinite, backgroundLuminance.isFinite else {
                contrast = .unavailable
                return
            }
            let lighter = max(luminance, backgroundLuminance)
            let darker = min(luminance, backgroundLuminance)
            let ratio = (lighter + 0.05) / (darker + 0.05)
            contrast = ratio.isFinite && ratio >= 1 ? .available(ratio: ratio) : .unavailable
        } else {
            contrast = .unavailable
        }
    }

    var rgbText: String {
        guard let rgbValues else { return "Unavailable" }
        return "R: \(rgbValues.r), G: \(rgbValues.g), B: \(rgbValues.b)"
    }

    var hslText: String {
        guard let hslValues else { return "Unavailable" }
        return "H: \(Int(hslValues.hue * 360))°, S: \(Int(hslValues.saturation * 100))%, L: \(Int(hslValues.lightness * 100))%"
    }

    private static func luminance(_ components: [CGFloat]) -> Double {
        // Preserve the inspector's legacy transfer function and component interpretation.
        // Preserve the legacy inspector threshold for component-based readings.
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        let red = linear(components[0])
        let green = linear(components[1])
        let blue = linear(components[2])
        return 0.2126 * red + 0.7152 * green + 0.0722 * blue
    }
}

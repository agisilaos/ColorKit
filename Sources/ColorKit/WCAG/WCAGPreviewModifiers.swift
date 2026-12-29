import SwiftUI

/// A view modifier that displays measured WCAG contrast or an unavailable result.
///
/// Uses fixed sRGB inputs and composites a translucent foreground over an opaque
/// background. Dynamic colors and other unsupported pairs display no ratio or badges.
public struct WCAGComplianceModifier: ViewModifier {
    private let foregroundColor: Color
    private let backgroundColor: Color
    private let showDetails: Bool

    public init(foreground: Color, background: Color, showDetails: Bool = true) {
        self.foregroundColor = foreground
        self.backgroundColor = background
        self.showDetails = showDetails
    }

    public func body(content: Content) -> some View {
        let ratio = showDetails ? foregroundColor.contrastResult(with: backgroundColor).ratio : nil

        return VStack(alignment: .leading, spacing: 8) {
            content
                .foregroundColor(foregroundColor)
                .padding()
                .background(backgroundColor)
                .cornerRadius(8)

            if let ratio {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Contrast Ratio: \(String(format: "%.2f", ratio)):1")
                        .font(.subheadline)

                    HStack { ContrastBadgeItems(ratio: ratio) }
                }
                .padding(.horizontal)
            } else if showDetails {
                Text("Contrast unavailable")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
            }
        }
    }
}

struct ContrastBadges: View {
    let ratio: Double

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), alignment: .leading)], alignment: .leading) {
            ContrastBadgeItems(ratio: ratio)
        }
    }
}

private struct ContrastBadgeItems: View {
    let ratio: Double

    var body: some View {
        ForEach(WCAGContrastLevel.allCases) { level in
            let passes = ratio >= level.minimumRatio
            HStack(spacing: 4) {
                Image(systemName: passes ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundColor(passes ? .green : .red)
                Text(level.rawValue)
                    .font(.caption.bold())
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(level.rawValue))
            .accessibilityValue(Text(passes ? "Passes" : "Fails"))
        }
    }
}

/// A deprecated compatibility modifier that leaves content unchanged.
@available(*, deprecated, message: "Transform fixed colors with Color.simulated(for:) instead.")
public struct ColorBlindnessPreviewModifier: ViewModifier {
    /// The cases accepted by the legacy arbitrary-view modifier.
    @available(*, deprecated, message: "Use ColorVisionDeficiency for fixed-color simulation.")
    public enum ColorBlindnessType: String, CaseIterable, Identifiable {
        case normal = "Normal Vision"
        case protanopia = "Protanopia (Red-Blind)"
        case deuteranopia = "Deuteranopia (Green-Blind)"
        case tritanopia = "Tritanopia (Blue-Blind)"
        case achromatopsia = "Achromatopsia (No Color)"

        public var id: String { rawValue }
    }

    /// Creates a no-op compatibility modifier.
    ///
    /// - Parameter type: The legacy simulation selection. It is accepted but not applied.
    @available(*, deprecated, message: "Transform fixed colors with Color.simulated(for:) instead.")
    public init(type: ColorBlindnessType) {
        _ = type
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// The deprecated matrix container used by the legacy preview API.
@available(*, deprecated, message: "Transform fixed colors with Color.simulated(for:) instead.")
public struct ColorEffect: Sendable {
    let matrix: [CGFloat]

    init(matrix: [CGFloat]) {
        precondition(matrix.count == 20, "Color matrix must have 20 elements")
        self.matrix = matrix
    }

    public static let identity = ColorEffect(matrix: [
        1, 0, 0, 0, 0,
        0, 1, 0, 0, 0,
        0, 0, 1, 0, 0,
        0, 0, 0, 1, 0
    ])

    public static let protanopia = ColorEffect(matrix: [
        0.567, 0.433, 0, 0, 0,
        0.558, 0.442, 0, 0, 0,
        0, 0.242, 0.758, 0, 0,
        0, 0, 0, 1, 0
    ])

    public static let deuteranopia = ColorEffect(matrix: [
        0.625, 0.375, 0, 0, 0,
        0.7, 0.3, 0, 0, 0,
        0, 0.3, 0.7, 0, 0,
        0, 0, 0, 1, 0
    ])

    public static let tritanopia = ColorEffect(matrix: [
        0.95, 0.05, 0, 0, 0,
        0, 0.433, 0.567, 0, 0,
        0, 0.475, 0.525, 0, 0,
        0, 0, 0, 1, 0
    ])

    public static let grayscale = ColorEffect(matrix: [
        0.299, 0.587, 0.114, 0, 0,
        0.299, 0.587, 0.114, 0, 0,
        0.299, 0.587, 0.114, 0, 0,
        0, 0, 0, 1, 0
    ])
}

extension View {
    /// Apply WCAG compliance checking to a view
    public func wcagCompliance(foreground: Color, background: Color, showDetails: Bool = true) -> some View {
        self.modifier(WCAGComplianceModifier(foreground: foreground, background: background, showDetails: showDetails))
    }

    /// A deprecated compatibility modifier that leaves this view unchanged.
    ///
    /// - Parameter type: The legacy simulation selection. It is accepted but not applied.
    /// - Returns: This view with a no-op compatibility modifier.
    @available(*, deprecated, message: "Transform fixed colors with Color.simulated(for:) instead.")
    public func colorBlindnessPreview(type: ColorBlindnessPreviewModifier.ColorBlindnessType) -> some View {
        self.modifier(ColorBlindnessPreviewModifier(type: type))
    }
}

import SwiftUI

struct AccessibilityLabSimulationSwatch: View {
    let simulated: Color?

    init(color: Color, deficiency: ColorVisionDeficiency) {
        self.init(simulated: color.simulated(for: deficiency))
    }

    init(simulated: Color?) {
        self.simulated = simulated
    }

    var body: some View {
        if let simulated {
            Rectangle().fill(simulated)
        } else {
            Rectangle()
                .fill(Color.secondary.opacity(0.1))
                .overlay(Image(systemName: "exclamationmark.triangle.fill"))
                .accessibilityLabel("Simulation unavailable for this color")
        }
    }
}

extension ColorVisionDeficiency {
    var previewPresentation: (name: String, description: String) {
        switch self {
        case .protanopia:
            return ("Protanopia", "Full-severity simulation of an absent long-wavelength cone response")
        case .deuteranopia:
            return ("Deuteranopia", "Full-severity simulation of an absent medium-wavelength cone response")
        case .tritanopia:
            return ("Tritanopia", "Full-severity simulation of an absent short-wavelength cone response")
        }
    }
}

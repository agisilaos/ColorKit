import SwiftUI

/// A small client of the result API; the existing color-space preview remains independent.
struct ComponentConversionPreview: View {
    @State private var sample = ComponentConversionSample.black

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Picker("Input color", selection: $sample) {
                ForEach(ComponentConversionSample.allCases) { sample in
                    Text(sample.rawValue).tag(sample)
                }
            }
            .pickerStyle(MenuPickerStyle())
            .padding()

            ComponentConversionInspection(sample: sample)
        }
        .navigationTitle("Component Results")
    }
}

enum ComponentConversionSample: String, CaseIterable, Identifiable {
    case black = "Fixed sRGB black"
    case wideGamut = "Display P3 red"
    case unresolved = "Dynamic primary"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .black: return Color(.sRGB, red: 0, green: 0, blue: 0)
        case .wideGamut: return Color(.displayP3, red: 1, green: 0, blue: 0)
        case .unresolved: return .primary
        }
    }

    var explanation: String {
        switch self {
        case .black:
            return "Zero is a valid component value. Black has zero hue by convention and 100% CMYK black."
        case .wideGamut:
            return "This red is outside sRGB. Extended sRGBA and finite XYZ/LAB remain available; bounded conversions would require clipping."
        case .unresolved:
            return "The swatch follows appearance, but .primary has no fixed components here. Resolve it for an explicit appearance before converting."
        }
    }
}

struct ComponentConversionInspection: View {
    let sample: ComponentConversionSample

    var body: some View {
        // One call supplies every row, including partial failures.
        let rows = ComponentConversionRow.rows(for: sample.color.componentConversionResults())
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                sample.color
                    .frame(height: 44)
                    .overlay(Rectangle().stroke(Color.secondary, lineWidth: 1))
                    .accessibilityHidden(true)
                Text(sample.rawValue).font(.title2).accessibilityAddTraits(.isHeader)
                Text(sample.explanation)
                Text("All values share one fixed, uncomposited sRGBA snapshot. No automatic appearance resolution or gamut clipping. Alpha is retained only in sRGBA and Hex.")
                    .font(.footnote)
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.title).font(.headline)
                        Text(row.isAvailable ? "Available" : "Unavailable").font(.subheadline)
                        Text(row.units).font(.footnote)
                        Text(row.detail).font(.body)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityLabel(Text(row.title))
                    .accessibilityValue(Text("\(row.isAvailable ? "Available" : "Unavailable"). \(row.units). \(row.detail)"))
                    .accessibilityIdentifier("conversion-\(row.title)")
                    Divider()
                }
                Text("Values are rounded for display. XYZ and LAB are coordinates, not percentages. CMYK uses no printer profile. The swatch is not a display-accuracy guarantee.")
                    .font(.footnote)
            }
            .padding()
            .accessibilityElement(children: .contain)
        }
    }
}

#Preview {
    ComponentConversionPreview()
}

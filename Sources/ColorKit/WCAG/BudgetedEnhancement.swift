import SwiftUI

/// Selects only verifiable, in-budget candidates from the existing strategy paths.
struct BudgetedEnhancement {
    struct Selection {
        let result: ColorAccessibilityResult
        let lab: LABColor
    }

    private let backgroundColor: Color
    private let background: StrictWCAGContrast.Background?
    let initial: ColorAccessibilityResult
    private let originalLAB: LABColor?

    init(_ color: Color, against backgroundColor: Color, configuration: AccessibilityEnhancer.Configuration) {
        self.backgroundColor = backgroundColor
        background = StrictWCAGContrast.Background(ResolvedSRGBA.resolve(backgroundColor))
        let original = ResolvedSRGBA.resolve(color)
        let budget = configuration.maxPerceptualDistance
        let comparable = original?.isComparable == true && AccessibilityEnhancer.Configuration.isValidDistanceBudget(budget)
        // A comparable foreground is opaque, so its contrast and LAB conversion
        // can share the same linear channels. Keep compositing for translucent inputs.
        let linear = comparable && background != nil ? original.map { SRGBColorConversion.linearRGB($0.rgb) } : nil
        let ratio: Double?
        if let linear, let background {
            ratio = SRGBColorConversion.contrastRatio(SRGBColorConversion.luminance(linear: linear), background.luminance)
        } else {
            ratio = background?.measure(original)?.ratio
        }
        initial = ColorAccessibilityResult(
            color: color,
            targetLevel: configuration.targetLevel,
            contrastRatio: ratio,
            perceptualDistance: comparable ? 0 : nil,
            maximumPerceptualDistance: budget
        )
        originalLAB = initial.status == .bestEffort && budget > 0 ? linear.map { ColorComparisonCalculator.lab(linear: $0) } : nil
    }

    // Only the strategy and direction vary between trials for a given input.
    func selection(using configuration: AccessibilityEnhancer.Configuration) -> Selection? {
        guard let originalLAB, let background, let budget = initial.maximumPerceptualDistance else { return nil }
        var passing: Selection?
        var bestEffort = Selection(result: initial, lab: originalLAB)
        let minimum = initial.minimumContrastRatio
        let rankByDistance = configuration.strategy == .minimumChange
        func examine(_ candidate: Color) {
            guard let resolved = ResolvedSRGBA.resolve(candidate), resolved.isComparable else { return }
            let linear = SRGBColorConversion.linearRGB(resolved.rgb)
            let contrast = SRGBColorConversion.contrastRatio(
                SRGBColorConversion.luminance(linear: linear), background.luminance
            )
            let meetsTarget = contrast >= minimum
            // A failing color cannot displace a pass or a higher-contrast fallback.
            // Keep ties: distance is the secondary ordering criterion.
            if !meetsTarget {
                guard passing == nil, contrast >= (bestEffort.result.contrastRatio ?? 0) else { return }
            }
            let candidateLAB = ColorComparisonCalculator.lab(linear: linear)
            let distance = CIEDE2000.difference(between: originalLAB, and: candidateLAB)
            guard distance <= budget else { return }
            if let passing {
                guard rankByDistance, distance < (passing.result.perceptualDistance ?? .infinity) else { return }
            } else if !meetsTarget {
                let best = bestEffort.result
                if contrast == best.contrastRatio, distance >= (best.perceptualDistance ?? .infinity) { return }
            }
            let result = ColorAccessibilityResult(
                color: candidate,
                targetLevel: initial.targetLevel,
                contrastRatio: contrast,
                perceptualDistance: distance,
                maximumPerceptualDistance: budget
            )
            let selected = Selection(result: result, lab: candidateLAB)
            if meetsTarget {
                passing = selected
            } else {
                bestEffort = selected
            }
        }

        let fallback = EnhancementCandidateSearch(configuration: configuration).candidate(
            for: initial.color,
            against: backgroundColor
        ) { candidate in
            examine(candidate)
            // Only minimumChange ranks later passes by distance.
            return passing != nil && !rankByDistance
        }
        if passing == nil || rankByDistance {
            examine(fallback)
        }
        return passing ?? bestEffort
    }
}

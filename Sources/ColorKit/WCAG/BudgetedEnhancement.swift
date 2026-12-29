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
        initial = ColorAccessibilityResult(
            color: color,
            targetLevel: configuration.targetLevel,
            contrastRatio: background?.measure(original)?.ratio,
            perceptualDistance: comparable ? 0 : nil,
            maximumPerceptualDistance: budget
        )
        originalLAB = initial.status == .bestEffort && budget > 0 ? Color.comparisonLAB(original) : nil
    }

    // Only the strategy and direction vary between trials for a given input.
    func selection(using configuration: AccessibilityEnhancer.Configuration) -> Selection? {
        guard let originalLAB, let background, let budget = initial.maximumPerceptualDistance else { return nil }
        var passing: Selection?
        var bestEffort = Selection(result: initial, lab: originalLAB)
        func examine(_ candidate: Color) {
            let resolved = ResolvedSRGBA.resolve(candidate)
            guard let candidateLAB = Color.comparisonLAB(resolved) else { return }
            let distance = CIEDE2000.difference(between: originalLAB, and: candidateLAB)
            guard distance <= budget, let contrast = background.measure(resolved)?.ratio else { return }

            let meetsTarget = contrast >= initial.minimumContrastRatio
            if meetsTarget {
                if let passing {
                    guard configuration.strategy == .minimumChange,
                          distance < (passing.result.perceptualDistance ?? .infinity) else { return }
                }
            } else {
                let best = bestEffort.result
                guard contrast > (best.contrastRatio ?? 0) || (
                    contrast == best.contrastRatio && distance < (best.perceptualDistance ?? .infinity)
                ) else { return }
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
            return passing != nil && configuration.strategy != .minimumChange
        }
        if passing == nil || configuration.strategy == .minimumChange {
            examine(fallback)
        }
        return passing ?? bestEffort
    }
}

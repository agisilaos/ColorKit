import SwiftUI

/// Selects only verifiable, in-budget candidates from the existing strategy paths.
struct BudgetedEnhancement {
    let configuration: AccessibilityEnhancer.Configuration

    func result(for original: Color, against background: Color) -> ColorAccessibilityResult {
        let budget = configuration.maxPerceptualDistance
        let resolvedOriginal = ResolvedSRGBA.resolve(original)
        let resolvedBackground = ResolvedSRGBA.resolve(background)
        let originalContrast = StrictWCAGContrast.measure(
            resolvedForeground: resolvedOriginal, resolvedBackground: resolvedBackground
        ).ratio
        guard AccessibilityEnhancer.Configuration.isValidDistanceBudget(budget) else {
            return result(color: original, contrast: originalContrast, distance: nil)
        }
        let originalLAB = Color.comparisonLAB(resolvedOriginal)
        let originalResult = result(
            color: original,
            contrast: originalContrast,
            distance: originalLAB == nil ? nil : 0
        )
        guard originalResult.status == .bestEffort, budget > 0, let originalLAB else { return originalResult }

        var passing: ColorAccessibilityResult?
        var bestEffort = originalResult
        func examine(_ candidate: Color) {
            let resolved = ResolvedSRGBA.resolve(candidate)
            guard let candidateLAB = Color.comparisonLAB(resolved) else { return }
            let distance = CIEDE2000.difference(between: originalLAB, and: candidateLAB)
            guard distance <= budget,
                  let contrast = StrictWCAGContrast.measure(
                      resolvedForeground: resolved, resolvedBackground: resolvedBackground
                  ).ratio else { return }
            let candidateResult = result(color: candidate, contrast: contrast, distance: distance)
            if candidateResult.meetsTarget {
                if passing == nil || (
                    configuration.strategy == .minimumChange &&
                    distance < (passing?.perceptualDistance ?? .infinity)
                ) {
                    passing = candidateResult
                }
            } else if contrast > (bestEffort.contrastRatio ?? 0) || (
                contrast == bestEffort.contrastRatio &&
                distance < (bestEffort.perceptualDistance ?? .infinity)
            ) {
                bestEffort = candidateResult
            }
        }
        let fallback = EnhancementCandidateSearch(configuration: configuration).candidate(
            for: original,
            against: background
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

    private func result(color: Color, contrast: Double?, distance: Double?) -> ColorAccessibilityResult {
        ColorAccessibilityResult(
            color: color,
            targetLevel: configuration.targetLevel,
            contrastRatio: contrast,
            perceptualDistance: distance,
            maximumPerceptualDistance: configuration.maxPerceptualDistance
        )
    }
}

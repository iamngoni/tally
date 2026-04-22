import Foundation

struct PricingRate: Sendable {
    let inputPerMillion: Decimal
    let cachedInputPerMillion: Decimal
    let cacheCreationPerMillion: Decimal
    let cacheReadPerMillion: Decimal
    let outputPerMillion: Decimal
}

enum PricingCatalog {
    static func estimatedCost(for usage: TokenUsage, model: String, agent: UsageAgent) -> Decimal {
        let rate = rate(for: model, agent: agent)
        let input = Decimal(max(0, usage.inputTokens - usage.cachedInputTokens))
        let cached = Decimal(usage.cachedInputTokens)
        let cacheCreation = Decimal(usage.cacheCreationInputTokens)
        let cacheRead = Decimal(usage.cacheReadInputTokens)
        let output = Decimal(usage.outputTokens)

        return (
            input * rate.inputPerMillion +
            cached * rate.cachedInputPerMillion +
            cacheCreation * rate.cacheCreationPerMillion +
            cacheRead * rate.cacheReadPerMillion +
            output * rate.outputPerMillion
        ) / Decimal(1_000_000)
    }

    private static func rate(for model: String, agent: UsageAgent) -> PricingRate {
        let normalized = model.lowercased()

        switch agent {
        case .codex:
            if normalized.contains("mini") || normalized.contains("spark") {
                return PricingRate(
                    inputPerMillion: 0.25,
                    cachedInputPerMillion: 0.025,
                    cacheCreationPerMillion: 0,
                    cacheReadPerMillion: 0,
                    outputPerMillion: 2.00
                )
            }

            return PricingRate(
                inputPerMillion: 1.25,
                cachedInputPerMillion: 0.125,
                cacheCreationPerMillion: 0,
                cacheReadPerMillion: 0,
                outputPerMillion: 10.00
            )

        case .claude:
            if normalized.contains("opus") {
                return PricingRate(
                    inputPerMillion: 15.00,
                    cachedInputPerMillion: 0,
                    cacheCreationPerMillion: 18.75,
                    cacheReadPerMillion: 1.50,
                    outputPerMillion: 75.00
                )
            }

            if normalized.contains("haiku") {
                return PricingRate(
                    inputPerMillion: 1.00,
                    cachedInputPerMillion: 0,
                    cacheCreationPerMillion: 1.25,
                    cacheReadPerMillion: 0.10,
                    outputPerMillion: 5.00
                )
            }

            return PricingRate(
                inputPerMillion: 3.00,
                cachedInputPerMillion: 0,
                cacheCreationPerMillion: 3.75,
                cacheReadPerMillion: 0.30,
                outputPerMillion: 15.00
            )
        }
    }
}

import Foundation

enum PlanTier: String, CaseIterable, Identifiable {
    case pro = "Pro"
    case max5 = "Max 5x"
    case max20 = "Max 20x"

    var id: String { rawValue }

    /// USD ceiling for a single 5-hour block on this tier (rough heuristic).
    var blockCostLimitUSD: Double {
        switch self {
        case .pro:   return 20
        case .max5:  return 100
        case .max20: return 400
        }
    }

    /// USD ceiling for a calendar week on this tier (rough heuristic).
    var weeklyCostLimitUSD: Double {
        switch self {
        case .pro:   return 100
        case .max5:  return 500
        case .max20: return 2000
        }
    }
}

struct PlanLimits {
    var tier: PlanTier
    var blockOverrideUSD: Double?
    var weeklyOverrideUSD: Double?

    var blockLimit: Double { blockOverrideUSD ?? tier.blockCostLimitUSD }
    var weeklyLimit: Double { weeklyOverrideUSD ?? tier.weeklyCostLimitUSD }

    static let defaultsTierKey = "plan.tier"
    static let defaultsBlockKey = "plan.blockOverride"
    static let defaultsWeeklyKey = "plan.weeklyOverride"

    static func load(from defaults: UserDefaults = .standard) -> PlanLimits {
        let tier = (defaults.string(forKey: defaultsTierKey).flatMap(PlanTier.init(rawValue:))) ?? .pro
        let block = defaults.object(forKey: defaultsBlockKey) as? Double
        let weekly = defaults.object(forKey: defaultsWeeklyKey) as? Double
        return PlanLimits(tier: tier, blockOverrideUSD: block, weeklyOverrideUSD: weekly)
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(tier.rawValue, forKey: Self.defaultsTierKey)
        if let b = blockOverrideUSD { defaults.set(b, forKey: Self.defaultsBlockKey) } else { defaults.removeObject(forKey: Self.defaultsBlockKey) }
        if let w = weeklyOverrideUSD { defaults.set(w, forKey: Self.defaultsWeeklyKey) } else { defaults.removeObject(forKey: Self.defaultsWeeklyKey) }
    }
}

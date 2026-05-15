import Foundation
import SwiftUI
import Combine

@MainActor
final class UsageStore: ObservableObject {
    @Published var blockCost: Double = 0
    @Published var blockTokens: Int = 0
    @Published var blockEndsAt: Date?
    /// User-pinned reset time from claude.ai. Overrides ccusage until it expires.
    @Published var blockEndsAtOverride: Date? {
        didSet {
            if let d = blockEndsAtOverride {
                UserDefaults.standard.set(d, forKey: "block.endsAtOverride")
            } else {
                UserDefaults.standard.removeObject(forKey: "block.endsAtOverride")
            }
        }
    }
    @Published var weeklyCost: Double = 0
    @Published var weeklyResetsAt: Date = ResetSchedule.load().nextOccurrence()
    @Published var lastRefresh: Date?
    @Published var lastError: String?
    @Published var snapshotAge: TimeInterval?
    @Published var usingSnapshot: Bool = false
    @Published var directBlockPct: Double = 0   // from snapshot (Anthropic-authoritative)
    @Published var directWeeklyPct: Double = 0  // from snapshot
    @Published var limits: PlanLimits = PlanLimits.load()
    @Published var schedule: ResetSchedule = ResetSchedule.load()

    private var timer: AnyCancellable?
    private var watcher: SnapshotWatcher?

    init() {
        if let d = UserDefaults.standard.object(forKey: "block.endsAtOverride") as? Date, d > Date() {
            blockEndsAtOverride = d
        }
        Task {
            await Notifier.shared.requestAuthorizationIfNeeded()
            await refresh()
        }
        timer = Timer.publish(every: 60, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in Task { await self?.refresh() } }

        // Instant updates whenever Claude Code rewrites the snapshot file.
        let w = SnapshotWatcher { [weak self] in
            Task { @MainActor in await self?.refresh() }
        }
        w.start()
        watcher = w
    }

    var blockPct: Double {
        if usingSnapshot { return min(directBlockPct / 100.0, 1.5) }
        guard limits.blockLimit > 0 else { return 0 }
        return min(blockCost / limits.blockLimit, 1.5)
    }

    var weeklyPct: Double {
        if usingSnapshot { return min(directWeeklyPct / 100.0, 1.5) }
        guard limits.weeklyLimit > 0 else { return 0 }
        return min(weeklyCost / limits.weeklyLimit, 1.5)
    }

    func updateLimits(_ new: PlanLimits) {
        limits = new
        new.save()
    }

    func updateSchedule(_ new: ResetSchedule) {
        schedule = new
        new.save()
        weeklyResetsAt = new.nextOccurrence()
    }

    /// Back-solve the implicit USD ceiling from a claude.ai % reading.
    /// Saves the result as a permanent override on `limits`.
    func calibrateBlock(percentShownOnClaudeAI pct: Double) {
        guard pct > 0, blockCost > 0 else { return }
        var l = limits
        l.blockOverrideUSD = blockCost / (pct / 100.0)
        updateLimits(l)
    }

    /// Pin the block reset to "X hours Y minutes from now" as seen on claude.ai.
    /// Persists until that timestamp passes, then falls back to ccusage.
    func calibrateBlockReset(hours: Int, minutes: Int) {
        let secs = TimeInterval(hours * 3600 + minutes * 60)
        guard secs > 0 else { return }
        blockEndsAtOverride = Date().addingTimeInterval(secs)
    }

    func clearBlockResetOverride() {
        blockEndsAtOverride = nil
    }

    /// What the UI should display as the block's end time.
    var effectiveBlockEndsAt: Date? {
        if let d = blockEndsAtOverride, d > Date() { return d }
        return blockEndsAt
    }

    func calibrateWeekly(percentShownOnClaudeAI pct: Double) {
        guard pct > 0, weeklyCost > 0 else { return }
        var l = limits
        l.weeklyOverrideUSD = weeklyCost / (pct / 100.0)
        updateLimits(l)
    }

    func refresh() async {
        // 1) Prefer the authoritative snapshot Claude Code writes via our statusline.
        if let snap = UsageSnapshot.load(), snap.isFresh {
            usingSnapshot = true
            snapshotAge = snap.age
            directBlockPct = snap.fiveHourPct
            directWeeklyPct = snap.sevenDayPct
            blockEndsAt = snap.fiveHourResetsAt
            weeklyResetsAt = snap.sevenDayResetsAt
            lastError = nil
            lastRefresh = Date()
            Notifier.shared.evaluate(blockPct: blockPct, weeklyPct: weeklyPct)
            return
        }
        usingSnapshot = false
        snapshotAge = UsageSnapshot.load()?.age   // stale snapshot if any

        do {
            let blocks = try await CCUsageClient.shared.fetchBlocks()
            let active = blocks.blocks.first(where: { $0.isActive })
            blockCost = active?.costUSD ?? 0
            blockTokens = active?.totalTokens ?? 0
            blockEndsAt = active?.endTime

            let periodStart = schedule.currentPeriodStart()
            weeklyCost = blocks.blocks
                .filter { !$0.isGap && $0.startTime >= periodStart }
                .reduce(0) { $0 + $1.costUSD }
            weeklyResetsAt = schedule.nextOccurrence()
            lastError = nil
            lastRefresh = Date()
            if let d = blockEndsAtOverride, d <= Date() { blockEndsAtOverride = nil }
            Notifier.shared.evaluate(blockPct: blockPct, weeklyPct: weeklyPct)
        } catch {
            lastError = (error as? LocalizedError)?.errorDescription ?? "\(error)"
            lastRefresh = Date()
        }
    }

}

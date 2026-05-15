import Foundation

/// Reads the statusline payload Claude Code writes to ~/.claude/usage-snapshot.json
/// via our statusline helper. This is the authoritative source (matches claude.ai
/// exactly) and lets us skip cost-based calibration entirely.
struct UsageSnapshot {
    let fiveHourPct: Double
    let fiveHourResetsAt: Date
    let sevenDayPct: Double
    let sevenDayResetsAt: Date
    let writtenAt: Date

    var age: TimeInterval { Date().timeIntervalSince(writtenAt) }
    var isFresh: Bool { age < 24 * 3600 }  // anything within 24h is useful

    static let path: URL = {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent(".claude/usage-snapshot.json")
    }()

    static func load() -> UsageSnapshot? {
        let url = path
        guard let data = try? Data(contentsOf: url) else { return nil }
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let mtime = attrs[.modificationDate] as? Date else { return nil }
        return decode(data, writtenAt: mtime)
    }

    static func decode(_ data: Data, writtenAt: Date) -> UsageSnapshot? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rl = obj["rate_limits"] as? [String: Any],
              let fh = rl["five_hour"] as? [String: Any],
              let sd = rl["seven_day"] as? [String: Any] else { return nil }

        guard let fhPct = (fh["used_percentage"] as? NSNumber)?.doubleValue,
              let fhReset = (fh["resets_at"] as? NSNumber)?.doubleValue,
              let sdPct = (sd["used_percentage"] as? NSNumber)?.doubleValue,
              let sdReset = (sd["resets_at"] as? NSNumber)?.doubleValue else { return nil }

        return UsageSnapshot(
            fiveHourPct: fhPct,
            fiveHourResetsAt: Date(timeIntervalSince1970: fhReset),
            sevenDayPct: sdPct,
            sevenDayResetsAt: Date(timeIntervalSince1970: sdReset),
            writtenAt: writtenAt
        )
    }
}

/// Installs / uninstalls the statusline helper inside ~/.claude/settings.json.
/// Preserves any pre-existing statusLine by stashing it under a backup key.
enum StatuslineInstaller {
    static let helperRelativePath = "ClaudeUsageBar/usage-statusline.sh"
    static let backupKey = "_claudeUsageBar_priorStatusLine"

    static var helperInstallPath: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/" + helperRelativePath)
    }

    static var settingsPath: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/settings.json")
    }

    static var isInstalled: Bool {
        guard let s = readSettings(),
              let sl = s["statusLine"] as? [String: Any],
              let cmd = sl["command"] as? String else { return false }
        return cmd.contains(helperRelativePath)
    }

    /// Copies the helper script next to ~/.claude/ and wires it as the statusLine.
    static func install(helperSource: URL) throws {
        let dest = helperInstallPath
        try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: helperSource, to: dest)
        // chmod +x
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dest.path)

        var settings = readSettings() ?? [:]
        // Stash any prior statusLine so we can restore on uninstall.
        if let prior = settings["statusLine"], settings[backupKey] == nil,
           !(prior is NSNull) {
            settings[backupKey] = prior
        }
        settings["statusLine"] = [
            "type": "command",
            "command": "bash \(dest.path)"
        ]
        try writeSettings(settings)
    }

    static func uninstall() throws {
        var settings = readSettings() ?? [:]
        if let backup = settings[backupKey] {
            settings["statusLine"] = backup
            settings.removeValue(forKey: backupKey)
        } else {
            settings.removeValue(forKey: "statusLine")
        }
        try writeSettings(settings)
    }

    private static func readSettings() -> [String: Any]? {
        guard let data = try? Data(contentsOf: settingsPath),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return obj
    }

    private static func writeSettings(_ obj: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: settingsPath, options: .atomic)
    }
}

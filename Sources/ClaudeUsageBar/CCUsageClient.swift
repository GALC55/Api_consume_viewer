import Foundation

enum CCUsageError: Error, LocalizedError {
    case notInstalled
    case processFailed(String)
    case decode(Error)

    var errorDescription: String? {
        switch self {
        case .notInstalled: return "ccusage no encontrado. Instálalo con: npm i -g ccusage"
        case .processFailed(let s): return "ccusage falló: \(s)"
        case .decode(let e): return "No se pudo leer la salida de ccusage: \(e.localizedDescription)"
        }
    }
}

actor CCUsageClient {
    static let shared = CCUsageClient()

    private let searchPaths = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "\(NSHomeDirectory())/.npm-global/bin",
        "\(NSHomeDirectory())/.nvm/versions/node/current/bin",
        "/usr/bin",
        "/bin",
    ]

    private lazy var ccusagePath: String? = resolveBinary("ccusage") ?? resolveBinary("npx")
    private lazy var usesNpx: Bool = ccusagePath?.hasSuffix("/npx") == true

    private func resolveBinary(_ name: String) -> String? {
        // Resolve common Node-managed bin dirs (including nvm "current" symlink fallback to latest).
        var paths = searchPaths
        if let nvmRoot = try? FileManager.default.contentsOfDirectory(atPath: "\(NSHomeDirectory())/.nvm/versions/node") {
            paths.append(contentsOf: nvmRoot.map { "\(NSHomeDirectory())/.nvm/versions/node/\($0)/bin" })
        }
        for p in paths {
            let full = "\(p)/\(name)"
            if FileManager.default.isExecutableFile(atPath: full) { return full }
        }
        return nil
    }

    func fetchBlocks() async throws -> BlocksResponse {
        let data = try await run(args: ["blocks", "--json", "--offline"])
        do { return try CCUsageDecoder.makeJSONDecoder().decode(BlocksResponse.self, from: data) }
        catch { throw CCUsageError.decode(error) }
    }

    func fetchWeekly(since: Date) async throws -> WeeklyResponse {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd"
        fmt.timeZone = TimeZone.current
        let args = ["weekly", "--json", "--offline", "--since", fmt.string(from: since)]
        let data = try await run(args: args)
        do { return try CCUsageDecoder.makeJSONDecoder().decode(WeeklyResponse.self, from: data) }
        catch { throw CCUsageError.decode(error) }
    }

    private func run(args: [String]) async throws -> Data {
        guard let bin = ccusagePath else { throw CCUsageError.notInstalled }
        return try await withCheckedThrowingContinuation { cont in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: bin)
            proc.arguments = usesNpx ? (["-y", "ccusage"] + args) : args
            let out = Pipe(); let err = Pipe()
            proc.standardOutput = out
            proc.standardError = err
            // Provide a sane PATH so child node finds itself.
            var env = ProcessInfo.processInfo.environment
            env["PATH"] = searchPaths.joined(separator: ":") + ":" + (env["PATH"] ?? "")
            proc.environment = env
            proc.terminationHandler = { p in
                let stdout = out.fileHandleForReading.readDataToEndOfFile()
                let stderr = err.fileHandleForReading.readDataToEndOfFile()
                if p.terminationStatus == 0 {
                    cont.resume(returning: stdout)
                } else {
                    let msg = String(data: stderr, encoding: .utf8) ?? "exit \(p.terminationStatus)"
                    cont.resume(throwing: CCUsageError.processFailed(msg))
                }
            }
            do { try proc.run() } catch { cont.resume(throwing: CCUsageError.processFailed("\(error)")) }
        }
    }
}

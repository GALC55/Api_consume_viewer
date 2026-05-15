import Foundation
import CoreServices

/// Watches ~/.claude/ for changes and fires `onChange` whenever
/// usage-snapshot.json is written/replaced. Uses FSEventStream at the
/// directory level, which survives atomic `mv` replacements (the file's
/// inode changes on every write from our statusline helper).
final class SnapshotWatcher {
    private var stream: FSEventStreamRef?
    private let onChange: () -> Void
    private let watchedDir: String
    private let snapshotFilename: String

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
        let url = UsageSnapshot.path
        self.watchedDir = url.deletingLastPathComponent().path
        self.snapshotFilename = url.lastPathComponent
    }

    func start() {
        guard stream == nil else { return }

        var ctx = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil
        )

        let callback: FSEventStreamCallback = { _, info, count, paths, _, _ in
            guard let info else { return }
            let watcher = Unmanaged<SnapshotWatcher>.fromOpaque(info).takeUnretainedValue()
            let cPaths = unsafeBitCast(paths, to: UnsafePointer<UnsafePointer<CChar>>.self)
            for i in 0..<count {
                let path = String(cString: cPaths[i])
                watcher.debugLog("event: \(path)")
                if path.hasSuffix("/" + watcher.snapshotFilename) || path == watcher.watchedDir {
                    DispatchQueue.main.async { watcher.onChange() }
                    return
                }
            }
        }

        let s = FSEventStreamCreate(
            kCFAllocatorDefault,
            callback,
            &ctx,
            [watchedDir] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.2,  // 200 ms coalescing
            UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer)
        )
        guard let s else { return }
        FSEventStreamSetDispatchQueue(s, DispatchQueue.global(qos: .utility))
        FSEventStreamStart(s)
        stream = s
        debugLog("started on \(watchedDir), looking for /\(snapshotFilename)")
    }

    func stop() {
        guard let s = stream else { return }
        FSEventStreamStop(s)
        FSEventStreamInvalidate(s)
        FSEventStreamRelease(s)
        stream = nil
    }

    deinit { stop() }

    fileprivate func debugLog(_ msg: String) {
        let line = "[\(Date())] watcher: \(msg)\n"
        if let data = line.data(using: .utf8) {
            let url = URL(fileURLWithPath: "/tmp/claudeusagebar.log")
            if let fh = try? FileHandle(forWritingTo: url) {
                fh.seekToEndOfFile()
                try? fh.write(contentsOf: data)
                try? fh.close()
            } else {
                try? data.write(to: url)
            }
        }
        NSLog("ClaudeUsageBar watcher: %@", msg)
    }
}

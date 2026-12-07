import Foundation

// Pure Valtz progress models. Valtz exposes two different views of its work:
// - The Valtz Server's OpenAI-style `GET /v1/videos`, which lists only jobs
//   submitted through that HTTP server (id, status, progress 0–100).
// - `valtzctl video` runs in its own process and prints JSON-line events
//   (`job.queued`, `job.started`, `job.finished`, ...) and
//   `[PROGRESS] 40% of 'denoise' completed at ... (80/200)` lines to stdout.
//   Those jobs never appear in /v1/videos, so they are read from the event
//   files a batch script redirects stdout into.

enum ValtzJobStatus: String, Codable {
    case queued, running, completed, failed, stalled

    var isActive: Bool { self == .queued || self == .running }
}

enum ValtzJobSource: String, Codable {
    case server, cli
}

struct ValtzJob: Identifiable, Equatable, Codable {
    let id: String
    var title: String
    var source: ValtzJobSource
    var status: ValtzJobStatus
    var stage: String?
    var percent: Int?
    var step: Int?
    var totalSteps: Int?
    var asset: String?
    var updatedAt: Date?
    var error: String?
    /// CLI: the exported video's file name in the events folder. Server: nil (use /v1/videos/{id}/content).
    var outputFile: String?
    /// CLI: the batch subfolder (relative to the events folder) and the log's segment name.
    var subfolder: String? = nil
    var segment: String? = nil

    var hasPreview: Bool { status == .completed && (source == .server || outputFile != nil) }
}

struct ValtzSnapshot: Equatable {
    var jobs: [ValtzJob] = []
    var checkedAt: Date?
    var errors: [String] = []

    var running: [ValtzJob] { jobs.filter { $0.status == .running } }
    var queued: [ValtzJob] { jobs.filter { $0.status == .queued } }
    var completedCount: Int { jobs.filter { $0.status == .completed }.count }
    var failedCount: Int { jobs.filter { $0.status == .failed || $0.status == .stalled }.count }

    /// Compact menu-bar text, nil when nothing is active.
    var badge: String? {
        if let job = running.first {
            return "V" + (job.percent.map { "\($0)%" } ?? "…")
        }
        return queued.isEmpty ? nil : "V⋯"
    }
}

enum ValtzParser {
    /// Parse `GET /v1/videos` (`{"data":[{"id","status","progress",...}]}`).
    static func parseVideos(_ data: Data) throws -> [ValtzJob] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = root["data"] as? [[String: Any]] else {
            throw NSError(domain: "Valtz", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unexpected /v1/videos response"])
        }
        return items.compactMap { item in
            guard let id = item["id"] as? String else { return nil }
            let raw = (item["status"] as? String ?? "").lowercased()
            let status: ValtzJobStatus
            switch raw {
            case "completed", "succeeded", "success": status = .completed
            case "failed", "error", "cancelled", "canceled", "expired": status = .failed
            case "in_progress", "running", "processing": status = .running
            default: status = .queued
            }
            let progress = (item["progress"] as? NSNumber)?.intValue
            let created = (item["created_at"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
            var title = (item["model"] as? String) ?? "Valtz video"
            if let size = item["size"] as? String { title += " · " + size }
            let message = (item["error"] as? [String: Any])?["message"] as? String ?? item["error"] as? String
            return ValtzJob(id: id, title: title, source: .server, status: status, stage: nil,
                            percent: progress, step: nil, totalSteps: nil, asset: nil,
                            updatedAt: created, error: message, outputFile: nil)
        }
    }

    private static let progressPattern = try! NSRegularExpression(
        pattern: #"\[PROGRESS\]\s+(\d+)%\s+of\s+'([^']+)'(?:.*\((\d+)/(\d+)\))?"#)

    /// Parse one `valtzctl video` stdout log. `name` is the file's base name,
    /// used as the title when no `job.queued` title is present. `modifiedAt` is
    /// the file's modification time; a running job whose log stopped changing
    /// for `staleAfter` seconds is reported as stalled, never as finished.
    static func parseEventLog(name: String, text: String, modifiedAt: Date?, now: Date = Date(),
                              staleAfter: TimeInterval = 900) -> ValtzJob? {
        var job: String?
        var title: String?
        var asset: String?
        var status: ValtzJobStatus?
        var stage: String?
        var percent: Int?
        var step: Int?
        var total: Int?
        var error: String?
        for line in text.split(whereSeparator: \.isNewline) {
            let line = String(line)
            if line.hasPrefix("{"), let data = line.data(using: .utf8),
               let event = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
               let kind = event["kind"] as? String {
                // Only the generation job matters; an export job in the same file would be separate.
                if let id = event["job"] as? String {
                    if job == nil { job = id } else if id != job { continue }
                }
                if let value = event["title"] as? String, title == nil { title = value }
                if let value = event["asset"] as? String { asset = value }
                switch kind {
                case "job.queued": status = status ?? .queued
                case "job.started": if status != .completed && status != .failed { status = .running }
                case "job.finished", "job.completed", "job.succeeded": status = .completed
                default:
                    if kind.hasPrefix("job."), ["fail", "error", "cancel", "abort"].contains(where: kind.contains) {
                        status = .failed
                        error = (event["error"] as? String) ?? (event["message"] as? String) ?? kind
                    }
                }
                continue
            }
            let range = NSRange(line.startIndex..., in: line)
            if let match = progressPattern.firstMatch(in: line, range: range) {
                func group(_ index: Int) -> String? {
                    Range(match.range(at: index), in: line).map { String(line[$0]) }
                }
                percent = group(1).flatMap(Int.init)
                stage = group(2)
                step = group(3).flatMap(Int.init)
                total = group(4).flatMap(Int.init)
                if status == nil || status == .queued { status = .running }
            } else if line.hasPrefix("[ERROR]") && error == nil {
                error = String(line.dropFirst(7)).trimmingCharacters(in: .whitespaces)
            }
        }
        guard var resolved = status else { return nil }
        if resolved.isActive, let modifiedAt, now.timeIntervalSince(modifiedAt) > staleAfter {
            resolved = .stalled
        }
        if resolved == .completed { percent = 100 }
        let directory = (name as NSString).deletingLastPathComponent
        let base = ((name as NSString).lastPathComponent).replacingOccurrences(of: ".events.jsonl", with: "")
        _ = title // Prompt-derived titles repeat across a batch; the segment name identifies the job.
        var batch = directory
        if batch.lowercased().hasPrefix("valtz ") { batch = String(batch.dropFirst(6)) }
        let display = directory.isEmpty ? base : batch + " · " + base
        var parsed = ValtzJob(id: job ?? name, title: display, source: .cli,
                        status: resolved, stage: stage, percent: percent, step: step, totalSteps: total,
                        asset: asset, updatedAt: modifiedAt, error: error, outputFile: nil)
        parsed.subfolder = directory.isEmpty ? nil : directory
        parsed.segment = base
        return parsed
    }

    /// The exported video for a segment log `name` ("07a.events.jsonl"): a file named
    /// "07a.mp4", "07a_*.mp4" or "*_07a_*.mp4" / "*_07a.mp4". Newest-listed wins.
    static func matchOutput(segment: String, videos: [String]) -> String? {
        let base = segment.replacingOccurrences(of: ".events.jsonl", with: "").lowercased()
        guard !base.isEmpty else { return nil }
        let stems = videos.map { ($0, ($0 as NSString).deletingPathExtension.lowercased()) }
        // "07-26120724" (segment-seed) matches "nc_07_241f_s26120724_valtz": every part is a token.
        let parts = base.split(separator: "-").map(String.init)
        let tokenMatch: (String) -> Bool = { stem in
            let tokens = Set(stem.split(separator: "_").map(String.init))
            return parts.count > 1 && parts.allSatisfy { tokens.contains($0) || tokens.contains("s" + $0) }
        }
        let rules: [(String) -> Bool] = [{ $0 == base }, { $0.hasPrefix(base + "_") }, { $0.contains("_" + base + "_") }, { $0.hasSuffix("_" + base) }, tokenMatch]
        for rule in rules { if let hit = stems.first(where: { rule($0.1) }) { return hit.0 } }
        return nil
    }

    /// Parse the SSH listing produced by `ValtzMonitor.remoteScript`:
    /// `@@FILE <epoch> <name>` headers followed by that file's relevant lines,
    /// and `@@MP4 <name>` lines for videos in the same folder (newest first).
    static func parseRemoteListing(_ text: String, now: Date = Date()) -> [ValtzJob] {
        var videos: [String] = []
        let lines = text.split(whereSeparator: \.isNewline).filter { line in
            if line.hasPrefix("@@MP4 ") { videos.append(String(line.dropFirst(6))); return false }
            return true
        }
        return parseLogs(lines.joined(separator: "\n"), now: now).map { job in
            var job = job
            if job.status == .completed, let segment = job.segment {
                // Only videos in the same batch folder belong to this log.
                let folder = job.subfolder.map { $0 + "/" } ?? ""
                let local = videos.filter { ($0 as NSString).deletingLastPathComponent == (job.subfolder ?? "") }
                    .map { ($0 as NSString).lastPathComponent }
                job.outputFile = matchOutput(segment: segment, videos: local).map { folder + $0 }
            }
            return job
        }
    }

    private static func parseLogs(_ text: String, now: Date) -> [ValtzJob] {
        var jobs: [ValtzJob] = []
        var name: String?
        var modified: Date?
        var body: [Substring] = []
        func flush() {
            if let name, let job = parseEventLog(name: name, text: body.joined(separator: "\n"), modifiedAt: modified, now: now) {
                jobs.append(job)
            }
            body = []
        }
        for line in text.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("@@FILE ") {
                flush()
                let parts = line.dropFirst(7).split(separator: " ", maxSplits: 1)
                modified = parts.first.flatMap { Double($0) }.map(Date.init(timeIntervalSince1970:))
                name = parts.count > 1 ? String(parts[1]) : nil
            } else {
                body.append(line)
            }
        }
        flush()
        return jobs
    }

    /// Single-quote a value for a POSIX shell.
    static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

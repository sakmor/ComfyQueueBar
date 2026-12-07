import Foundation
import Security

/// Polls Valtz progress read-only. It never submits, cancels or changes Valtz work.
@MainActor
final class ValtzMonitor: ObservableObject {
    static let shared = ValtzMonitor()

    @Published var enabled: Bool { didSet { defaults.set(enabled, forKey: "valtz.enabled"); restart() } }
    @Published var endpoint: String { didSet { defaults.set(endpoint, forKey: "valtz.endpoint") } }
    @Published var sshHost: String { didSet { defaults.set(sshHost, forKey: "valtz.sshHost") } }
    @Published var eventsFolder: String { didSet { defaults.set(eventsFolder, forKey: "valtz.eventsFolder") } }
    @Published private(set) var hasToken: Bool
    @Published var tokenDraft = ""
    @Published private(set) var snapshot = ValtzSnapshot()

    private let defaults = UserDefaults.standard
    private var timer: Timer?
    private var inFlight = false
    static let pollInterval: TimeInterval = 4
    private static let keychainService = "io.github.sakmor.comfyqueuebar.valtz"

    private init() {
        enabled = defaults.bool(forKey: "valtz.enabled")
        endpoint = defaults.string(forKey: "valtz.endpoint") ?? ""
        sshHost = defaults.string(forKey: "valtz.sshHost") ?? ""
        eventsFolder = defaults.string(forKey: "valtz.eventsFolder") ?? ""
        hasToken = Self.readToken() != nil
        restart()
    }

    func saveToken(_ token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: Self.keychainService, kSecAttrAccount as String: "server-token"]
        SecItemDelete(query as CFDictionary)
        if !trimmed.isEmpty {
            var item = query
            item[kSecValueData as String] = Data(trimmed.utf8)
            SecItemAdd(item as CFDictionary, nil)
        }
        hasToken = Self.readToken() != nil
    }

    private static func readToken() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: keychainService, kSecAttrAccount as String: "server-token",
                                    kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, let token = String(data: data, encoding: .utf8), !token.isEmpty else { return nil }
        return token
    }

    private func restart() {
        timer?.invalidate()
        timer = nil
        guard enabled else { snapshot = ValtzSnapshot(); writeAgentSnapshot(); return }
        let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        Task { await refresh() }
    }

    func refresh() async {
        guard enabled, !inFlight else { return }
        inFlight = true
        defer { inFlight = false }
        var jobs: [ValtzJob] = []
        var errors: [String] = []
        let endpoint = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = Self.readToken()
        if !endpoint.isEmpty {
            do { jobs += try await Self.fetchServerJobs(endpoint: endpoint, token: token) }
            catch { errors.append("Valtz Server: " + error.localizedDescription) }
        }
        let host = sshHost.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = eventsFolder.trimmingCharacters(in: .whitespacesAndNewlines)
        if !host.isEmpty && !folder.isEmpty {
            do { jobs += try await Self.fetchCLIJobs(host: host, folder: folder) }
            catch { errors.append("valtzctl logs: " + error.localizedDescription) }
        }
        // Active work first, then most recently updated.
        jobs.sort { a, b in
            if a.status.isActive != b.status.isActive { return a.status.isActive }
            return (a.updatedAt ?? .distantPast) > (b.updatedAt ?? .distantPast)
        }
        snapshot = ValtzSnapshot(jobs: jobs, checkedAt: Date(), errors: errors)
        writeAgentSnapshot()
    }

    static func fetchServerJobs(endpoint: String, token: String?) async throws -> [ValtzJob] {
        var base = endpoint
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + "/v1/videos"), ["http", "https"].contains(url.scheme ?? "") else {
            throw NSError(domain: "Valtz", code: 2, userInfo: [NSLocalizedDescriptionKey: "Invalid Valtz Server address"])
        }
        var request = URLRequest(url: url, timeoutInterval: 6)
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let message = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])
                .flatMap { ($0["error"] as? [String: Any])?["message"] as? String } ?? "HTTP \(http.statusCode)"
            throw NSError(domain: "Valtz", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: message])
        }
        return try ValtzParser.parseVideos(data)
    }

    /// Lists the newest `*.events.jsonl` logs (last 7 days) in the folder and its direct
    /// subfolders (one per batch) with only their event and progress lines, then the videos.
    static func remoteScript(folder: String) -> String {
        """
        cd \(ValtzParser.shellQuote(folder)) || exit 3
        find . -maxdepth 2 -name '*.events.jsonl' -mtime -7 -print0 | xargs -0 ls -t 2>/dev/null | head -60 | while IFS= read -r f; do
          printf '@@FILE %s %s\\n' "$(stat -f %m "$f")" "${f#./}"
          grep -E '"kind"|^\\[ERROR\\]' "$f" | grep -v '"kind":"history.changed"' | tail -12
          grep '^\\[PROGRESS\\]' "$f" | tail -1
        done
        find . -maxdepth 2 \\( -name '*.mp4' -o -name '*.mov' \\) -mtime -7 -print0 | xargs -0 ls -t 2>/dev/null | head -400 | sed 's#^\\./#@@MP4 #'
        """
    }

    static func fetchCLIJobs(host: String, folder: String) async throws -> [ValtzJob] {
        guard !host.hasPrefix("-"), !host.contains(where: { $0.isWhitespace }) else {
            throw NSError(domain: "Valtz", code: 4, userInfo: [NSLocalizedDescriptionKey: "Invalid SSH host"])
        }
        let script = remoteScript(folder: folder)
        let output: String = try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
                process.arguments = ["-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "--", host, "/bin/sh -c " + ValtzParser.shellQuote(script)]
                let out = Pipe(), err = Pipe()
                process.standardOutput = out
                process.standardError = err
                do { try process.run() } catch { continuation.resume(throwing: error); return }
                // Drain stderr concurrently so neither pipe can fill and block ssh.
                var errorData = Data()
                let group = DispatchGroup()
                group.enter()
                DispatchQueue.global(qos: .utility).async { errorData = err.fileHandleForReading.readDataToEndOfFile(); group.leave() }
                let data = out.fileHandleForReading.readDataToEndOfFile()
                group.wait()
                process.waitUntilExit()
                if process.terminationStatus == 0 {
                    continuation.resume(returning: String(decoding: data, as: UTF8.self))
                } else {
                    let errorText = String(decoding: errorData, as: UTF8.self)
                    let reason = process.terminationStatus == 3 ? "Folder not found on \(host)"
                        : errorText.split(whereSeparator: \.isNewline).last(where: { !$0.contains("Xcode license") }).map(String.init)
                            ?? "ssh exited with \(process.terminationStatus)"
                    continuation.resume(throwing: NSError(domain: "Valtz", code: Int(process.terminationStatus),
                                                          userInfo: [NSLocalizedDescriptionKey: reason]))
                }
            }
        }
        return ValtzParser.parseRemoteListing(output)
    }

    private var downloads: [String: Task<URL, Error>] = [:]

    private static var cacheDirectory: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("io.github.sakmor.comfyqueuebar/valtz", isDirectory: true)
    }

    /// A local copy of a finished job's video, fetched once and cached.
    func localVideo(for job: ValtzJob) async throws -> URL {
        let safe = job.id.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        let destination = Self.cacheDirectory.appendingPathComponent(safe + ".mp4")
        if FileManager.default.fileExists(atPath: destination.path) { return destination }
        if let running = downloads[job.id] { return try await running.value }
        let endpoint = endpoint, host = sshHost, folder = eventsFolder, token = Self.readToken()
        let task = Task<URL, Error> {
            try FileManager.default.createDirectory(at: Self.cacheDirectory, withIntermediateDirectories: true)
            let staging = destination.appendingPathExtension("part")
            defer { try? FileManager.default.removeItem(at: staging) }
            switch job.source {
            case .server:
                var base = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
                while base.hasSuffix("/") { base.removeLast() }
                guard let encoded = job.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                      let url = URL(string: base + "/v1/videos/" + encoded + "/content") else { throw URLError(.badURL) }
                var request = URLRequest(url: url, timeoutInterval: 120)
                if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
                let (temporary, response) = try await URLSession.shared.download(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                try? FileManager.default.removeItem(at: staging)
                try FileManager.default.moveItem(at: temporary, to: staging)
            case .cli:
                guard let file = job.outputFile, !file.hasPrefix("/"), !file.split(separator: "/").contains("..") else { throw URLError(.fileDoesNotExist) }
                let path = (folder as NSString).appendingPathComponent(file)
                try await Self.copyOverSSH(host: host, path: path, to: staging)
            }
            try FileManager.default.moveItem(at: staging, to: destination)
            return destination
        }
        downloads[job.id] = task
        defer { downloads[job.id] = nil }
        return try await task.value
    }

    private static func copyOverSSH(host: String, path: String, to destination: URL) async throws {
        guard !host.hasPrefix("-"), !host.contains(where: { $0.isWhitespace }) else { throw URLError(.badURL) }
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
            process.arguments = ["-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "--", host, "cat " + ValtzParser.shellQuote(path)]
            process.standardOutput = handle
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { process in
                try? handle.close()
                if process.terminationStatus == 0 { continuation.resume() }
                else { continuation.resume(throwing: NSError(domain: "Valtz", code: Int(process.terminationStatus),
                                                             userInfo: [NSLocalizedDescriptionKey: "Could not copy \((path as NSString).lastPathComponent) over SSH"])) }
            }
            do { try process.run() } catch { try? handle.close(); continuation.resume(throwing: error) }
        }
    }

    /// Same-user file for the MCP bridge's `valtz_status` tool.
    private func writeAgentSnapshot() {
        let root = AgentBridge.defaultRoot
        guard FileManager.default.fileExists(atPath: root.path) else { return }
        struct Payload: Encodable {
            let enabled: Bool
            let checked_at: Double?
            let jobs: [ValtzJob]
            let errors: [String]
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let payload = Payload(enabled: enabled, checked_at: snapshot.checkedAt?.timeIntervalSince1970,
                              jobs: snapshot.jobs, errors: snapshot.errors)
        try? encoder.encode(payload).write(to: root.appendingPathComponent("valtz.json"), options: .atomic)
    }
}

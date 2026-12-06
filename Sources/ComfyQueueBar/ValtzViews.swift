import SwiftUI

import AVKit

/// Valtz as one host in the server browser, styled like a ComfyUI server row.
struct ValtzServerRow: View {
    @ObservedObject var monitor: ValtzMonitor
    var selected: Bool
    var action: () -> Void

    private var running: ValtzJob? { monitor.snapshot.running.first }
    private var color: Color {
        if !monitor.snapshot.errors.isEmpty && monitor.snapshot.jobs.isEmpty { return .orange }
        return running != nil ? .blue : .green
    }
    private var status: String {
        if monitor.snapshot.checkedAt == nil { return L10n.text("Checking…") }
        if !monitor.snapshot.errors.isEmpty && monitor.snapshot.jobs.isEmpty { return L10n.text("Availability unknown") }
        return running != nil ? L10n.text("Rendering") : L10n.text("Available")
    }
    private var detail: String {
        if let job = running {
            return [Optional(job.title), job.stage, job.percent.map { "\($0)%" }]
                .compactMap { $0 }.joined(separator: " · ")
        }
        return L10n.text("%@ done · %@ failed", String(monitor.snapshot.completedCount), String(monitor.snapshot.failedCount))
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "film.stack").font(.system(size: 16)).foregroundStyle(color).frame(width: 24)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text("Valtz").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(status).font(.system(size: 9, weight: .medium)).lineLimit(1)
                            .foregroundStyle(color).padding(.horizontal, 6).padding(.vertical, 3)
                            .background(color.opacity(0.09), in: Capsule())
                    }
                    Text(detail).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                    if let percent = running?.percent {
                        ProgressView(value: Double(percent), total: 100).controlSize(.mini)
                    }
                }
            }.padding(.horizontal, 10).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(selected ? Color.accentColor.opacity(0.09) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help([monitor.endpoint, monitor.sshHost + ":" + monitor.eventsFolder].filter { $0.count > 1 }.joined(separator: "\n"))
    }
}

/// The workspace detail for Valtz: the same Queue / History layout as a ComfyUI server.
struct ValtzWorkspace: View {
    @ObservedObject var monitor: ValtzMonitor
    @Binding var section: WorkspaceSection
    var openSettings: () -> Void

    private var active: [ValtzJob] { monitor.snapshot.jobs.filter { $0.status.isActive } }
    private var finished: [ValtzJob] { monitor.snapshot.jobs.filter { $0.status == .completed } }
    private var problems: [ValtzJob] { monitor.snapshot.jobs.filter { $0.status == .failed || $0.status == .stalled } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Valtz").font(.system(size: 22, weight: .semibold))
                    Text([monitor.endpoint, monitor.sshHost].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                }
                Spacer()
                Button { Task { await monitor.refresh() } } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.bordered).help(L10n.text("Refresh now"))
            }.padding(24)
            HStack {
                Picker(L10n.text("View"), selection: $section) {
                    Text(L10n.text("Queue")).tag(WorkspaceSection.queue)
                    Text(problems.isEmpty ? L10n.text("History") : L10n.text("History · %@ issues", String(problems.count)))
                        .tag(WorkspaceSection.history)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 220)
                Spacer()
                Button(action: openSettings) { Image(systemName: "gearshape") }
                    .buttonStyle(.plain).help(L10n.text("Settings"))
            }.padding(.horizontal, 24).padding(.bottom, 18)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(monitor.snapshot.errors, id: \.self) { error in
                        Text(error).font(.system(size: 11)).foregroundStyle(.red).textSelection(.enabled)
                    }
                    if section == .history { history } else { queue }
                }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Circle().fill(monitor.snapshot.errors.isEmpty ? Color.green : Color.orange).frame(width: 5, height: 5)
                Text(L10n.text("Read-only"))
                Spacer()
                Text(monitor.snapshot.checkedAt.map { L10n.text("Updated %@", $0.formatted(Date.FormatStyle(date: .omitted, time: .standard).locale(L10n.locale))) }
                     ?? L10n.text("Refreshes every 4 seconds"))
            }.font(.system(size: 10)).foregroundStyle(.secondary).padding(.horizontal, 24).padding(.vertical, 12)
        }
    }

    private func heading(_ title: String, _ count: Int) -> some View {
        HStack { Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary); Spacer()
            Text(String(count)).font(.system(size: 11)).foregroundStyle(.secondary) }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5) }
    }

    private func empty(_ text: String, _ symbol: String) -> some View {
        Label(text, systemImage: symbol).font(.system(size: 11)).foregroundStyle(.secondary).padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder private var queue: some View {
        VStack(alignment: .leading, spacing: 9) {
            heading(L10n.text("Running"), active.count)
            if active.isEmpty { empty(L10n.text("No Valtz job is running"), "film") }
            else { card { ForEach(active) { job in ValtzJobRow(job: job).padding(14); if job.id != active.last?.id { Divider() } } } }
        }
    }

    @ViewBuilder private var history: some View {
        VStack(alignment: .leading, spacing: 9) {
            heading(L10n.text("Recently completed"), finished.count)
            if finished.isEmpty { empty(L10n.text("No recently completed jobs"), "checkmark.circle") }
            else {
                card {
                    ForEach(finished) { job in
                        ValtzHistoryRow(monitor: monitor, job: job)
                        if job.id != finished.last?.id { Divider().padding(.leading, 14) }
                    }
                }
            }
            if !problems.isEmpty {
                heading(L10n.text("Failures & interruptions"), problems.count).padding(.top, 14)
                card { ForEach(problems) { job in ValtzJobRow(job: job).padding(14); if job.id != problems.last?.id { Divider() } } }
            }
        }
    }
}

struct ValtzHistoryRow: View {
    @ObservedObject var monitor: ValtzMonitor
    let job: ValtzJob

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if job.hasPreview {
                Button { ValtzPreviewWindow.shared.open(job: job, monitor: monitor) } label: {
                    ValtzThumbnail(monitor: monitor, job: job)
                }.buttonStyle(.plain).help(L10n.text("Preview"))
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(job.title).font(.system(size: 12, weight: .medium)).lineLimit(2)
                    Spacer(minLength: 4)
                    if let date = job.updatedAt {
                        Text(date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(L10n.locale)))
                            .font(.system(size: 10)).foregroundStyle(.secondary).help(date.formatted(date: .abbreviated, time: .shortened))
                    }
                }
                Text(job.outputFile ?? (job.source == .server ? job.id : L10n.text("No output files reported")))
                    .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                if job.hasPreview {
                    Button(L10n.text("Preview & download…")) { ValtzPreviewWindow.shared.open(job: job, monitor: monitor) }
                        .buttonStyle(.link).font(.system(size: 10))
                }
            }
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor
final class ValtzThumbnailState: ObservableObject {
    @Published var image: NSImage?
    @Published var url: URL?
    @Published var error: String?
    @Published var loading = false
    @Published var player: AVPlayer?
    @Published var saved = false
}

struct ValtzThumbnail: View {
    @ObservedObject var monitor: ValtzMonitor
    let job: ValtzJob
    @StateObject private var state = ValtzThumbnailState()

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.05))
            if let image = state.image { Image(nsImage: image).resizable().scaledToFill() }
            else { Image(systemName: "play.rectangle").foregroundStyle(.secondary) }
        }
        .frame(width: 74, height: 42).clipShape(RoundedRectangle(cornerRadius: 6))
        .task(id: job.id) {
            guard state.image == nil, let url = try? await monitor.localVideo(for: job) else { return }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 240, height: 240)
            if let frame = try? await generator.image(at: CMTime(seconds: 0.5, preferredTimescale: 600)), !Task.isCancelled {
                state.image = NSImage(cgImage: frame.image, size: .zero)
            }
        }
    }
}

struct ValtzPreview: View {
    @ObservedObject var monitor: ValtzMonitor
    let job: ValtzJob
    @ObservedObject var state: ValtzThumbnailState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(job.title).font(.headline).lineLimit(2)
            if let player = state.player {
                VideoPlayer(player: player).frame(height: 300)
            } else if let error = state.error {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary)
            } else {
                ProgressView(L10n.text("Checking…")).frame(maxWidth: .infinity, minHeight: 120)
            }
            Text(job.outputFile ?? job.id).font(.caption).textSelection(.enabled)
            if let url = state.url {
                HStack {
                    Button(L10n.text("Download…")) { save(url) }
                    Button(L10n.text("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
                if state.saved { Text(L10n.text("Downloaded")).foregroundStyle(.secondary) }
            }
        }
        .padding(20).frame(width: 560)
        .task {
            do {
                let url = try await monitor.localVideo(for: job)
                state.url = url
                state.player = AVPlayer(url: url)
            } catch { state.error = error.localizedDescription }
        }
        .onDisappear { state.player?.pause(); state.player = nil }
    }

    private func save(_ url: URL) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = job.outputFile ?? (job.id + ".mp4")
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        do {
            if FileManager.default.fileExists(atPath: destination.path) { try FileManager.default.removeItem(at: destination) }
            try FileManager.default.copyItem(at: url, to: destination)
            state.saved = true
        } catch { state.error = error.localizedDescription }
    }
}

@MainActor
final class ValtzPreviewWindow: NSObject, NSWindowDelegate {
    static let shared = ValtzPreviewWindow()
    private var window: NSWindow?

    func open(job: ValtzJob, monitor: ValtzMonitor) {
        window?.close()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 470), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = job.title
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentViewController = NSHostingController(rootView: ValtzPreview(monitor: monitor, job: job, state: ValtzThumbnailState()))
        self.window = window
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window?.contentViewController = nil
        window = nil
    }
}

struct ValtzJobRow: View {
    let job: ValtzJob

    private var statusText: String {
        switch job.status {
        case .running:
            var parts = [job.stage ?? L10n.text("Rendering")]
            if let percent = job.percent { parts.append("\(percent)%") }
            if let step = job.step, let total = job.totalSteps { parts.append("\(step)/\(total)") }
            return parts.joined(separator: " · ")
        case .queued: return L10n.text("Waiting to run")
        case .completed: return L10n.text("Completed")
        case .failed: return L10n.text("Failed") + (job.error.map { " · " + $0 } ?? "")
        case .stalled: return L10n.text("No progress for 15 minutes")
        }
    }

    private var color: Color {
        switch job.status {
        case .running: return .blue
        case .queued: return .orange
        case .completed: return .green
        case .failed, .stalled: return .red
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(job.title).font(.system(size: 11, weight: .medium)).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 4)
                Text(job.source == .cli ? "valtzctl" : "Server").font(.system(size: 9)).foregroundStyle(.secondary)
            }
            Text(statusText).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            if job.status == .running, let percent = job.percent {
                ProgressView(value: Double(percent), total: 100).controlSize(.small)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct ValtzSettings: View {
    @ObservedObject var monitor: ValtzMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(L10n.text("Monitor Valtz progress"), isOn: $monitor.enabled)
            Text(L10n.text("Read-only. The Valtz Server lists only jobs submitted over HTTP; valtzctl jobs are read from their event logs over SSH."))
                .font(.caption).foregroundStyle(.secondary)
            TextField(L10n.text("Valtz Server address, e.g. http://192.168.1.109:47600"), text: $monitor.endpoint)
                .textFieldStyle(.roundedBorder)
            HStack {
                SecureField(monitor.hasToken ? L10n.text("Token saved in Keychain") : L10n.text("Valtz Server token"), text: $monitor.tokenDraft)
                    .textFieldStyle(.roundedBorder)
                Button(L10n.text("Save token")) { monitor.saveToken(monitor.tokenDraft); monitor.tokenDraft = "" }.controlSize(.small)
            }
            TextField(L10n.text("SSH host for valtzctl logs, e.g. gb@192.168.1.109"), text: $monitor.sshHost)
                .textFieldStyle(.roundedBorder)
            TextField(L10n.text("Folder with *.events.jsonl on that host"), text: $monitor.eventsFolder)
                .textFieldStyle(.roundedBorder)
            Text(L10n.text("Uses this Mac's existing SSH key. Polls every 4 seconds."))
                .font(.caption).foregroundStyle(.secondary)
            Button(L10n.text("Refresh now")) { Task { await monitor.refresh() } }.controlSize(.small)
        }
    }
}

import SwiftUI

/// Valtz jobs shown beside the ComfyUI overview. Hidden while monitoring is off.
struct ValtzSection: View {
    @ObservedObject var monitor: ValtzMonitor

    var body: some View {
        if monitor.enabled {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text("Valtz").font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text(L10n.text("%@ done · %@ failed", String(monitor.snapshot.completedCount), String(monitor.snapshot.failedCount)))
                        .font(.system(size: 10)).foregroundStyle(.secondary)
                }
                let active = monitor.snapshot.jobs.filter { $0.status.isActive || $0.status == .stalled }
                if active.isEmpty {
                    Text(monitor.snapshot.checkedAt == nil ? L10n.text("Checking…") : L10n.text("No Valtz job is running"))
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                ForEach(active.prefix(3)) { job in ValtzJobRow(job: job) }
                if let last = monitor.snapshot.jobs.first(where: { !$0.status.isActive && $0.status != .stalled }) {
                    ValtzJobRow(job: last)
                }
                ForEach(monitor.snapshot.errors, id: \.self) { error in
                    Text(error).font(.system(size: 10)).foregroundStyle(.red).lineLimit(2)
                }
            }
            .padding(12)
            .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 14).padding(.bottom, 10)
        }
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
            ValtzSection(monitor: monitor).padding(.horizontal, -14)
        }
    }
}

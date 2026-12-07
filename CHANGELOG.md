# Changelog

## 1.8.2 — 2026-12-07

- Valtz event folder may now be a parent folder (for example `~/Movies`): logs and videos in its direct subfolders (one per batch) are scanned automatically, so new batch folders need no settings change. Jobs are titled `<batch> · <segment>`, and outputs are matched only within the same batch folder.
- Match `<segment>-<seed>` logs (for example `07-26120724.events.jsonl`) to videos such as `nc_07_241f_s26120724_valtz.mp4`.

## 1.8.1 — 2026-12-07

- Show Valtz as a host in the server browser with the same Queue / History workspace as a ComfyUI server; idle or rendering Valtz counts toward the ready/rendering host totals.
- Valtz history lists the last 7 days of jobs with video thumbnails and a preview window (play, save, show in Finder). Server jobs download from `/v1/videos/{id}/content`; valtzctl jobs copy the matching exported video from the events folder over SSH. Videos are cached under `~/Library/Caches`.
- valtzctl jobs are titled by segment name instead of the repeated prompt prefix.

## 1.8.0 — 2026-12-07

- Add read-only Valtz progress monitoring (Settings > Valtz): the Valtz Server's `GET /v1/videos` (Bearer token kept in Keychain) plus `valtzctl video` JSON-line event logs read over SSH, since CLI jobs never appear in `/v1/videos`. The menu bar shows `V<percent>` while a Valtz job runs; the popover lists running, last finished and stalled (no log change for 15 minutes) jobs. New MCP tool `valtz_status` reads the app's `valtz.json` snapshot. No Valtz completion notifications yet.

## 1.7.3 — 2026-11-03

- Explain GPUtw service responses containing `404 page not found` with dashboard and SSH recovery suggestions, while keeping stopped/deleted instances and unavailable HTTP ports as possible causes.
- Add local-port connection failure guidance for IPv4/IPv6 loopback and localhost addresses, including restarting an SSH tunnel or using GPUtw 8090 via SSH in Settings.
- Restrict GPUtw diagnosis to valid service addresses; preserve original errors for unrelated hosts, other HTTP responses and timeouts. Add four-language strings and network regressions for diagnosis boundaries and loopback ports.

## 1.7.2 — 2026-11-03

- Start ordinary GPUtw sign-in at the dashboard so a stopped or replaced instance does not trap users at a saved service address. Return failed exact-port recovery to instance selection with distinct missing-port and sign-in guidance.
- Cancel stale recovery checks and clear saved port/key state when selecting a different service. Keep optional API-key port setup under an advanced disclosure, with dashboard-based connection first.
- Resume interrupted batch output downloads with HTTP Range requests. Use If-Range when a strong ETag or Last-Modified validator is available; restart safely if the server refuses a range, changes the file, or returns an inconsistent range/size. Record successful resume status with the existing size and local SHA256 checks.
- Add real HTTP/curl regressions for partial downloads, range refusal, invalid ranges, changed validators and temporary-file cleanup; extend GPUtw recovery and cancellation regressions.
- Document separate user-scope MCP registration for the Claude Code CLI.

## 1.7.1 — 2026-11-01

- Reject invalid batch settings before launch, including fractional retry counts, non-finite numbers, zero timeouts, and relative segment output folders.
- Preserve cancellation across concurrent runner saves and check it before submitting another segment. Serialize batch creation to keep repeated batch IDs idempotent across adapter processes; use the full batch UUID in new client IDs.
- Bound retries after unknown submission outcomes and check exact prompt history before the recent 200-record window, reducing accidental duplicate generation after lost responses or busy-server history churn.
- Require explicit successful completion before downloading or reporting a drained successful queue. Treat malformed queue responses as unknown.
- Isolate downloaded outputs by batch and segment, distinguish identical names in different server folders, reject unsafe filenames, and use private temporary files and state files.
- Include the previously developed batch pipeline and watchdog in the public release. Downloads run in the background while independent prepared graphs wait behind existing users' jobs.
- Add release-review regressions for validation, cancellation, submission recovery, exact history, and output safety.
- Package releases from a clean verified staging copy so synced-folder Finder metadata cannot invalidate the distributed app signature.

- Default fresh installs to batch completion and problem alerts while preserving saved opt-outs; show macOS notification permission, system settings and a test button, and refresh permission when the app becomes active.
- Add **Connect Port 8090**: use a transient scoped GPUtw key to preserve/merge HTTP ports, add a missing port privately, obtain its owner-session handoff, verify ComfyUI, and save/select it for monitoring. Preserve existing access modes/passwords and reject handoffs for other services.
- Keep HTTP 404/502/503 proxy errors distinct from expired login; describe 404 as an observed response rather than proof of a disabled port.
- Add MCP/CLI `wait_for_completion` for one active long wait through brief reconnects, with explicit review/attention states; keep the existing short status wait compatible.
- Reconcile stale running/queued results against the current app snapshot and report completion-notification availability accurately.
- Separate status-check and production skill workflows: retrieve and QC completed outputs, then continue authorized dependent work; never auto-approve QC or promise idle-chat wakeup.
- Add regression coverage for terminal results, historical events, reconnects, cancellation, deadlines, stale states, notification settings and the read-only CLI. Adapter version 0.3.3.

## 1.7.0 — 2026-10-19

- Add managed agent batches: MCP tools `submit_batch`, `batch_status` and `cancel_batch` hand a manifest of ComfyUI API graphs to a detached runner (`batch_runner.py`) that outlives the agent. It submits one segment at a time behind other users' jobs, retries every HTTP call with backoff, uses a fixed `client_id` per segment and reconciles `/queue` and `/history` before any (re)submission so a lost `/prompt` response never duplicates work, resubmits prompts missing after a ComfyUI restart, downloads outputs with curl plus size and SHA256 verification, and persists state in `AgentBridge/batches/` so the app resumes it after a restart.
- Notify on server loss with a sleep/`caffeinate` hint and send Wake-on-LAN from the manifest or the app's saved Wake settings; notify on each finished segment, the finished batch, and anything that needs a person (`node_errors`, execution errors, repeatedly lost segments).
- Pipeline managed batches: keep one own segment running plus a configurable `pipeline_depth` (default 1) queued, download/verify outputs in the background, and never queue ahead of other users' jobs.
- Abort uploads and downloads that stay below `stall_bytes_per_second` (default 50 KB/s) for `stall_seconds` (default 20) and retry; downloads land in `.part` files and are renamed only after size and SHA256 checks.
- Record per-segment GPU execution intervals, gaps between segments and the total GPU idle time in `batch_status` and notifications.
- Add a watchdog: `expect_work` alerts (macOS notification plus `queue_idle_unexpected` event) when a queue stays empty while work is expected, including running managed batches; `heartbeat` (MCP or `server.py --heartbeat` from scripts) alerts with the last message when a batch script goes silent; subscribers get `queue_drained` with the last prompt ID and outputs when a queue empties after a successful job.
- Document the batch workflow and how to resolve the “AI agent integration heartbeat is missing or stale” error; bump the MCP adapter to 0.3.0.

## 1.6.7 — 2026-10-16

- Resolve menu-bar icon and label colors from AppKit's semantic label color at draw time, so they follow the status item's effective appearance instead of the app-wide light/dark mode.

## 1.6.6 — 2026-10-16

- Draw both the menu-bar icon and label with the same explicit appearance-aware color, including when a server is unavailable, so neither can render dark against a dark menu bar.

## 1.6.5 — 2026-10-16

- Draw the menu-bar queue count in a custom hit-test-transparent view so explicit white/black text colors render correctly in dark/light appearances.

## 1.6.4 — 2026-10-16

- Resolve the menu-bar label to explicit white or black from the effective macOS appearance so dark-mode counts stay visible.

## 1.6.3 — 2026-10-16

- Apply the adaptive foreground color directly to the menu-bar title, so queue counts remain visible in dark and light appearances.

## 1.6.2 — 2026-10-16

- Keep the menu-bar queue label readable by using the system-adaptive text color in normal states, while retaining orange for unavailable or unconfirmed status.

## 1.6.1 — 2026-10-15

- Reconcile subscribed job states with individual ComfyUI history records even when the batch history endpoint fails, and add an exact-job refresh command with verification source, timestamp, and diagnostic details.
- Report App notifications, active MCP event delivery, transport verification, and idle wake-up as separate capabilities so agents do not mistake user alerts for automatic chat wake-up.
- Clarify notification behavior in the agent settings and status views, and refine the menu-bar status display and queue controls.
- Add regressions for individual-history recovery, exact-job refresh, and notification capability reporting.

## 1.6.0 — 2026-10-11

- Monitor every saved server at once, with independent running/waiting counts, availability, and an optional notification when any server's queue becomes empty and ready for the next batch.
- Show available/total servers in the menu bar when several servers are monitored, with per-server details in the tooltip.
- Replace the fixed panel with a compact overview (search and an Available filter) and a resizable workspace window with a server sidebar, separate Queue/History views, and Connections/Notifications/Agents/App settings pages. Add standard Close (⌘W) and Minimize (⌘M) window commands.
- Add a local network scanner that finds ComfyUI on this Mac and nearby Wi-Fi/Ethernet devices on chosen ports, limited to a nearby /22 range and 48 concurrent probes.
- Reduce network load: the selected server is requested once per four-second refresh instead of twice, unselected healthy servers are polled every 12 seconds, and unreachable servers back off from 4 to 60 seconds. The refresh button still checks every server immediately.
- Send at most one disconnection notice per server every five minutes, so an unstable connection cannot flood Notification Center.
- Split the main source file into focused files and compile regression checks against them directly.

## 1.5.4 — 2026-10-10

- When an 8080/8090 GPUtw queue is empty, automatically check the paired port with a 30-second throttle and show any running or waiting work, without switching the monitored server.
- Distinguish a missing HTTP port (404), a required owner sign-in, and a temporary connection failure; point private-port sign-in to the dashboard's Other ports handoff.
- Keep manual connection review as the explicit step before changing the monitored port.
- Keep retrying an unavailable or expired monitored connection every four seconds, including while the menu or popover is being used.
- Clear stale address-validation warnings after a new connection is reviewed or successfully monitored, and keep connection feedback separate from queue-action results.
- Keep primary queue polling independent from slower progress, history, and Agent enrichment requests, and reject stale progress responses after the running job changes.
- Canonicalize saved server addresses so query strings, fragments, and equivalent trailing-slash variants cannot create duplicate profiles or retain handoff secrets.
- Harden Agent integration against malformed command starvation and unbounded completed-subscription retention, while reducing unchanged snapshot writes to a ten-second heartbeat.

## 1.5.3 — 2026-10-06

- Add GPUtw browser sign-in for private and password-protected ComfyUI services, with scoped authenticated queue/history/progress requests, media previews, and downloads.
- Review the service port, queue, and recent successful history before switching; preserve the current server when review is cancelled and retain custom GPUtw bookmark names.
- Distinguish a confirmed empty queue (`0`) from unavailable/stale data (`—`), required sign-in (`!`), and initial connection checks (`…`); reject malformed queue payloads and bypass local API caches.
- Add optional per-server Wake-on-LAN settings, manual UDP magic packets, and automatic waking for selected-server network failures with a two-minute retry limit.
- Add English, Traditional Chinese, Simplified Chinese, and Japanese remote setup tutorials covering GPUtw ports, status interpretation, login recovery, Wake-on-LAN, SSH, and remote progress installation.
- Extend isolated network, authentication, media, history/profile, and UDP regression checks. GPUtw connection review was also checked against a live instance; physical Mac wake compatibility remains environment-dependent.

## 1.5.2 — 2026-10-03

- Add absolute path copying for completed image and video outputs, with output-folder settings remembered per server endpoint.
- Support macOS/Linux, Windows drive, and UNC network paths; reject relative folders and output references containing parent traversal.
- Add English, Traditional Chinese, Simplified Chinese, and Japanese controls and output-path regression checks.

## 1.5.1 — 2026-10-03

- Add one-click installation of the bundled node progress extension for local ComfyUI installations, with restart guidance and multilingual settings.
- Stage extension files before installation and refuse existing destinations without deleting their contents when installation fails.
- Add detailed agent token-saving tutorials in English, Traditional Chinese, Simplified Chinese, and Japanese.

## 1.5.0 — 2026-10-02

- Add opt-in AI agent integration with a local stdio MCP adapter that recommends delegating monitoring to the app instead of repeated model queries.
- Persist exact-job subscriptions, output references, failure and batch events, and acknowledgments; recover subscribed jobs outside the UI history window.
- Add cancellable programmatic waits and experimental Claude channel delivery with an inbound verification probe. Standard desktop MCP clearly reports its lack of idle wakeup support.
- Add one-click Claude/Codex MCP registration with original-file backups, a stable adapter location, and independent success/failure feedback.
- Bundle adapter/setup instructions and add settings controls to copy MCP configuration. Add Swift/Python IPC and protocol regression tests.
- Install the shared Claude Code/Codex skill with backups; support connection checks, exact-job verification, and saved-subscription recovery.
- Add copy-ready skill usage examples and upgrade instructions to the English and translated README guides.

## 1.4.1 — 2026-10-02

- Replaced SwiftUI menu-bar scene ownership with a retained native NSStatusItem and transient SwiftUI popover.
- Bounded the menu-bar width and capped its visible count at 99+; the tooltip retains the exact total.
- Restore the item on wake and display reconfiguration. Reopening the running app restores its item and opens a normal queue window, usable when menu-bar space is exhausted.
- Explicitly link AVKit, fixing a native video-view superclass loading failure reproduced in the preview-window test.
- Output previews now open in a retained standalone window instead of a nested menu-bar popover; closing it stops playback and pending preview loads.
- Closing the fallback window keeps queue monitoring running. Status item placement remains controlled by macOS; notch/crowding cannot be forcibly bypassed.

## 1.4.0 — 2026-10-01

- Added opt-in native completion/batch, failure, and disconnection notifications with first-connection suppression and deduplication.
- Added image/video thumbnails, native media previews, output selection, and save-dialog downloads.
- Added searchable history with last-hour, last-day, today, and loaded-history filters over the newest 200 server records.
- Added named server bookmarks and quick switching from the panel header.
- Added observed runtime and median remaining-time estimates requiring three matching successful history records.
- Added failed/interrupted jobs and selectable server error details.
- Localized all new controls in English, Simplified Chinese, Traditional Chinese, and Japanese; refreshed English screenshots and usage guides.

## 1.3.0 — 2026-10-01

- Redesigned the panel with native materials, restrained list rows, compact typography, and settings in a gear popover.
- Added recently completed jobs with finish times and output filenames from ComfyUI history, refreshed every 15 seconds.
- Excluded failed/interrupted jobs; capped the list at 20 successful jobs from the newest 50 history records, with a 24-hour filter for dated entries.
- Updated English interface screenshots; retained the earlier desktop context capture with a version note.


## 1.2.0 — 2026-10-01

- Added Sparkle automatic update checks, downloads, installation, and a manual check button.
- Added multilingual update controls and required signed update feeds and archives.
- Added a Keychain-backed release packaging script and bundled Sparkle license.


## 1.1.0 — 2026-10-01

- Published a prebuilt Apple Silicon macOS app ZIP and SHA-256 checksum.

- Localized the macOS interface into Simplified Chinese, Traditional Chinese, and Japanese, including confirmations, recovery messages, accessibility labels, and update times. Documentation screenshots remain English.

- Added Simplified Chinese, Traditional Chinese, and Japanese README guides with language navigation and shared screenshots. The app interface remains English.

- Added a real macOS desktop context capture with a menu bar callout at the top of the README.

- Simplified the menu bar mark to three queue rows and a separate play triangle for small-size readability.

- Added a custom macOS app icon, matching panel branding, and a monochrome menu bar mark.
- Added native light/dark interface screenshots and a visual-first README.
- Added a reproducible screenshot capture build with isolated sample data and no server access.
- Kept the displayed update time in English across system locales.

## 1.0.0 — 2026-10-01

- Extracted the macOS queue helper into a standalone repository.
- Translated the interface, confirmation dialogs, errors, and installer into English.
- Added setup, usage, remote SSH, troubleshooting, API, and contributor documentation.
- Added an independent bundle identifier and `/comfyqueuebar/queue-progress` route.
- Reset the progress snapshot before registering each new prompt.
- Used a refresh symbol compatible with the declared macOS runtime target.
- Moved panel state into an observable object to avoid SwiftUI State macro/toolchain conflicts.
- Added isolated Python tests and macOS build verification through GitHub Actions.

This entry describes the source version. It does not imply a notarized binary release or a complete compatibility matrix.

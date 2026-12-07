import Foundation

let now = Date(timeIntervalSince1970: 1_800_000_000)
let running = """
[INFO] plugin loaded: valtz v0.1.0
{"asset":"a1","job":"j1","kind":"job.queued","op":"generate-video","title":"Bright clay robber"}
{"engine":"vpipe 0.1","job":"j1","kind":"job.started"}
[PROGRESS] 0% of 'denoise' completed at 00:08:35 (0/200)
[PROGRESS] 40% of 'denoise' completed at 00:09:17 (80/200)
"""
let job = ValtzParser.parseEventLog(name: "07a.events.jsonl", text: running, modifiedAt: now, now: now)!
precondition(job.id == "j1" && job.status == .running && job.percent == 40 && job.stage == "denoise")
precondition(job.step == 80 && job.totalSteps == 200 && job.source == .cli && job.title == "07a")
let stalled = ValtzParser.parseEventLog(name: "07a.events.jsonl", text: running, modifiedAt: now.addingTimeInterval(-901), now: now)!
precondition(stalled.status == .stalled)
let finished = running + "\n{\"asset\":\"a1\",\"job\":\"j1\",\"kind\":\"job.finished\"}\n"
let done = ValtzParser.parseEventLog(name: "05.events.jsonl", text: finished, modifiedAt: now.addingTimeInterval(-3600), now: now)!
precondition(done.status == .completed && done.percent == 100 && done.asset == "a1")
let failed = ValtzParser.parseEventLog(name: "x.events.jsonl", text: "{\"job\":\"j2\",\"kind\":\"job.started\"}\n{\"job\":\"j2\",\"kind\":\"job.failed\",\"error\":\"out of memory\"}", modifiedAt: now, now: now)!
precondition(failed.status == .failed && failed.error == "out of memory")
precondition(ValtzParser.parseEventLog(name: "empty.events.jsonl", text: "[INFO] nothing yet", modifiedAt: now, now: now) == nil)

let listing = "@@FILE 1800000000 07a.events.jsonl\n" + running + "\n@@FILE 1799990000 05.events.jsonl\n" + finished
let jobs = ValtzParser.parseRemoteListing(listing, now: now)
precondition(jobs.count == 2 && jobs[0].status == .running && jobs[1].status == .completed)
let snapshot = ValtzSnapshot(jobs: jobs, checkedAt: now)
precondition(snapshot.badge == "V40%" && snapshot.completedCount == 1 && snapshot.failedCount == 0)
precondition(ValtzSnapshot().badge == nil)

let videos = """
{"data":[{"created_at":1796558918,"error":null,"id":"video_1","model":"minimax-h3-fl2va","progress":100,"size":"1088x608","status":"completed"},
{"id":"video_2","model":"minimax-h3-fl2va","progress":35,"status":"in_progress"},{"id":"video_3","status":"queued"},
{"id":"video_4","status":"failed","error":{"message":"bad input"}}],"object":"list"}
"""
let server = try! ValtzParser.parseVideos(Data(videos.utf8))
precondition(server.map(\.status) == [.completed, .running, .queued, .failed])
precondition(server[1].percent == 35 && server[0].title == "minimax-h3-fl2va · 1088x608" && server[3].error == "bad input")
precondition((try? ValtzParser.parseVideos(Data("{}".utf8))) == nil)
precondition(ValtzParser.shellQuote("/a b/it's") == "'/a b/it'\\''s'")
let withVideos = listing + "\n@@MP4 bbq_07a_s26120701.mp4\n@@MP4 bbq_05_s26120701.mp4\n@@MP4 other.mov"
let matched = ValtzParser.parseRemoteListing(withVideos, now: now)
precondition(matched[0].outputFile == nil && matched[1].outputFile == "bbq_05_s26120701.mp4" && matched[1].hasPreview)
precondition(ValtzParser.matchOutput(segment: "07a.events.jsonl", videos: ["bbq_07ab_x.mp4", "07a.mp4"]) == "07a.mp4")
precondition(ValtzParser.matchOutput(segment: "7.events.jsonl", videos: ["bbq_07_s1.mp4"]) == nil)
precondition(server[0].hasPreview && !server[1].hasPreview)
precondition(ValtzParser.matchOutput(segment: "06.events.jsonl", videos: ["hq_06.mov", "bbq_06_s1.mp4"]) == "bbq_06_s1.mp4")
let nested = "@@FILE 1800000000 Valtz Nutcracker v1/07-26120724.events.jsonl\n" + finished
    + "\n@@MP4 Valtz BBQ v1/bbq_07_s26120724.mp4\n@@MP4 Valtz Nutcracker v1/nc_07_241f_s26120724_valtz.mp4"
let nut = ValtzParser.parseRemoteListing(nested, now: now)[0]
precondition(nut.title == "Nutcracker v1 · 07-26120724" && nut.subfolder == "Valtz Nutcracker v1")
precondition(nut.outputFile == "Valtz Nutcracker v1/nc_07_241f_s26120724_valtz.mp4")
precondition(ValtzParser.matchOutput(segment: "07-26120724", videos: ["nc_07_241f_s99_valtz.mp4"]) == nil)
print("Valtz parsing passed: valtzctl events, progress, stall, failure, SSH listing, /v1/videos and badge")

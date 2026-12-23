import SwiftUI
import ServiceManagement

struct Job: Identifiable {
    var id: String { path }
    let label, path, domain, schedule: String
    let log: String?
    var loaded = false
    var pid: String?
    var exit: String?
    var editable: Bool { path.hasPrefix(NSHomeDirectory()) }
    var failed: Bool { loaded && exit != nil && exit != "0" && !exit!.hasPrefix("(") }
    var status: String {
        if !loaded { return "not loaded" }
        var s = pid.map { "runs (pid \($0))" } ?? "waits"
        if let e = exit { s += e.hasPrefix("(") ? " · never exited" : " · last exit \(e)" }
        return s
    }
}

@discardableResult
func launchctl(_ args: [String]) -> (code: Int32, out: String) {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    p.arguments = args
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return (-1, "\(error)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}

func schedule(_ d: [String: Any]) -> String {
    var parts: [String] = []
    let cal = d["StartCalendarInterval"]
    let entries = (cal as? [[String: Int]]) ?? (cal as? [String: Int]).map { [$0] } ?? []
    let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    for e in entries {
        var s = e["Weekday"].map { days[$0 % 7] } ?? e["Day"].map { "day \($0)" } ?? "daily"
        if let h = e["Hour"] { s += String(format: " %02d:%02d", h, e["Minute"] ?? 0) }
        else if let m = e["Minute"] { s = "hourly at :" + String(format: "%02d", m) }
        parts.append(s)
    }
    if let n = d["StartInterval"] as? Int { parts.append(n >= 3600 ? "every \(n / 3600) h" : "every \(n) s") }
    if d["RunAtLoad"] as? Bool == true { parts.append("at load") }
    if d["KeepAlive"] != nil && d["KeepAlive"] as? Bool != false { parts.append("keep alive") }
    return parts.isEmpty ? "on demand" : parts.joined(separator: ", ")
}

func loadJobs() -> [Job] {
    let gui = "gui/\(getuid())"
    let dirs = [(NSHomeDirectory() + "/Library/LaunchAgents", gui),
                ("/Library/LaunchAgents", gui), ("/Library/LaunchDaemons", "system")]
    return dirs.flatMap { dir, domain -> [Job] in
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []
        return files.filter { $0.hasSuffix(".plist") }.sorted().compactMap { file in
            let path = dir + "/" + file
            guard let d = NSDictionary(contentsOfFile: path) as? [String: Any],
                  let label = d["Label"] as? String else { return nil }
            var job = Job(label: label, path: path, domain: domain, schedule: schedule(d),
                          log: (d["StandardErrorPath"] ?? d["StandardOutPath"]) as? String)
            let r = launchctl(["print", "\(domain)/\(label)"])
            job.loaded = r.code == 0
            for line in r.out.split(separator: "\n") where line.hasPrefix("\t") && !line.hasPrefix("\t\t") {
                let kv = line.dropFirst().components(separatedBy: " = ")
                if kv.count == 2 && kv[0] == "pid" { job.pid = kv[1] }
                if kv.count == 2 && kv[0] == "last exit code" { job.exit = kv[1] }
            }
            return job
        }
    }
}

final class Store: ObservableObject {
    @Published var jobs: [Job] = []
    @Published var error = ""
    @Published var atLogin = SMAppService.mainApp.status == .enabled
    private var timer: Timer?

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.refresh() }
    }
    func refresh() {
        DispatchQueue.global().async {
            let jobs = loadJobs()
            DispatchQueue.main.async { self.jobs = jobs }
        }
    }
    func act(_ args: [String]) {
        let r = launchctl(args)
        error = r.code == 0 ? "" : r.out.trimmingCharacters(in: .whitespacesAndNewlines)
        refresh()
    }
    func setAtLogin(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { self.error = error.localizedDescription }
        atLogin = SMAppService.mainApp.status == .enabled
    }
}

struct Row: View {
    let job: Job
    let store: Store
    var body: some View {
        HStack {
            Circle().fill(job.failed ? Color.red : job.loaded ? Color.green : Color.gray).frame(width: 8, height: 8)
            VStack(alignment: .leading) {
                Text(job.label).lineLimit(1)
                Text("\(job.schedule) · \(job.status)").font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Menu("…") {
                if job.editable && job.loaded {
                    Button("Run now") { store.act(["kickstart", "\(job.domain)/\(job.label)"]) }
                    Button("Unload") { store.act(["bootout", "\(job.domain)/\(job.label)"]) }
                }
                if job.editable && !job.loaded {
                    Button("Load") { store.act(["bootstrap", job.domain, job.path]) }
                }
                if let log = job.log, FileManager.default.fileExists(atPath: log) {
                    Button("Open log") { NSWorkspace.shared.open(URL(fileURLWithPath: log)) }
                }
                Button("Show file") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: job.path)]) }
            }.fixedSize()
        }
    }
}

struct Panel: View {
    @ObservedObject var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("My jobs").font(.headline)
                    ForEach(store.jobs.filter { $0.editable }) { Row(job: $0, store: store) }
                    Text("System-wide (read only)").font(.headline).padding(.top, 6)
                    ForEach(store.jobs.filter { !$0.editable }) { Row(job: $0, store: store) }
                }.padding(.trailing, 8)
            }.frame(height: 360)
            if !store.error.isEmpty { Text(store.error).font(.caption).foregroundColor(.red) }
            Divider()
            HStack {
                Toggle("Open at login", isOn: Binding(get: { store.atLogin }, set: { store.setAtLogin($0) }))
                Spacer()
                Button("Refresh") { store.refresh() }
                Button("Quit") { NSApp.terminate(nil) }
            }
        }.padding(12).frame(width: 440).onAppear { store.refresh() }
    }
}

struct MonitorApp: App {
    @StateObject var store = Store()
    var body: some Scene {
        MenuBarExtra {
            Panel(store: store)
        } label: {
            Image(systemName: store.jobs.contains { $0.editable && $0.failed } ? "exclamationmark.triangle" : "clock")
        }.menuBarExtraStyle(.window)
    }
}

if CommandLine.arguments.contains("--list") {
    for j in loadJobs() { print("\(j.label) | \(j.schedule) | \(j.status)") }
} else {
    MonitorApp.main()
}

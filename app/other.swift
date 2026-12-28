import AppKit
// 网易云、QQ 音乐这些没给别的软件留口子，改从系统的「正在播放」里看；读的活交给 now.js，只在名单里的软件开着时才跑
@MainActor final class Other {
    static var names = ["com.netease.163music": "网易云音乐", "com.tencent.QQMusicMac": "QQ 音乐", "com.kugou.mac.Music": "酷狗音乐", "com.kugou.kugou1002": "酷狗音乐", "com.kugou.kgyouth": "酷狗概念版", "com.wenyu.kwplayermac": "酷我音乐", "cn.wenyu.bodian.bodianPc": "波点音乐", "com.soda.music": "汽水音乐", "cn.toside.music.desktop": "洛雪音乐", "com.github.th-ch.youtube-music": "YouTube Music", "com.kkbox.electron-app": "KKBOX", "com.amazon.music": "Amazon Music", "com.tidal.desktop": "TIDAL", "com.foobar2000.mac": "foobar2000", "com.coppertino.Vox": "VOX", "com.swinsian.Swinsian": "Swinsian"]
    static var rough: Set = ["com.netease.163music", "com.tencent.QQMusicMac", "cn.wenyu.bodian.bodianPc"]     // 这几家只报到整秒，还会前后晃
    var also: Set<String> = []      // Spotify、Apple Music 直接问读不到的时候，也从这里看
    static var asked = ["com.spotify.client", "com.apple.Music"]
    struct Hit { var song: Song, pos: Double, on: Bool, stamp: Double, rough: Bool }
    var proc: Process?, rest = Data(), got: [String: Any] = [:], pics: [String: Data] = [:], born = Date.distantPast
    func look() {      // 名单里的软件开着就读，都关了就停
        let on = NSWorkspace.shared.runningApplications.contains { Other.names[$0.bundleIdentifier ?? ""] != nil || also.contains($0.bundleIdentifier ?? "") }
        if !on { stop(); return }; if proc?.isRunning == true || Date().timeIntervalSince(born) < 5 { return }; stop(); born = Date()
        guard let u = Bundle.main.url(forResource: "now", withExtension: "js") else { return }
        let p = Process(), o = Pipe(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); p.arguments = ["-l", "JavaScript", u.path, (Other.names.keys.sorted() + Other.asked).joined(separator: ",")]; p.standardOutput = o; p.standardError = FileHandle.nullDevice
        o.fileHandleForReading.readabilityHandler = { h in let d = h.availableData; if d.isEmpty { h.readabilityHandler = nil } else { Task { @MainActor in self.take(d) } } }
        do { try p.run(); proc = p } catch {}
    }
    func stop() { proc?.terminate(); proc = nil; rest = Data(); got = [:]; clock = Clock() }
    func take(_ d: Data) {
        rest += d
        while let i = rest.firstIndex(of: 10) { let l = rest[rest.startIndex..<i]; rest = Data(rest[rest.index(after: i)...]); if let o = (try? JSONSerialization.jsonObject(with: l)) as? [String: Any] { tick(o) } }
    }
    func tick(_ o: [String: Any]) {
        got = o; guard let n = o["name"] as? String, !n.isEmpty else { hit = nil; return }
        let g = { (k: String) in (o[k] as? NSNumber)?.doubleValue }, app = o["app"] as? String ?? ""; if Other.asked.contains(app), !also.contains(app) { hit = nil; return }; let on = o["on"] as? Bool ?? false, t = g("t") ?? Date().timeIntervalSince1970
        // 有的软件在每个字后面夹看不见的字符
        let tidy = { (k: String) in (o[k] as? String ?? "").replacingOccurrences(of: "\u{200B}", with: "").trimmingCharacters(in: .whitespacesAndNewlines) }
        let s = Song(id: app + "|" + tidy("name") + "|" + tidy("artist"), name: tidy("name"), artist: tidy("artist"), album: tidy("album"), length: (g("length") ?? 0).rounded())
        if let p = o["pic"] as? String, let d = Data(base64Encoded: p) { pics = [s.id: d] }
        hit = Hit(song: s, pos: clock.at(s.id, g("at"), g("stamp"), on, t, s.length, Other.rough.contains(app)), on: on, stamp: t * 1000, rough: Other.rough.contains(app))
    }
    var hit: Hit?, clock = Clock()
}
// 把播放器报的数换算成「现在唱到第几秒」：有的只在开头报一次，有的每秒报一次但只到整秒，有的干脆不报
struct Clock {
    var key = "", base = 0.0, since = 0.0, held = 0.0, last = 0.0, was = false, offs: [Double] = []
    static func mid(_ a: [Double]) -> Double { let s = a.sorted(); return (s[(s.count - 1) / 2] + s[s.count / 2]) / 2 }
    mutating func at(_ song: String, _ at: Double?, _ stamp: Double?, _ on: Bool, _ t: Double, _ length: Double, _ rough: Bool) -> Double {
        let k = "\(song)|\(at ?? -1)|\(at == nil ? 0 : stamp ?? 0)"
        if k != key { if !k.hasPrefix(song + "|") || !key.hasPrefix(song + "|") { offs = [] }; key = k; base = at ?? 0; since = at == nil ? t : min(stamp ?? t, t); held = on ? 0 : t - since }
        else if !on { held += (t - last) * (was ? 0.5 : 1) } else if !was { held += (t - last) * 0.5 }     // 停着的时间不算
        last = t; was = on; var p = base + t - since - held
        if rough { if !on { offs = [] } else { let o = p - t; if !offs.isEmpty, abs(o - Clock.mid(offs)) > 2.2 { offs = [] }; offs = (offs + [o]).suffix(17); p = Clock.mid(offs) + t }; p += 0.5 }
        return length > 0 ? min(p, length) : p
    }
}

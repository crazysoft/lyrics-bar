import AppKit
// 连用户电脑上的 AI 助手（Claude 桌面版、Codex、WorkBuddy 这类能读写文件的）：软件把封面和问题放进一个小文件夹，助手看完把答案写回来，软件自己换上；用户只说一次，助手那边跑着 watch.sh，放到没配过的专辑软件写一个 need.txt，助手就接着配
@MainActor final class Mate {
    unowned let app: App; var dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".lyrics-bar"), sent: [String: Song] = [:], last: String?, slip = 0, now = "", born = Date(), called = false      // now 是正在放的这张的编号，born 是从什么时候开始放的，called 是喊过助手了
    init(_ a: App) { app = a }
    var on: Bool { D.bool(forKey: "mate") }
    var line: String { "请先读 \(dir.path)/guide.md，照里面写的给歌词条配专辑" }
    // 助手还在不在盯：脚本每三秒动一下 alive.txt；喊过以后正在配的那几分钟，脚本停着也算在
    func age(_ n: String) -> Double { ((try? FileManager.default.attributesOfItem(atPath: at(n).path))?[.modificationDate] as? Date).map { Date().timeIntervalSince($0) } ?? 1e9 }
    var here: Bool { on && (age("alive.txt") < 15 || age("seen.txt") < 180) }
    func at(_ n: String) -> URL { dir.appendingPathComponent(n) }
    func drop(_ n: String) { try? FileManager.default.removeItem(at: at(n)) }
    @discardableResult func write(_ n: String, _ s: String) -> Bool { (try? Data(s.utf8).write(to: at(n), options: .atomic)) != nil }
    // 用户点过「复制这句话」才建这个文件夹
    func start() -> Bool {
        guard (try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])) != nil, files() else { return false }
        D.set(true, forKey: "mate"); last = nil; lay(); return true
    }
    func files() -> Bool { for (n, x) in [("guide", "md"), ("watch", "sh")] { guard let u = Bundle.main.url(forResource: n, withExtension: x), let g = try? String(contentsOf: u, encoding: .utf8), write("\(n).\(x)", g.replacingOccurrences(of: "{DIR}", with: dir.path)) else { return false } }; return true }
    // 换歌就把这张专辑的封面和问题放进去
    func lay() {
        guard on else { return }; let s = app.song, none = s.id.isEmpty, own = app.owned, d = app.art0.flatMap { Data(base64Encoded: String($0.dropFirst(23))) }.flatMap { AI.small($0) }, k = none ? "" : "\(AI.tag(s))|\(own)|\(d != nil)"
        guard k != last else { return }; if last == nil { if !FileManager.default.fileExists(atPath: dir.path) { _ = start(); return }; _ = files() }     // 软件更新过，说明和脚本也换成新的
        last = k; slip = 0; now = ""; born = Date(); called = false; for n in ["cover.jpg", "answer.json", "result.txt", "need.txt"] { drop(n) }
        if none { write("ask.txt", "现在不用配：还没在放歌\n"); return }
        if own { write("ask.txt", "现在不用配：《\(s.album.isEmpty ? s.name : s.album)》软件里已经单独做过了\n"); return }
        let id = sent.first { AI.tag($0.value) == AI.tag(s) }?.key ?? String(UInt32.random(in: 0x100000...0xffffff), radix: 16); sent[id] = s; now = d == nil ? "" : id
        if let d { try? d.write(to: at("cover.jpg"), options: .atomic) }; write("ask.txt", AI.question(s, app.faces, app.drawn, to: id))
    }
    // 用户嫌这张不好看，换个编号让助手重新配
    func again() { sent = sent.filter { AI.tag($0.value) != AI.tag(app.song) }; last = nil; lay(); if !now.isEmpty { called = write("need.txt", now) } }
    // 每秒看一眼：没配过的专辑放够十五秒就喊助手，切歌切得快的不喊；助手写回来了就换上
    func look() async {
        guard on else { return }
        if !called, !now.isEmpty, Date().timeIntervalSince(born) > 15, app.link == nil, app.auto, app.look == "跟着封面", AI.kept[AI.tag(app.song)] == nil { called = write("need.txt", now) }
        guard let n = (try? FileManager.default.attributesOfItem(atPath: at("answer.json").path))?[.size] as? Int, n > 0 else { return }
        func tell(_ t: String, _ bad: Bool = false) { slip = 0; drop("answer.json"); drop("need.txt"); write("result.txt", t + "\n"); app.setup?.tell(t, bad) }
        guard n < 65536, let t = try? String(contentsOf: at("answer.json"), encoding: .utf8), var o = AI.read(t) else { slip += 1; if slip > 2 { tell("没配成：answer.json 里没找到配好的样子，照 ask.txt 最后列的那些项重新写一个 JSON", true) }; return }     // 可能刚写到一半，多等两秒
        guard let s = sent[(o["id"] as? String ?? "").trimmingCharacters(in: .whitespaces)] else { tell("没配成：编号对不上，重新读 ask.txt，把里面的编号原样填进 id", true); return }
        guard let f = o["font"] as? String, app.faces.contains(where: { $0[0] == f }) else { tell("没配成：font 要从字体表里挑，一个字都不能差", true); return }
        o["id"] = nil; await app.put(s, o); let w = App.tidy(o["why"] as? String ?? ""), now = AI.tag(app.song) == AI.tag(s)
        if app.auto, now, app.look != "AI 配的" { tell("没配成：这套样子画不出来，检查一下颜色和每一项的写法", true); return }
        tell((!app.auto ? "配好了，在 ♪ 里打开「样子跟着专辑走」就能看到" : now ? "配好了，歌词已经换上" : "配好了，下次放到《\(s.album.isEmpty ? s.name : s.album)》就是这个样子") + (w.isEmpty ? "" : "\n这张：" + w)); app.setup?.fresh()
    }
}

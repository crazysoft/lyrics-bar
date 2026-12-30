import AppKit
// 自查用，正式版不编进去
extension App {
    // 自查 AI 这条路：--aitest 题目.json，每题有歌、封面、样子（或者去问 --aiurl 那个本机假服务器）
    func aitest() async {
        func arg(_ k: String) -> String? { CommandLine.arguments.firstIndex(of: k).map { CommandLine.arguments[$0 + 1] } }
        let L = (try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: arg("--aitest")!)))) as! [[String: Any]], demo = try! String(contentsOf: Bundle.main.url(forResource: "demo", withExtension: "lrc")!, encoding: .utf8)
        if arg("--out") != nil { try! JSONSerialization.data(withJSONObject: ["faces": faces, "drawn": drawn, "prompt": AI.prompt(Song(id: "1", name: "歌", artist: "人", album: "专辑"), faces, AI.form(faces.map { $0[0] }, drawn + AI.icons.keys.sorted()))]).write(to: URL(fileURLWithPath: arg("--out")!)) }
        for (n, x) in L.enumerated() {
            let g = { (k: String) in x[k] as? String ?? "" }, s = Song(id: "t\(n)", name: g("name"), artist: g("artist"), album: g("album")), d = try! Data(contentsOf: URL(fileURLWithPath: g("cover"))), art = App.pack(d); song = s; art0 = art; genre = x["genre"] as? [String] ?? []; auto = true
            if let u = arg("--aiurl") { link = Link(id: g("maker").isEmpty ? "other" : g("maker"), key: "test-key", model: g("model"), url: u + "/" + g("case") + "/chat/completions"); halt = false }
            await js("card", s.name, s.artist, art); await js("song", x["lrc"] as? String ?? demo); await js("clock", 9, false, 0); await dress(s, art); let a = look; try? await Task.sleep(nanoseconds: 500_000_000); if arg("--aiurl") == nil { await snap("\(n)_兜底") }
            if let o = x["look"] as? [String: Any] { await wear(o, false); try? await Task.sleep(nanoseconds: 500_000_000); await snap("\(n)_AI"); print(s.album, "|", a, "→", look, "|", aiSay, "| 画一句", Int(await js("bench", "remember to fold the paper before you say goodnight") as? Double ?? 0), "毫秒") }
            if arg("--aiurl") != nil { for _ in 0..<400 where !asking.isEmpty { try? await Task.sleep(nanoseconds: 100_000_000) }; print(g("case"), "|", look, "|", aiSay, "| 停下等改", halt) }
        }
        if arg("--out") != nil {
            // 设置窗口画成图，不弹出来
            drawSetup()
            // 钥匙存、读、删
            print("钥匙", Keys.set("self-check", "abc 123"), Keys.get("self-check") ?? "读不到", Keys.set("self-check", nil), Keys.get("self-check") ?? "删掉了")
            // 右上角菜单
            menuNeedsUpdate(item.menu!); print("没连 AI 的菜单", item.menu!.items.map { $0.title }); link = Link(id: "zhipu", key: "x", model: "", url: ""); menuNeedsUpdate(item.menu!); print("连了 AI 的菜单", item.menu!.items.prefix(9).map { $0.title }); link = nil
            // 唱到一半 AI 配好了：这一句不动，下一句才换
            await js("skin", "a", "b", "c", art0!, ""); await js("clock", 3.2, true); try? await Task.sleep(nanoseconds: 900_000_000); await wear(L[0]["look"] as! [String: Any], true); await js("gap"); var log: [String] = []
            for _ in 0..<14 { let t = await js("pos", 0) as? Double ?? 0, f = await js("which") as? String ?? "?"; log.append(String(format: "%.1f秒 %@", t, f)); try? await Task.sleep(nanoseconds: 200_000_000) }; print("中途换", log, "最长一帧", Int(await js("gap") as? Double ?? 0), "毫秒"); await js("clock", 0, false)
        }
        if let base = arg("--gpt") { await gpt(base) }
        if arg("--flow") != nil {
            // 走一遍：贴钥匙 → 试一下 → 存好 → 重新读出来 → 断开
            let s = song; AI.kept = [:]; let w = Setup(self); w.turn(3); w.who.selectItem(at: 7); w.pick(); w.tryIt(); print("什么都不填:", w.say.stringValue); w.addr.stringValue = "http://example.com/v1"; w.key.stringValue = "k"; w.tryIt(); print("http 外网:", w.say.stringValue)
            w.addr.stringValue = arg("--flow")! + "/nomodel"; w.key.stringValue = "test-key"; w.model.stringValue = "m1"; w.tryIt(); while !w.go.isEnabled { try? await Task.sleep(nanoseconds: 100_000_000) }; print("模型名错:", w.say.stringValue, w.model.objectValues, "存了吗", D.string(forKey: "ai") ?? "没存")
            w.addr.stringValue = arg("--flow")! + "/ok"; w.key.stringValue = " test-key\n"; w.model.stringValue = "m1"; w.tryIt(); while !w.go.isEnabled { try? await Task.sleep(nanoseconds: 100_000_000) }; let l = Link.saved(); print("试通了:", w.say.stringValue.replacingOccurrences(of: "\n", with: " / "), "| 读回来", l?.id ?? "-", l?.key ?? "-", l?.model ?? "-", "| 这张已经换上", look, "| 钥匙框清空", w.key.stringValue.isEmpty)
            AI.keep(s, ["font": "didot", "fill": ["#ffffff"]], save: true); let back = try? JSONSerialization.jsonObject(with: Data(contentsOf: AI.file)) as? [String: Any]; print("存档:", back?.keys.sorted() ?? [], "权限窗口高", Int(w.win.frame.height))
            w.addr.stringValue = "https://example.com/v1"; w.key.stringValue = ""; w.tryIt(); print("换成外网地址没贴钥匙:", w.say.stringValue, "| 发出去了吗", !w.go.isEnabled)
            w.addr.stringValue = arg("--flow")! + "/fence"; w.key.stringValue = ""; w.model.stringValue = "m1"; w.tryIt(); while !w.go.isEnabled { try? await Task.sleep(nanoseconds: 100_000_000) }; print("换成本机地址没贴钥匙:", w.say.stringValue.components(separatedBy: "\n")[0])
            w.addr.stringValue = arg("--flow")! + "/ok"; w.key.stringValue = "test-key"; w.tryIt(); while !w.go.isEnabled { try? await Task.sleep(nanoseconds: 100_000_000) }; w.key.stringValue = ""; w.tryIt(); while !w.go.isEnabled { try? await Task.sleep(nanoseconds: 100_000_000) }; print("地址没变没贴钥匙:", w.say.stringValue.components(separatedBy: "\n")[0]); w.key.stringValue = String(repeating: "k", count: 200); print("长钥匙单行", w.key.usesSingleLineMode, w.key.cell?.wraps ?? true, Int(w.key.frame.height)); w.key.stringValue = ""
            w.cut(); print("断开:", w.say.stringValue, Link.saved() == nil, Keys.get("other") ?? "钥匙没了")
        }
        fflush(stdout); NSApp.terminate(nil)
    }
}
extension App {
    // ChatGPT 会员这条路，对着假服务器走一遍；「浏览器」用一次普通的网页请求代替
    func gpt(_ base: String) async {
        let s = song; AI.kept = [:]; Member.show = { u in URLSession.shared.dataTask(with: u) { d, _, _ in print("   网页上写:", String(decoding: d ?? Data(), as: UTF8.self).components(separatedBy: "\">").last ?? "") }.resume() }
        func way(_ c: String) { Member.root = base + "/" + c; Member.api = base + "/" + c + "/v1" }
        func reset() { Member.forget(); _ = Member.keep(nil); link = nil; halt = false; look = "跟着封面"; AI.kept = [:] }
        for c in ["ok", "denied", "stray", "noscope", "badsig", "nonce", "aud", "expired", "token500", "swap"] {
            reset(); way(c); let w = Setup(self); w.turn(1); await w.gpt()
            print("登录", c, "|", w.say.stringValue.replacingOccurrences(of: "\n", with: " / "), "| 连上", link?.id ?? "没有", link?.model ?? "", "| 存了通行证", Keys.get("chatgpt") != nil, "| 样子", look, "| 能选", w.gptModel.itemTitles)
        }
        reset(); way("ok"); let w = Setup(self); w.turn(1); await w.gpt(); let first = D.string(forKey: "gptClient") ?? ""
        // 重开软件能不能读回来
        Member.pass = Keys.get("chatgpt").flatMap { try? JSONDecoder().decode(Pass.self, from: Data($0.utf8)) }; print("重开软件:", Link.saved()?.id ?? "没读回来", Link.saved()?.model ?? "")
        for c in ["ok", "limit", "limit200", "free", "e401", "e403", "badmodel", "cut", "always503", "junk"] { way(c); halt = false; do { let o = try await AI.look(link!, s, Data(base64Encoded: String(art0!.dropFirst(23)))!, faces, drawn); print("配", c, "| 成", o["font"] ?? "") } catch { let e = error as? AIError; print("配", c, "| 没成:", e?.say ?? "\(error)", "| 停下等改", e?.stop ?? false) } }
        // 快到期时同时来三个，只该续一次
        way("ok"); Member.pass?.until = Date(); async let a = try? Member.token(), b = try? Member.token(), d = try? Member.token(); print("续期:", await [a ?? "-", b ?? "-", d ?? "-"], "新的续期码", Member.pass?.refresh ?? "-")
        way("always503"); Member.pass?.until = Date(); do { _ = try await Member.token(); print("续期 503 居然成了") } catch { print("续期时断网:", (error as? AIError)?.say ?? "", "| 通行证还在", Member.pass != nil) }
        way("dead"); Member.pass?.until = Date(); do { _ = try await Member.token(); print("续期 dead 居然成了") } catch { print("续期码失效:", (error as? AIError)?.say ?? "", "| 通行证还在", Member.pass != nil, "| 登记号还在", D.string(forKey: "gptClient") == first) }
        // 再登一次要用原来那个登记号；换了账号要说清楚
        way("ok"); await w.gpt(); print("再登一次:", w.say.stringValue.components(separatedBy: "\n")[0], "| 登记号没变", D.string(forKey: "gptClient") == first); w.logoutGPT(); try? await Task.sleep(nanoseconds: 600_000_000); print("退出:", w.say.stringValue, "| 通行证", Keys.get("chatgpt") ?? "没了", "| 连着", link?.id ?? "没连")
        way("other"); await w.gpt(); print("换个账号:", w.say.stringValue, "| 连着", link?.id ?? "没连"); way("ok"); await w.gpt(); print("再点一次:", w.say.stringValue.components(separatedBy: "\n")[0])
        // 复制粘贴
        reset(); await dress(s, art0); let h = Setup(self), pb = NSPasteboard.general, had = pb.string(forType: .string); h.turn(2); print("粘贴页:", h.album.stringValue, "能点", h.copyArt.isEnabled)
        h.takeArt(); print("封面在剪贴板里", NSImage(pasteboard: pb)?.size ?? .zero); song = Song(id: "x2", name: "另一首", artist: "另一个人", album: "另一张"); h.fresh(); print("中途换歌:", h.album.stringValue); h.takeAsk(); let q = pb.string(forType: .string) ?? ""; print("问题", q.count, "字，问的还是原来那张", q.contains(s.album) && !q.contains("另一张")); pb.clearContents(); if let had { pb.setString(had, forType: .string) }
        await h.back(q); print("贴成问题:", h.say.stringValue); await h.back("我看不到图片哦"); print("贴了闲聊:", h.say.stringValue); await h.back("   "); let one = String(decoding: try! JSONSerialization.data(withJSONObject: ["font": "didot", "fill": ["#ffffff"], "why": "照封面的白字"]), as: UTF8.self)
        await h.back("好的：\n```json\n" + one + "\n```\n喜欢吗"); print("贴对了:", h.say.stringValue.replacingOccurrences(of: "\n", with: " / "), "| 存到了", AI.kept.keys.sorted(), "| 没动现在这首", look, "| 框清空", h.paste.stringValue.isEmpty)
        song = s; h.fresh(); await h.back(one.replacingOccurrences(of: "\"", with: "”")); print("弯引号:", h.say.stringValue.replacingOccurrences(of: "\n", with: " / "), "|", look); menuNeedsUpdate(item.menu!); print("菜单", item.menu!.items.prefix(7).map { $0.title }); reset()
        for x in ["chatgpt"] { Keys.set(x, nil) }
    }
}
extension App {
    // 开机水印：出来、停住、消失，放歌词的时候也看一眼
    func markTest() async {
        await showDemo(); await js("clock", 9, true, 0); await js("mark"); let see = "(()=>{const w=document.getElementById('w');return w?getComputedStyle(w).opacity:'没有了'})()"
        for (n, t) in [0.3, 2.7, 1.5, 2.0].enumerated() { try? await Task.sleep(nanoseconds: UInt64(t * 1_000_000_000)); print("第 \(n) 次看", (try? await web.evaluateJavaScript(see)) ?? "-"); await snap("水印\(n)") }
        await js("song", ""); await js("song", try! String(contentsOf: Bundle.main.url(forResource: "demo", withExtension: "lrc")!, encoding: .utf8)); await js("layout", "top"); print("换歌、换排法以后", (try? await web.evaluateJavaScript(see)) ?? "-"); fflush(stdout); NSApp.terminate(nil)
    }
}
extension App {
    // 接别的播放器：旁边放着一个不出声的假播放器，看读到的歌和秒数对不对
    func npTest() async {
        scripted = false; Other.names["studio.antibes.fakeplayer"] = "假播放器"; let end = Date().addingTimeInterval(24); var seen = ""
        while Date() < end { if other.hit?.song.name == "整秒还晃" || Date() > end.addingTimeInterval(-14.5) { Other.rough.insert("studio.antibes.fakeplayer") }; await poll(); let t = Date().timeIntervalSince1970, p = await js("pos", t * 1000) as? Double ?? -1; print(String(format: "%.3f", t), song.name.isEmpty ? "没在放" : song.name, String(format: "%.2f", p), playing ? "在放" : "停着", art0 == nil ? "没封面" : "有封面"); if song.id != seen { seen = song.id; await snap("np_\(song.name)") }; try? await Task.sleep(nanoseconds: 500_000_000) }
        for x in [("孙燕姿", "遇见", 210.0), ("周杰伦/费玉清", "千里之外", 256), ("邓紫棋", "光年之外（《太空旅客》电影中文主题曲）", 235), ("Olivia Rodrigo", "vampire", 220), ("没有这个人", "没有这首歌", 200)] { let l = await App.lyrics(Song(id: "x", name: x.1, artist: x.0, album: "", length: x.2)); print("找歌词", x.0, x.1, l.map { "\($0.split(separator: "\n").count) 行" } ?? "没有") }
        for x in [("孙燕姿", "遇见", "The Moment", 210.0), ("周杰伦", "晴天", "叶惠美", 269), ("告五人", "爱人错过", "", 292), ("G.E.M. 邓紫棋", "光年之外", "光年之外", 235), ("没有这个人", "没有这首歌", "", 200)] { let s = Song(id: "a|b", name: x.1, artist: x.0, album: x.2, length: x.3), u = await App.apple(s), f = await App.face(s); print("找封面", x.0, x.1, u?.components(separatedBy: "/").suffix(2).joined(separator: "/") ?? "没有", "头像", f == nil ? "没有" : "有") }
        let p = other.proc?.processIdentifier ?? 0; other.stop(); try? await Task.sleep(nanoseconds: 500_000_000); print("读的进程关掉了", p > 0 && kill(p, 0) != 0); fflush(stdout); NSApp.terminate(nil)
    }
}
extension App {
    // Apple Music 放的歌：装作连不上 Deezer 和 Spotify，看封面还有没有；再装作直接问读不到，看能不能换条路
    func amTest() async {
        let off = CommandLine.arguments.contains("--off"); if off { for h in ["api.deezer.com", "open.spotify.com"] { App.down[h] = Date() + 999 } }
        for (i, x) in [("Super Bass", "Nicki Minaj", "Pink Friday (Deluxe Edition)", 200.0), ("I'm Not Here To Make Friends", "Sam Smith", "Gloria (Apple Music Edition)", 229), ("晴天", "周杰伦", "叶惠美", 269), ("这首歌不存在啊啊", "没有这个人啊啊", "", 200)].enumerated() {
            let s = Song(id: "ABCDEF012345678\(i)", name: x.0, artist: x.1, album: x.2, length: x.3), t = Date(); song = s; async let a = App.art(s, nil), f = App.face(s); let (art, img) = await (a, f); art0 = art; await dress(s, art); await js("card", s.name, s.artist, img ?? art ?? "")
            await js("song", try! String(contentsOf: Bundle.main.url(forResource: "demo", withExtension: "lrc")!, encoding: .utf8)); await js("clock", 9, false, 0); try? await Task.sleep(nanoseconds: 900_000_000); await snap("am\(off ? "断" : "通")\(i)")
            let w = Setup(self); w.turn(2); print(s.name, "| 封面", art != nil, "头像", img != nil, "样子", look, "| 窗口写", w.album.stringValue, "| 复制封面", w.copyArt.isEnabled, "复制问题", w.copyAsk.isEnabled, String(format: "| %.1f 秒", Date().timeIntervalSince(t)))
        }
        let b = NSPasteboard(name: .init("lyrics-bar-check")), w = Setup(self); w.board = b; w.turn(2); w.takeAsk(); print("没封面也能复制问题", (b.string(forType: .string) ?? "").contains("没有这个人啊啊"), "|", w.say.stringValue, "| 第 3 步能粘", w.paste.isEnabled); b.releaseGlobally()
        App.down = [:]; let t = Date(); _ = await App.get("https://10.255.255.1/x"); let t1 = Date(); _ = await App.get("https://10.255.255.1/y"); print(String(format: "连不上的网站：第一次等 %.1f 秒，第二次 %.2f 秒", t1.timeIntervalSince(t), Date().timeIntervalSince(t1)))
        if CommandLine.arguments.contains("--fake") {
            let me = "studio.antibes.fakeplayer"; scripted = false; song = Song(); Other.asked.append(me); Other.names["studio.antibes.keeper"] = "占位"; for i in 0..<18 { if i == 6 { other.also.insert(me) }; await poll(); print("第 \(i) 秒", song.name.isEmpty ? "没读到" : song.name, playing ? "在放" : "停着"); try? await Task.sleep(nanoseconds: 1_000_000_000) }; other.stop()
        }
        fflush(stdout); NSApp.terminate(nil)
    }
}
extension App {
    // 看指定的几套样子配短句长什么样，还有整句掉下来、收上去的时候边上切没切
    func lookTest() async {
        let W = panel.frame.size; print("窗口", W, "倍率", await js("ratio") ?? "-", (try? await web.evaluateJavaScript("devicePixelRatio")) ?? "-")
        await js("card", "super bass", "nicki minaj", ""); await js("song", "[00:01.00]hey hello there\n[00:05.00]he got the big high jelly boots\n[00:09.00]x")
        for (i, f) in ["霓虹", "哥特", "娅娅新专辑"].enumerated() { await js("font", f); for t in i == 2 ? [1.1, 1.2, 1.35, 1.6, 2.5, 4.85] : [2.5, 6.5] { await js("clock", t, false, 0); try? await web.evaluateJavaScript("api.render(\(t));1"); try? await Task.sleep(nanoseconds: 150_000_000); await snap("look\(i)_\(Int(t * 100))") } }
        await js("clock", 0.9, true, 0); await js("gap"); try? await Task.sleep(nanoseconds: 6_000_000_000); print("娅娅连放 6 秒，最长一帧", Int(await js("gap") as? Double ?? 0), "毫秒"); fflush(stdout); NSApp.terminate(nil)
    }
}

extension App {
    // 电脑上的 AI 助手：先自己写几种写错的回答，再留时间给真的助手来写
    func mateTest() async {
        let a = CommandLine.arguments, i = a.firstIndex(of: "--mate")!; mate.dir = URL(fileURLWithPath: a[i + 1]); let wait = Double(a[i + 2]) ?? 0, old = D.object(forKey: "mate"); defer { D.set(old, forKey: "mate") }
        func said() -> String { (try? String(contentsOf: mate.at("result.txt"), encoding: .utf8))?.trimmingCharacters(in: .newlines) ?? "没有" }
        func have() -> String { ((try? FileManager.default.contentsOfDirectory(atPath: mate.dir.path)) ?? []).sorted().joined(separator: " ") }
        AI.kept = [:]; D.set(false, forKey: "mate"); mate.lay(); print("没点过就不建文件夹", !FileManager.default.fileExists(atPath: mate.dir.path))
        let b = NSPasteboard(name: .init("lyrics-bar-check")), w = Setup(self); setup = w; w.board = b; w.turn(0); print("没放歌:", w.mateNow.stringValue, w.hail.isEnabled)
        func play(_ s: Song) async { song = s; art0 = await App.art(s, nil); await dress(s, art0); mate.lay(); w.fresh(); await js("card", s.name, s.artist, art0 ?? ""); await js("song", try! String(contentsOf: Bundle.main.url(forResource: "demo", withExtension: "lrc")!, encoding: .utf8)); await js("clock", 9, false, 0) }
        await play(Song(id: "a|1", name: "Super Bass", artist: "Nicki Minaj", album: "Pink Friday", length: 200)); w.call(); print("放歌:", w.mateNow.stringValue, w.hail.isEnabled, "| 复制的话:", b.string(forType: .string) ?? "", "|", w.say.stringValue, "| 文件", have())
        let id = mate.sent.keys.first!, f = faces[0][0]
        for (n, t, k) in [("写了一半", "{\"id\":", 3), ("编号不对", "{\"id\":\"zz\",\"font\":\"\(f)\",\"fill\":\"#fff\"}", 1), ("字体不对", "{\"id\":\"\(id)\",\"font\":\"没有这款\",\"fill\":\"#fff\"}", 1)] { mate.drop("result.txt"); mate.write("answer.json", t); for _ in 0..<k { await mate.look() }; print(n + ":", said(), "| 样子", look) }
        await play(Song(id: "a|2", name: "vampire", artist: "Olivia Rodrigo", album: "GUTS", length: 219)); print("单独做过的:", (try? String(contentsOf: mate.at("ask.txt"), encoding: .utf8)) ?? "", "| 文件", have())
        await play(Song(id: "a|3", name: "Not Like Us", artist: "Kendrick Lamar", album: "Not Like Us", length: 274)); print("等助手", have(), look); fflush(stdout); let t = Date()
        while Date().timeIntervalSince(t) < wait, look != "AI 配的" { await mate.look(); try? await Task.sleep(nanoseconds: 1_000_000_000) }
        print("结果:", said(), "| 样子", look, "| 窗口写", w.say.stringValue); await snap("mate"); song = Song(); art0 = nil; mate.lay(); print("停了:", (try? String(contentsOf: mate.at("ask.txt"), encoding: .utf8)) ?? "", have()); b.releaseGlobally(); setup = nil; NSApp.terminate(nil)
    }
}
extension App {
    // 头像不放的时候还能不能关掉、拖动：♪ 出来、点一下、拖走、收起来，再打开一次软件有没有反应
    func exitTest() async {
        func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
        func pick(_ v: String) { let i = NSMenuItem(); i.representedObject = v; setLayout(i) }
        func said() -> String { menuNeedsUpdate(item.menu!); return item.menu!.items.first { $0.title.contains("拖") }?.title ?? "没有" }
        func ev(_ t: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: t, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: grip.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
        let g = grip.contentView as! Grip; var pops = 0; g.pop = { pops += 1; return nil }; await showDemo(); await js("clock", 9, false, 0); await wait(0.6)
        print("有头像：把手", grip.isVisible, "点一下当菜单", g.tap, "|", said()); g.mouseDown(with: ev(.leftMouseDown)); g.mouseUp(with: ev(.leftMouseUp)); print("有头像时点一下，弹菜单", pops, "次")
        pick("none"); await wait(1.2); print("刚选不放：", knob, "把手", grip.isVisible, grip.frame, "窗口", panel.frame, "|", said()); await snap("带说明"); let f = panel.frame
        g.mouseDown(with: ev(.leftMouseDown)); g.mouseUp(with: ev(.leftMouseUp)); print("点 ♪，弹菜单", pops, "次，窗口没动", panel.frame == f)
        tell = .distantPast; watch?.invalidate(); let far = NSPoint(x: f.midX, y: f.minY - 200); for _ in 0..<8 { peek(far); await wait(0.05) }; print("鼠标在别处：", knob, "把手", grip.isVisible)
        for i in 0..<4 { peek(NSPoint(x: f.minX + 200 - Double(i) * 5, y: f.midY)); await wait(0.05) }; await wait(0.4); print("移到左边：", knob, "把手", grip.isVisible, grip.frame); await snap("只有♪")
        let a = panel.frame.origin; g.from = NSPoint(x: NSEvent.mouseLocation.x, y: NSEvent.mouseLocation.y + 60); g.at = a; g.mouseDragged(with: ev(.leftMouseDragged)); print("拖动：窗口上下走了", panel.frame.minY - a.y, "♪ 跟着", grip.frame.midY - panel.frame.midY); panel.setFrameOrigin(a)
        await js("card", ""); await js("song", ""); await placeGrip(); print("没在放歌：把手", grip.isVisible); await showDemo(); await js("clock", 9, false, 0)
        pick("left"); await wait(0.8); print("放回左边：把手", grip.isVisible, "点一下当菜单", g.tap, "还在盯", watch != nil, "|", said()); await snap("放回来"); fflush(stdout); await wait(CommandLine.arguments.contains("--stay") ? 8 : 0); NSApp.terminate(nil)
    }
}

extension App {
    // 设置窗口每一页画成图，不弹出来，剪贴板用单独的
    func drawSetup() {
        let pb = NSPasteboard(name: .init("lyrics-bar-check")); defer { pb.releaseGlobally() }
        for (n, i) in [("你有哪个", -5), ("助手", -4), ("会员", -1), ("会员连上了", -2), ("粘贴", -3), ("钥匙", 0), ("智谱", 4), ("自己填", 7)] { if i == -2 { Member.pass = Pass(client: "c", id: "", access: "a", refresh: "r", sub: "s", email: "name@example.com", until: Date().addingTimeInterval(9999)); link = Link(id: "chatgpt", key: "", model: "gpt-6.2-sol", url: "") }; let w = Setup(self); w.board = pb; w.turn(i >= 0 ? 3 : i == -3 ? 2 : i == -4 ? 0 : i == -5 ? -1 : 1); if i == -2 { link = nil; Member.pass = nil }; w.who.selectItem(at: max(0, i)); w.pick(); if i == -3 { w.takeArt() }; if i == 4 { w.tell("模型名「glm」用不了，换一个，点「模型」右边的箭头能看到你能用的", true) }; w.win.layoutIfNeeded(); let v = w.win.contentView!; v.wantsLayer = true; v.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor; let r = v.bitmapImageRepForCachingDisplay(in: v.bounds)!; v.cacheDisplay(in: v.bounds, to: r); try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: test! + "/窗口_\(n).png")) }
    }
    func winTest() async {
        let s = Song(id: "a|1", name: "Good Luck, Babe!", artist: "Chappell Roan", album: "The Rise and Fall of a Midwest Princess", length: 200); song = s; art0 = await App.art(s, nil); look = "跟着封面"; AI.kept = [:]; drawSetup()
        let w = Setup(self); w.toHome(); w.cards[1].tap(); print("点第二张卡", w.cards.map { $0.on }); w.forth(); print("下一步到", w.at, "返回键在", !w.back.isHidden); w.toHome(); print("回来", w.at, "还选着", w.cards.map { $0.on }); fflush(stdout); NSApp.terminate(nil)
    }
}
extension App {
    // 只说一次能不能一直配：连着放几张没配过的专辑，等真的助手来；中间夹一张软件自己做过的、一张只放几秒的，这两张不该喊
    func autoTest() async {
        let a = CommandLine.arguments; mate.dir = URL(fileURLWithPath: a[a.firstIndex(of: "--auto")! + 1]); let old = D.object(forKey: "mate"); AI.kept = [:]; D.set(false, forKey: "mate"); let t0 = Date(); auto = true
        func log(_ s: String) { print(String(format: "%5.0f 秒", Date().timeIntervalSince(t0)), s); fflush(stdout) }
        func play(_ n: String, _ who: String, _ al: String) async { let s = Song(id: "a|\(n)", name: n, artist: who, album: al, length: 200); song = s; art0 = await App.art(s, nil); await dress(s, art0); mate.lay(); await js("card", s.name, s.artist, art0 ?? ""); await js("song", try! String(contentsOf: Bundle.main.url(forResource: "demo", withExtension: "lrc")!, encoding: .utf8)); await js("clock", 9, false, 0); log("放《\(al)》，样子 \(look)，封面 \(art0 != nil)") }
        func hold(_ n: Double) async { let t = Date(); var c = false, h = mate.here; while Date().timeIntervalSince(t) < n, look != "AI 配的" { await mate.look(); if mate.called != c { c = mate.called; log("喊助手 \(c)") }; if mate.here != h { h = mate.here; log("助手在盯 \(h)") }; try? await Task.sleep(nanoseconds: 1_000_000_000) } }
        await play("Good Luck, Babe!", "Chappell Roan", "The Rise and Fall of a Midwest Princess"); print("说明放好了", mate.start()); log("等助手来配第一张"); await hold(400); log("第一张：\(look)"); await snap("auto1")
        await play("vampire", "Olivia Rodrigo", "GUTS"); await hold(20); await play("360", "Charli xcx", "BRAT"); await hold(20); await play("Kill Bill", "SZA", "SOS"); await hold(6); log("上面三张都没喊：\(!mate.called)")
        for (i, x) in [("Super Bass", "Nicki Minaj", "Pink Friday"), ("bad guy", "Billie Eilish", "WHEN WE ALL FALL ASLEEP, WHERE DO WE GO?")].enumerated() { await play(x.0, x.1, x.2); await hold(300); log("自动的第 \(i + 1) 张：\(look)"); await snap("auto\(i + 2)") }
        try? await Task.sleep(nanoseconds: 20_000_000_000); menuNeedsUpdate(item.menu!); log("助手还在盯 \(mate.here)，菜单：" + item.menu!.items.prefix(9).map { $0.title }.joined(separator: " / ")); D.set(old, forKey: "mate"); NSApp.terminate(nil)
    }
}

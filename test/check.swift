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
            for (n, i) in [("刚打开", 0), ("智谱", 4), ("自己填", 7)] { let w = Setup(self); w.who.selectItem(at: i); w.pick(); if i == 4 { w.tell("模型名「glm」用不了，换一个，点「模型」右边的箭头能看到你能用的", true) }; w.win.layoutIfNeeded(); let v = w.win.contentView!; v.wantsLayer = true; v.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor; let r = v.bitmapImageRepForCachingDisplay(in: v.bounds)!; v.cacheDisplay(in: v.bounds, to: r); try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: test! + "/窗口_\(n).png")) }
            // 钥匙存、读、删
            print("钥匙", Keys.set("self-check", "abc 123"), Keys.get("self-check") ?? "读不到", Keys.set("self-check", nil), Keys.get("self-check") ?? "删掉了")
            // 右上角菜单
            menuNeedsUpdate(item.menu!); print("没连 AI 的菜单", item.menu!.items.map { $0.title }); link = Link(id: "zhipu", key: "x", model: "", url: ""); menuNeedsUpdate(item.menu!); print("连了 AI 的菜单", item.menu!.items.prefix(9).map { $0.title }); link = nil
            // 唱到一半 AI 配好了：这一句不动，下一句才换
            await js("skin", "a", "b", "c", art0!, ""); await js("clock", 3.2, true); try? await Task.sleep(nanoseconds: 900_000_000); await wear(L[0]["look"] as! [String: Any], true); await js("gap"); var log: [String] = []
            for _ in 0..<14 { let t = await js("pos", 0) as? Double ?? 0, f = await js("which") as? String ?? "?"; log.append(String(format: "%.1f秒 %@", t, f)); try? await Task.sleep(nanoseconds: 200_000_000) }; print("中途换", log, "最长一帧", Int(await js("gap") as? Double ?? 0), "毫秒"); await js("clock", 0, false)
        }
        if arg("--flow") != nil {
            // 走一遍：贴钥匙 → 试一下 → 存好 → 重新读出来 → 断开
            let s = song; AI.kept = [:]; let w = Setup(self); w.who.selectItem(at: 7); w.pick(); w.tryIt(); print("什么都不填:", w.say.stringValue); w.addr.stringValue = "http://example.com/v1"; w.key.stringValue = "k"; w.tryIt(); print("http 外网:", w.say.stringValue)
            w.addr.stringValue = arg("--flow")! + "/nomodel"; w.key.stringValue = "test-key"; w.model.stringValue = "m1"; w.tryIt(); while !w.go.isEnabled { try? await Task.sleep(nanoseconds: 100_000_000) }; print("模型名错:", w.say.stringValue, w.model.objectValues, "存了吗", D.string(forKey: "ai") ?? "没存")
            w.addr.stringValue = arg("--flow")! + "/ok"; w.key.stringValue = " test-key\n"; w.model.stringValue = "m1"; w.tryIt(); while !w.go.isEnabled { try? await Task.sleep(nanoseconds: 100_000_000) }; let l = Link.saved(); print("试通了:", w.say.stringValue.replacingOccurrences(of: "\n", with: " / "), "| 读回来", l?.id ?? "-", l?.key ?? "-", l?.model ?? "-", "| 这张已经换上", look, "| 钥匙框清空", w.key.stringValue.isEmpty)
            AI.keep(s, ["font": "didot", "fill": ["#ffffff"]], save: true); let back = try? JSONSerialization.jsonObject(with: Data(contentsOf: AI.file)) as? [String: Any]; print("存档:", back?.keys.sorted() ?? [], "权限窗口高", Int(w.win.frame.height))
            w.cut(); print("断开:", w.say.stringValue, Link.saved() == nil, Keys.get("other") ?? "钥匙没了")
        }
        fflush(stdout); NSApp.terminate(nil)
    }
}

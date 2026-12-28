import AppKit
// 「让 AI 配歌词」窗口，四种连法：让电脑上的 AI 助手来看、ChatGPT 会员登录、复制给别的 AI 再贴回来、API Key；真的配得出来才算连上
@MainActor final class Setup: NSObject, NSWindowDelegate, NSTextFieldDelegate {
    unowned let app: App; let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 330), styleMask: [.titled, .closable], backing: .buffered, defer: false)
    let tabs = NSSegmentedControl(labels: ["我的 AI 助手", "ChatGPT 会员", "复制粘贴", "API Key"], trackingMode: .selectOne, target: nil, action: nil)
    let who = NSPopUpButton(), key = NSSecureTextField(), model = NSComboBox(), addr = NSTextField(), say = NSTextField(wrappingLabelWithString: ""), go = NSButton(title: "试一下，能用就保存", target: nil, action: nil), off = NSButton(title: "断开", target: nil, action: nil), page = NSButton(title: "去拿钥匙", target: nil, action: nil), spin = NSProgressIndicator()
    let inGPT = NSButton(title: "用 ChatGPT 继续", target: nil, action: nil), gptModel = NSPopUpButton(), usage = NSButton(title: "管理额度", target: nil, action: nil), outGPT = NSButton(title: "退出登录", target: nil, action: nil), gptWho = NSTextField(wrappingLabelWithString: "")
    let mateNow = NSTextField(wrappingLabelWithString: ""), hail = NSButton(title: "复制这句话", target: nil, action: nil), album = NSTextField(wrappingLabelWithString: ""), copyArt = NSButton(title: "复制封面", target: nil, action: nil), copyAsk = NSButton(title: "复制问题", target: nil, action: nil), paste = NSTextField()
    var addrRow, gptRow, tail: NSStackView!, all: NSStackView!, pages: [[NSView]] = [], board = NSPasteboard.general, held: (Song, Data)?      // held：正拿去问 AI 的那张专辑，中途换歌也不变
    var m: Maker { makers[max(0, who.indexOfSelectedItem)] }
    init(_ a: App) {
        app = a; super.init(); win.title = "让 AI 看专辑配歌词"; win.isReleasedWhenClosed = false; win.delegate = self
        func note(_ s: String) -> NSTextField { let t = NSTextField(wrappingLabelWithString: s); t.textColor = .secondaryLabelColor; t.font = .systemFont(ofSize: 12); return t }
        for x in makers { who.addItem(withTitle: x.name) }; key.placeholderString = "API Key，贴在这里"; key.usesSingleLineMode = true; key.cell?.wraps = false; key.cell?.isScrollable = true; addr.placeholderString = "https://…/v1，兼容 OpenAI 格式的地址"; model.completes = true; paste.placeholderString = "AI 回答完，整段复制，粘到这里"; paste.delegate = self; paste.usesSingleLineMode = true; paste.cell?.isScrollable = true
        func row(_ t: String, _ v: [NSView], _ w: CGFloat = 44) -> NSStackView { let l = NSTextField(labelWithString: t); l.alignment = .right; l.widthAnchor.constraint(equalToConstant: w).isActive = true; let s = NSStackView(views: [l] + v); s.spacing = 8; v[0].setContentHuggingPriority(.init(1), for: .horizontal); return s }
        func step(_ n: String, _ b: NSView, _ t: String) -> NSStackView { let l = NSTextField(labelWithString: t); l.setContentHuggingPriority(.init(1), for: .horizontal); let s = NSStackView(views: [NSTextField(labelWithString: n), b, l]); s.spacing = 8; return s }
        func plain(_ n: String, _ t: String) -> NSStackView { let l = NSTextField(wrappingLabelWithString: t); l.setContentHuggingPriority(.init(1), for: .horizontal); let s = NSStackView(views: [NSTextField(labelWithString: n), l]); s.spacing = 8; s.alignment = .firstBaseline; return s }
        addrRow = row("地址", [addr]); gptRow = row("模型", [gptModel, usage, outGPT]); spin.style = .spinning; spin.controlSize = .small; spin.isDisplayedWhenStopped = false; say.font = .systemFont(ofSize: 12); say.isSelectable = true; go.keyEquivalent = "\r"
        for (b, s) in [(go, #selector(tryIt)), (off, #selector(cut)), (page, #selector(open)), (inGPT, #selector(loginGPT)), (usage, #selector(openUsage)), (outGPT, #selector(logoutGPT)), (copyArt, #selector(takeArt)), (copyAsk, #selector(takeAsk)), (hail, #selector(call))] { b.target = self; b.action = s; b.bezelStyle = .rounded }; who.target = self; who.action = #selector(pick); tabs.target = self; tabs.action = #selector(turn); gptModel.target = self; gptModel.action = #selector(pickGPT)
        inGPT.controlSize = .large; for x in [album, mateNow] { x.font = .systemFont(ofSize: 13, weight: .semibold) }
        let gap = NSView(); gap.setContentHuggingPriority(.init(1), for: .horizontal); let foot = NSStackView(views: [off, gap, go]); foot.spacing = 8
        let pasteRow = NSStackView(views: [NSTextField(labelWithString: "3"), paste]); pasteRow.spacing = 8; paste.setContentHuggingPriority(.init(1), for: .horizontal)
        pages = [[note("电脑上装了 Claude、Codex 或者 WorkBuddy 这类能读写文件的助手，就用这个\n用的是你自己的会员，不用 API Key，也不用在这里登录"), mateNow, step("1", hail, "发给你的助手，Claude 桌面版要在 Code 里发"), plain("2", "助手问能不能读写 .lyrics-bar 文件夹，点允许，看完会自己换上"), plain("3", "换了专辑，在同一个对话里说「再配这张」")],
                 [note("开了 ChatGPT Go、Plus、Pro 或者 Business 就能连，不用 API Key\n在浏览器里登录、点同意，以后放到新专辑会自动配\n用的是会员里的额度，软件看不到你的密码和聊天记录"), gptWho, inGPT, gptRow],
                 [note("Claude、豆包、Kimi、Gemini，能看图的都行，网页版和免费账号也可以\n要自己复制粘贴两下，一张专辑配一次就记住了"), album, step("1", copyArt, "粘到 AI 的对话框里"), step("2", copyAsk, "也粘进去，和封面一起发出去"), pasteRow],
                 [note("API Key 是另外花钱买的，和会员不是一回事，没有的话用前面三种就好\n费用走你自己的账号，钥匙存在这台 Mac 的钥匙串里"), row("用哪家", [who]), row("钥匙", [key, page]), row("模型", [model]), addrRow, foot]]
        tail = NSStackView(views: [spin, say]); tail.spacing = 8; tail.alignment = .top; tail.detachesHiddenViews = true; spin.isHidden = true; say.setContentHuggingPriority(.init(1), for: .horizontal)
        let rows = [tabs] + pages.flatMap { $0 } + [tail!, note("只给 AI 看专辑封面、歌手、专辑名和歌名\n不连也能用，照专辑封面自动配")] as [NSView], v = NSStackView(views: rows); v.orientation = .vertical; v.alignment = .leading; v.spacing = 12; v.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 18, right: 20); v.translatesAutoresizingMaskIntoConstraints = false
        all = v; let c = NSView(); win.contentView = c; c.addSubview(v); NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo: c.leadingAnchor), v.trailingAnchor.constraint(equalTo: c.trailingAnchor), v.topAnchor.constraint(equalTo: c.topAnchor), v.bottomAnchor.constraint(equalTo: c.bottomAnchor), c.widthAnchor.constraint(equalToConstant: 480)] + rows.filter { $0 != inGPT }.map { $0.widthAnchor.constraint(equalToConstant: 440) })
        if let l = app.link, let i = makers.firstIndex(where: { $0.id == l.id }) { who.selectItem(at: i) } else { who.selectItem(at: 0) }; pick()
        if let l = app.link, l.id != member.id { if !l.model.isEmpty { model.stringValue = l.model }; addr.stringValue = l.url }
        tabs.selectedSegment = app.link.map { $0.id == member.id ? 1 : 3 } ?? min(3, max(0, D.integer(forKey: "aiTab"))); turn()
        if let l = app.link, l.id != member.id { tell("已经连上 \(l.maker.name)") }
    }
    func tell(_ s: String, _ bad: Bool = false) { say.stringValue = s; say.textColor = bad ? .systemRed : .labelColor; say.isHidden = s.isEmpty; tail.isHidden = s.isEmpty; fit() }
    func spinning(_ on: Bool) { spin.isHidden = !on; if on { spin.startAnimation(nil) } else { spin.stopAnimation(nil) } }
    func fit() { win.contentView!.layoutSubtreeIfNeeded(); let h = all.fittingSize.height, f = win.frame, d = win.frameRect(forContentRect: NSRect(x: 0, y: 0, width: 480, height: h)).height; win.setFrame(NSRect(x: f.minX, y: f.maxY - d, width: f.width, height: d), display: true) }   // 多一行少一行，窗口跟着变高变矮
    @objc func turn() { D.set(tabs.selectedSegment, forKey: "aiTab"); for (i, p) in pages.enumerated() { for v in p { v.isHidden = i != tabs.selectedSegment } }; go.keyEquivalent = tabs.selectedSegment == 3 ? "\r" : ""; inGPT.keyEquivalent = tabs.selectedSegment == 1 ? "\r" : ""; addrRow.isHidden = tabs.selectedSegment != 3 || m.id != "other"; tell(""); fresh(); aside() }
    // 复制粘贴那页要来回切到 AI 那边复制，窗口留在最前面、靠右边，别挡住对话框
    func aside() { let on = tabs.selectedSegment == 2; win.level = on ? .floating : .normal; if on, win.isVisible, let s = (win.screen ?? NSScreen.main)?.visibleFrame { win.setFrameOrigin(NSPoint(x: s.maxX - win.frame.width - 24, y: s.midY - win.frame.height / 2)) } }
    func fresh() {      // 照现在的情况更新前三页
        if tabs.selectedSegment == 0 { let s = app.song; mateNow.stringValue = s.id.isEmpty ? "先放一首歌，再来配这张专辑" : app.owned ? "《\(s.album.isEmpty ? s.name : s.album)》软件里已经单独做过了，放别的专辑再来" : "这次配：\(s.artist)《\(s.album.isEmpty ? s.name : s.album)》"; hail.isEnabled = !s.id.isEmpty && !app.owned }
        if tabs.selectedSegment == 1 { let p = Member.pass, on = app.link?.id == member.id && p != nil; inGPT.isHidden = on; gptRow.isHidden = !on; gptWho.isHidden = !on; gptWho.stringValue = "正在用你的 ChatGPT 会员" + ((p?.email ?? "").isEmpty ? "" : "（\(p!.email)）"); if on, let l = app.link, gptModel.numberOfItems == 0 { fill([l.model], l.model); Task { let a = await Member.models(); if !a.isEmpty { fill(a, app.link?.model ?? l.model) } } } }
        if tabs.selectedSegment == 2 {
            let s = held?.0 ?? app.song, has = held != nil || (!s.id.isEmpty && app.art0 != nil), done = has && held == nil && app.owned
            let bare = !has && !s.id.isEmpty; album.stringValue = bare ? "《\(s.name)》没找到封面，先复制问题，再自己截一张封面，一起发给 AI" : !has ? "先放一首歌，再来配这张专辑" : done ? "《\(s.album.isEmpty ? s.name : s.album)》软件里已经单独做过了，放别的专辑再来" : "这次配：\(s.artist)《\(s.album.isEmpty ? s.name : s.album)》"
            copyArt.isEnabled = has && !done; copyAsk.isEnabled = (has || bare) && !done; paste.isEnabled = (has || bare) && !done
        }; fit()
    }
    // —— ChatGPT 会员
    func fill(_ a: [String], _ now: String) { gptModel.removeAllItems(); gptModel.addItems(withTitles: a.contains(now) || now.isEmpty ? a : [now] + a); if !now.isEmpty { gptModel.selectItem(withTitle: now) } }
    @objc func openUsage() { NSWorkspace.shared.open(Member.usage) }
    @objc func pickGPT() { guard var l = app.link, l.id == member.id, let t = gptModel.titleOfSelectedItem else { return }; l.model = t; app.link = l; app.halt = false; D.set(t, forKey: "aiModel"); tell("以后用 \(t) 配") }
    @objc func loginGPT() { inGPT.title = "重新打开登录网页"; spinning(true); tell("去浏览器里登录，点同意就行，好了这里会自己变"); Task { await gpt() } }
    func gpt() async {
        do {
            try await Member.login(); win.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); inGPT.isEnabled = false; tell("登录好了，正在让 AI 看一张专辑，一般要十几秒到一分钟")
            let a = await Member.models(), l = Link(id: member.id, key: "", model: a.first ?? "gpt-6.2-sol", url: ""); app.link = l; app.halt = false; D.set(l.id, forKey: "ai"); D.set(l.model, forKey: "aiModel"); D.removeObject(forKey: "aiURL"); fill(a.isEmpty ? [l.model] : a, l.model); fresh()
            do { let o = try await app.tryLink(l), w = o["why"] as? String ?? ""; tell("连上了，以后换歌会自动配" + (w.isEmpty ? "" : "\nAI 说这张：" + App.tidy(w))) } catch { let e = error as? AIError; if e?.stop == true { app.halt = true }; tell("登录好了，但是这一张没配成：" + (e?.say ?? "过会儿再试"), true) }
        } catch { let e = (error as? AIError)?.say ?? "没登录好，再点一次"; if e.isEmpty { return }; tell(e, true) }     // 空的是用户又点了一次，由新的那次来说
        inGPT.title = "用 ChatGPT 继续"; inGPT.isEnabled = true; spinning(false); fresh()
    }
    @objc func logoutGPT() { drop(); gptModel.removeAllItems(); fresh(); tell("退出了，配过的专辑还留着"); Task { if !(await Member.logout()) { tell("这台电脑上退出了，但是没通知到 ChatGPT，可以去 ChatGPT 的设置里把「桌面歌词条」断开", true) } } }
    func drop() { app.link = nil; D.removeObject(forKey: "ai"); app.halt = false; app.aiSay = "" }
    // —— 电脑上的 AI 助手
    @objc func call() { guard app.mate.start() else { tell("建不了交接用的文件夹，换后面几种试试", true); return }; board.clearContents(); board.setString(app.mate.line, forType: .string); tell("复制好了，去助手的对话框里粘贴、发送") }
    // —— 其他 AI：复制过去，再把回答贴回来
    @objc func takeArt() { guard !app.song.id.isEmpty, let a = app.art0, let d = Data(base64Encoded: String(a.dropFirst(23))), let j = AI.small(d), let i = NSImage(data: j) else { tell("这张专辑没拿到封面，换一首试试", true); return }
        held = (app.song, d); let b = board; b.clearContents(); b.writeObjects([i]); fresh(); tell("封面复制好了，去 AI 的对话框里粘贴，再回来点「复制问题」") }
    @objc func takeAsk() { if held == nil { guard !app.song.id.isEmpty else { return }; held = (app.song, app.art0.flatMap { Data(base64Encoded: String($0.dropFirst(23))) } ?? Data()) }
        let b = board; b.clearContents(); b.setString(AI.question(held!.0, app.faces, app.drawn, chat: true), forType: .string); fresh(); tell("问题复制好了，粘到封面后面一起发，AI 回完把回答整段复制，粘到第 3 步") }
    func controlTextDidChange(_ n: Notification) { if n.object as? NSTextField === paste { Task { await back(paste.stringValue) } } }
    func back(_ t: String) async {
        if t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }; guard let o = AI.read(t) else { tell(t.contains("图片是一张专辑的封面") ? "这是问题，要粘 AI 的回答" : "这段里没找到配好的样子，把 AI 的回答从头到尾复制过来", true); return }
        let s = held?.0 ?? app.song; paste.stringValue = ""; win.makeFirstResponder(nil); await app.put(s, o); held = nil; let w = App.tidy(o["why"] as? String ?? ""); fresh(); tell((!app.auto ? "配好了，在 ♪ 里打开「样子跟着专辑走」就能看到" : AI.tag(app.song) == AI.tag(s) ? "配好了，歌词已经换上" : "配好了，下次放到《\(s.album.isEmpty ? s.name : s.album)》就是这个样子") + (w.isEmpty ? "" : "\nAI 说这张：" + w))
    }
    // —— API Key
    @objc func pick() { model.removeAllItems(); model.stringValue = m.model; if !m.model.isEmpty { model.addItem(withObjectValue: m.model) }; addrRow.isHidden = tabs.selectedSegment != 3 || m.id != "other"; page.isHidden = m.page.isEmpty; key.stringValue = ""; key.placeholderString = app.link?.id == m.id ? "已经存过，不换就空着" : m.id == "other" ? "API Key，本机的模型可以空着" : "API Key，贴在这里"; off.isHidden = app.link == nil || app.link?.id == member.id; tell("") }
    @objc func open() { if let u = URL(string: m.page) { NSWorkspace.shared.open(u) } }
    @objc func cut() { if let l = app.link { Keys.set(l.id, nil) }; drop(); pick(); tell("断开了，钥匙也删了，配过的专辑还留着") }
    @objc func tryIt() {
        var k = key.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        // 存过的钥匙只发给原来那个地址；自己填地址的，换了地址就要重新贴，本机的模型可以不要钥匙
        if k.isEmpty, let l = app.link, l.id == m.id {
            let to = Link(id: m.id, key: "", model: "", url: m.id == "other" ? addr.stringValue : "").end
            if m.id != "other" || (to != nil && to == l.end) { k = l.key } else if let h = to?.host, !["localhost", "127.0.0.1"].contains(h) { tell("换了地址，要重新贴这个地址的钥匙", true); return }
        }
        guard !k.isEmpty || m.id == "other" else { tell("先贴钥匙", true); return }; let l = Link(id: m.id, key: k, model: model.stringValue.trimmingCharacters(in: .whitespaces), url: m.id == "other" ? addr.stringValue : "")
        guard l.end != nil else { tell("地址不对，要 https 开头，或者是本机的 http://localhost", true); return }; if m.id == "other", l.model.isEmpty { tell("写一下用哪个模型", true); return }
        go.isEnabled = false; spinning(true); tell("正在让 AI 看一张专辑，一般要十几秒"); Task {
            defer { go.isEnabled = true; spinning(false) }
            do {
                let o = try await app.tryLink(l); guard Keys.set(l.id, l.key.isEmpty ? "-" : l.key) else { tell("能用，但是钥匙没存进钥匙串，重开软件要再贴一次", true); app.link = l; return }
                D.set(l.id, forKey: "ai"); D.set(l.model, forKey: "aiModel"); D.set(l.url, forKey: "aiURL"); app.link = l; app.halt = false; let w = o["why"] as? String ?? ""; pick(); model.stringValue = l.model; addr.stringValue = l.url; tell("连上了，以后换歌会自动配" + (w.isEmpty ? "" : "\nAI 说这张：" + App.tidy(w)))
            } catch { let e = error as? AIError; tell(e?.say ?? "没连上，再试一次", true); if e?.say.hasPrefix("模型名") == true || e?.say.hasPrefix("这个模型") == true { let a = await AI.models(l); if !a.isEmpty { model.removeAllItems(); model.addItems(withObjectValues: a); tell(e!.say + "，点「模型」右边的箭头能看到你能用的", true) } } }
        }
    }
    func show(_ p: Int? = nil) { if let p { tabs.selectedSegment = p; turn() } else { fresh() }; if !win.isVisible { win.center() }; NSApp.activate(ignoringOtherApps: true); win.makeKeyAndOrderFront(nil); aside(); win.makeFirstResponder(tabs.selectedSegment == 3 ? key : nil) }
    func windowWillClose(_ n: Notification) { Member.door?.cancel(); app.setup = nil }
}

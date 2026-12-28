import AppKit
// 「连上我的 AI」窗口：选哪家、贴钥匙、真的问一次，配得出来才算连上
@MainActor final class Setup: NSObject, NSWindowDelegate {
    unowned let app: App; let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 330), styleMask: [.titled, .closable], backing: .buffered, defer: false)
    let who = NSPopUpButton(), key = NSSecureTextField(), model = NSComboBox(), addr = NSTextField(), say = NSTextField(wrappingLabelWithString: ""), go = NSButton(title: "试一下，能用就保存", target: nil, action: nil), off = NSButton(title: "断开", target: nil, action: nil), page = NSButton(title: "去拿钥匙", target: nil, action: nil), spin = NSProgressIndicator()
    var addrRow: NSStackView!, all: NSStackView!
    var m: Maker { makers[max(0, who.indexOfSelectedItem)] }
    init(_ a: App) {
        app = a; super.init(); win.title = "连上我的 AI"; win.isReleasedWhenClosed = false; win.delegate = self
        let intro = NSTextField(wrappingLabelWithString: "放歌的时候，软件把专辑封面、歌手、专辑名和歌名发给你选的 AI，让 AI 看着这张专辑配歌词的字体、颜色和小图案\n每张专辑只问一次，费用走你自己的账号，钥匙存在这台 Mac 的钥匙串里\n没连、或者 AI 没配成，就照专辑封面自动配"); intro.textColor = .secondaryLabelColor; intro.font = .systemFont(ofSize: 12)
        for x in makers { who.addItem(withTitle: x.name) }; key.placeholderString = "API Key，贴在这里"; addr.placeholderString = "https://…/v1，兼容 OpenAI 格式的地址"; model.completes = true
        func row(_ t: String, _ v: [NSView]) -> NSStackView { let l = NSTextField(labelWithString: t); l.alignment = .right; l.widthAnchor.constraint(equalToConstant: 44).isActive = true; let s = NSStackView(views: [l] + v); s.spacing = 8; v[0].setContentHuggingPriority(.init(1), for: .horizontal); return s }
        addrRow = row("地址", [addr]); spin.style = .spinning; spin.controlSize = .small; spin.isDisplayedWhenStopped = false; say.font = .systemFont(ofSize: 12); say.isSelectable = true; go.keyEquivalent = "\r"; go.bezelStyle = .rounded; off.bezelStyle = .rounded; page.bezelStyle = .rounded
        for (b, s) in [(go, #selector(tryIt)), (off, #selector(cut)), (page, #selector(open))] { b.target = self; b.action = s }; who.target = self; who.action = #selector(pick)
        let gap = NSView(); gap.setContentHuggingPriority(.init(1), for: .horizontal); let foot = NSStackView(views: [off, gap, spin, go]); foot.spacing = 8
        let rows = [intro, row("用哪家", [who]), row("钥匙", [key, page]), row("模型", [model]), addrRow!, say, foot] as [NSView], v = NSStackView(views: rows); v.orientation = .vertical; v.alignment = .leading; v.spacing = 12; v.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 18, right: 20); v.translatesAutoresizingMaskIntoConstraints = false
        all = v; let c = NSView(); win.contentView = c; c.addSubview(v); NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo: c.leadingAnchor), v.trailingAnchor.constraint(equalTo: c.trailingAnchor), v.topAnchor.constraint(equalTo: c.topAnchor), v.bottomAnchor.constraint(equalTo: c.bottomAnchor), c.widthAnchor.constraint(equalToConstant: 480)] + rows.map { $0.widthAnchor.constraint(equalToConstant: 440) })
        if let l = app.link, let i = makers.firstIndex(where: { $0.id == l.id }) { who.selectItem(at: i) } else { who.selectItem(at: 0) }; pick()
        if let l = app.link { if !l.model.isEmpty { model.stringValue = l.model }; addr.stringValue = l.url; tell("已经连上 \(l.maker.name)") }
    }
    func tell(_ s: String, _ bad: Bool = false) { say.stringValue = s; say.textColor = bad ? .systemRed : .labelColor; say.isHidden = s.isEmpty; fit() }
    func fit() { win.contentView!.layoutSubtreeIfNeeded(); let h = all.fittingSize.height, f = win.frame, d = win.frameRect(forContentRect: NSRect(x: 0, y: 0, width: 480, height: h)).height; win.setFrame(NSRect(x: f.minX, y: f.maxY - d, width: f.width, height: d), display: true) }   // 多一行少一行，窗口跟着变高变矮
    @objc func pick() { model.removeAllItems(); model.stringValue = m.model; if !m.model.isEmpty { model.addItem(withObjectValue: m.model) }; addrRow.isHidden = m.id != "other"; page.isHidden = m.page.isEmpty; key.stringValue = ""; key.placeholderString = app.link?.id == m.id ? "已经存过，不换就空着" : m.id == "other" ? "API Key，本机的模型可以空着" : "API Key，贴在这里"; off.isHidden = app.link == nil; tell("") }
    @objc func open() { if let u = URL(string: m.page) { NSWorkspace.shared.open(u) } }
    @objc func cut() { if let l = app.link { Keys.set(l.id, nil) }; app.link = nil; D.removeObject(forKey: "ai"); app.halt = false; app.aiSay = ""; pick(); tell("断开了，钥匙也删了，配过的专辑还留着") }
    @objc func tryIt() {
        var k = key.stringValue.trimmingCharacters(in: .whitespacesAndNewlines); if k.isEmpty, let l = app.link, l.id == m.id { k = l.key }
        guard !k.isEmpty || m.id == "other" else { tell("先贴钥匙", true); return }; let l = Link(id: m.id, key: k, model: model.stringValue.trimmingCharacters(in: .whitespaces), url: m.id == "other" ? addr.stringValue : "")
        guard l.end != nil else { tell("地址不对，要 https 开头，或者是本机的 http://localhost", true); return }; if m.id == "other", l.model.isEmpty { tell("写一下用哪个模型", true); return }
        go.isEnabled = false; spin.startAnimation(nil); tell("正在让 AI 看一张专辑，一般要十几秒"); Task {
            defer { go.isEnabled = true; spin.stopAnimation(nil) }
            do {
                let o = try await app.tryLink(l); guard Keys.set(l.id, l.key.isEmpty ? "-" : l.key) else { tell("能用，但是钥匙没存进钥匙串，重开软件要再贴一次", true); app.link = l; return }
                D.set(l.id, forKey: "ai"); D.set(l.model, forKey: "aiModel"); D.set(l.url, forKey: "aiURL"); app.link = l; app.halt = false; let w = o["why"] as? String ?? ""; pick(); model.stringValue = l.model; addr.stringValue = l.url; tell("连上了，以后换歌会自动配" + (w.isEmpty ? "" : "\nAI 说这张：" + App.tidy(w)))
            } catch { let e = error as? AIError; tell(e?.say ?? "没连上，再试一次", true); if e?.say.hasPrefix("模型名") == true || e?.say.hasPrefix("这个模型") == true { let a = await AI.models(l); if !a.isEmpty { model.removeAllItems(); model.addItems(withObjectValues: a); tell(e!.say + "，点「模型」右边的箭头能看到你能用的", true) } } }
        }
    }
    func show() { if !win.isVisible { win.center() }; NSApp.activate(ignoringOtherApps: true); win.makeKeyAndOrderFront(nil); win.makeFirstResponder(key) }
    func windowWillClose(_ n: Notification) { app.setup = nil }
}

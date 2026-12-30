import AppKit
import Security
import Vision
// 让用户自己的 AI 看专辑，配出歌词条的样子。钥匙存在系统的「钥匙串」里，只发给用户选的那一家
struct Maker { let id, name, base, model, page: String; var extra: [String: Any] = [:], raw = false }
let makers: [Maker] = [
    Maker(id: "claude", name: "Claude", base: "https://api.anthropic.com/v1/messages", model: "claude-opus-5-6", page: "https://platform.claude.com/settings/keys"),
    Maker(id: "openai", name: "ChatGPT（OpenAI）", base: "https://api.openai.com/v1/chat/completions", model: "gpt-6.1-terra", page: "https://platform.openai.com/api-keys"),
    Maker(id: "gemini", name: "Gemini", base: "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions", model: "gemini-3.8-flash", page: "https://aistudio.google.com/apikey"),
    Maker(id: "kimi", name: "Kimi", base: "https://api.moonshot.cn/v1/chat/completions", model: "kimi-k3", page: "https://platform.kimi.com/console/api-keys"),
    Maker(id: "zhipu", name: "智谱（有免费的模型）", base: "https://open.bigmodel.cn/api/paas/v4/chat/completions", model: "glm-4.6v-flash", page: "https://bigmodel.cn/usercenter/proj-mgmt/apikeys", extra: ["thinking": ["type": "disabled"]], raw: true),
    Maker(id: "qwen", name: "通义千问", base: "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions", model: "qwen3-vl-plus", page: "https://bailian.console.aliyun.com/?tab=model#/api-key"),
    Maker(id: "doubao", name: "豆包（火山方舟）", base: "https://ark.cn-beijing.volces.com/api/v3/chat/completions", model: "doubao-seed-2-1-lite-260915", page: "https://console.volcengine.com/ark/region:ark+cn-beijing/apiKey"),
    Maker(id: "other", name: "其他（自己填地址）", base: "", model: "", page: ""),
]
let member = Maker(id: "chatgpt", name: "ChatGPT 会员", base: "", model: "", page: "")      // 不用钥匙，见 chatgpt.swift
struct AIError: Error { let say: String; var stop = false }   // stop：钥匙、模型这类问题，换歌也不会好，先停下等用户改

// —— 钥匙串
enum Keys {
    #if TEST
    static let service = "studio.antibes.lyrics-bar.test"
    #else
    static let service = "studio.antibes.lyrics-bar.ai"
    #endif
    static func q(_ id: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: id] }
    static func get(_ id: String) -> String? { var o: AnyObject?; var a = q(id); a[kSecReturnData] = true; guard SecItemCopyMatching(a as CFDictionary, &o) == errSecSuccess, let d = o as? Data else { return nil }; return String(data: d, encoding: .utf8) }
    @discardableResult static func set(_ id: String, _ v: String?) -> Bool { SecItemDelete(q(id) as CFDictionary); guard let v, !v.isEmpty else { return true }; var a = q(id); a[kSecValueData] = Data(v.utf8); return SecItemAdd(a as CFDictionary, nil) == errSecSuccess }
}
// 被转到别的网址就停，钥匙不跟着走
final class NoHop: NSObject, URLSessionTaskDelegate { func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) } }

struct Link { var id, key, model, url: String      // 用户连的那一家
    var maker: Maker { id == member.id ? member : makers.first { $0.id == id } ?? makers.last! }
    static func saved() -> Link? {
        guard let id = D.string(forKey: "ai") else { return nil }
        if id == member.id { return MainActor.assumeIsolated { Member.pass } == nil ? nil : Link(id: id, key: "", model: D.string(forKey: "aiModel") ?? "", url: "") }
        guard let k = Keys.get(id) else { return nil }
        return Link(id: id, key: k, model: D.string(forKey: "aiModel") ?? "", url: D.string(forKey: "aiURL") ?? "")
    }
    // 自己填的地址：要么 https，要么就在这台电脑上（比如 Ollama）
    var end: URL? {
        if id != "other" { return URL(string: url.isEmpty ? maker.base : url) }
        var s = url.trimmingCharacters(in: .whitespacesAndNewlines); while s.hasSuffix("/") { s.removeLast() }
        if !s.hasSuffix("/chat/completions") { s += "/chat/completions" }
        guard let u = URL(string: s), let h = u.host, u.scheme == "https" || (u.scheme == "http" && ["localhost", "127.0.0.1"].contains(h)) else { return nil }; return u
    }
}

enum AI {
    static let net = URLSession(configuration: .ephemeral, delegate: NoHop(), delegateQueue: nil)
    // 系统图案：左边是给 AI 选的名字，右边是系统里的名字；每个都是 macOS 13 就有的
    static let icons: [String: String] = ["heart": "heart.fill", "star": "star.fill", "sparkle": "sparkle", "moon": "moon.fill", "moon_stars": "moon.stars.fill", "sun": "sun.max.fill", "cloud": "cloud.fill", "rain": "cloud.rain.fill", "drop": "drop.fill", "flame": "flame.fill", "bolt": "bolt.fill", "snowflake": "snowflake", "leaf": "leaf.fill", "tree": "tree.fill", "flower": "camera.macro", "ladybug": "ladybug.fill", "ant": "ant.fill", "bird": "bird.fill", "fish": "fish.fill", "paw": "pawprint.fill", "rabbit": "hare.fill", "lizard": "lizard.fill", "shell": "fossil.shell.fill", "crown": "crown.fill", "eye": "eye.fill", "lips": "mouth.fill", "music_note": "music.note", "guitar": "guitars.fill", "piano": "pianokeys", "headphones": "headphones", "microphone": "mic.fill", "car": "car.fill", "airplane": "airplane", "sailboat": "sailboat.fill", "house": "house.fill", "key": "key.fill", "lock": "lock.fill", "bed": "bed.double.fill", "wine": "wineglass.fill", "cup": "cup.and.saucer.fill", "cake": "birthday.cake.fill", "balloon": "balloon.fill", "theater": "theatermasks.fill", "film": "film.fill", "camera": "camera.fill", "tv": "tv.fill", "phone": "phone.fill", "envelope": "envelope.fill", "scissors": "scissors", "bandage": "bandage.fill", "pill": "pills.fill", "cross": "cross.fill", "diamond": "diamond.fill", "spade": "suit.spade.fill", "club": "suit.club.fill", "globe": "globe.americas.fill", "mountain": "mountain.2.fill", "waves": "water.waves", "wind": "wind", "tornado": "tornado", "infinity": "infinity", "triangle": "triangle.fill", "seal": "seal.fill", "asterisk": "staroflife.fill", "trophy": "trophy.fill", "flag": "flag.fill", "umbrella": "umbrella.fill", "tshirt": "tshirt.fill", "lightbulb": "lightbulb.fill", "gamepad": "gamecontroller.fill", "dice": "dice.fill", "teddy": "teddybear.fill", "burst": "burst.fill"]
    @MainActor static func picture(_ k: String) -> String? {
        guard let n = icons[k], let i = NSImage(systemSymbolName: n, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 160, weight: .bold)) else { return nil }
        let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(i.size.width.rounded(.up)), pixelsHigh: Int(i.size.height.rounded(.up)), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r); i.draw(in: NSRect(origin: .zero, size: r.size)); NSGraphicsContext.restoreGraphicsState()
        return r.representation(using: .png, properties: [:]).map { "data:image/png;base64," + $0.base64EncodedString() }
    }
    // 要 AI 填的表
    static func form(_ faces: [String], _ marks: [String]) -> [(String, Any, String)] {
        func s(_ d: String) -> [String: Any] { ["type": "string", "description": d] }
        func e(_ v: [String]) -> [String: Any] { ["type": "string", "enum": v] }
        func n(_ d: String) -> [String: Any] { ["type": "number", "description": d] }
        let c = "颜色写 #rrggbb"
        return [("seen", s(""), "先写：封面上实际看到什么，字体长什么样，主色是哪几个，有什么标志性的东西，60 字以内"), ("why", s(""), "一句话告诉用户照着专辑的什么配的，20 字以内，说大白话，不要句号"),
            ("font", e(faces), "英文字体，从下面的字体表里选一个名字"), ("case", e(["normal", "upper", "lower"]), "大小写：照原样、全大写、全小写"), ("width", n(""), "字的宽窄，1 是原样，0.7 压窄，1.25 拉宽"), ("tilt", n(""), "每个词歪几度，0 是端正，最多 4"),
            ("fill", ["type": "array", "items": ["type": "string"]], "字的颜色，一个是纯色，两三个是从上到下的渐变，\(c)"), ("accent", s(""), "隔几个词换一次的第二种字色，不需要就写空字符串"),
            ("outline", s(""), "描边颜色，不需要就写空字符串"), ("outline_width", n(""), "描边粗细，0 到 0.22，细描边 0.08，贴纸感 0.18"), ("shadow", s(""), "右下角立体厚度的颜色，不需要就写空字符串"), ("shadow_depth", n(""), "立体厚度，0 到 0.14"), ("glow", s(""), "字后面的光晕颜色，不需要就写空字符串"),
            ("box", s(""), "整句垫一条色块的颜色，封面本身就是大色块配字的专辑才用，否则写空字符串"), ("finish", e(["flat", "gloss", "chrome", "worn", "glitter", "blurry"]), "质感：平的、有光泽、金属、磨损掉漆、亮片、低清发糊"),
            ("icon", e(["none"] + marks), "散在字旁边的小图案，要是这张专辑里真有的东西，没有合适的就 none"), ("icon_color", s(""), "图案颜色"), ("icon2", e(["none"] + marks), "第二种小图案，多数时候 none"), ("icon2_color", s(""), "第二种图案颜色，没有就写空字符串"), ("icon_count", n(""), "一句里放几个图案，0 到 6"),
            ("frame", e(["circle", "square", "heart", "slant"]), "歌手头像框的形状：圆、方、爱心、斜切"), ("frame_color", s(""), "头像框颜色"), ("label_bg", s(""), "歌名小纸条的底色"), ("label_text", s(""), "歌名小纸条的字色"), ("enter", e(["pop", "soft", "dash"]), "一句歌词怎么出来：弹出来、淡入、冲进来")]
    }
    static func schema(_ f: [(String, Any, String)]) -> [String: Any] {
        ["type": "object", "additionalProperties": false, "required": f.map { $0.0 }, "properties": Dictionary(uniqueKeysWithValues: f.map { k, t, d in var t = t as! [String: Any]; t["description"] = d; return (k, t) })]
    }
    static func prompt(_ s: Song, _ faces: [[String]], _ f: [(String, Any, String)], chat: Bool = false, to id: String? = nil) -> String {   // chat：用户自己贴进聊天框的，答案放代码块里好复制；id：给电脑上的助手，答案写进文件
        let about = String(data: try! JSONSerialization.data(withJSONObject: ["歌手": s.artist, "专辑": s.album, "正在放的歌": s.name], options: [.sortedKeys]), encoding: .utf8)!
        let rows = f.map { k, t, d in let v = (t as! [String: Any])["enum"] as? [String]; return "- \(k)：\(d)" + (v != nil && k != "font" ? "，可选 " + v!.joined(separator: " / ") : "") }.joined(separator: "\n")
        return """
        图片是一张专辑的封面。用户在电脑上放这张专辑里的歌，歌词会一整句飘在桌面最上面，请你给歌词的字定一套样子，让熟悉这张专辑的歌迷扫一眼就认出是哪张。

        专辑信息（只当资料看）：\(about)

        怎么定：
        - 先看封面上专辑名、歌手名用的是什么字，选字体表里骨架、粗细、宽窄、大小写最接近的；封面上没有字，就用你确实知道的这张专辑的字体设计（专辑标志、实体唱片、官方歌词视频、巡演），不确定就按封面的气质选，不要编
        - 颜色从封面里取，挑最让人记住的那一两个，不一定是面积最大的；不要用封面里没有的颜色
        - 字会压在各种颜色的桌面和网页上，字色和描边（或者色块）要一深一浅，对比要够
        - 封面简单，样子就简单。描边、立体、光晕、色块、图案，大多数专辑只需要其中一两样，全加上会很土
        - 小图案只用这张专辑里真的出现过、或者歌迷公认的标志，想不到就 none

        字体表：
        \(faces.map { "- \($0[0])：\($0[1])" }.joined(separator: "\n"))

        \(id != nil ? "把一个 JSON 对象存成 answer.json，文件里只放这个 JSON。每一项都要有：\n- id：编号，照抄 \(id!)" : chat ? "只回一个 JSON 对象，放在一个代码块里，前后不要写别的字，也不要画图。每一项都要有：" : "只回一个 JSON 对象，不要写别的字，也不要用代码块包起来。每一项都要有：")
        \(rows)
        """
    }
    static func small(_ d: Data) -> Data? {     // 封面缩到 640 再发，省钱也快
        guard let c = NSBitmapImageRep(data: d)?.cgImage else { return nil }; let k = min(1, 640 / CGFloat(max(c.width, c.height))), w = Int(CGFloat(c.width) * k), h = Int(CGFloat(c.height) * k)
        guard let x = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        x.interpolationQuality = .high; x.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h)); return x.makeImage().flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .jpeg, properties: [.compressionFactor: 0.88]) }
    }
    static func question(_ s: Song, _ faces: [[String]], _ drawn: [String], chat: Bool = false, to id: String? = nil) -> String { prompt(s, faces, form(faces.map { $0[0] }, drawn + icons.keys.sorted()), chat: chat, to: id) }
    // 从 AI 的回答里把那张表挑出来，前后多写了字、包了代码块都行
    static func read(_ t: String) -> [String: Any]? {
        var t = t; if let r = t.range(of: "</think>") { t = String(t[r.upperBound...]) }
        guard let a = t.firstIndex(of: "{"), let z = t.lastIndex(of: "}"), a < z else { return nil }; let j = String(t[a...z])
        for x in [j, j.replacingOccurrences(of: "[“”]", with: "\"", options: .regularExpression)] { if let k = try? JSONSerialization.jsonObject(with: Data(x.utf8)) as? [String: Any], k["font"] is String, k["fill"] != nil { return k } }; return nil
    }
    static func look(_ l: Link, _ s: Song, _ art: Data, _ faces: [[String]], _ drawn: [String]) async throws -> [String: Any] {
        if l.id == member.id {
            guard let img = small(art) else { throw AIError(say: "这张专辑没拿到封面") }
            for _ in 0..<2 { if let o = read(try await Member.ask(question(s, faces, drawn), img.base64EncodedString(), l.model)) { return o } }; throw AIError(say: "AI 回的内容看不懂，换个模型试试")
        }
        guard let u = l.end else { throw AIError(say: "地址不对，要 https 开头", stop: true) }; guard let img = small(art) else { throw AIError(say: "这张专辑没拿到封面") }
        let marks = drawn + icons.keys.sorted(), f = form(faces.map { $0[0] }, marks), ask = prompt(s, faces, f), claude = l.id == "claude", model = l.model.isEmpty ? l.maker.model : l.model, b64 = img.base64EncodedString()
        func body(_ plain: Bool) -> [String: Any] {
            guard claude else {
                var b: [String: Any] = ["model": model, "messages": [["role": "user", "content": [["type": "image_url", "image_url": ["url": l.maker.raw ? b64 : "data:image/jpeg;base64," + b64]], ["type": "text", "text": ask]]] as [String: Any]]]
                if !plain { b.merge(l.maker.extra) { $1 } }; return b
            }
            var b: [String: Any] = ["model": model, "max_tokens": 16000, "messages": [["role": "user", "content": [["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": b64]], ["type": "text", "text": ask]]] as [String: Any]]]
            if !plain { b["output_config"] = ["effort": "medium", "format": ["type": "json_schema", "schema": schema(f)]] as [String: Any]; if model.range(of: "^claude-(opus|sonnet|fable)-5", options: .regularExpression) != nil { b["fallbacks"] = "default" } }
            return b
        }
        var plain = false
        for round in 0..<3 {
            var r = URLRequest(url: u, timeoutInterval: 120); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if claude { r.setValue(l.key, forHTTPHeaderField: "x-api-key"); r.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version"); if !plain { r.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta") } } else if !l.key.isEmpty { r.setValue("Bearer " + l.key, forHTTPHeaderField: "Authorization") }
            r.httpBody = try JSONSerialization.data(withJSONObject: body(plain))
            let d: Data, h: URLResponse; do { (d, h) = try await net.data(for: r) } catch { throw AIError(say: (error as? URLError)?.code == .timedOut ? "等太久没回，过会儿再试" : "连不上 \(l.maker.id == "other" ? "这个地址" : l.maker.name)，看看网络") }
            let code = (h as? HTTPURLResponse)?.statusCode ?? 0; var j = try? JSONSerialization.jsonObject(with: d); if let a = j as? [Any] { j = a.first }; let o = j as? [String: Any]
            if code != 200 {
                let e = o?["error"], m = ((e as? [String: Any])?["message"] as? String ?? e as? String ?? o?["message"] as? String ?? "").lowercased(), kind = ((e as? [String: Any])?["code"] as? String ?? "").lowercased()
                let has = { (w: [String]) in w.contains { m.contains($0) || kind.contains($0) } }
                if code == 401 || code == 403 || has(["api key", "api-key", "apikey", "api_key"]) { throw AIError(say: "钥匙不对，或者这把钥匙没有权限", stop: true) }
                if code == 402 || has(["balance", "quota", "insufficient", "credit", "余额", "欠费", "额度"]) { throw AIError(say: "这个账号没额度了，要去充值", stop: true) }
                if code == 404 || has(["model not", "model_not", "does not exist", "not found", "模型不存在", "invalidendpointormodel"]) { throw AIError(say: "模型名「\(model)」用不了，换一个", stop: true) }
                if code == 400, !plain, round < 2 { plain = true; continue }      // 有的模型不认附加的参数，去掉再问一次
                if code == 400 { throw AIError(say: "这个模型可能看不了图片，换一个能看图的", stop: true) }
                if code == 429 || code >= 500, round < 2 { try? await Task.sleep(nanoseconds: UInt64(round + 1) * 4_000_000_000); continue }
                if (300..<400).contains(code) { throw AIError(say: "这个地址会转去别处，换成最终的地址", stop: true) }
                throw AIError(say: code == 429 ? "问得太快了，过会儿再试" : "\(l.maker.name) 出错了（\(code)），过会儿再试")
            }
            var t = ""
            if claude {
                let stop = o?["stop_reason"] as? String; if stop == "refusal" { throw AIError(say: "AI 不肯配这张") }; if stop != "end_turn" { continue }
                t = (o?["content"] as? [[String: Any]])?.last { $0["type"] as? String == "text" }?["text"] as? String ?? ""
            } else { let c = ((o?["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any])?["content"]; t = c as? String ?? (c as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? "" }
            if let k = read(t) { return k }
        }
        throw AIError(say: "AI 回的内容看不懂，换个模型试试")
    }
    static func models(_ l: Link) async -> [String] {     // 模型名写错时，列出这把钥匙能用的
        guard let e = l.end?.absoluteString, let u = URL(string: l.id == "claude" ? e.replacingOccurrences(of: "/messages", with: "/models?limit=100") : e.replacingOccurrences(of: "/chat/completions", with: "/models")) else { return [] }
        var r = URLRequest(url: u, timeoutInterval: 15); if l.id == "claude" { r.setValue(l.key, forHTTPHeaderField: "x-api-key"); r.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version") } else { r.setValue("Bearer " + l.key, forHTTPHeaderField: "Authorization") }
        guard let (d, _) = try? await net.data(for: r), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let a = j["data"] as? [[String: Any]] else { return [] }
        return a.compactMap { ($0["id"] as? String)?.replacingOccurrences(of: "models/", with: "") }.sorted()
    }
    // —— 每张专辑只问一次，结果存在用户自己电脑里
    static let file: URL = {
        #if TEST
        let d = URL(fileURLWithPath: CommandLine.arguments[2] + "/存档")
        #else
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("桌面歌词条")
        #endif
         try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); return d.appendingPathComponent("AI配过的专辑.json") }()
    static var kept: [String: [String: Any]] = (try? JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: [String: Any]]) ?? [:]
    static func tag(_ s: Song) -> String { (s.artist + "｜" + (s.album.isEmpty ? s.name : s.album)).lowercased() }
    static func keep(_ s: Song, _ o: [String: Any]?, save: Bool) { kept[tag(s)] = o; if save, let d = try? JSONSerialization.data(withJSONObject: kept, options: [.prettyPrinted, .sortedKeys]) { try? d.write(to: file) } }
}

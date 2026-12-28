import AppKit
import CryptoKit
import Security
// 用 ChatGPT 会员：走 OpenAI 给开源软件开的「Sign in with ChatGPT」，在浏览器里登录和同意，软件只拿到一张能用会员额度问 AI 的通行证，看不到密码和聊天记录
// 官方说明 https://developers.openai.com/siwc/token-sharing-open-source
struct Pass: Codable { var client, id, access, refresh, sub, email: String; var until: Date }

// 浏览器登录完会跳回 127.0.0.1，这里开一扇只有这台电脑自己能进的门等着接
final class Door: @unchecked Sendable {
    let fd: Int32; private(set) var port: UInt16 = 0; private let lock = NSLock(); private var shut = false
    init?() {
        fd = socket(AF_INET, SOCK_STREAM, 0); guard fd >= 0 else { return nil }; var yes: Int32 = 1; setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, 4)
        for p in [UInt16(1455), 0] {
            var a = sockaddr_in(); a.sin_family = sa_family_t(AF_INET); a.sin_port = p.bigEndian; a.sin_addr.s_addr = inet_addr("127.0.0.1"); var n = socklen_t(MemoryLayout<sockaddr_in>.size)
            let ok = withUnsafeMutablePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, n) == 0 && listen(fd, 8) == 0 && getsockname(fd, $0, &n) == 0 } }
            if ok { port = UInt16(bigEndian: a.sin_port); return }
        }
        Darwin.close(fd); return nil
    }
    var back: String { "http://127.0.0.1:\(port)/auth/callback" }
    func cancel() { lock.lock(); shut = true; lock.unlock() }
    private var gone: Bool { lock.lock(); defer { lock.unlock() }; return shut }
    // 只认带着这次暗号（state）的那一下，别的一律不理；最多等 5 分钟
    func wait(_ state: String) async -> [String: String]? {
        await withCheckedContinuation { c in Thread.detachNewThread { [self] in
            var got: [String: String]?; let end = Date().addingTimeInterval(300)
            while got == nil, !gone, Date() < end {
                var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0); guard poll(&p, 1, 300) > 0 else { continue }; let s = accept(fd, nil, nil); guard s >= 0 else { continue }
                var t = timeval(tv_sec: 3, tv_usec: 0), one: Int32 = 1; setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &t, socklen_t(MemoryLayout<timeval>.size)); setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &one, 4)
                var d = Data(), b = [UInt8](repeating: 0, count: 4096); while d.count < 32768, d.range(of: Data("\r\n\r\n".utf8)) == nil { let n = read(s, &b, b.count); if n <= 0 { break }; d.append(contentsOf: b[0..<n]) }
                let l = String(decoding: d, as: UTF8.self).components(separatedBy: "\r\n")[0].components(separatedBy: " "), u = l.count > 1 && l[0] == "GET" ? URLComponents(string: l[1]) : nil
                let q = Dictionary((u?.percentEncodedQuery ?? "").components(separatedBy: "&").compactMap { x -> (String, String)? in let k = x.split(separator: "=", maxSplits: 1).map { $0.replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? "" }; return k.count == 2 ? (k[0], k[1]) : nil }, uniquingKeysWith: { a, _ in a })
                let hit = u?.path == "/auth/callback" && q["state"] == state; if hit { got = q }
                let say = !hit ? "" : q["code"] == nil ? "没有连上，可以关掉这一页了" : "登录好了，可以关掉这一页，回到桌面歌词条看结果"
                let h = Data("<!doctype html><meta charset=utf-8><title>桌面歌词条</title><body style=\"font:22px/1.6 -apple-system;display:grid;place-items:center;height:90vh;margin:0\">\(say)".utf8)
                let r = Data("HTTP/1.1 \(hit ? "200 OK" : "404 Not Found")\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(h.count)\r\nConnection: close\r\nReferrer-Policy: no-referrer\r\n\r\n".utf8) + h
                _ = r.withUnsafeBytes { write(s, $0.baseAddress, r.count) }; Darwin.close(s)
            }
            Darwin.close(fd); c.resume(returning: got)
        } }
    }
}

@MainActor enum Member {
    #if TEST
    static var root = "https://auth.openai.com", api = "https://api.openai.com/v1", show: (URL) -> Void = { _ in }
    #else
    static let root = "https://auth.openai.com", api = "https://api.openai.com/v1", show: (URL) -> Void = { NSWorkspace.shared.open($0) }
    #endif
    static let usage = URL(string: "https://chatgpt.com/settings/usage")!, need = "chatgpt.tokens.use.direct", res = "https://api.openai.com/v1"
    static var pass: Pass? = Keys.get("chatgpt").flatMap { try? JSONDecoder().decode(Pass.self, from: Data($0.utf8)) }
    static var door: Door?, renewing: Task<String, Error>?
    static func keep(_ p: Pass?) -> Bool { pass = p; return Keys.set("chatgpt", p.flatMap { try? JSONEncoder().encode($0) }.map { String(decoding: $0, as: UTF8.self) }) }
    static func dice() -> String { b64(Data((0..<32).map { _ in UInt8.random(in: 0...255) })) }     // 系统的安全随机数
    nonisolated static func b64(_ d: Data) -> String { d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
    nonisolated static func unb64(_ s: String) -> Data? { var t = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/"); while t.count % 4 != 0 { t += "=" }; return Data(base64Encoded: t) }
    nonisolated static func pack(_ q: [(String, String)]) -> String { var ok = CharacterSet.alphanumerics; ok.insert(charactersIn: "-._~"); return q.map { $0 + "=" + ($1.addingPercentEncoding(withAllowedCharacters: ok) ?? "") }.joined(separator: "&") }
    static func post(_ path: String, _ q: [(String, String)]) async throws -> (Int, [String: Any]) {
        var r = URLRequest(url: URL(string: root + "/api/accounts/oauth/" + path)!, timeoutInterval: 30); r.httpMethod = "POST"; r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type"); r.httpBody = Data(pack(q).utf8)
        guard let (d, h) = try? await AI.net.data(for: r) else { throw AIError(say: "连不上 ChatGPT，看看网络") }
        return ((h as? HTTPURLResponse)?.statusCode ?? 0, (try? JSONSerialization.jsonObject(with: d) as? [String: Any]) ?? [:])
    }
    // 点「用 ChatGPT 继续」：打开浏览器登录 → 接回来 → 换通行证 → 核对身份 → 存进钥匙串
    static func login() async throws {
        door?.cancel(); guard let d = Door() else { throw AIError(say: "没法接收登录结果，重开软件再试一次") }; door = d; defer { if door === d { door = nil } }
        let host = D.string(forKey: "gptHost") ?? "urn:uuid:" + UUID().uuidString.lowercased(); D.set(host, forKey: "gptHost")
        let old = D.string(forKey: "gptClient"), state = dice(), nonce = dice(), proof = dice()
        var q = [("client_id", old ?? "dynamic_agent_client"), ("ext_agent_host_id", host), ("response_type", "code"), ("redirect_uri", d.back), ("scope", "openid profile email offline_access resource.invoke " + need), ("resource", res), ("state", state), ("nonce", nonce), ("code_challenge_method", "S256"), ("code_challenge", b64(Data(SHA256.hash(data: Data(proof.utf8)))))]
        if old == nil { q.append(("agent_name_hint", "桌面歌词条")) }
        show(URL(string: root + "/api/accounts/authorize?" + pack(q))!)
        guard let b = await d.wait(state) else { throw AIError(say: door === d ? "等了 5 分钟没登录好，再点一次" : "") }
        guard let code = b["code"] else { if b["error"] != "access_denied" { forget() }; throw AIError(say: b["error"] == "access_denied" ? "你在网页里点了不同意，没有连" : "ChatGPT 没让登录，再点一次试试") }
        let client = b["client_id"] ?? old ?? ""; guard !client.isEmpty, old == nil || client == old else { forget(); throw AIError(say: "登录结果对不上，再点一次") }
        let (c, o) = try await post("token", [("grant_type", "authorization_code"), ("client_id", client), ("code", code), ("code_verifier", proof), ("redirect_uri", d.back), ("resource", res)])
        guard c == 200, let id = o["id_token"] as? String, let a = o["access_token"] as? String, let f = o["refresh_token"] as? String else { throw AIError(say: "登录没走完（\(c)），再点一次") }
        let who = try await check(id, client, nonce), sub = who["sub"] as? String ?? ""
        if let was = D.string(forKey: "gptSub"), old != nil, was != sub { forget(); throw AIError(say: "这次登的不是上次那个账号，再点一次就按新账号连") }
        D.set(client, forKey: "gptClient"); D.set(sub, forKey: "gptSub")
        guard (o["scope"] as? String ?? "").components(separatedBy: " ").contains(need) else { throw AIError(say: "登录了，但是没同意用会员额度，再点一次，把「Use your ChatGPT plan」打开") }
        guard keep(Pass(client: client, id: id, access: a, refresh: f, sub: sub, email: who["email"] as? String ?? "", until: Date().addingTimeInterval(o["expires_in"] as? Double ?? 3600))) else { throw AIError(say: "登录好了，但是没存进钥匙串，重开软件要再登一次") }
    }
    static func forget() { for k in ["gptClient", "gptSub"] { D.removeObject(forKey: k) } }
    // 身份证明要真是 OpenAI 签的、发给这个软件的、这一次的
    static func check(_ t: String, _ client: String, _ nonce: String) async throws -> [String: Any] {
        let bad = AIError(say: "登录结果没通过核对，再点一次"), p = t.components(separatedBy: "."); guard p.count == 3, let hd = unb64(p[0]), let bd = unb64(p[1]), let sig = unb64(p[2]), let h = try? JSONSerialization.jsonObject(with: hd) as? [String: Any], let o = try? JSONSerialization.jsonObject(with: bd) as? [String: Any], h["alg"] as? String == "RS256" else { throw bad }
        guard let (d, _) = try? await AI.net.data(from: URL(string: root + "/.well-known/jwks.json")!) else { throw AIError(say: "连不上 ChatGPT，看看网络") }
        guard let ks = (try? JSONSerialization.jsonObject(with: d) as? [String: Any])?["keys"] as? [[String: Any]], let k = ks.first(where: { $0["kid"] as? String == h["kid"] as? String && $0["kty"] as? String == "RSA" }), let n = (k["n"] as? String).flatMap(unb64), let e = (k["e"] as? String).flatMap(unb64) else { throw bad }
        func der(_ tag: UInt8, _ v: Data) -> Data { var l = [UInt8](); if v.count < 128 { l = [UInt8(v.count)] } else { var c = v.count; while c > 0 { l.insert(UInt8(c & 255), at: 0); c >>= 8 }; l.insert(0x80 | UInt8(l.count), at: 0) }; return Data([tag] + l) + v }
        func int(_ v: Data) -> Data { der(2, (v.first ?? 0) > 127 ? Data([0]) + v : v) }
        guard let key = SecKeyCreateWithData(der(0x30, int(n) + int(e)) as CFData, [kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPublic] as [CFString: Any] as CFDictionary, nil), SecKeyVerifySignature(key, .rsaSignatureMessagePKCS1v15SHA256, Data((p[0] + "." + p[1]).utf8) as CFData, sig as CFData, nil) else { throw bad }
        let aud = o["aud"] as? [String] ?? [o["aud"] as? String ?? ""]; guard o["iss"] as? String == "https://auth.openai.com", aud.contains(client), o["nonce"] as? String == nonce, (o["exp"] as? Double ?? 0) > Date().timeIntervalSince1970 - 300, !(o["sub"] as? String ?? "").isEmpty else { throw bad }
        return o
    }
    // 通行证一小时一换，快到期就续；同时来几个只续一次
    static func token() async throws -> String {
        guard let p = pass else { throw AIError(say: "ChatGPT 没登录，重新点一次登录", stop: true) }; if p.until.timeIntervalSinceNow > 120 { return p.access }
        if let r = renewing { return try await r.value }
        let t = Task { () throws -> String in
            let (c, o) = try await post("token", [("grant_type", "refresh_token"), ("client_id", p.client), ("refresh_token", p.refresh), ("resource", res)])
            guard c == 200, let a = o["access_token"] as? String else {
                let e = o["error"] as? String ?? (o["error"] as? [String: Any])?["code"] as? String ?? ""
                if c < 500, ["invalid_grant", "invalid_refresh_token", "token_expired", "refresh_token_expired", "refresh_token_invalidated", "refresh_token_reused"].contains(e) { _ = keep(nil); throw AIError(say: "ChatGPT 的登录过期了，重新点一次登录", stop: true) }
                throw AIError(say: "ChatGPT 续登录没成（\(c)），过会儿再试")
            }
            var n = p; n.access = a; n.refresh = o["refresh_token"] as? String ?? p.refresh; n.id = o["id_token"] as? String ?? p.id; n.until = Date().addingTimeInterval(o["expires_in"] as? Double ?? 3600); if pass?.client == p.client { _ = keep(n) }; return a
        }
        renewing = t; defer { renewing = nil }; return try await t.value
    }
    static func logout() async -> Bool { guard let p = pass else { return true }; _ = keep(nil); return (try? await post("revoke", [("token", p.refresh), ("token_type_hint", "refresh_token"), ("client_id", p.client)]))?.0 == 200 }
    static func models() async -> [String] {     // 这个会员能用哪些，照 ChatGPT 给的顺序
        guard let t = try? await token() else { return [] }; var r = URLRequest(url: URL(string: api + "/models")!, timeoutInterval: 20); r.setValue("Bearer " + t, forHTTPHeaderField: "Authorization")
        guard let (d, _) = try? await AI.net.data(for: r), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let a = o["models"] as? [[String: Any]] else { return [] }
        return a.filter { $0["visibility"] as? String == "list" }.compactMap { $0["slug"] as? String }
    }
    static func why(_ code: Int, _ e: String, _ model: String) -> AIError {
        switch e {
        case "subscription_sharing_usage_limit_exceeded": return AIError(say: "ChatGPT 这阵子的额度用完了，点「管理额度」看看")
        case "subscription_sharing_user_not_eligible": return AIError(say: "这个 ChatGPT 账号不能用，要 Go、Plus、Pro 或者 Business 会员", stop: true)
        case "subscription_sharing_unsupported_capability", "model_not_found": return AIError(say: "模型「\(model)」用不了，换一个", stop: true)
        default: break
        }
        if code == 401 { return AIError(say: "ChatGPT 不认这次登录了，退出重新登一次", stop: true) }
        if code == 403 { return AIError(say: "ChatGPT 不让这个账号或者这个地区用", stop: true) }
        if code == 400 || code == 404 { return AIError(say: "模型「\(model)」用不了，换一个", stop: true) }
        return AIError(say: "ChatGPT 现在忙不过来，过会儿再试")
    }
    static func ask(_ text: String, _ jpg: String, _ model: String) async throws -> String {
        let body: [String: Any] = ["model": model, "store": false, "stream": true, "input": [["role": "user", "content": [["type": "input_image", "image_url": "data:image/jpeg;base64," + jpg], ["type": "input_text", "text": text]]] as [String: Any]]]
        for round in 0..<3 {
            var r = URLRequest(url: URL(string: api + "/responses")!, timeoutInterval: 180); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.setValue("Bearer " + (try await token()), forHTTPHeaderField: "Authorization"); r.httpBody = try JSONSerialization.data(withJSONObject: body)
            var out = "", fail: AIError?
            do {
                let (b, h) = try await AI.net.bytes(for: r), code = (h as? HTTPURLResponse)?.statusCode ?? 0
                if code != 200 { var d = Data(); for try await x in b { d.append(x); if d.count > 65536 { break } }; let e = (try? JSONSerialization.jsonObject(with: d) as? [String: Any])?["error"] as? [String: Any]; fail = why(code, e?["code"] as? String ?? "", model) }
                else {
                    for try await l in b.lines where l.hasPrefix("data:") {
                        guard let o = try? JSONSerialization.jsonObject(with: Data(l.dropFirst(5).utf8)) as? [String: Any], let t = o["type"] as? String else { continue }
                        if t == "response.output_text.delta" { out += o["delta"] as? String ?? "" } else if t == "response.completed" { return out }
                        else if t == "response.failed" || t == "error" { let e = (o["response"] as? [String: Any])?["error"] as? [String: Any] ?? o["error"] as? [String: Any] ?? o; fail = why(500, e["code"] as? String ?? "", model); break } else if t == "response.incomplete" { break }
                    }
                }
            } catch let e as AIError { throw e } catch { throw AIError(say: (error as? URLError)?.code == .timedOut ? "等太久没回，过会儿再试" : "连不上 ChatGPT，看看网络") }
            if let f = fail, f.stop || f.say.contains("额度") { throw f }; if round < 2 { try? await Task.sleep(nanoseconds: UInt64(round + 1) * 3_000_000_000) } else { throw fail ?? AIError(say: "ChatGPT 说到一半断了，过会儿再试") }
        }
        throw AIError(say: "ChatGPT 说到一半断了，过会儿再试")
    }
}

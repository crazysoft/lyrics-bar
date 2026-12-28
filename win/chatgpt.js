// 用 ChatGPT 会员：走 OpenAI 给开源软件开的「Sign in with ChatGPT」，在浏览器里登录和同意，软件只拿到一张能用会员额度问 AI 的通行证，看不到密码和聊天记录
// 官方说明 https://developers.openai.com/siwc/token-sharing-open-source
const http = require('http'), crypto = require('crypto'), { shell } = require('electron'), { bad, go, sleep } = require('./ai'), box = require('./box')
const cfg = { root: 'https://auth.openai.com', api: 'https://api.openai.com/v1', show: u => shell.openExternal(u) }
const need = 'chatgpt.tokens.use.direct', res = 'https://api.openai.com/v1', usage = 'https://chatgpt.com/settings/usage'
let pass, door, renewing
const load = () => { if (pass === undefined) try { pass = JSON.parse(box.secret('chatgpt') || 'null') } catch { pass = null } return pass }
const keep = p => { pass = p; return box.secret('chatgpt', p && JSON.stringify(p)) }
const dice = () => crypto.randomBytes(32).toString('base64url')
async function post(path, q) {
  try { const r = await go(cfg.root + '/api/accounts/oauth/' + path, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: new URLSearchParams(q).toString() }); let o = {}; try { o = await r.json() } catch { } return [r.status, o || {}] } catch { throw bad('连不上 ChatGPT，看看网络') }
}
// 浏览器登录完会跳回 127.0.0.1，这里开一扇只有这台电脑自己能进的门等着接；只认带着这次暗号（state）的那一下，最多等 5 分钟
async function open() {
  const listen = p => new Promise((ok, no) => { const s = http.createServer(); s.once('error', no); s.listen(p, '127.0.0.1', () => ok(s)) })
  let s; try { s = await listen(1455) } catch { try { s = await listen(0) } catch { return null } }
  let done, timer; const got = new Promise(r => done = r), shut = v => { clearTimeout(timer); done(v); s.close(); setTimeout(() => s.closeAllConnections(), 500) }; timer = setTimeout(() => shut(null), 300000)
  const d = { back: `http://127.0.0.1:${s.address().port}/auth/callback`, state: '', got, cancel: () => shut(null) }
  s.on('request', (q, r) => {
    const u = new URL(q.url, d.back), hit = q.method == 'GET' && u.pathname == '/auth/callback' && u.searchParams.get('state') == d.state, a = Object.fromEntries(u.searchParams)
    r.writeHead(hit ? 200 : 404, { 'Content-Type': 'text/html; charset=utf-8', Connection: 'close', 'Referrer-Policy': 'no-referrer' })
    r.end('<!doctype html><meta charset=utf-8><title>桌面歌词条</title><body style="font:22px/1.6 sans-serif;display:grid;place-items:center;height:90vh;margin:0">' + (!hit ? '' : a.code ? '登录好了，可以关掉这一页，回到桌面歌词条看结果' : '没有连上，可以关掉这一页了')); if (hit) shut(a)
  }); return d
}
const forget = () => { box.set('gptClient'); box.set('gptSub') }
async function login() {
  door?.cancel(); const d = await open(); if (!d) throw bad('没法接收登录结果，重开软件再试一次'); door = d
  try {
    const host = box.get('gptHost') || 'urn:uuid:' + crypto.randomUUID(); box.set('gptHost', host)
    const old = box.get('gptClient'), nonce = dice(), proof = dice(); d.state = dice()
    const q = { client_id: old || 'dynamic_agent_client', ext_agent_host_id: host, response_type: 'code', redirect_uri: d.back, scope: 'openid profile email offline_access resource.invoke ' + need, resource: res, state: d.state, nonce, code_challenge_method: 'S256', code_challenge: crypto.createHash('sha256').update(proof).digest('base64url'), ...(old ? {} : { agent_name_hint: '桌面歌词条' }) }
    cfg.show(cfg.root + '/api/accounts/authorize?' + new URLSearchParams(q).toString().replace(/\+/g, '%20'))
    const b = await d.got; if (!b) throw bad(door === d ? '等了 5 分钟没登录好，再点一次' : '')
    if (!b.code) { if (b.error != 'access_denied') forget(); throw bad(b.error == 'access_denied' ? '你在网页里点了不同意，没有连' : 'ChatGPT 没让登录，再点一次试试') }
    const client = b.client_id || old || ''; if (!client || (old && client != old)) { forget(); throw bad('登录结果对不上，再点一次') }
    const [c, o] = await post('token', { grant_type: 'authorization_code', client_id: client, code: b.code, code_verifier: proof, redirect_uri: d.back, resource: res })
    if (c != 200 || !o.id_token || !o.access_token || !o.refresh_token) throw bad(`登录没走完（${c}），再点一次`)
    const who = await check(o.id_token, client, nonce), was = box.get('gptSub'); if (old && was && was != who.sub) { forget(); throw bad('这次登的不是上次那个账号，再点一次就按新账号连') }
    box.set('gptClient', client); box.set('gptSub', who.sub)
    if (!String(o.scope || '').split(' ').includes(need)) throw bad('登录了，但是没同意用会员额度，再点一次，把「Use your ChatGPT plan」打开')
    if (!keep({ client, id: o.id_token, access: o.access_token, refresh: o.refresh_token, sub: who.sub, email: who.email || '', until: Date.now() + (o.expires_in || 3600) * 1000 })) throw bad('登录好了，但是没存下来，重开软件要再登一次')
  } finally { if (door === d) door = null }
}
// 身份证明要真是 OpenAI 签的、发给这个软件的、这一次的
async function check(t, client, nonce) {
  const no = bad('登录结果没通过核对，再点一次'), p = String(t).split('.'), un = x => JSON.parse(Buffer.from(x, 'base64url').toString()); let h, o, ks
  try { h = un(p[0]); o = un(p[1]) } catch { throw no } if (p.length != 3 || h.alg != 'RS256') throw no
  try { ks = (await (await go(cfg.root + '/.well-known/jwks.json')).json()).keys } catch { throw bad('连不上 ChatGPT，看看网络') }
  const k = (ks || []).find(x => x.kid == h.kid && x.kty == 'RSA'); if (!k) throw no
  let ok = false; try { ok = crypto.verify('RSA-SHA256', Buffer.from(p[0] + '.' + p[1]), crypto.createPublicKey({ key: { kty: 'RSA', n: k.n, e: k.e }, format: 'jwk' }), Buffer.from(p[2], 'base64url')) } catch { }
  if (!ok || o.iss != 'https://auth.openai.com' || ![].concat(o.aud).includes(client) || o.nonce !== nonce || !(o.exp > Date.now() / 1000 - 300) || !o.sub) throw no; return o
}
// 通行证一小时一换，快到期就续；同时来几个只续一次
async function token() {
  const p = load(); if (!p) throw bad('ChatGPT 没登录，重新点一次登录', 1); if (p.until - Date.now() > 120000) return p.access; if (renewing) return renewing
  renewing = (async () => {
    const [c, o] = await post('token', { grant_type: 'refresh_token', client_id: p.client, refresh_token: p.refresh, resource: res })
    if (c != 200 || !o.access_token) {
      const e = typeof o.error == 'string' ? o.error : o.error?.code || ''
      if (c < 500 && ['invalid_grant', 'invalid_refresh_token', 'token_expired', 'refresh_token_expired', 'refresh_token_invalidated', 'refresh_token_reused'].includes(e)) { keep(null); throw bad('ChatGPT 的登录过期了，重新点一次登录', 1) }
      throw bad(`ChatGPT 续登录没成（${c}），过会儿再试`)
    }
    if (pass?.client == p.client) keep({ ...p, access: o.access_token, refresh: o.refresh_token || p.refresh, id: o.id_token || p.id, until: Date.now() + (o.expires_in || 3600) * 1000 }); return o.access_token
  })(); try { return await renewing } finally { renewing = null }
}
async function logout() { const p = load(); if (!p) return true; keep(null); try { return (await post('revoke', { token: p.refresh, token_type_hint: 'refresh_token', client_id: p.client }))[0] == 200 } catch { return false } }
async function models() { try { const o = await (await go(cfg.api + '/models', { headers: { Authorization: 'Bearer ' + await token() } }, 20)).json(); return (o.models || []).filter(x => x.visibility == 'list').map(x => x.slug).filter(Boolean) } catch { return [] } }
function why(code, e, model) {
  if (e == 'subscription_sharing_usage_limit_exceeded') return Object.assign(bad('ChatGPT 这阵子的额度用完了，点「管理额度」看看'), { now: 1 })
  if (e == 'subscription_sharing_user_not_eligible') return bad('这个 ChatGPT 账号不能用，要 Go、Plus、Pro 或者 Business 会员', 1)
  if (['subscription_sharing_unsupported_capability', 'model_not_found'].includes(e) || code == 400 || code == 404) return bad(`模型「${model}」用不了，换一个`, 1)
  if (code == 401) return bad('ChatGPT 不认这次登录了，退出重新登一次', 1)
  if (code == 403) return bad('ChatGPT 不让这个账号或者这个地区用', 1)
  return bad('ChatGPT 现在忙不过来，过会儿再试')
}
async function ask(text, jpg, model) {
  const body = JSON.stringify({ model, store: false, stream: true, input: [{ role: 'user', content: [{ type: 'input_image', image_url: 'data:image/jpeg;base64,' + jpg }, { type: 'input_text', text }] }] })
  for (let round = 0; ; round++) {
    const t = await token(); let out = '', fail, rest = ''
    try {
      const r = await go(cfg.api + '/responses', { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + t }, body }, 180)
      if (r.status != 200) { let e = {}; try { e = (await r.json()).error || {} } catch { } fail = why(r.status, e.code || '', model) }
      else { const dec = new TextDecoder(); scan: for await (const x of r.body) { rest += dec.decode(x, { stream: true }); let i; while ((i = rest.indexOf('\n')) >= 0) {
        const l = rest.slice(0, i).trim(); rest = rest.slice(i + 1); if (!l.startsWith('data:')) continue; let o; try { o = JSON.parse(l.slice(5)) } catch { continue }
        if (o.type == 'response.output_text.delta') out += o.delta || ''; else if (o.type == 'response.completed') return out
        else if (o.type == 'response.failed' || o.type == 'error') { fail = why(500, (o.response?.error || o.error || o).code || '', model); break scan } else if (o.type == 'response.incomplete') break scan } } }
    } catch (x) { throw bad(x.name == 'TimeoutError' ? '等太久没回，过会儿再试' : '连不上 ChatGPT，看看网络') }
    if (fail && (fail.stop || fail.now)) throw fail; if (round >= 2) throw fail || bad('ChatGPT 说到一半断了，过会儿再试'); await sleep((round + 1) * 3000)
  }
}
module.exports = { cfg, usage, login, logout, models, ask, token, pass: load, cancel: () => door?.cancel(), wipe: () => { pass = undefined } }

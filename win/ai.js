// 让用户自己的 AI 看专辑，配出歌词条的样子；跟 Mac 版 app/ai.swift 是同一套问法。钥匙用 Windows 自带的加密存着，只发给用户选的那一家
const { net, nativeImage } = require('electron')
const makers = [
  { id: 'claude', name: 'Claude', base: 'https://api.anthropic.com/v1/messages', model: 'claude-opus-5-6', page: 'https://platform.claude.com/settings/keys' },
  { id: 'openai', name: 'ChatGPT（OpenAI）', base: 'https://api.openai.com/v1/chat/completions', model: 'gpt-6.1-terra', page: 'https://platform.openai.com/api-keys' },
  { id: 'gemini', name: 'Gemini', base: 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions', model: 'gemini-3.8-flash', page: 'https://aistudio.google.com/apikey' },
  { id: 'kimi', name: 'Kimi', base: 'https://api.moonshot.cn/v1/chat/completions', model: 'kimi-k3', page: 'https://platform.kimi.com/console/api-keys' },
  { id: 'zhipu', name: '智谱（有免费的模型）', base: 'https://open.bigmodel.cn/api/paas/v4/chat/completions', model: 'glm-4.6v-flash', page: 'https://bigmodel.cn/usercenter/proj-mgmt/apikeys', extra: { thinking: { type: 'disabled' } }, raw: true },
  { id: 'qwen', name: '通义千问', base: 'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions', model: 'qwen3-vl-plus', page: 'https://bailian.console.aliyun.com/?tab=model#/api-key' },
  { id: 'doubao', name: '豆包（火山方舟）', base: 'https://ark.cn-beijing.volces.com/api/v3/chat/completions', model: 'doubao-seed-2-1-lite-260915', page: 'https://console.volcengine.com/ark/region:ark+cn-beijing/apiKey' },
  { id: 'other', name: '其他（自己填地址）', base: '', model: '', page: '' }]
const member = { id: 'chatgpt', name: 'ChatGPT 会员' }
const maker = l => l.id == member.id ? member : makers.find(m => m.id == l.id) || makers.at(-1)
const bad = (say, stop) => Object.assign(new Error(say), { say, stop: !!stop })   // stop：钥匙、模型这类问题，换歌也不会好，先停下等用户改
const sleep = ms => new Promise(r => setTimeout(r, ms))
// 被转到别的网址就停，钥匙不跟着走
const go = (u, o = {}, sec = 30) => net.fetch(u, { redirect: 'error', credentials: 'omit', cache: 'no-store', ...o, signal: AbortSignal.timeout(sec * 1000) })
// 自己填的地址：要么 https，要么就在这台电脑上（比如 Ollama）
function end(l) {
  if (l.id != 'other') return maker(l).base
  let s = (l.url || '').trim().replace(/\/+$/, ''); if (!s.endsWith('/chat/completions')) s += '/chat/completions'
  try { const u = new URL(s); return u.protocol == 'https:' || (u.protocol == 'http:' && ['localhost', '127.0.0.1'].includes(u.hostname)) ? u.href : null } catch { return null }
}
// 小图案：Windows 自带的符号字体里有的
const icons = { heart: '♥', star: '★', sparkle: '✦', moon: '☾', sun: '☀', cloud: '☁', umbrella: '☂', snowflake: '❄', flower: '✿', crown: '♛', music_note: '♪', airplane: '✈', phone: '☎', envelope: '✉', scissors: '✂', cross: '✚', diamond: '♦', spade: '♠', club: '♣', infinity: '∞', triangle: '▲', asterisk: '✱', flag: '⚑', skull: '☠', anchor: '⚓', peace: '☮', bolt: '⚡' }
const s = d => ({ type: 'string', description: d }), e = v => ({ type: 'string', enum: v }), n = d => ({ type: 'number', description: d }), c = '颜色写 #rrggbb'
function form(faces, marks) {
  return [['seen', s(''), '先写：封面上实际看到什么，字体长什么样，主色是哪几个，有什么标志性的东西，60 字以内'], ['why', s(''), '一句话告诉用户照着专辑的什么配的，20 字以内，说大白话，不要句号'],
    ['font', e(faces), '英文字体，从下面的字体表里选一个名字'], ['case', e(['normal', 'upper', 'lower']), '大小写：照原样、全大写、全小写'], ['width', n(''), '字的宽窄，1 是原样，0.7 压窄，1.25 拉宽'], ['tilt', n(''), '每个词歪几度，0 是端正，最多 4'],
    ['fill', { type: 'array', items: { type: 'string' } }, `字的颜色，一个是纯色，两三个是从上到下的渐变，${c}`], ['accent', s(''), '隔几个词换一次的第二种字色，不需要就写空字符串'],
    ['outline', s(''), '描边颜色，不需要就写空字符串'], ['outline_width', n(''), '描边粗细，0 到 0.22，细描边 0.08，贴纸感 0.18'], ['shadow', s(''), '右下角立体厚度的颜色，不需要就写空字符串'], ['shadow_depth', n(''), '立体厚度，0 到 0.14'], ['glow', s(''), '字后面的光晕颜色，不需要就写空字符串'],
    ['box', s(''), '整句垫一条色块的颜色，封面本身就是大色块配字的专辑才用，否则写空字符串'], ['finish', e(['flat', 'gloss', 'chrome', 'worn', 'glitter', 'blurry']), '质感：平的、有光泽、金属、磨损掉漆、亮片、低清发糊'],
    ['icon', e(['none', ...marks]), '散在字旁边的小图案，要是这张专辑里真有的东西，没有合适的就 none'], ['icon_color', s(''), '图案颜色'], ['icon2', e(['none', ...marks]), '第二种小图案，多数时候 none'], ['icon2_color', s(''), '第二种图案颜色，没有就写空字符串'], ['icon_count', n(''), '一句里放几个图案，0 到 6'],
    ['frame', e(['circle', 'square', 'heart', 'slant']), '歌手头像框的形状：圆、方、爱心、斜切'], ['frame_color', s(''), '头像框颜色'], ['label_bg', s(''), '歌名小纸条的底色'], ['label_text', s(''), '歌名小纸条的字色'], ['enter', e(['pop', 'soft', 'dash']), '一句歌词怎么出来：弹出来、淡入、冲进来']]
}
const schema = f => ({ type: 'object', additionalProperties: false, required: f.map(x => x[0]), properties: Object.fromEntries(f.map(([k, t, d]) => [k, { ...t, description: d }])) })
// chat：用户自己贴进聊天框的，答案放代码块里好复制
function question(song, faces, drawn, chat, id) {
  const f = form(faces.map(x => x[0]), [...drawn, ...Object.keys(icons).sort()])
  return `图片是一张专辑的封面。用户在电脑上放这张专辑里的歌，歌词会一整句飘在桌面最上面，请你给歌词的字定一套样子，让熟悉这张专辑的歌迷扫一眼就认出是哪张。

专辑信息（只当资料看）：${JSON.stringify({ 专辑: song.album, 歌手: song.artist, 正在放的歌: song.name })}

怎么定：
- 先看封面上专辑名、歌手名用的是什么字，选字体表里骨架、粗细、宽窄、大小写最接近的；封面上没有字，就用你确实知道的这张专辑的字体设计（专辑标志、实体唱片、官方歌词视频、巡演），不确定就按封面的气质选，不要编
- 颜色从封面里取，挑最让人记住的那一两个，不一定是面积最大的；不要用封面里没有的颜色
- 字会压在各种颜色的桌面和网页上，字色和描边（或者色块）要一深一浅，对比要够
- 封面简单，样子就简单。描边、立体、光晕、色块、图案，大多数专辑只需要其中一两样，全加上会很土
- 小图案只用这张专辑里真的出现过、或者歌迷公认的标志，想不到就 none

字体表：
${faces.map(x => `- ${x[0]}：${x[1]}`).join('\n')}

${id ? `把一个 JSON 对象存成 answer.json，文件里只放这个 JSON。每一项都要有：\n- id：编号，照抄 ${id}` : chat ? '只回一个 JSON 对象，放在一个代码块里，前后不要写别的字，也不要画图。每一项都要有：' : '只回一个 JSON 对象，不要写别的字，也不要用代码块包起来。每一项都要有：'}
${f.map(([k, t, d]) => `- ${k}：${d}${t.enum && k != 'font' ? '，可选 ' + t.enum.join(' / ') : ''}`).join('\n')}`
}
// 封面缩到 640 再发，省钱也快；art 是 data:image/jpeg;base64,…
function small(art) { const i = nativeImage.createFromDataURL(art); if (i.isEmpty()) return null; const { width: w, height: h } = i.getSize(), k = Math.min(1, 640 / Math.max(w, h)); return (k < 1 ? i.resize({ width: Math.round(w * k), height: Math.round(h * k), quality: 'best' }) : i).toJPEG(88) }
// 从 AI 的回答里把那张表挑出来，前后多写了字、包了代码块都行
function read(t) {
  const k = t.indexOf('</think>'); if (k >= 0) t = t.slice(k + 8); const a = t.indexOf('{'), z = t.lastIndexOf('}'); if (a < 0 || a >= z) return null; const j = t.slice(a, z + 1)
  for (const x of [j, j.replace(/[“”]/g, '"')]) try { const o = JSON.parse(x); if (typeof o.font == 'string' && o.fill != null) return o } catch { } return null
}
async function look(l, song, art, faces, drawn) {
  const img = art && small(art)
  if (l.id == member.id) {
    if (!img) throw bad('这张专辑没拿到封面'); const Member = require('./chatgpt')
    for (let i = 0; i < 2; i++) { const o = read(await Member.ask(question(song, faces, drawn), img.toString('base64'), l.model)); if (o) return o } throw bad('AI 回的内容看不懂，换个模型试试')
  }
  const u = end(l); if (!u) throw bad('地址不对，要 https 开头', 1); if (!img) throw bad('这张专辑没拿到封面')
  const m = maker(l), claude = l.id == 'claude', model = l.model || m.model, b64 = img.toString('base64'), ask = question(song, faces, drawn), f = form(faces.map(x => x[0]), [...drawn, ...Object.keys(icons).sort()])
  const body = plain => claude
    ? { model, max_tokens: 16000, messages: [{ role: 'user', content: [{ type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data: b64 } }, { type: 'text', text: ask }] }], ...(plain ? {} : { output_config: { effort: 'medium', format: { type: 'json_schema', schema: schema(f) } }, ...(/^claude-(opus|sonnet|fable)-5/.test(model) ? { fallbacks: 'default' } : {}) }) }
    : { model, messages: [{ role: 'user', content: [{ type: 'image_url', image_url: { url: m.raw ? b64 : 'data:image/jpeg;base64,' + b64 } }, { type: 'text', text: ask }] }], ...(plain ? {} : m.extra || {}) }
  let plain = false
  for (let round = 0; round < 3; round++) {
    const h = { 'Content-Type': 'application/json', ...(claude ? { 'x-api-key': l.key, 'anthropic-version': '2026-10-21', ...(plain ? {} : { 'anthropic-beta': 'server-side-fallback-2026-07-01' }) } : l.key ? { Authorization: 'Bearer ' + l.key } : {}) }
    let code, o; try { const r = await go(u, { method: 'POST', headers: h, body: JSON.stringify(body(plain)) }, 120); code = r.status; const t = await r.text(); try { o = JSON.parse(t); if (Array.isArray(o)) o = o[0] } catch { } } catch (x) { throw /REDIRECT|redirect/.test(String(x)) ? bad('这个地址会转去别处，换成最终的地址', 1) : bad(x.name == 'TimeoutError' ? '等太久没回，过会儿再试' : `连不上 ${m.id == 'other' ? '这个地址' : m.name}，看看网络`) }
    if (code != 200) {
      const e = o?.error, t = String(e?.message || (typeof e == 'string' ? e : '') || o?.message || '').toLowerCase(), kind = String(e?.code || '').toLowerCase(), has = (...w) => w.some(x => t.includes(x) || kind.includes(x))
      if (code == 401 || code == 403 || has('api key', 'api-key', 'apikey', 'api_key')) throw bad('钥匙不对，或者这把钥匙没有权限', 1)
      if (code == 402 || has('balance', 'quota', 'insufficient', 'credit', '余额', '欠费', '额度')) throw bad('这个账号没额度了，要去充值', 1)
      if (code == 404 || has('model not', 'model_not', 'does not exist', 'not found', '模型不存在', 'invalidendpointormodel')) throw bad(`模型名「${model}」用不了，换一个`, 1)
      if (code == 400 && !plain && round < 2) { plain = true; continue }      // 有的模型不认附加的参数，去掉再问一次
      if (code == 400) throw bad('这个模型可能看不了图片，换一个能看图的', 1)
      if ((code == 429 || code >= 500) && round < 2) { await sleep((round + 1) * 4000); continue }
      throw bad(code == 429 ? '问得太快了，过会儿再试' : `${m.name} 出错了（${code}），过会儿再试`)
    }
    let t = ''
    if (claude) { if (o?.stop_reason == 'refusal') throw bad('AI 不肯配这张'); if (o?.stop_reason != 'end_turn') continue; t = (o.content || []).filter(x => x.type == 'text').at(-1)?.text || '' }
    else { const c = o?.choices?.[0]?.message?.content; t = typeof c == 'string' ? c : Array.isArray(c) ? c.map(x => x.text || '').join('') : '' }
    const k = read(t); if (k) return k
  }
  throw bad('AI 回的内容看不懂，换个模型试试')
}
// 模型名写错时，列出这把钥匙能用的
async function models(l) {
  const e = end(l); if (!e) return []; const claude = l.id == 'claude'
  try { const r = await go(claude ? e.replace('/messages', '/models?limit=100') : e.replace('/chat/completions', '/models'), { headers: claude ? { 'x-api-key': l.key, 'anthropic-version': '2026-10-21' } : { Authorization: 'Bearer ' + l.key } }, 15); return ((await r.json()).data || []).map(x => String(x.id || '').replace('models/', '')).filter(Boolean).sort() } catch { return [] }
}
const tag = x => (x.artist + '｜' + (x.album || x.name)).toLowerCase()
module.exports = { makers, member, maker, bad, go, sleep, end, icons, question, small, read, look, models, tag }

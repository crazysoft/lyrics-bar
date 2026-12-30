// 找歌词、封面、歌手头像：跟 Mac 版一样，都是放歌时现取的公开数据
const { nativeImage } = require('electron'), { go } = require('./ai')
const UA = { headers: { 'User-Agent': 'lyrics-bar/1.0' } }
// 连不上的网站先歇五分钟，免得每首歌都干等
const down = {}, raw = async (u, sec = 8) => { const h = new URL(u).host; if (down[h] > Date.now()) return null; try { const r = await go(u, UA, sec); return r.status == 200 ? Buffer.from(await r.arrayBuffer()) : null } catch (e) { if (h != 'lrclib.net' && (e.name == 'TimeoutError' || /ERR_(CONNECTION|NAME|TIMED|SSL|ADDRESS)/.test(e.message + (e.cause?.message || '')))) down[h] = Date.now() + 3e5; return null } }
const json = async u => { const d = await raw(u, u.includes('//lrclib.net/') ? 20 : 8); try { return d && JSON.parse(d) } catch { return null } }
const enc = encodeURIComponent, main = a => a.split(/[\/、,，;&]/)[0].trim(), bare = n => n.replace(/\s*[（(].*$/, '')
// 繁体简体当成一样；第一行简→繁，第二行繁→简
const [S2T, T2S] = require('fs').readFileSync(require('path').join(__dirname, 'hant.txt'), 'utf8').split('\n').map(l => { const o = {}, c = [...l]; for (let i = 0; i < c.length; i += 2) o[c[i]] = c[i + 1]; return o })
const hant = x => [...x].map(c => S2T[c] || c).join(''), hans = x => [...x].map(c => T2S[c] || c).join(''), plain = x => hans(x || '').toLowerCase().replace(/\s*[（(\[].*$|\s/g, '')

async function lyrics(s) {
  const name = s.name.replace(/\s*(\(|\[|- ).*?(feat|with|remaster|version|edit|live|explicit).*$/i, ''), get = (p, q) => json(`https://lrclib.net/api/${p}?` + Object.entries(q).map(([k, v]) => k + '=' + enc(v)).join('&'))
  if (s.length) { const j = await get('get', { artist_name: s.artist, track_name: s.name, album_name: s.album, duration: Math.round(s.length) }); if (j?.syncedLyrics) return j.syncedLyrics }
  const gap = x => Math.abs((x.duration || 0) - s.length), one = main(s.artist), n0 = bare(name), seen = new Set()
  // 先照原样找；国内软件常把几个歌手写在一起，再只用第一个找；中文歌再换成繁体找一遍
  for (const [a, n] of [[s.artist, name], [one, n0], [hant(one), hant(n0)]]) {
    if (!n || seen.has(a + '|' + n)) continue; seen.add(a + '|' + n); const l = await get('search', { artist_name: a, track_name: n }), b = (Array.isArray(l) ? l : []).filter(x => x.syncedLyrics).sort((x, y) => gap(x) - gap(y))[0]
    if (b && (!s.length || gap(b) < 8)) return b.syncedLyrics
  } return null
}
const pack = d => { const i = nativeImage.createFromBuffer(d); return i.isEmpty() ? null : 'data:image/jpeg;base64,' + i.toJPEG(88).toString('base64') }
async function apple(s) {
  const who = plain(main(s.artist)), what = plain(s.name); if (!what) return null
  const l = ((await json('https://itunes.apple.com/search?country=hk&media=music&entity=song&limit=15&term=' + enc(main(s.artist) + ' ' + bare(s.name))))?.results || []).filter(x => { const a = plain(x.artistName), n = plain(x.trackName); return n.startsWith(what) && (!who || a.includes(who) || (a && who.includes(a))) })
  const far = x => (plain(x.collectionName) == plain(s.album) ? 0 : 3) + (plain(x.trackName) == what ? 0 : 5) + (s.length ? Math.min(20, Math.abs((x.trackTimeMillis || 0) / 1000 - s.length)) : 0)
  return l.sort((a, b) => far(a) - far(b))[0]?.artworkUrl100?.replace('100x100bb', '600x600bb') || null
}
// 播放器自己给了封面就用，没给再去苹果、Deezer 的公开搜索里找
async function art(s, own) {
  if (own) { const p = pack(own); if (p) return p }
  for (const f of [() => apple(s), async () => (await json('https://api.deezer.com/search?limit=5&q=' + enc(main(s.artist) + ' ' + s.name)))?.data?.[0]?.album?.cover_big]) { const u = await f(), d = u && await raw(u), p = d && pack(d); if (p) return p } return null
}
async function genres(s) { const id = (await json('https://api.deezer.com/search?limit=1&q=' + enc(s.artist + ' ' + s.name)))?.data?.[0]?.album?.id; return id ? ((await json('https://api.deezer.com/album/' + id))?.genres?.data || []).map(x => x.name) : [] }
const faces = {}
async function face(s) {
  const a = main(s.artist); if (faces[a]) return faces[a]; const l = (await json('https://api.deezer.com/search/artist?limit=5&q=' + enc(a)))?.data || [], h = l.find(x => plain(x.name) == plain(a)), d = h?.picture_xl && !/\/artist\/\//.test(h.picture_xl) && await raw(h.picture_xl); if (!d) return null
  const p = pack(d); if (p) faces[a] = p; return p
}
const list = [['rap', 'futura_condensed'], ['hip', 'futura_condensed'], ['country', 'rockwell'], ['metal', 'luminari'], ['rock', 'impact'], ['electro', 'avenir_italic'], ['dance', 'avenir_italic'], ['jazz', 'cochin'], ['classical', 'didot'], ['soul', 'phosphate'], ['folk', 'typewriter'], ['r&b', 'didot'], ['latin', 'signpainter']]
const font = g => { for (const x of g) { const h = list.find(k => x.toLowerCase().includes(k[0])); if (h) return h[1] } return '' }
module.exports = { down, lyrics, art, face, genres, font }

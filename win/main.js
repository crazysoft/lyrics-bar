// 桌面歌词条 Windows 版：media.ps1 读正在放的歌 → 去歌词库取带时间的歌词 → 画面用跟 Mac 版同一个 lyrics.html
const { app, BrowserWindow, Tray, Menu, ipcMain, screen, shell, nativeImage } = require('electron'), path = require('path'), fs = require('fs'), { spawn } = require('child_process')
const dev = !app.isPackaged, env = dev ? process.env : {}, here = (...a) => path.join(__dirname, ...a), view = n => fs.existsSync(here('view', n)) ? here('view', n) : here('..', 'app', n)
app.setPath('userData', env.LB_HOME || path.join(app.getPath('appData'), '桌面歌词条')); app.setAppUserModelId('studio.antibes.lyrics-bar'); app.commandLine.appendSwitch('disable-features', 'CalculateNativeWinOcclusion'); if (dev) app.commandLine.appendSwitch('use-mock-keychain')
const D = require('./box'), AI = require('./ai'), GPT = require('./chatgpt'), Find = require('./find'), Clock = require('./clock'), Knob = require('./knob'), fonts = require('./fonts')
if (!app.requestSingleInstanceLock()) app.exit()
// 只认名单里的音乐软件，浏览器和视频不看；at 是空的说明这家不报唱到第几秒
const PLAYERS = [[/spotify/i, 'Spotify'], [/cloudmusic|netease/i, '网易云音乐'], [/qqmusic/i, 'QQ 音乐'], [/kugou/i, '酷狗音乐'], [/kuwo|kwmusic/i, '酷我音乐'], [/soda.?music|汽水/i, '汽水音乐'], [/apple.*music|applemusic/i, 'Apple Music'], [/itunes/i, 'iTunes'], [/lx-?music/i, '洛雪音乐'], [/youtube.?music/i, 'YouTube Music'], [/tidal/i, 'TIDAL'], [/deezer/i, 'Deezer'], [/foobar/i, 'foobar2000'], [/musicbee/i, 'MusicBee'], [/aimp/i, 'AIMP'], [/kkbox/i, 'KKBOX'], [/amazon.?music/i, 'Amazon Music']]
const who = a => /chrome|msedge|firefox|browser|opera|brave/i.test(a) ? null : PLAYERS.find(p => p[0].test(a))?.[1]
const A = { song: null, art: null, playing: false, demo: false, look: '', say: '', status: '还没在放歌', faces: [], drawn: [], genre: [], offs: [], link: null, halt: false, asking: new Set(), tried: {}, own: false }
const kept = () => A.kept ||= D.load('AI配过的专辑.json'), tidy = s => String(s || '').replaceAll('。', '，').slice(0, 40).replace(/^[，,\s]+|[，,\s]+$/g, '')
const opt = { get auto() { return D.get('auto', true) }, get layout() { return D.get('layout', 'left') }, get banner() { return D.get('banner', 'auto') }, get font() { return D.get('font', '娅娅新专辑') }, get size() { return D.get('size', 1) }, get alpha() { return D.get('alpha', .9) }, get wide() { return D.get('wide', 1) } }
let win, tray, setup, ready = false, busy = false, hit = null, clock = new Clock(), feed, quitting = false
const js = (f, ...a) => win.webContents.executeJavaScript(`api.${f}(...${JSON.stringify(a)})`).catch(() => null)

// —— 歌词窗口：透明、最前、鼠标穿过去，默认横着铺满贴在屏幕最上面
const barH = w => Math.round(Math.min(320, w * (opt.layout == 'top' ? .2 : .16)))
function place(reset) {
  const b = reset ? null : D.get('bar'), on = b && screen.getAllDisplays().find(d => b.x < d.workArea.x + d.workArea.width && b.x + b.width > d.workArea.x && b.y < d.workArea.y + d.workArea.height - 40 && b.y + 40 > d.workArea.y), a = (on || screen.getPrimaryDisplay()).workArea
  const width = Math.round(a.width * opt.wide), height = barH(width); return { width, height, x: on && opt.wide < 1 ? Math.max(a.x, Math.min(a.x + a.width - width, b.x)) : a.x + Math.round((a.width - width) / 2), y: on ? b.y : a.y + 2 }
}
function put(b) { win.setBounds(b); D.set('bar', b); grip() }
// 头像不放的时候没有头像可按，改成盯着鼠标，停在歌词上就放一个 ♪ 出来
const knob = new Knob(); let watch = null
const grip = async () => {
  const none = opt.layout == 'none'
  if (none) watch ||= setInterval(() => { if (!from && !quitting && knob.look(screen.getCursorScreenPoint(), win.getBounds())) grip() }, 250); else { clearInterval(watch); watch = null; knob.now = 0; await js('knob', 0) }
  const b = none ? await js('knob', knob.now) : await js('grip'); knob.box = none ? b : null; win.webContents.send('grip', b, none)
}
const tell = ms => { knob.tell = Date.now() + ms; D.set('toldKnob', 1) }
function open() {
  win = new BrowserWindow({ ...place(), show: false, frame: false, transparent: true, hasShadow: false, resizable: false, maximizable: false, minimizable: false, fullscreenable: false, skipTaskbar: true, focusable: false, alwaysOnTop: true, title: '桌面歌词条', webPreferences: { preload: here('page.js'), backgroundThrottling: false } })
  win.setAlwaysOnTop(true, 'screen-saver'); win.setIgnoreMouseEvents(true, { forward: true }); win.setMenu(null); win.on('close', e => { if (!quitting) e.preventDefault() })
  win.webContents.on('will-navigate', e => e.preventDefault()); win.webContents.setWindowOpenHandler(() => ({ action: 'deny' })); win.loadFile(view('lyrics.html')).then(start)
  for (const e of ['display-removed', 'display-metrics-changed', 'display-added']) screen.on(e, () => win.setBounds(place()))
}
let from = null
ipcMain.on('over', (_, v) => { if (!from) win.setIgnoreMouseEvents(!v, { forward: true }) }); ipcMain.on('menu', () => pop())
ipcMain.on('drag', (_, on) => {
  if (from) { clearInterval(from.timer); from = null; if (!on) { D.set('bar', win.getBounds()); return put(place()) } } if (!on) return
  const m = screen.getCursorScreenPoint(), b = win.getBounds()
  from = { timer: setInterval(() => { const p = screen.getCursorScreenPoint(), a = screen.getDisplayNearestPoint(p).workArea, full = opt.wide == 1, w = full ? a.width : b.width; win.setBounds({ x: full ? a.x : b.x + p.x - m.x, y: b.y + p.y - m.y, width: w, height: b.height }) }, 12) }
})

async function start() {
  await win.webContents.executeJavaScript(`Promise.all(${JSON.stringify([...fonts])}.map(async([n,s,d])=>{try{const f=new FontFace(n,s,{weight:'100 900',...d});await f.load();document.fonts.add(f);return n}catch(e){}}))`)
  const all = await js('faces') || []; A.faces = all.filter(x => fonts.good.includes(x[0])); A.drawn = await js('drawn') || []; A.themes = await js('fonts') || []; await owned(); await js('ready'); await js('font', opt.font); await js('size', opt.size); await js('layout', opt.layout); await js('banner', opt.banner); await fade(); A.link = saved(); ready = true; if (!env.LB_HIDE) win.showInactive()
  if (opt.layout == 'none' && !D.get('toldKnob')) tell(12000)     // 以前就关掉头像的，更新后第一次打开也说一声
  await js('mark'); read(); await demo(true)
  if (!D.get('hello')) { D.set('hello', 1); tray.displayBalloon?.({ iconType: 'custom', icon: nativeImage.createFromPath(here('icon.png')), title: '桌面歌词条已经打开了', content: '放一首歌，歌词就出来。换样子、连 AI、退出，都点右下角这个 ♪ 图标；没看到就点一下 ^ 箭头，或者再双击一次软件' }) }
}
const fade = () => win.webContents.executeJavaScript(`document.documentElement.style.opacity=${opt.alpha}`)
// 用户装没装娅娅那款原版字：量一下字宽，跟替身不一样就是装了
const owned = async () => A.own = await win.webContents.executeJavaScript(`(()=>{const x=document.createElement('canvas').getContext('2d'),w=f=>{x.font='80px '+f;return x.measureText('left my heart on it').width};return ['monospace','serif'].every(b=>w('"Just Like Heaven",'+b)!=w(b))})()`)
async function demo(on) { A.demo = on; if (!on) return clear(); await js('card', '示例歌曲', '歌手名', ''); await js('song', fs.readFileSync(view('demo.lrc'), 'utf8')); await js('clock', 0, true); await grip() }
async function clear() { await js('song', ''); await js('card', ''); await js('clock', 0, false); await grip() }

// —— 读正在放的歌
function run(file, fake, f, ...more) {
  const [c, a] = fake ? [env.LB_NODE, [fake, ...more]] : [path.join(process.env.SystemRoot || 'C:\\Windows', 'System32\\WindowsPowerShell\\v1.0\\powershell.exe'), ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', here(file), '-Parent', String(process.pid), ...more]]
  let rest = ''; const p = spawn(c, a, { windowsHide: true, stdio: ['ignore', 'pipe', 'pipe'] })
  p.stdout.on('data', d => { rest += d; let i; while ((i = rest.indexOf('\n')) >= 0) { const l = rest.slice(0, i).trim(); rest = rest.slice(i + 1); let o; try { o = JSON.parse(Buffer.from(l, 'base64')) } catch { continue } f(o) } }); return p
}
function read() {
  let err = ''; const born = Date.now(), p = feed = run('media.ps1', env.LB_FEED, take)
  p.stderr.on('data', d => { err = (err + d).slice(-600) }); let over = false; const bye = e => { if (over || quitting) return; over = true; hit = null; const m = (e?.message || err).replace(/\s+/g, ' ').trim(); D.save('读歌出错.json', { 时间: new Date().toLocaleString(), 说明: m }); if (Date.now() - born < 8000) A.status = '读不到正在放的歌：' + (m.slice(0, 50) || '没有说原因'); setTimeout(read, 5000); poll() }; p.on('error', bye); p.on('exit', () => bye())
}
// 网易云要用户自己在设置里勾「开启 SMTC」才把歌报给 Windows，默认没勾；读不到就改看网易云窗口的标题。这个单独跑，出错不连累上面那个，连着出错三次就算了
const many = v => [].concat(v?.value || v || []), named = v => many(v).map(x => ({ ...x, by: who(x.app || '') })).filter(x => x.by && x.name)
let last = [], opened = [], side = null, bare = 0, weak = 0
function title(need) {
  if (!need) { bare = 0; if (side) { const p = side.p; side = null; p.kill() } return } if (++bare < 3 || side || weak > 2) return
  let err = ''; const born = Date.now(), me = side = { l: [] }, p = me.p = run('title.ps1', env.LB_FEED2, o => { if (side != me) return; me.l = named(o.all); if (!last.some(x => x.on)) settle(o.t) }, '-NoAudio', weak ? '1' : '0')
  p.stderr.on('data', d => { err = (err + d).slice(-600) }); let over = false; const bye = e => { if (over) return; over = true; if (side != me || quitting) return; side = null; bare = 0; if (Date.now() - born < 20000) weak++; D.save('读网易云出错.json', { 时间: new Date().toLocaleString(), 说明: (e?.message || err).replace(/\s+/g, ' ').trim() }) }; p.on('error', bye); p.on('exit', () => bye())
}
// 音乐软件开着、Windows 里却没有它的歌，多半是它自己那个开关没开，在菜单第一行告诉用户去哪开
const switches = [['cloudmusic', '网易云音乐', '网易云在放的话，去它的「设置 → 常规 → 系统」勾上「开启 SMTC」'], ['QQMusic', 'QQ 音乐', 'QQ 音乐在放的话，去它的「设置 → 常规设置 → 通知」打开 SMTC'], ['KuGou', '酷狗音乐', '酷狗在放的话，去它的「设置 → 常规设置 → 播放」打开「支持系统播放控件」']]
const hint = () => { const s = switches.find(([p]) => opened.some(o => o.toLowerCase() == p.toLowerCase())); return s && !hit ? '没读到歌，' + s[2] : '' }
function take(o) { last = named(o.all); opened = many(o.open); title(opened.some(p => /^cloudmusic$/i.test(p)) && !last.some(x => x.by == '网易云音乐')); settle(o.t) }
const pics = {}
function settle(t) {
  const l = [...last, ...(side?.l || [])]; for (const x of l) if (x.pic) pics[x.app] = { id: x.name + '|' + (x.by == 'Apple Music' ? x.artist.split(' — ')[0] : x.artist), d: Buffer.from(x.pic, 'base64') }
  const x = l.find(x => x.on && x.app == hit?.app) || l.find(x => x.on) || l.find(x => x.app == hit?.app) || l[0]; if (!x) { hit = null; return poll() }
  // Windows 上的 Apple Music 把歌手和专辑写在一起：歌手 — 专辑
  if (x.by == 'Apple Music' && / — /.test(x.artist || '')) { const [who, ...al] = x.artist.split(' — '); x.artist = who; x.album ||= al.join(' — ') }
  // 网易云、酷狗这类不报进度的，位置、总长、时间全是 0，从换歌那一刻自己数
  const none = !(x.length > 0) && !(x.at > 0), s = { id: x.app + '|' + x.name + '|' + x.artist, name: x.name.trim(), artist: (x.artist || '').trim(), album: (x.album || '').trim(), length: Math.max(0, Math.round(x.length || 0)) }, old = x.stamp < 1e9
  const key = x.name + '|' + x.artist; hit = { app: x.app, by: x.by, song: s, on: !!x.on, none, stamp: t * 1000, pic: pics[x.app]?.id == key ? pics[x.app].d : null, pos: clock.at(s.id, none ? null : x.at, old ? null : x.stamp, !!x.on, t, s.length) }; poll()
}
const same = (a, b) => a && b && a.id == b.id && a.album == b.album && a.length == b.length
const mid = a => { const s = [...a].sort((x, y) => x - y); return (s[(s.length - 1) >> 1] + s[s.length >> 1]) / 2 }
// 手动调的快慢只算这一首，记在用户自己电脑里，下次放还算数
const tune = () => A.song.name + '|' + A.song.artist, shift = () => (A.song && D.get('shifts', {})[tune()]) || 0, nudge = v => { if (!A.song) return; const d = { ...D.get('shifts', {}) }; d[tune()] = v ? shift() + v : 0; if (!d[tune()]) delete d[tune()]; D.set('shifts', d) }
async function poll() {
  if (!ready || busy) return; busy = true
  try {
    await mate.look()
    if (!hit) { if (A.demo && await js('pos', 0) > 92) await demo(false); if (A.song) { A.song = null; A.art = null; A.playing = false; A.status = '还没在放歌'; await clear(); mate.lay() } return }
    const h = hit, s = h.song; A.demo = false
    if (!same(s, A.song)) {
      A.song = s; A.offs = []; A.status = s.name + ' · 找歌词中'; await js('song', ''); await js('clock', h.pos + shift(), h.on, h.stamp)
      // 头像和曲风最多等三秒，连得慢就先把歌词放出来，头像到了再换上
      const three = new Promise(r => setTimeout(r, 3000)), fx = Find.face(s), [l, art, img, g] = await Promise.all([Find.lyrics(s), Find.art(s, h.pic), Promise.race([fx, three]), Promise.race([Find.genres(s), three])]); if (hit && !same(hit.song, s)) return
      if (img === undefined) fx.then(async f => { if (f && same(A.song, s)) { await js('card', s.name, s.artist, f); await grip() } })
      A.genre = g || []; A.art = art; await dress(); mate.lay(); await js('card', s.name, s.artist, img || art || ''); await grip(); setup?.webContents.send('fresh')
      A.status = `${s.name} · ${s.artist}` + (l ? '' : '（歌词库里没有）'); await js('song', l || ''); A.playing = null; if (A.look == '娅娅新专辑') offer()
    }
    const k = hit && same(hit.song, s) ? hit : h, raw = k.pos - k.stamp / 1000
    // 每次读到的都有一点点晃，取最近几次的中间值；一下子差很多就是拖了进度条，重新算
    if (!k.on || k.on !== A.playing || (A.offs.length && Math.abs(raw - mid(A.offs)) > .6)) A.offs = []; A.offs = [...A.offs, raw].slice(-5)
    const want = mid(A.offs) + k.stamp / 1000 + shift(), now = await js('pos', k.stamp) || 0
    if (k.on !== A.playing || Math.abs(now - want) > .1) { A.playing = k.on; await js('clock', want, k.on, k.stamp) }
  } finally { busy = false }
}

// —— 样子跟着专辑走：单独做过的专辑用专门那套，其他的先从封面配，连了 AI 就让 AI 看过再换
async function dress() {
  const s = A.song; A.look = ''; A.say = ''; await owned()
  if (opt.auto && s) {
    A.look = await js('skin', s.artist, s.album, s.name, '', '') || ''; const o = kept()[AI.tag(s)]
    if (!A.look && o) await wear(o, false); if (!A.look) { A.look = await js('skin', s.artist, s.album, s.name, A.art || '', Find.font(A.genre)) || ''; ask() }
  }
  if (!A.look) { A.look = opt.font; await js('font', opt.font) }
}
// 小图案现场用系统的符号字体画成白色剪影
const picture = c => win.webContents.executeJavaScript(`(()=>{const c=document.createElement('canvas'),x=c.getContext('2d',{willReadFrequently:true});c.width=c.height=320;x.font='200px "Segoe UI Symbol","Apple Symbols"';x.textAlign='center';x.textBaseline='middle';x.fillStyle='#fff';x.fillText(${JSON.stringify(c + '\uFE0E')},160,160);const d=x.getImageData(0,0,320,320).data;let a=320,b=320,p=-1,q=-1;for(let y=0;y<320;y++)for(let i=0;i<320;i++)if(d[(y*320+i)*4+3]>20){a=Math.min(a,i);b=Math.min(b,y);p=Math.max(p,i);q=Math.max(q,y)}if(p<0)return null;const o=document.createElement('canvas');o.width=p-a+1;o.height=q-b+1;o.getContext('2d').drawImage(c,-a,-b);return o.toDataURL()})()`)
async function wear(o, later) { const p = {}; for (const k of ['icon', 'icon2']) if (AI.icons[o[k]]) { const u = await picture(AI.icons[o[k]]); if (u) p[o[k]] = u } A.look = await js('wear', o, p, later) || ''; const w = tidy(o.why); A.say = A.look ? 'AI 配的' + (w ? '：' + w : '') : '' }
function ask(again) {
  const l = A.link, s = A.song, art = A.art; if (!l || !opt.auto || !art || !s || (A.halt && !again)) return; const t = AI.tag(s)
  if (A.asking.has(t) || (!again && Date.now() - (A.tried[t] || 0) < 600000)) return; A.asking.add(t); A.tried[t] = Date.now(); A.say = 'AI 正在看这张专辑'
  AI.look(l, s, art, A.faces, A.drawn).then(async o => { keep(s, o); if (A.song && AI.tag(A.song) == t && opt.auto) await wear(o, true) }, e => { if (e.stop) A.halt = true; if (A.song && AI.tag(A.song) == t) A.say = 'AI 没配成：' + (e.say || '过会儿再试') }).finally(() => A.asking.delete(t))
}
const keep = (s, o) => { kept()[AI.tag(s)] = o; D.save('AI配过的专辑.json', kept()) }
async function give(s, o) { keep(s, o); if (A.song && AI.tag(A.song) == AI.tag(s) && opt.auto && !await js('skin', s.artist, s.album, s.name, '', '')) await wear(o, false) }
function saved() { const id = D.get('ai'); if (!id) return null; if (id == 'chatgpt') return GPT.pass() ? { id, key: '', model: D.get('aiModel', ''), url: '' } : null; const key = D.secret(id); return key ? { id, key: key == '-' ? '' : key, model: D.get('aiModel', ''), url: D.get('aiURL', '') } : null }
const page = 'https://www.1001fonts.com/just-like-heaven-font.html'
function offer() { if (A.own || D.get('askedFont')) return; D.set('askedFont', 1); getFont() }
async function getFont() { const { dialog } = require('electron'), r = await dialog.showMessageBox({ type: 'info', noLink: true, title: '桌面歌词条', message: '娅娅这张专辑有自己的手写字', detail: '装上以后，歌词会换成专辑上那款字（Just Like Heaven，作者 Jes Sheldon，个人用免费）\n\n1. 点「去下载」，在打开的网页里点 Download\n2. 打开下载好的压缩包，双击里面的字体，点「安装」\n3. 退出桌面歌词条，再打开一次\n\n不装也能用，先用普通手写体', buttons: ['去下载', '先不用'], cancelId: 1 }); if (!r.response) shell.openExternal(page) }

// —— 右下角 ♪ 菜单；Windows 上从托盘弹，出现在鼠标那里，点别处能收起来
const pop = () => process.platform == 'win32' ? tray.popUpContextMenu(menu()) : menu().popup({ window: win })
function menu() {
  const s = A.song, by = !A.link && mate.here(), soft = s && opt.auto && ['AI 配的', '跟着封面'].includes(A.look), one = (label, on, click) => ({ label, type: 'checkbox', checked: !!on, click }), pick = (label, list, now, f) => ({ label, submenu: list.map(([t, v]) => one(t, v === now, () => f(v))) })
  return Menu.buildFromTemplate([{ label: ((A.status == '还没在放歌' && hint()) || A.status).replaceAll('&', '&&').slice(0, 60), enabled: false }, ...(A.say ? [{ label: A.say.replaceAll('&', '&&'), enabled: false }] : []), ...(hit?.none ? [{ label: hit.by + '不报唱到第几秒，拖动进度条后歌词跟不上，换下一首就好', enabled: false }] : []), { type: 'separator' },
    one('样子跟着专辑走', opt.auto, async () => { D.set('auto', !opt.auto); await dress(); await grip() }), pick('固定用一套', A.themes.map(f => [f, f]), opt.auto ? null : opt.font, async f => { D.set('font', f); D.set('auto', false); A.look = f; A.say = ''; await js('font', f); await grip(); if (f == '娅娅新专辑') offer() }),
    { label: A.link ? `AI 看专辑来配（${AI.maker(A.link).name.split('（')[0]}）…` : by ? 'AI 看专辑来配（电脑上的助手在盯着）…' : '连上我的 AI，每张专辑单独配…', click: () => show() }, ...(soft ? [A.link || by ? { label: '让 AI 重新配这张', click: () => A.link ? ask(true) : mate.again() } : { label: A.look == 'AI 配的' ? '这张重新拿给 AI 配…' : '把这张专辑拿给 AI 配…', click: () => show(mate.on() ? 0 : 2) }] : []), ...(A.own ? [] : [{ label: '装上娅娅专辑的原版字…', click: getFont }]), { type: 'separator' },
    pick('歌手头像和歌名', [['放左边', 'left'], ['放上面', 'top'], ['不放', 'none']], opt.layout, async v => { D.set('layout', v); if (v == 'none') tell(8000); else knob.tell = 0; win.setBounds(place()); await js('layout', v); await grip() }), pick('中文专辑的背景横幅', [['只有陶喆黄专带', 'auto'], ['都带上', 'on'], ['都不带', 'off']], opt.banner, async v => { D.set('banner', v); await js('banner', v); await grip() }), pick('字的大小', [['小', .7], ['正常', 1], ['大', 1.3]], opt.size, v => { D.set('size', v); js('size', v) }), pick('透明度', [['不透明', 1], ['稍微透明', .9], ['更透明', .75], ['很淡', .5]], opt.alpha, v => { D.set('alpha', v); fade() }), pick('歌词条多宽', [['铺满屏幕', 1], ['四分之三', .75], ['一半', .5]], opt.wide, v => { D.set('wide', v); put(place()) }),
    { label: '这首歌词快了或慢了', submenu: [...[['早半秒出来', .5], ['晚半秒出来', -.5], ['早 3 秒出来', 3], ['晚 3 秒出来', -3]].map(([label, v]) => ({ label, click: () => nudge(v) })), one('不调', !shift(), () => nudge(0))] },
    { label: opt.layout == 'none' ? '鼠标停在歌词上，左边会出来 ♪，按住能拖' : '按住头像就能拖到别处', enabled: false }, { label: '放回屏幕最上面', click: () => put(place(true)) }, one('不放歌也看看效果', A.demo, async () => { if (A.demo) { A.song = null; await demo(false) } else await demo(true) }), one('开机自动打开', app.getLoginItemSettings().openAtLogin, i => app.setLoginItemSettings({ openAtLogin: i.checked })), { type: 'separator' },
    { label: '作者：小红书 @盖比Gabe', click: () => shell.openExternal('https://www.xiaohongshu.com/user/profile/5e30224d0000000001002b1b') }, { label: '退出', click: quit }])
}
function quit() { quitting = true; if (mate.on()) mate.drop('need.txt'); feed?.kill(); side?.p.kill(); GPT.cancel(); app.quit() }

// —— 「让 AI 配歌词」窗口
function show(p) {
  if (setup) { setup.show(); setup.focus(); if (p != null) setup.webContents.send('page', p); return } pages.begin(p)
  setup = new BrowserWindow({ width: 500, height: 420, useContentSize: true, resizable: false, maximizable: false, fullscreenable: false, title: '让 AI 看专辑配歌词', icon: here('icon.png'), show: !env.LB_HIDE, backgroundColor: '#ffffff', webPreferences: { preload: here('setup-bridge.js') } }); setup.setMenu(null)
  setup.webContents.on('will-navigate', e => e.preventDefault()); setup.webContents.setWindowOpenHandler(() => ({ action: 'deny' })); setup.loadFile(here('setup.html')); setup.on('closed', () => { setup = null; GPT.cancel() })
}
const mate = require('./mate')({ A, AI, D, opt, give, tidy, view, home: env.LB_MATE, say: r => setup?.webContents.send('say', r) })
const pages = require('./setup')({ mate, A, AI, GPT, D, opt, give, tidy, ipcMain, shell, get win() { return setup }, screen })
app.on('second-instance', pop); app.on('window-all-closed', () => { }); app.on('before-quit', () => { quitting = true; feed?.kill(); side?.p.kill() })
app.whenReady().then(() => {
  Menu.setApplicationMenu(null); if (dev && process.platform == 'darwin') app.dock?.hide(); tray = new Tray(nativeImage.createFromPath(here(process.platform == 'win32' ? 'tray.ico' : 'tray.png'))); tray.setToolTip('桌面歌词条'); for (const e of ['click', 'right-click']) tray.on(e, () => tray.popUpContextMenu(menu())); open()
  if (env.LB_TEST) require(env.LB_TEST)({ A, js, menu, show, dress, ask, wear, place, hit: () => hit, win: () => win, setup: () => setup, GPT, AI, Find, D, quit, picture, mate })
})

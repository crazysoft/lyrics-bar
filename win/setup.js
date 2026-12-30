// 「让 AI 配歌词」窗口背后的活，四种连法：让电脑上的 AI 助手来看、ChatGPT 会员登录、复制给别的 AI 再贴回来、API Key；真的配得出来才算连上
const { clipboard, nativeImage } = require('electron'), path = require('path')
module.exports = X => {
  const { mate, A, AI, GPT, D, opt, give, tidy, ipcMain, shell, screen } = X; let held = null, list = [], at = null      // at 是在哪一页，-1 是「你有哪个」；held：正拿去问 AI 的那张专辑，中途换歌也不变
  const why = o => { const w = tidy(o.why); return w ? '\nAI 说这张：' + w : '' }, drop = () => { A.link = null; D.set('ai'); A.halt = false; A.say = '' }, use = l => { A.link = l; A.halt = false; D.set('ai', l.id); D.set('aiModel', l.model); D.set('aiURL', l.url || null) }
  // 设置窗口里试一下：正在放歌就拿这张专辑试，没放就拿软件图标当封面
  const trial = async l => { const now = A.song && A.art, s = now ? { ...A.song } : { name: '示例歌曲', artist: '示例歌手', album: '桌面歌词条' }, o = await AI.look(l, s, now ? A.art : nativeImage.createFromPath(path.join(__dirname, 'icon.png')).toDataURL(), A.faces, A.drawn); if (now) await give(s, o); return o }
  const act = {
    state(p) {
      if (p != null) { at = p; if (p >= 0) D.set('aiTab', p); const w = X.win; if (w) { w.setAlwaysOnTop(p == 2); if (p == 2) { const a = screen.getDisplayMatching(w.getBounds()).workArea, b = w.getBounds(); w.setPosition(a.x + a.width - b.width - 24, a.y + Math.round((a.height - b.height) / 2)) } } }     // 复制粘贴那页要来回切到 AI 那边复制，窗口留在最前面、靠右边
      const by = A.link ? (A.link.id == 'chatgpt' ? 1 : 3) : mate.here() ? 0 : -1; at ??= by
      const l = A.link, pass = GPT.pass(), on = l?.id == 'chatgpt' && !!pass, s = held?.s || A.song, has = !!(held || (A.song && A.art)), done = has && !held && mate.owned(), t = s && `《${s.album || s.name}》`
      return { page: at, used: by, last: Math.min(3, Math.max(0, D.get('aiTab', 0))), mate: { here: mate.here(), line: mate.line().replace(require('os').homedir(), '~'), text: mate.here() ? '助手正在盯着，放到新专辑会自己配' : '跟助手说一次，以后放到新专辑都自己配' }, gpt: { on, email: pass?.email || '', model: on ? l.model : '', list }, album: { can: has && !done, ask: !!s && !done, text: !has && s ? `《${s.name}》没找到封面，先复制问题，再自己截一张封面，一起发给 AI` : !has ? '先放一首歌，再来配这张专辑' : done ? t + '软件里已经单独做过了，放别的专辑再来' : `这次配：${s.artist}${t}` }, key: { makers: AI.makers.map(({ id, name, model, page }) => ({ id, name, model, page: !!page })), id: l && l.id != 'chatgpt' ? l.id : null, model: l?.model || '', url: l?.url || '' } }
    },
    size: h => X.win?.setContentSize(500, Math.min(900, Math.ceil(h))), usage: () => shell.openExternal(GPT.usage), open: id => { const u = AI.makers.find(m => m.id == id)?.page; if (u) shell.openExternal(u) },
    async login() {
      try { await GPT.login() } catch (e) { return e.say === '' ? { skip: 1 } : { bad: 1, say: e.say || '没登录好，再点一次' } }     // 空的是用户又点了一次，由新的那次来说
      X.win?.show(); X.win?.focus(); list = await GPT.models(); const l = { id: 'chatgpt', key: '', model: list[0] || 'gpt-6.2-sol', url: '' }; use(l); return { say: '登录好了，正在让 AI 看一张专辑，一般要十几秒到一分钟', next: 1 }
    },
    async first() { try { return { say: '连上了，以后换歌会自动配' + why(await trial(A.link)) } } catch (e) { if (e.stop) A.halt = true; return { bad: 1, say: '登录好了，但是这一张没配成：' + (e.say || '过会儿再试') } } },
    async models() { if (!list.length) list = await GPT.models(); return list }, model(m) { if (A.link?.id != 'chatgpt') return; use({ ...A.link, model: m }); return { say: `以后用 ${m} 配` } },
    async logout() { drop(); list = []; return await GPT.logout() ? { say: '退出了，配过的专辑还留着' } : { bad: 1, say: '这台电脑上退出了，但是没通知到 ChatGPT，可以去 ChatGPT 的设置里把「桌面歌词条」断开' } },
    // 电脑上的 AI 助手
    hail() {
      if (A.link) return { bad: 1, say: `现在连着 ${A.link.id == 'chatgpt' ? 'ChatGPT 会员' : AI.maker(A.link).name}，已经是全自动了，想换成助手，先去那一页断开` }
      if (!mate.start()) return { bad: 1, say: '建不了交接用的文件夹，换一种试试' }; clipboard.writeText(mate.line()); return { wait: !mate.here(), say: '复制好了，去粘贴、发送，' + (!A.song || mate.owned() ? '以后放到没配过的专辑，助手会自己配' : '助手看完封面，歌词会自己换上') }
    },
    // 其他 AI：复制过去，再把回答贴回来
    art() { const j = A.song && A.art && AI.small(A.art); if (!j) return { bad: 1, say: '这张专辑没拿到封面，换一首试试' }; held = { s: A.song }; clipboard.writeImage(nativeImage.createFromBuffer(j)); return { say: '封面复制好了，去 AI 的对话框里粘贴，再回来点「复制问题」' } },
    question() { if (!held) { if (!A.song) return { bad: 1, say: '先放一首歌' }; held = { s: A.song } } clipboard.writeText(AI.question(held.s, A.faces, A.drawn, true)); return { say: '问题复制好了，粘到封面后面一起发，AI 回完把回答整段复制，粘到第 3 步' } },
    async back(t) {
      const o = AI.read(t); if (!o) return { bad: 1, say: t.includes('图片是一张专辑的封面') ? '这是问题，要粘 AI 的回答' : '这段里没找到配好的样子，把 AI 的回答从头到尾复制过来' }
      const s = held?.s || A.song; if (!s) return { bad: 1, say: '先放一首歌' }; await give(s, o); held = null
      return { ok: 1, say: (!opt.auto ? '配好了，在 ♪ 里打开「样子跟着专辑走」就能看到' : A.song && AI.tag(A.song) == AI.tag(s) ? '配好了，歌词已经换上' : `配好了，下次放到《${s.album || s.name}》就是这个样子`) + why(o) }
    },
    // API Key：存过的钥匙只发给原来那个地址；自己填地址的，换了地址就要重新贴，本机的模型可以不要钥匙
    async key({ id, key, model, url }) {
      let k = (key || '').trim(); const to = AI.end({ id, url }); if (!to) return { bad: 1, say: '地址不对，要 https 开头，或者是本机的 http://localhost' }; const home = id == 'other' && ['localhost', '127.0.0.1'].includes(new URL(to).hostname)
      if (!k && A.link?.id == id) { if (to == AI.end(A.link)) k = A.link.key; else if (!home) return { bad: 1, say: '换了地址，要重新贴这个地址的钥匙' } } if (!k && id != 'other') return { bad: 1, say: '先贴钥匙' }; if (id == 'other' && !(model || '').trim()) return { bad: 1, say: '写一下用哪个模型' }
      const l = { id, key: k, model: (model || '').trim(), url: id == 'other' ? url : '' }
      try { const o = await trial(l), ok = D.secret(id, k || '-'); use(l); return ok ? { ok: 1, say: '连上了，以后换歌会自动配' + why(o) } : { bad: 1, say: '能用，但是钥匙没存下来，重开软件要再贴一次' } }
      catch (e) { const r = { bad: 1, say: e.say || '没连上，再试一次' }; if (/^(模型名|这个模型)/.test(r.say)) { const a = await AI.models(l); if (a.length) { r.models = a; r.say += '，点「模型」那一格能看到你能用的' } } return r }
    },
    cut() { if (A.link) D.secret(A.link.id, null); drop(); return { say: '断开了，钥匙也删了，配过的专辑还留着' } }
  }
  ipcMain.handle('setup', (e, n, ...a) => e.sender === X.win?.webContents && Object.hasOwn(act, n) ? act[n](...a) : null); return { act, begin: p => { at = p ?? null } }
}

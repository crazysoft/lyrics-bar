// 连用户电脑上的 AI 助手（Claude 桌面版、Codex、WorkBuddy 这类能读写文件的）：软件把封面和问题放进一个小文件夹，助手看完把答案写回来，软件自己换上；用户只说一次，助手那边跑着 watch 脚本，放到没配过的专辑软件写一个 need.txt，助手就接着配
const fs = require('fs'), path = require('path'), crypto = require('crypto')
module.exports = X => {
  const { A, AI, D, opt, give, tidy, view, home } = X, dir = home || path.join(require('os').homedir(), '.lyrics-bar'), at = n => path.join(dir, n), sent = {}; let last = null, slip = 0, now = '', born = 0, called = false     // now 是正在放的这张的编号，born 是从什么时候开始放的，called 是喊过助手了
  const drop = n => { try { fs.unlinkSync(at(n)) } catch {} }, write = (n, s) => { try { fs.writeFileSync(at(n) + '.tmp', s); fs.renameSync(at(n) + '.tmp', at(n)); return true } catch { return false } }
  const owned = () => opt.auto && !['跟着封面', 'AI 配的'].includes(A.look), name = s => `《${s.album || s.name}》`
  // 用户点过「复制这句话」才建这个文件夹
  function start() { try { fs.mkdirSync(dir, { recursive: true }) } catch { return false } if (!files()) return false; D.set('mate', true); last = null; lay(); return true }
  function files() { return ['guide.md', 'watch.sh', 'watch.ps1'].every(n => write(n, fs.readFileSync(view(n), 'utf8').replaceAll('\r\n', '\n').replaceAll('{DIR}', dir.replaceAll('\\', '/')))) }
  // 助手还在不在盯：脚本每三秒动一下 alive.txt；喊过以后正在配的那几分钟，脚本停着也算在
  const age = n => { try { return (Date.now() - fs.statSync(at(n)).mtimeMs) / 1000 } catch { return 1e9 } }, here = () => !!D.get('mate') && (age('alive.txt') < 15 || age('seen.txt') < 180)
  // 换歌就把这张专辑的封面和问题放进去
  function lay() {
    if (!D.get('mate')) return; const s = A.song, own = s && owned(), d = s && A.art && AI.small(A.art), k = s ? `${AI.tag(s)}|${own}|${!!d}` : ''; if (k === last) return; if (last === null) { if (!fs.existsSync(dir)) { start(); return } files() }     // 软件更新过，说明和脚本也换成新的
    last = k; slip = 0; now = ''; born = Date.now(); called = false; for (const n of ['cover.jpg', 'answer.json', 'result.txt', 'need.txt']) drop(n)
    if (!s) return write('ask.txt', '现在不用配：还没在放歌\n'); if (own) return write('ask.txt', `现在不用配：${name(s)}软件里已经单独做过了\n`)
    const id = Object.keys(sent).find(i => AI.tag(sent[i]) == AI.tag(s)) || crypto.randomBytes(3).toString('hex'); sent[id] = { ...s }; if (d) { write('cover.jpg', d); now = id } write('ask.txt', AI.question(s, A.faces, A.drawn, false, id))
  }
  // 用户嫌这张不好看，换个编号让助手重新配
  function again() { for (const i of Object.keys(sent)) if (A.song && AI.tag(sent[i]) == AI.tag(A.song)) delete sent[i]; last = null; lay(); if (now) called = write('need.txt', now) }
  // 每秒看一眼：没配过的专辑放够十五秒就喊助手，切歌切得快的不喊；助手写回来了就换上
  async function look() {
    if (!D.get('mate')) return; if (!called && now && Date.now() - born > 15000 && !A.link && opt.auto && A.look == '跟着封面') called = write('need.txt', now)
    let n = 0; try { n = fs.statSync(at('answer.json')).size } catch {} if (!n) return
    const tell = (t, bad) => { slip = 0; drop('answer.json'); drop('need.txt'); write('result.txt', t + '\n'); X.say?.({ say: t, bad: bad ? 1 : 0 }) }; let o = null; if (n < 65536) try { o = AI.read(fs.readFileSync(at('answer.json'), 'utf8').replace(/^\uFEFF/, '')) } catch {}
    if (!o) { if (++slip > 2) tell('没配成：answer.json 里没找到配好的样子，照 ask.txt 最后列的那些项重新写一个 JSON', 1); return }     // 可能刚写到一半，多等两秒
    const id = String(o.id || '').trim(), s = Object.hasOwn(sent, id) ? sent[id] : null; if (!s) return tell('没配成：编号对不上，重新读 ask.txt，把里面的编号原样填进 id', 1); if (!A.faces.some(f => f[0] === o.font)) return tell('没配成：font 要从字体表里挑，一个字都不能差', 1)
    delete o.id; await give(s, o); const w = tidy(o.why), cur = A.song && AI.tag(A.song) == AI.tag(s); if (opt.auto && cur && A.look != 'AI 配的') return tell('没配成：这套样子画不出来，检查一下颜色和每一项的写法', 1)
    tell((!opt.auto ? '配好了，在 ♪ 里打开「样子跟着专辑走」就能看到' : cur ? '配好了，歌词已经换上' : `配好了，下次放到${name(s)}就是这个样子`) + (w ? '\n这张：' + w : ''))
  }
  return { start, lay, look, owned, here, again, on: () => !!D.get('mate'), drop, line: () => `请先读 ${at('guide.md')}，照里面写的给歌词条配专辑` }
}

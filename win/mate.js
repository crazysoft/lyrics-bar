// 连用户电脑上的 AI 助手（Claude 桌面版、Codex、WorkBuddy 这类能读写文件的）：软件把封面和问题放进一个小文件夹，助手看完把答案写回来，软件自己换上
const fs = require('fs'), path = require('path'), crypto = require('crypto')
module.exports = X => {
  const { A, AI, D, opt, give, tidy, view, home } = X, dir = home || path.join(require('os').homedir(), '.lyrics-bar'), at = n => path.join(dir, n), sent = {}; let last = null, slip = 0
  const drop = n => { try { fs.unlinkSync(at(n)) } catch {} }, write = (n, s) => { try { fs.writeFileSync(at(n) + '.tmp', s); fs.renameSync(at(n) + '.tmp', at(n)); return true } catch { return false } }
  const owned = () => opt.auto && !['跟着封面', 'AI 配的'].includes(A.look), name = s => `《${s.album || s.name}》`
  // 用户点过「复制这句话」才建这个文件夹
  function start() { try { fs.mkdirSync(dir, { recursive: true }) } catch { return false } if (!write('guide.md', fs.readFileSync(view('guide.md'), 'utf8').replaceAll('{DIR}', dir.replaceAll('\\', '/')))) return false; D.set('mate', true); last = null; lay(); return true }
  // 换歌就把这张专辑的封面和问题放进去
  function lay() {
    if (!D.get('mate')) return; const s = A.song, own = s && owned(), d = s && A.art && AI.small(A.art), k = s ? `${AI.tag(s)}|${own}|${!!d}` : ''; if (k === last) return; if (last === null && !fs.existsSync(dir)) { start(); return }
    last = k; slip = 0; for (const n of ['cover.jpg', 'answer.json', 'result.txt']) drop(n)
    if (!s) return write('ask.txt', '现在不用配：还没在放歌，请用户放一首歌再来\n'); if (own) return write('ask.txt', `现在不用配：${name(s)}软件里已经单独做过了，请用户放别的专辑再来\n`)
    const id = Object.keys(sent).find(i => AI.tag(sent[i]) == AI.tag(s)) || crypto.randomBytes(3).toString('hex'); sent[id] = { ...s }; if (d) write('cover.jpg', d); write('ask.txt', AI.question(s, A.faces, A.drawn, false, id))
  }
  // 每秒看一眼助手写回来没有
  async function look() {
    if (!D.get('mate')) return; let n = 0; try { n = fs.statSync(at('answer.json')).size } catch {} if (!n) return
    const tell = (t, bad) => { slip = 0; drop('answer.json'); write('result.txt', t + '\n'); X.say?.({ say: t, bad: bad ? 1 : 0 }) }; let o = null; if (n < 65536) try { o = AI.read(fs.readFileSync(at('answer.json'), 'utf8').replace(/^\uFEFF/, '')) } catch {}
    if (!o) { if (++slip > 2) tell('没配成：answer.json 里没找到配好的样子，照 ask.txt 最后列的那些项重新写一个 JSON', 1); return }     // 可能刚写到一半，多等两秒
    const id = String(o.id || '').trim(), s = Object.hasOwn(sent, id) ? sent[id] : null; if (!s) return tell('没配成：编号对不上，重新读 ask.txt，把里面的编号原样填进 id', 1); if (!A.faces.some(f => f[0] === o.font)) return tell('没配成：font 要从字体表里挑，一个字都不能差', 1)
    delete o.id; await give(s, o); const w = tidy(o.why), now = A.song && AI.tag(A.song) == AI.tag(s); if (opt.auto && now && A.look != 'AI 配的') return tell('没配成：这套样子画不出来，检查一下颜色和每一项的写法', 1)
    tell((!opt.auto ? '配好了，在 ♪ 里打开「样子跟着专辑走」就能看到' : now ? '配好了，歌词已经换上' : `配好了，下次放到${name(s)}就是这个样子`) + (w ? '\n这张：' + w : ''))
  }
  return { start, lay, look, owned, line: () => `请先读 ${at('guide.md')}，照里面写的给歌词条配这张专辑` }
}

// 把播放器报的数换算成「现在唱到第几秒」：有的只在开头报一次，有的每秒报一次还只到整秒，有的干脆不报；跟 Mac 版 app/other.swift 里的 Clock 一个意思
module.exports = class {
  key = ''; song = ''; whole = true; base = 0; since = 0; held = 0; last = 0; was = false
  at(song, at, stamp, on, t, length) {
    const k = `${song}|${at}|${at == null ? 0 : stamp}`, fresh = song != this.song; if (fresh) { this.song = song; this.whole = true } if (at > 0 && !Number.isInteger(at)) this.whole = false
    if (k != this.key) {
      const since = at == null ? t : Math.min(stamp ?? t, t); let base = at ?? 0
      // 只报整秒的，真实位置在这一秒里的哪儿不知道：照着自己数的慢慢靠过去，差太多才是用户拖了进度条
      if (at > 0 && this.whole) { base += .4; const mine = this.base + since - this.since - this.held; if (!fresh && Math.abs(base - mine) < 1.4) base = mine + (base - mine) * .15 }
      this.key = k; this.base = base; this.since = since; this.held = on ? 0 : t - since
    }
    else if (!on) this.held += (t - this.last) * (this.was ? .5 : 1); else if (!this.was) this.held += (t - this.last) * .5     // 停着的时间不算
    this.last = t; this.was = on; const p = this.base + t - this.since - this.held; return length > 0 ? Math.min(p, length) : p
  }
}

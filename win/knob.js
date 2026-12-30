// 头像不放的时候留个出口：鼠标停在歌词上，左边冒出一个 ♪，点一下出菜单、按住能拖；规矩跟 Mac 版 peek 一样，四分之一秒看一次
module.exports = class Knob {
  constructor() { this.now = 0; this.inside = this.away = this.rest = 0; this.spot = {}; this.tell = 0; this.box = null }     // now：0 没出来，1 只有 ♪，2 带说明；box 是它占的那块（窗口里的位置）
  look(p, w, t = Date.now()) {
    const b = this.box, x = p.x - w.x, y = p.y - w.y, on = !!b && x >= b[0] - 6 && y >= b[1] - 6 && x < b[0] + b[2] + 6 && y < b[1] + b[3] + 6, near = on || (x >= 0 && y >= 0 && x < w.width && y < w.height)
    this.rest = p.x == this.spot.x && p.y == this.spot.y ? this.rest + 1 : 0; this.spot = p; this.inside = near ? this.inside + 1 : 0; this.away = near ? 0 : this.away + 1
    const out = near && this.rest < 12 && (this.now == 1 || (x < w.width / 3 ? this.inside >= 2 : this.rest >= 3)), want = this.tell > t ? 2 : on || out || (this.now == 1 && !near && this.away < 5) ? 1 : 0
    if (want == this.now) return false; this.now = want; return true
  }
}

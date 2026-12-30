// 歌词窗口平时让鼠标穿过去，只有移到歌手头像上才接：按住拖动，右键出菜单；头像不放的时候换成左边的 ♪，点一下也出菜单
const { ipcRenderer: ipc } = require('electron')
let box = null, over = false, drag = false, tap = false, from = null
const set = v => { if (v == over) return; over = v; document.documentElement.style.cursor = v ? 'grab' : ''; ipc.send('over', v) }
ipc.on('grip', (_, b, t) => { box = b; tap = !!t; if (!b && !drag) set(false) })
addEventListener('mousemove', e => { if (drag) { if (!e.buttons) { drag = false; ipc.send('drag', false) } return } set(!!box && e.clientX >= box[0] && e.clientY >= box[1] && e.clientX < box[0] + box[2] && e.clientY < box[1] + box[3]) })
addEventListener('mousedown', e => { if (over && !e.button) { drag = true; from = [e.screenX, e.screenY]; ipc.send('drag', true) } })
addEventListener('mouseup', e => { if (drag) { drag = false; ipc.send('drag', false); if (tap && Math.hypot(e.screenX - from[0], e.screenY - from[1]) < 4) ipc.send('menu') } })
document.addEventListener('mouseleave', () => { if (!drag) set(false) })
addEventListener('contextmenu', e => { e.preventDefault(); if (over) ipc.send('menu') })

// 歌词窗口平时让鼠标穿过去，只有移到歌手头像上才接：按住拖动，右键出菜单
const { ipcRenderer: ipc } = require('electron')
let box = null, over = false, drag = false
const set = v => { if (v == over) return; over = v; document.documentElement.style.cursor = v ? 'grab' : ''; ipc.send('over', v) }
ipc.on('grip', (_, b) => { box = b; if (!b && !drag) set(false) })
addEventListener('mousemove', e => { if (drag) { if (!e.buttons) { drag = false; ipc.send('drag', false) } return } set(!!box && e.clientX >= box[0] && e.clientY >= box[1] && e.clientX < box[0] + box[2] && e.clientY < box[1] + box[3]) })
addEventListener('mousedown', e => { if (over && !e.button) { drag = true; ipc.send('drag', true) } })
addEventListener('mouseup', () => { if (drag) { drag = false; ipc.send('drag', false) } })
document.addEventListener('mouseleave', () => { if (!drag) set(false) })
addEventListener('contextmenu', e => { e.preventDefault(); if (over) ipc.send('menu') })

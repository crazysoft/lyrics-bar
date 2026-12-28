const { contextBridge, ipcRenderer: ipc } = require('electron')
contextBridge.exposeInMainWorld('lb', { do: (n, ...a) => ipc.invoke('setup', n, ...a), on: f => { ipc.on('fresh', () => f('fresh')); ipc.on('say', (_, r) => f('say', r)); ipc.on('page', (_, p) => f('page', p)) } })

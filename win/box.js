// 设置和钥匙都存在用户自己电脑里：%APPDATA%\桌面歌词条\设置.json，钥匙先用 Windows 自带的加密（只有这个账号能解开）再存
const fs = require('fs'), path = require('path'), { app, safeStorage } = require('electron')
const file = n => path.join(app.getPath('userData'), n), load = n => { try { return JSON.parse(fs.readFileSync(file(n), 'utf8')) } catch { return {} } }
const save = (n, o) => { try { fs.mkdirSync(app.getPath('userData'), { recursive: true }); fs.writeFileSync(file(n) + '.new', JSON.stringify(o, null, 1)); fs.renameSync(file(n) + '.new', file(n)); return true } catch { return false } }
let D
const all = () => D ||= load('设置.json'), get = (k, d) => all()[k] ?? d, set = (k, v) => { if (v == null) delete all()[k]; else all()[k] = v; return save('设置.json', D) }
// 不带第二个参数是读，null 是删
function secret(id, v) {
  if (v === undefined) { const x = get('锁_' + id); if (!x) return null; try { return safeStorage.decryptString(Buffer.from(x, 'base64')) } catch { return null } }
  if (!v) return set('锁_' + id); try { return safeStorage.isEncryptionAvailable() && set('锁_' + id, safeStorage.encryptString(v).toString('base64')) } catch { return false }
}
module.exports = { get, set, secret, load, save }

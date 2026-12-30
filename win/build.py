#!/usr/bin/env python3
"""打 Windows 安装包，在 Mac 上就能跑：python3 -I win/build.py 解开的Electron文件夹
Electron 从 https://github.com/electron/electron/releases 下 win32-x64 那个 zip，核对过 SHASUMS256 再解开"""
import os, sys, struct, shutil, zipfile, json
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(here); shell = os.path.abspath(sys.argv[1]); name = '桌面歌词条'; ver = json.load(open(here + '/package.json', encoding='utf-8'))['version']
out = root + '/build/win/' + name

def pad(b, n=4): return b + b'\0' * (-len(b) % n)

def icon(png_sizes):   # exe 里图标组要的格式
    grp = struct.pack('<HHH', 0, 1, len(png_sizes)); imgs = {}
    for i, (s, d) in enumerate(png_sizes, 1): grp += struct.pack('<BBBBHHIH', s & 255, s & 255, 0, 0, 1, 32, len(d), i); imgs[i] = d
    return grp, imgs

def version(info, v):   # VS_VERSIONINFO
    u = lambda s: (s + '\0').encode('utf-16le')
    def node(key, val=b'', kids=b'', text=False):
        head = pad(b'\0' * 6 + u(key)); b = head + val; b = pad(b) + kids if kids else b
        return struct.pack('<HHH', len(b), len(val) // 2 if text else len(val), 1 if text else 0) + b[6:]
    a, b, c = map(int, v.split('.')); hi, lo = a << 16 | b, c << 16; fixed = struct.pack('<13I', 0xFEEF04BD, 0x10000, hi, lo, hi, lo, 0x3F, 0, 0x40004, 1, 0, 0, 0)
    strs = b''.join(pad(node(k, u(t), text=True)) for k, t in info.items()); table = pad(node('040904b0', kids=strs, text=True))
    return node('VS_VERSION_INFO', fixed, pad(node('StringFileInfo', kids=table, text=True)) + node('VarFileInfo', kids=node('Translation', struct.pack('<HH', 0x409, 1200)), text=True))

def patch(src, dst, icons, info):
    """换掉 exe 里的图标和版本信息：把资源表读出来改好，整段放到文件最后新加的一节里，其他地方一个字节不动"""
    d = bytearray(open(src, 'rb').read()); pe = struct.unpack_from('<I', d, 0x3C)[0]; assert d[pe:pe + 4] == b'PE\0\0'
    n, optn = struct.unpack_from('<H', d, pe + 6)[0], struct.unpack_from('<H', d, pe + 20)[0]; opt = pe + 24; assert struct.unpack_from('<H', d, opt)[0] == 0x20B
    sal, fal = struct.unpack_from('<II', d, opt + 32); dirs = opt + 112; sec = opt + optn; S = [struct.unpack_from('<8sIIII', d, sec + 40 * i) for i in range(n)]
    off = lambda rva: next(p + rva - va for _, vs, va, rs, p in S if va <= rva < va + max(vs, rs)); rva, _ = struct.unpack_from('<II', d, dirs + 16); base = off(rva)
    def read(o, deep):
        a, b = struct.unpack_from('<HH', d, base + o + 12); r = []
        for i in range(a + b):
            k, v = struct.unpack_from('<II', d, base + o + 16 + 8 * i)
            if k >> 31: q = base + (k & 0x7FFFFFFF); k = bytes(d[q + 2:q + 2 + 2 * struct.unpack_from('<H', d, q)[0]]).decode('utf-16le')
            if v >> 31: r.append((k, read(v & 0x7FFFFFFF, deep + 1)))
            else: x, s, cp = struct.unpack_from('<III', d, base + v); r.append((k, (bytes(d[off(x):off(x) + s]), cp)))
        return r
    tree = read(0, 0); T = dict(tree); grp, imgs = icons; gid = T[14][0][0]; lang = T[14][0][1][0][0]
    T[3] = [(i, [(lang, (x, 0))]) for i, x in imgs.items()]; T[14] = [(gid, [(lang, (grp, 0))])]; T[16] = [(1, [(lang, (info, 0))])]
    order = lambda l: sorted(l, key=lambda e: (0, e[0].upper(), 0) if isinstance(e[0], str) else (1, '', e[0]))
    tables, strs, data, leaves = bytearray(), bytearray(), bytearray(), []
    def size(l): return 16 + 8 * len(l) + sum(size(v) for _, v in l if isinstance(v, list))
    tree = [(k, T[k]) for k, _ in order(list(T.items()))]; tn = size(tree); names = {}
    def collect(l):
        for k, v in l:
            if isinstance(k, str) and k not in names: names[k] = len(strs); strs.extend(struct.pack('<H', len(k)) + k.encode('utf-16le'))
            if isinstance(v, list): collect(v)
            else: leaves.append(v)
    collect(tree); so = tn; lo = (so + len(strs) + 7) & ~7; do = (lo + 16 * len(leaves) + 7) & ~7; top = max(va + max(vs, rs) for _, vs, va, rs, _ in S); new = (top + sal - 1) & -sal
    buf = bytearray(tn); cur = [0]; leaf = [0]; ents = bytearray()
    def write(l):
        o = cur[0]; l = order(l); cur[0] += 16 + 8 * len(l); a = sum(isinstance(k, str) for k, _ in l); struct.pack_into('<IIHHHH', buf, o, 0, 0, 0, 0, a, len(l) - a)
        for i, (k, v) in enumerate(l):
            kk = 1 << 31 | so + names[k] if isinstance(k, str) else k
            if isinstance(v, list): vv = 1 << 31 | write(v)
            else:
                while len(data) % 8: data.append(0)
                vv = lo + 16 * leaf[0]; leaf[0] += 1; ents.extend(struct.pack('<IIII', new + do + len(data), len(v[0]), v[1], 0)); data.extend(v[0])
            struct.pack_into('<II', buf, o + 16 + 8 * i, kk, vv)
        return o
    write(tree); r = bytes(buf) + bytes(strs); r = r.ljust(lo, b'\0') + bytes(ents); r = r.ljust(do, b'\0') + bytes(data)
    assert sec + 40 * (n + 1) <= min(p for *_, p in S if p), '没地方加新的一节'; assert struct.unpack_from('<II', d, dirs + 32) == (0, 0), '这个 exe 签过名，改了会失效'
    end = max(p + rs for *_, rs, p in S); assert end <= len(d); while_pad = -len(d) % fal; d += b'\0' * while_pad; p = len(d); raw = r.ljust((len(r) + fal - 1) & -fal, b'\0'); d += raw
    struct.pack_into('<8sIIIIIIHHI', d, sec + 40 * n, b'.rsrc2', len(r), new, len(raw), p, 0, 0, 0, 0, 0x40000040); struct.pack_into('<H', d, pe + 6, n + 1); struct.pack_into('<II', d, dirs + 16, new, len(r)); struct.pack_into('<I', d, opt + 56, (new + len(r) + sal - 1) & -sal); struct.pack_into('<I', d, opt + 64, 0)
    open(dst, 'wb').write(d)

def main():
    if os.path.isdir(out): shutil.rmtree(out)
    os.makedirs(out + '/locales'); skip = {'electron.exe', 'locales', 'resources', 'LICENSE', 'LICENSES.chromium.html'}
    for f in sorted(os.listdir(shell)):
        if f not in skip: shutil.copy(f'{shell}/{f}', out)
    for l in ('zh-CN', 'en-US'): shutil.copy(f'{shell}/locales/{l}.pak', out + '/locales')
    os.makedirs(out + '/许可证'); shutil.copy(shell + '/LICENSE', out + '/许可证/Electron.txt'); shutil.copy(shell + '/LICENSES.chromium.html', out + '/许可证/Chromium.html'); shutil.copy(root + '/LICENSE', out + '/许可证/桌面歌词条.txt')
    app = out + '/resources/app'; os.makedirs(app + '/view')
    for f in ('package.json', 'main.js', 'ai.js', 'chatgpt.js', 'box.js', 'clock.js', 'find.js', 'fonts.js', 'page.js', 'knob.js', 'setup.js', 'mate.js', 'setup-bridge.js', 'setup.html', 'media.ps1', 'title.ps1', 'hant.txt', 'icon.png', 'tray.ico'): shutil.copy(f'{here}/{f}', app)
    for f in ('lyrics.html', 'cn.js', 'paper.js', 'demo.lrc', 'guide.md', 'watch.sh', 'watch.ps1'): shutil.copy(f'{root}/app/{f}', app + '/view')
    shutil.copytree(root + '/app/fonts', app + '/view/fonts', ignore=shutil.ignore_patterns('.DS_Store'))
    shutil.copytree(root + '/app/cn', app + '/view/cn', ignore=shutil.ignore_patterns('.DS_Store'))
    ico = open(here + '/app.ico', 'rb').read(); L = []
    for i in range(struct.unpack_from('<H', ico, 4)[0]): w, *_, s, o = struct.unpack_from('<BBBBHHII', ico, 6 + 16 * i); L.append((w or 256, ico[o:o + s]))
    patch(shell + '/electron.exe', f'{out}/{name}.exe', icon(L), version({'CompanyName': 'Gabriel Xie', 'FileDescription': name, 'FileVersion': ver, 'InternalName': name, 'LegalCopyright': 'MIT，作者 Gabriel Xie（小红书 @盖比Gabe）', 'OriginalFilename': name + '.exe', 'ProductName': name, 'ProductVersion': ver}, ver))
    z = root + '/build/LyricsBar-windows.zip'
    with zipfile.ZipFile(z, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as f:
        for d, _, fs in sorted(os.walk(out)):
            for x in sorted(fs): f.write(f'{d}/{x}', os.path.relpath(f'{d}/{x}', root + '/build/win'))
    print(z, round(os.path.getsize(z) / 1e6), 'MB')

main()

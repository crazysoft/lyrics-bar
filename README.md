# 桌面歌词条

Mac 上的悬浮歌词，放谁的歌，歌词就长谁的样子

![桌面歌词条](docs/preview.jpg)

作者：Gabriel Xie（小红书 **@盖比Gabe**）

## 有哪些样子

| 放什么 | 歌词长什么样 |
|---|---|
| Charli xcx《BRAT》 | 荧光绿底，压扁的小写黑字 |
| Olivia Rodrigo《you seem pretty sad for a girl so in love》 | 粉白色手写卷卷字，句尾甩一条长尾巴 |
| Sabrina Carpenter《Short n' Sweet》 | 黄色粗衬线字，爱心头像 |
| 其他歌 | 照着专辑封面，自动配颜色和字体 |

歌词一整句一整句地出，左边是歌手头像和歌名

## 下载安装

1. 到右侧的 **Releases** 下载 `LyricsBar-mac.zip`
2. 解压，把「桌面歌词条」拖进「应用程序」文件夹
3. 第一次打开会被系统拦下（没有付费做苹果签名），这样放行：
   - 先双击打开一次，弹窗里点「完成」
   - 打开「系统设置 → 隐私与安全性」，拉到最下面，点「仍要打开」
4. 用 Spotify 或者 Apple Music 放一首歌，弹窗问能不能控制播放器时点「允许」，歌词就出来了

系统要求：macOS 13 及以上，Apple 芯片和 Intel 芯片都可以

## 怎么用

软件没有 Dock 图标，都在屏幕右上角的 **♪** 里：

- 按住歌手头像，能把歌词拖到别的地方
- 调字的大小、透明度，头像放左边、放上面或者不放
- 歌词快了慢了，可以半秒半秒地调
- 固定用某一套样子，或者换成自己电脑里的字体
- 退出也在这里

娅娅那张专辑的手写字是 Just Like Heaven（作者 Jes Sheldon，个人用免费），条款不允许随软件一起发，第一次放到那张专辑时会带你去下载；不装也能用，会先用普通手写体

## 现在还不行的

- 只有 Mac 能用，网易云音乐和 QQ 音乐没接
- 歌词库里没有的歌就没有歌词
- Apple Music 的读取写好了，但还没真的放歌试过，有问题提 Issue 告诉我
- 没在国内网络不开代理的情况下测过

## 歌词和图片从哪来

- 歌词来自公开歌词库 [LRCLIB](https://lrclib.net)，放歌时现取，不存到电脑里
- 歌手头像和封面来自 Spotify 和 Deezer 的公开页面，也是放歌时现取
- 软件只会把正在放的歌名、歌手、专辑和时长发给上面几个网站去查歌词和图片，没有自己的服务器，也不用登录

## 自己编译

先装 Xcode 命令行工具（终端运行 `xcode-select --install`），然后在项目目录里运行：

```bash
./build.sh
```

软件会出现在 `build/` 里

## 版权

- 粉丝向的非官方作品，和上面提到的歌手、唱片公司、Spotify、Apple 没有任何关系
- 歌手肖像、专辑视觉和歌词的版权归各自的权利方，权利方希望删除的话请提 Issue，会尽快处理
- 自带的字体 Pacifico 和 Titan One 用的是 SIL Open Font License 1.1
- 代码以 MIT 协议开源，见 [LICENSE](LICENSE)

用 [Claude Code](https://claude.com/claude-code) vibe coding 做的

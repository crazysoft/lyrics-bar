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
| 其他歌，用你自己的 AI 配 | AI 现场看这张专辑，配字体、颜色、质感和小图案 |
| 其他歌，没用 AI | 颜色从专辑封面里取，字体按曲风和封面的气质选 |

歌词一整句一整句地出，左边是歌手头像和歌名

**想要每张专辑都不一样，要用上你自己的 AI**，有会员就行，不用买 API Key，怎么连见下面

## 支持哪些音乐软件

| 音乐软件 | 能不能用 |
|---|---|
| Spotify（Mac 客户端） | 能用 |
| Apple Music（Mac 自带的「音乐」） | 接好了，还没真的放歌试过，有问题提 Issue 告诉我 |
| 网易云音乐、QQ 音乐、酷狗、酷我、汽水音乐 | 还不支持 |
| 网页版播放器、手机上放的歌 | 还不支持 |

## 下载安装

1. 到右侧的 **Releases** 下载 `LyricsBar-mac.zip`
2. 解压，把「桌面歌词条」拖进「应用程序」文件夹
3. 第一次打开会被系统拦下（没有付费做苹果签名），这样放行：
   - 先双击打开一次，弹窗里点「完成」
   - 打开「系统设置 → 隐私与安全性」，拉到最下面，点「仍要打开」
4. 打开 Mac 上的 Spotify 或者 Apple Music 放一首歌，弹窗问能不能控制播放器时点同意，歌词就出来了

系统要求：macOS 13 及以上，Apple 芯片和 Intel 芯片都可以

## 用你自己的 AI 配专辑

不连也能用，颜色和字体照封面自动配；让 AI 看过专辑再配，效果最好

点屏幕右上角的 **♪ → 连上我的 AI**，三种办法选一种：

| 你有什么 | 怎么连 | 配起来 |
|---|---|---|
| ChatGPT 会员（Go、Plus、Pro、Business） | 点「用 ChatGPT 继续」，在浏览器里登录、点同意 | 全自动，用会员里的额度 |
| Claude、豆包、Kimi、Gemini 或者别的 AI，免费账号也行 | 点「复制封面」「复制问题」粘给 AI，再把回答粘回来 | 每张新专辑自己动手配一次 |
| API Key | 选一家，贴进来，点「试一下，能用就保存」 | 全自动，费用算在你自己的账号里 |

- 每张专辑只配一次，结果存在你自己电脑里，下次放到直接用
- 自动配的时候，第一次放到某张专辑要等一会儿，先用照封面配的样子，AI 配好了等这句唱完再换
- 不满意就点 ♪ → 让 AI 重新配这张
- 为什么 Claude 会员不能一键登录：Anthropic 不允许别的软件用 Claude 会员的额度，只能自己复制粘贴；Claude Max、Ultra 和 Team 会员每个月送 [API 额度](https://platform.claude.com/docs/en/about-claude/api-credits-for-subscribers)，领了以后可以开一把 API Key 走第三种
- ChatGPT 会员走的是 OpenAI 给开源软件开的 [Sign in with ChatGPT](https://developers.openai.com/siwc)，软件看不到你的密码和聊天记录，随时能在 ChatGPT 的设置里断开
- API Key 这边一定要用能看图的模型；本机跑的模型也行，选「其他」，地址填 `http://localhost:11434/v1` 这种

## 怎么用

软件没有 Dock 图标，都在屏幕右上角的 **♪** 里：

- 按住歌手头像，能把歌词拖到别的地方
- 调字的大小、透明度，头像放左边、放上面或者不放
- 歌词快了慢了，可以半秒半秒地调
- 固定用某一套样子，或者换成自己电脑里的字体
- 退出也在这里

娅娅那张专辑的手写字是 Just Like Heaven（作者 Jes Sheldon，个人用免费），条款不允许随软件一起发，第一次放到那张专辑时会带你去下载；不装也能用，会先用普通手写体

## 现在还不行的

- 只有 Mac 能用，音乐软件只认 Spotify 和 Apple Music
- 歌词库里没有的歌就没有歌词
- ChatGPT 会员登录和各家 API Key 都是照官方文档接的，还没用真账号试过，连不上的话提 Issue 告诉我是哪一家、窗口里写了什么
- 没在国内网络不开代理的情况下测过
- 能选的字体是 Mac 自带的几十款加两款开源字体，AI 挑的是最接近的，不是专辑原版字体

## 歌词和图片从哪来

- 歌词来自公开歌词库 [LRCLIB](https://lrclib.net)，放歌时现取，不存到电脑里
- 歌手头像和封面来自 Spotify 和 Deezer 的公开页面，也是放歌时现取
- 软件会把正在放的歌名、歌手、专辑和时长发给上面几个网站去查歌词、图片和曲风，没有自己的服务器，也不用登录
- 用 AI 配的话，还会把专辑封面、歌手、专辑名和歌名发给你选的那一家，他们怎么保存数据看各家自己的条款（比如 Claude Opus 5.6 会保留 30 天）
- API Key 和 ChatGPT 的登录都存在 Mac 的钥匙串里，只发给对应的那一家

## 自己编译

先装 Xcode 命令行工具（终端运行 `xcode-select --install`），然后在项目目录里运行：

```bash
./build.sh
```

软件会出现在 `build/` 里。

如果想在 HomePod 自己播放、Mac 只当遥控器时也显示同步歌词，可以[编译带 HomePod 支持的版本](homepod/README.md)。从 Mac 通过 AirPlay 投放时，普通版就能用。

## 版权

- 粉丝向的非官方作品，和上面提到的歌手、唱片公司、Spotify、Apple 没有任何关系
- 歌手肖像、专辑视觉和歌词的版权归各自的权利方，权利方希望删除的话请提 Issue，会尽快处理
- 自带的字体 Pacifico 和 Titan One 用的是 SIL Open Font License 1.1
- 代码以 MIT 协议开源，见 [LICENSE](LICENSE)

用 [Claude Code](https://claude.com/claude-code) vibe coding 做的

# osu!stable on macOS

[English](README.md) · [한국어](README_KO.md) · **中文** · [日本語](README_JA.md)

在 macOS 上把 **osu!stable** 装进 CrossOver 容器（bottle），并处理好那些容易出错的
环节：.NET 运行时、CJK 字体回退、正规的 `.app` 程序包，以及 `.osz` 文件关联。

已在 macOS 26（Apple Silicon）+ CrossOver 25.0.1 上测试。

```sh
git clone https://github.com/tanso0126/osu-stable-macos
cd osu-stable-macos
./install.sh
```

装好之后，从启动台或聚焦搜索里打开 **osu!stable** 即可。


## 环境要求

- macOS 11 及以上，Intel 或 Apple Silicon
- **[CrossOver](https://www.codeweavers.com/crossover)** — 商业软件，提供 14 天试用。
  Apple Silicon 上建议使用 24 及以上版本。
- Python 3（macOS 自带）。`fontTools` 和 `Pillow` 会在需要时自动安装。

CrossOver 是商业产品。本项目与 CodeWeavers 和 ppy 均无关联。

## 安装脚本做了什么

| 步骤 | 说明 |
| --- | --- |
| 创建容器 | 使用 `cxbottle`，因为 CrossOver 25.x 的图形界面可能卡死在 `revealNewBottle` |
| 安装 osu! | 运行官方 `osu!install.exe`，由它下载游戏本体 |
| 安装 .NET 4.8 | osu!stable 在自带的 wine-mono 上会崩溃 |
| 固定 CJK 字体 | 把字体族名改写成 Wine 回退链真正会去找的名字 |
| 生成 `.app` | AppleScript applet，图标从 `osu!.exe` 中提取 |
| 注册文件类型 | `.osz` / `.osk` / `.osr` 默认用 osu!stable 打开 |

所有步骤都是幂等的，重复运行会跳过已完成的部分。

### 选项

```
./install.sh --lang zh          # CJK 字体包：ko | ja | zh | none（默认自动识别）
./install.sh --bottle myosu     # 容器名（默认 osu）
./install.sh --installer ./osu!install.exe
./install.sh --no-app           # 跳过生成 .app
./install.sh --no-fonts         # 跳过字体设置
./install.sh -y                 # 不询问直接执行
```

## 项目要点

**完全不经过 CrossOver 图形界面。** 创建容器、安装、启动都直接调用 `cxbottle`
和 `wineloader`，根本不会进入会卡死的那段界面代码。

**CJK 文字不会乱跳。** 新建的容器里 `windows/Fonts` 是空的，所有字形都从 macOS
借用。但 Wine 会把 `~/Library/Fonts` 里的每一个字体都注册进去，于是中文可能落到
某个装饰性字体上，而且重启之后还会换成另一个。本脚本会把字体文件内部的族名
改写为 `SimSun` / `Microsoft YaHei` / `SimHei` —— 也就是 Wine 回退链实际请求的
名字 —— 再装进容器，并删掉 CrossOver 设置的重定向。

**文件关联是真的能用。** macOS 通过 Apple Event 而不是 `argv` 把待打开的文件交给
程序，所以 shell 脚本包会直接忽略它们。这里生成的是带 `on open` 处理器的
AppleScript applet。

## 从 osu!lazer 迁移

lazer 把每个文件都以内容哈希命名存放，因此单独复制 `files/` 毫无意义。
`tools/lazer-migrate/` 下的脚本会读取 `client.realm`，还原「文件名↔哈希」的
对应关系，重建真正的 `Songs/` 目录，并把成绩转换成 `scores.db`。

```sh
cd tools/lazer-migrate
npm install
node export-beatmaps.js --dry     # 预览
node export-beatmaps.js
node export-scores.js
```

请先退出两个游戏。完成后在选歌界面按 <kbd>F5</kbd> 重新扫描。

注意事项：

- 成绩转换在 **mania** 下是准确的（两边都是 100 万满分，判定一一对应）。
  其他模式只是近似。
- stable 里没有对应概念的 mod 会被丢弃：`CL` `DC` `HO` `IN` `WU`
- 回放文件会一并复制，但 lazer 的回放在 stable 里无法正确播放，
  它们只是用来把成绩列表填满。
- 覆盖前会把 `scores.db` 备份为 `scores.db.bak`。

## 已知限制

- 输入延迟比原生 osu!lazer 高。如果你追求竞技表现，lazer 是更合适的客户端；
  stable 更适合用来欣赏皮肤。
- 多人游戏可用，但未经充分验证。
- CrossOver 自身的图形界面在 25.x 上仍可能出问题，这属于上游问题。

## 许可

MIT，详见 [LICENSE](LICENSE)。

osu! 版权归 ppy Pty Ltd 所有，CrossOver 版权归 CodeWeavers 所有。Noto 字体采用
SIL Open Font License，仅在安装时下载，并未在本仓库中再分发。

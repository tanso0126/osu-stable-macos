# osu!stable on macOS

[English](README.md) · [한국어](README_KO.md) · **中文** · [日本語](README_JA.md)

用 CrossOver 在 Mac 上安装 **osu!stable**。

中文、日文、韩文的歌曲名都能正常显示，`.osz` 谱面文件双击即可打开。

已在 macOS 26（Apple Silicon）+ CrossOver 25.0.1 上测试。

## 需要准备

- macOS 11 或更新版本
- **[CrossOver](https://www.codeweavers.com/crossover)** — 付费软件，有 14 天免费试用

## 安装

```sh
git clone https://github.com/tanso0126/osu-stable-macos
cd osu-stable-macos
./install.sh
```

大约 20～30 分钟，主要时间都花在下载上，开着等就行。

装完后从启动台或聚焦搜索里打开 **osu!stable**。

## 选项

大多数人用不到。

```
./install.sh --lang zh      # 歌曲名语言：ko、ja、zh 或 none
                            # （默认跟随 Mac 的系统语言）
./install.sh --no-fonts     # 跳过字体设置
./install.sh --no-app       # 不创建应用图标
./install.sh -y             # 不询问，直接安装
```

中途失败了再跑一次就行，会接着上次的进度继续。

## 遇到问题

请看 **[docs/TROUBLESHOOTING_ZH.md](docs/TROUBLESHOOTING_ZH.md)**。

## 需要知道

- 相比在 Mac 上原生运行的 osu!lazer，输入延迟会稍高一些。认真打的话 lazer 更合适；
  stable 适合用来玩 lazer 无法完整呈现的皮肤。
- 要手动改配置文件时，请先退出 osu!。游戏退出时会覆盖该文件。

## 许可

MIT，详见 [LICENSE](LICENSE)。

osu! 版权归 ppy Pty Ltd 所有，CrossOver 版权归 CodeWeavers 所有，本项目与二者均无关联。

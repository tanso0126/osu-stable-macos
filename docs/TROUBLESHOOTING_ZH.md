# 疑难解答

[English](TROUBLESHOOTING.md) · [한국어](TROUBLESHOOTING_KO.md) · **中文** · [日本語](TROUBLESHOOTING_JA.md)

这里列出的每一条，都是在 Apple Silicon 的 Mac 上用 CrossOver 25.0.1 跑起
osu!stable 的过程中真实遇到过的问题，按「现象 → 原因 → 解决」整理。

---

## 创建容器时 CrossOver 卡死

**现象.** 安装途中 CrossOver 失去响应，只能强制退出。崩溃报告指向
`installationCompleted -> revealNewBottle`：主线程在等 Python 的 GIL，工作线程又
在等主线程，形成死锁。容器最终没有创建成功。

**原因.** CrossOver 25.x 安装界面的一个缺陷。如果系统里还残留着上次留下的
`winedevice.exe` 进程，触发概率会高得多。

**解决.** 不走图形界面。`install.sh` 直接调用 `cxbottle`：

```sh
"$CX/bin/cxbottle" --bottle osu --create --template win10_64
```

先清理残留进程：

```sh
pkill -9 -f winedevice.exe; pkill -9 -f wineserver
```

容器建好之后，请一直用生成的 `.app` 启动。它直接调用 `wineloader`，根本不会进入
那段会卡死的界面代码。

---

## `winewrapper.exe:error: cannot execute ...`

**现象.** winetricks（或任何自动驱动 Wine 的脚本）立刻失败，命令行被弄乱了。

**原因.** `$CX/bin/wine` 不是 Wine 本体，而是一个 **Perl 包装脚本**。它要求环境里
有 `CX_BOTTLE`，并且会改写传递过去的参数，于是像 `/q /c:install.exe /q` 这种带引号
的参数就被破坏了。

**解决.** 改用真正的 Mach-O 可执行文件 `$CX/bin/wineloader`，并显式设置环境变量：

```sh
CX_ROOT="$CX" WINEPREFIX="$BOTTLE" WINEDLLPATH="$CX/lib/wine" \
    "$CX/bin/wineloader" 'C:\osu!\osu!.exe'
```

`lib/dotnet.sh` 会创建一个这样的小 shim 目录，并把它放在 `PATH` 最前面，让
winetricks 取到它。

---

## osu! 刚启动就报 Mono 断言并退出

**现象.**

```
* Assertion at mono/utils/mono-error.c:647,
  condition `error_code != MONO_ERROR_CLEANUP_CALLED_SENTINEL' not met
```

**原因.** CrossOver 自带 `wine-mono`，而 osu!stable 无法在它上面运行。

**解决.** 安装真正的 .NET Framework 4.8。`winetricks dotnet48` 会先装 .NET 4.0，
移除 wine-mono，并设置 `"*mscoree"="native"`。请保留这项设置，删掉它崩溃就会回来。

---

## 中文／日文／韩文显示成方框（豆腐块）

**现象.** 所有 CJK 字符都是空心方块，英文正常。

**原因.** `winetricks gdiplus_winxp` 会设置 `"*gdiplus"="native"`，并把 Windows XP
的 GDI+ 覆盖到 `drive_c/windows/syswow64/gdiplus.dll`。原生 GDI+ 自己解析字体，
够不到 CrossOver 通往 macOS 字体的那条通道。osu!stable 是 32 位程序，会加载
syswow64，因此正好中招。

之所以要特别提醒，是因为 Linux 上常用的安装脚本 **[osu-winello][winello]** 执行的是：

```
winetricks -q ... dotnet48 dotnet20 gdiplus_winxp meiryo dxvk win10
```

这套组合是针对 Linux 和日语用户调好的。在 macOS 上只需要 `dotnet48`；
`gdiplus_winxp` 反而有害，而 `meiryo` 根本不含韩文字形。

**解决.** 从 `user.reg` 里删掉 `"*gdiplus"="native"`，并还原原本的文件：

```sh
cp "$CX/lib/wine/i386-windows/gdiplus.dll" \
   "$BOTTLE/drive_c/windows/syswow64/gdiplus.dll"
```

`install.sh` 会检测到这种情况并询问是否还原。

[winello]: https://github.com/NelloKudo/osu-winello

---

## 每次启动游戏，中文字体都不一样

**现象.** 中文被显示成某种手写体或装饰字体，而且重启之后又换成*另一种*。

**原因.** 三件事叠加在一起：

1. 新建容器的 `drive_c/windows/Fonts` 是**空的**，所有字形都通过 Wine 从 macOS
   借用。
2. Wine 会把 `~/Library/Fonts` 里的**每一个**字体都注册进去。如果装了几百个装饰
   字体，CJK 请求可能落到任何一个上，具体是哪个取决于字体缓存的顺序 —— 所以每次
   启动都会漂移。
3. Wine 的回退链会按顺序去找特定的 Windows 字体名：

   ```
   "Tahoma" = GULIM.TTC,Gulim -> MSGOTHIC.TTC,MS UI Gothic
              -> MINGLIU.TTC,PMingLiU -> SIMSUN.TTC,SimSun
              -> MALGUN.TTF,Malgun Gothic -> ...
   ```

   而 CrossOver 还自带了类似 `[Software\Wine\Fonts\Replacements]` 的重定向，会把
   请求又送回宿主机的字体堆里。

**解决.** Wine 匹配的是文件*内部*记录的字体名，而不是文件名 —— 把
`NotoSansSC-Regular.otf` 复制成 `simsun.ttf` 是没有用的。`install.sh` 会重写字体的
`name` 表（改写 ID 1/2/4/6，删除 16/17），让这个文件真的就叫 `SimSun`，然后装进
容器，在 `Windows\CurrentVersion\Fonts` 和 `Windows NT\CurrentVersion\Fonts`
**两处都**注册，并删除 Replacements 条目。

系统里没有别的东西叫 `SimSun`，因此不存在竞争，结果每次都一样。清理字体缓存
其实并不需要。

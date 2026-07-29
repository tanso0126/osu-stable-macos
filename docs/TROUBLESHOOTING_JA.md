# トラブルシューティング

[English](TROUBLESHOOTING.md) · [한국어](TROUBLESHOOTING_KO.md) · [中文](TROUBLESHOOTING_ZH.md) · **日本語**

ここに挙げているのは、Apple Silicon の Mac に CrossOver 25.0.1 で osu!stable を
入れる過程で実際に起きたことばかりです。「症状 → 原因 → 対処」の順にまとめています。

---

## ボトル作成中に CrossOver が固まる

**症状.** インストールの途中で CrossOver が応答しなくなり、強制終了するしか
なくなります。クラッシュレポートは `installationCompleted -> revealNewBottle` を
指しています。メインスレッドが Python の GIL を待ち、ワーカースレッドがその
メインスレッドを待つデッドロックです。ボトルは作られません。

**原因.** CrossOver 25.x のインストーラー画面の不具合です。前回のセッションで
残った `winedevice.exe` プロセスがあると、発生する確率がかなり上がります。

**対処.** 画面操作を使いません。`install.sh` は `cxbottle` を直接呼びます。

```sh
"$CX/bin/cxbottle" --bottle osu --create --template win10_64
```

先に残ったプロセスを片付けてください。

```sh
pkill -9 -f winedevice.exe; pkill -9 -f wineserver
```

ボトルができたあとは、生成された `.app` から起動してください。このアプリは
`wineloader` を直接呼ぶので、固まるコードには一切触れません。

---

## `winewrapper.exe:error: cannot execute ...`

**症状.** winetricks（あるいは Wine を自動操作するスクリプト）が、コマンドラインが
壊れた状態ですぐに失敗します。

**原因.** `$CX/bin/wine` は Wine 本体ではなく **Perl のラッパー**です。環境変数
`CX_BOTTLE` を必要とし、渡された引数を途中で書き換えるため、
`/q /c:install.exe /q` のような引用符を含む引数が壊れます。

**対処.** 本物の Mach-O バイナリである `$CX/bin/wineloader` を、環境変数を明示した
うえで直接呼びます。

```sh
CX_ROOT="$CX" WINEPREFIX="$BOTTLE" WINEDLLPATH="$CX/lib/wine" \
    "$CX/bin/wineloader" 'C:\osu!\osu!.exe'
```

`lib/dotnet.sh` はこの動作をする小さな shim ディレクトリを作り、`PATH` の先頭に
置いて winetricks に拾わせます。

---

## osu! が Mono のアサーションを出して即座に終了する

**症状.**

```
* Assertion at mono/utils/mono-error.c:647,
  condition `error_code != MONO_ERROR_CLEANUP_CALLED_SENTINEL' not met
```

**原因.** CrossOver には `wine-mono` が同梱されていますが、osu!stable はその上では
動きません。

**対処.** 本物の .NET Framework 4.8 を入れます。`winetricks dotnet48` がまず
.NET 4.0 を導入し、wine-mono を取り除き、`"*mscoree"="native"` を設定します。この
設定はそのまま残してください。消すと同じクラッシュが再発します。

---

## 日本語・韓国語・中国語が豆腐（□）になる

**症状.** CJK の文字がすべて白い四角になります。英数字は正常です。

**原因.** `winetricks gdiplus_winxp` は `"*gdiplus"="native"` を設定し、Windows XP
の GDI+ を `drive_c/windows/syswow64/gdiplus.dll` に上書きします。ネイティブの
GDI+ は自前でフォントを解決するため、CrossOver が macOS のフォントへ橋渡しして
いる経路に届きません。osu!stable は 32 ビットなので syswow64 を読み込み、まともに
この影響を受けます。

Linux でよく使われるインストーラー **[osu-winello][winello]** が次を実行するため、
特に注意が必要です。

```
winetricks -q ... dotnet48 dotnet20 gdiplus_winxp meiryo dxvk win10
```

この組み合わせは Linux と日本語ユーザー向けに調整されたものです。macOS で必要なのは
`dotnet48` だけで、`gdiplus_winxp` はむしろ害になります。

**対処.** `user.reg` から `"*gdiplus"="native"` を削除し、元のファイルに戻します。

```sh
cp "$CX/lib/wine/i386-windows/gdiplus.dll" \
   "$BOTTLE/drive_c/windows/syswow64/gdiplus.dll"
```

`install.sh` はこの状態を検出し、戻すかどうか尋ねます。

[winello]: https://github.com/NelloKudo/osu-winello

---

## 起動するたびに日本語フォントが変わる

**症状.** 日本語が手書き風や装飾系の書体で表示され、再起動すると*また別の*書体に
なっています。

**原因.** 次の三つが重なっています。

1. 新規ボトルの `drive_c/windows/Fonts` は**空**です。字形はすべて Wine 経由で
   macOS から借りてきます。
2. Wine は `~/Library/Fonts` にあるフォントを**すべて**登録します。装飾フォントが
   何百も入っていると CJK の要求がどれに当たるか分からず、しかもどれが選ばれるかは
   フォントキャッシュの順序次第です。だから起動のたびに変わります。
3. Wine のフォールバック連鎖は、特定の Windows フォント名を順番に探します。

   ```
   "Tahoma" = GULIM.TTC,Gulim -> MSGOTHIC.TTC,MS UI Gothic
              -> MINGLIU.TTC,PMingLiU -> SIMSUN.TTC,SimSun
              -> MALGUN.TTF,Malgun Gothic -> ...
   ```

   さらに CrossOver には `[Software\Wine\Fonts\Replacements]` による読み替えが
   入っており、要求がホスト側のフォントの山へ送り返されてしまいます。

**対処.** Wine が照合するのはファイル名ではなくファイル*内部*に書かれたフォント名
です。そのため `NotoSansJP-Regular.otf` を `msgothic.ttf` にコピーしても意味が
ありません。`install.sh` はフォントの `name` テーブル（ID 1/2/4/6 を書き換え、
16/17 を削除）を書き直してそのファイルを本当に `MS Gothic` にしたうえでボトルへ
導入し、`Windows\CurrentVersion\Fonts` と `Windows NT\CurrentVersion\Fonts` の
**両方**に登録し、Replacements の項目を削除します。

`MS Gothic` という名前を持つものが他にないので競合が起きず、結果が毎回同じに
なります。フォントキャッシュの削除は不要でした。

---

## Esc を押してから一時停止まで 10 秒ほどかかる

**症状.** 画面はすぐ止まるのに、音楽が数秒鳴り続けてから一時停止メニューが出ます。

**原因.** スキンの `pause-loop.ogg` が長すぎることです。osu! は一時停止した時点で
このファイルを丸ごとメモリに展開しますが、そのコストはビットレートではなく
**長さ**に比例します。あるスキンには 178 秒（3.4 MB）のループが入っており、展開
すると 30 MB を優に超えるため、Wine 上では数秒かかります。

**対処.** 短く切ります。ループなら 20 秒あれば十分です。

```sh
ffmpeg -i pause-loop.ogg -t 20 -af "afade=t=out:st=18.4:d=1.6" \
       -c:a libvorbis -q:a 5 out.ogg
```

リザルト画面の `applause.ogg` にも同じ問題があります。

---

## Esc を押していないのに勝手に一時停止する

**症状.** プレイ中に突然止まります。osu! の設定でマウスボタンとホイールを無効に
しても直りません。

**原因（可能性の高い順）.**

1. **キーリマッパーが入力を注入している。** この文書を書いた環境では、
   [Karabiner-Elements][k] のあるルールが `CGEventPost` で **Shift+Esc** を送って
   いました。`CGEventPost` は入力ストリームの最下層に直接差し込まれるため、Wine は
   実際のキー入力と区別できず、osu! 側の入力設定では止められません。

   対処：問題のルールに条件を付けて、ゲーム中は発動しないようにします。osu! の
   画面プロセスは `wineloader` でバンドル識別子を持たないため、`file_paths` で
   一致させます。

   ```json
   {
     "type": "frontmost_application_unless",
     "file_paths": ["wineloader"],
     "bundle_identifiers": ["^com\\.codeweavers\\.CrossOver$"]
   }
   ```

2. **ウィンドウがフォーカスを失っている。** osu!stable はウィンドウが背面に回ると
   必ず一時停止します。ウィンドウモードで `ConfineMouse = Fullscreen` の場合、
   カーソルがウィンドウの外へ出られるため、外側を一度クリックしただけで止まります。
   通知バナーでも同じことが起きるので、集中モードを有効にしておくとよいです。

[k]: https://karabiner-elements.pqrs.org/

---

## スキンが切れる・ずれる

**症状.** 16:10 のディスプレイ（MacBook は多くが 2880×1864）で、選曲画面や
リザルト画面の右下にあるキャラクターの絵が切れ、ランクが枠から外れます。

**原因.** ほとんどのスキンは 16:9 を前提に描かれています。osu!stable は UI を
*高さ*基準で拡大するため、幅が同じで縦に長い画面ではすべてが約 15 % 大きくなり、
画面幅いっぱいのスキン画像の右端が画面外へはみ出します。

```
selection-mode.png = 幅 1371 px
16:9  1920x1080 -> 倍率 1.406 -> 1928 px（画面幅 1920 — 収まる）
16:10 1920x1243 -> 倍率 1.618 -> 2219 px（299 px はみ出す）
```

**対処（おすすめの順）.**

1. レターボックスを有効にして 16:9 の解像度を選びます。2880×1864 なら上下に約
   122 px の黒帯が出ますが、スキンは作者の意図どおりに表示されます。
2. 問題の PNG の右側にある透明な余白だけを切り落とします。画像全体を縮小しては
   **いけません**。スキンだけが小さくなり、osu! 自身が描く UI とのつなぎ目が
   合わなくなります。

なお osu! の解像度一覧にはディスプレイが実際に報告するモードしか出ないため、
16:10 のパネルでは 1920×1080 が候補に現れません。ゲームを終了した状態で設定
ファイルに直接書いてください。

```
WidthFullscreen = 1920
HeightFullscreen = 1080
Letterboxing = 1
```

---

## osu! を終了するたびに設定が元に戻る

**原因.** osu! は終了時に、メモリ上の内容で `osu!.<ユーザー名>.cfg` を丸ごと
上書きします。

**対処.** ファイルを編集する前に必ずゲームを終了してください。起動中に変更した
内容はすべて上書きされます。

---

## 譜面が unranked と表示される

**原因.** フォルダーを `Songs/` へ直接コピーすると正規の取り込み処理を飛ばすため、
オンライン ID が `osu!.db` に入りません。

**対処.** 選曲画面で <kbd>F5</kbd> を押して再スキャンしてください。osu! が `.osu`
ファイルから `BeatmapID`/`BeatmapSetID` を読み取り、ほとんどは復元されます。
それでも残るものは `.osz` を取得し直して開けば正しく取り込まれます。インストール時に
生成された `.app` が `.osz` を開くアプリとして登録されています。

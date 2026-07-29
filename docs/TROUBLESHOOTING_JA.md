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

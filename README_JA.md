# osu!stable on macOS

[English](README.md) · [한국어](README_KO.md) · [中文](README_ZH.md) · **日本語**

macOS 上の CrossOver ボトルに **osu!stable** をセットアップします。つまずきやすい
ところ — .NET ランタイム、CJK フォントのフォールバック、まともな `.app` バンドル、
`.osz` のファイル関連付け — までまとめて面倒を見ます。

macOS 26（Apple Silicon）と CrossOver 25.0.1 で動作を確認しています。

```sh
git clone https://github.com/tanso0126/osu-stable-macos
cd osu-stable-macos
./install.sh
```

インストール後は Launchpad か Spotlight から **osu!stable** を起動してください。


## 必要なもの

- macOS 11 以降（Intel / Apple Silicon）
- **[CrossOver](https://www.codeweavers.com/crossover)** — 有償、14 日間の試用あり。
  Apple Silicon では 24 以降を推奨します。
- Python 3（macOS に標準搭載）。`fontTools` と `Pillow` は必要になった時点で
  自動的に導入されます。

CrossOver は商用製品です。本プロジェクトは CodeWeavers および ppy とは
一切関係ありません。

## インストーラーの処理内容

| 手順 | 説明 |
| --- | --- |
| ボトル作成 | `cxbottle` を使用。CrossOver 25.x の GUI は `revealNewBottle` で固まることがあります |
| osu! の導入 | 公式の `osu!install.exe` を実行し、ゲーム本体をダウンロードさせます |
| .NET 4.8 の導入 | 同梱の wine-mono では osu!stable が起動しません |
| CJK フォント固定 | Wine のフォールバック連鎖が実際に要求する名前へフォントのファミリー名を書き換えます |
| `.app` の生成 | AppleScript アプレット。アイコンは `osu!.exe` から抽出します |
| ファイル種別の登録 | `.osz` / `.osk` / `.osr` を osu!stable で開くようにします |

すべて冪等なので、再実行しても完了済みの処理は飛ばされます。

### オプション

```
./install.sh --lang ja          # CJK フォント: ko | ja | zh | none（既定は自動判定）
./install.sh --bottle myosu     # ボトル名（既定は osu）
./install.sh --installer ./osu!install.exe
./install.sh --no-app           # .app バンドルの生成を省略
./install.sh --no-fonts         # フォント設定を省略
./install.sh -y                 # 確認せずに実行
```

## このプロジェクトの特徴

**CrossOver の GUI を一切経由しません。** ボトル作成・インストール・起動のすべてが
`cxbottle` と `wineloader` の直接呼び出しです。デッドロックする UI のコードパスには
そもそも入りません。

**CJK の表示が勝手に変わりません。** 新規ボトルの `windows/Fonts` は空で、字形は
すべて macOS 側から借りてきます。ところが Wine は `~/Library/Fonts` にあるフォントを
すべて登録するため、日本語が装飾用の書体に割り当てられたり、再起動のたびに別の
書体へ変わったりします。本スクリプトはフォントファイル内部のファミリー名を
`MS Gothic` / `MS UI Gothic` / `Meiryo` — Wine のフォールバック連鎖が実際に要求する
名前 — に書き換えたうえでボトルへ導入し、CrossOver が設定したリダイレクトを
削除します。

**ファイル関連付けがきちんと機能します。** macOS は開く対象のファイルを `argv` では
なく Apple Event で渡すため、シェルスクリプトのバンドルはそれを黙って無視します。
ここで生成するのは `on open` ハンドラを持つ AppleScript アプレットです。

## osu!lazer からの移行

lazer はすべてのファイルを内容ハッシュ名で保存するため、`files/` だけをコピーしても
意味がありません。`tools/lazer-migrate/` のスクリプトは `client.realm` を読んで
「ファイル名↔ハッシュ」の対応を復元し、実際の `Songs/` フォルダーを組み直し、
スコアを `scores.db` に変換します。

```sh
cd tools/lazer-migrate
npm install
node export-beatmaps.js --dry     # プレビュー
node export-beatmaps.js
node export-scores.js
```

両方のゲームを先に終了させてください。完了後、選曲画面で <kbd>F5</kbd> を押すと
再スキャンされます。

注意点：

- スコア変換が正確なのは **mania** です（どちらも 100 万点満点で、判定が 1 対 1 で
  対応します）。他のルールセットは近似になります。
- stable に対応する概念がない Mod は落ちます：`CL` `DC` `HO` `IN` `WU`
- リプレイファイルもコピーされますが、lazer のリプレイは stable では正しく
  再生されません。スコア一覧を埋めるためのものです。
- `scores.db` は上書き前に `scores.db.bak` として退避します。

## 既知の制限

- 入力遅延はネイティブの osu!lazer より大きくなります。競技的にプレイするなら
  lazer のほうが適しており、stable はスキンを楽しむ用途に向いています。
- マルチプレイは動作しますが、十分な検証はできていません。
- CrossOver 自体の GUI は 25.x でも不安定なことがあります。これは上流側の問題です。

## ライセンス

MIT。[LICENSE](LICENSE) を参照してください。

osu! は © ppy Pty Ltd、CrossOver は © CodeWeavers の著作物です。Noto フォントは
SIL Open Font License のもとで提供されており、インストール時にダウンロードする
だけで、本リポジトリでは再配布していません。

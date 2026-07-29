# osu!stable on macOS

[English](README.md) · [한국어](README_KO.md) · [中文](README_ZH.md) · **日本語**

CrossOver を使って Mac に **osu!stable** をインストールします。

日本語・韓国語・中国語の曲名が文字化けせずに表示され、`.osz` の譜面ファイルは
ダブルクリックでそのまま開けます。

macOS 26（Apple Silicon）と CrossOver 25.0.1 で動作を確認しています。

## 必要なもの

- macOS 11 以降
- **[CrossOver](https://www.codeweavers.com/crossover)** — 有償アプリ、14 日間の無料体験あり

## インストール

```sh
git clone https://github.com/tanso0126/osu-stable-macos
cd osu-stable-macos
./install.sh
```

20〜30 分ほどかかります。ほとんどダウンロードの時間なので、そのまま放っておいて
大丈夫です。

終わったら Launchpad か Spotlight から **osu!stable** を起動してください。

## オプション

ほとんどの場合、指定しなくて構いません。

```
./install.sh --lang ja      # 曲名の言語: ko, ja, zh, none のいずれか
                            # （既定では Mac の言語設定に従います）
./install.sh --no-fonts     # フォント設定を省略
./install.sh --no-app       # アプリのアイコンを作らない
./install.sh -y             # 確認せずにそのままインストール
```

途中で失敗しても、もう一度実行すれば続きから進みます。

## うまくいかないときは

**[docs/TROUBLESHOOTING_JA.md](docs/TROUBLESHOOTING_JA.md)** を見てください。

## 知っておくとよいこと

- Mac でそのまま動く osu!lazer と比べると、入力の遅延がわずかに大きくなります。
  本気でプレイするなら lazer のほうが向いており、stable は lazer では再現しきれない
  スキンを使いたいときの選択肢です。
- 設定ファイルを直接編集するときは、先に osu! を終了してください。ゲームは終了時に
  そのファイルを上書きします。

## ライセンス

MIT。[LICENSE](LICENSE) を参照してください。

osu! は © ppy Pty Ltd、CrossOver は © CodeWeavers の著作物であり、本プロジェクトは
どちらとも関係ありません。

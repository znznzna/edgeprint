# Edgeprint

[English](README.md) | **日本語**

オールドレンズやフィルムカメラで撮った写真に、EXIF に入らなかったレンズとフィルムの情報を書き込む
Lightroom Classic 用のプラグインです。

- **レンズを選んで、ボタンを 1 回押すだけ。** コマンドを組み立ててから実行する、2 段階の操作はありません
- **レンズ・カメラ・フィルム・スキャナーは別々のプリセット**で、書き込むときに組み合わせます。
  カメラ 10 台とフィルム 20 種類なら、プリセットは 200 個ではなく 30 個で済みます
- **F 値とシャッター速度は書き込むたびに入力**し、プリセットには保存しません
- **Lightroom が変更を自動で読み込みます。** 書き込む前に Lightroom のメタデータをファイルに保存し、
  exiftool で書き込んだあとに Lightroom に読み直させます
- **「前回と同じ内容で書き込む」メニュー**があるので、ロール 1 本分をショートカット 1 つで書き込めます
- LensTagger のプリセットを取り込めます（`Portra400` と `Portra 400` のような表記ゆれはまとめます）
- 表示は日本語と英語（Lightroom の言語に合わせるか、プラグインマネージャーで選べます）

<p>
  <img src="docs/images/dialog.png" width="480" alt="Edgeprint のダイアログ: レンズ、この 1 枚、フィルム">
  <img src="docs/images/lens-menu.png" width="360" alt="メーカーごとに区切られたレンズのプルダウン">
</p>

## 必要なもの

- Lightroom Classic 10 以降（16.0.1 / macOS で確認）
- [ExifTool](https://exiftool.org/) 12.60 以降（macOS なら `brew install exiftool`）。
  `/opt/homebrew/bin`・`/usr/local/bin`・`/opt/local/bin`・`/usr/bin` から自動で探します。
  プラグインマネージャーで実行ファイルを指定することもできます

## インストール

[最新のリリース](https://github.com/znznzna/edgeprint/releases/latest)から `edgeprint.lrplugin.zip` をダウンロードして展開します。
Lightroom Classic の「ファイル → プラグインマネージャー → 追加」で `edgeprint.lrplugin` フォルダを選びます。

リポジトリを clone して、`edgeprint/edgeprint.lrplugin` を選んでもかまいません。

```sh
git clone https://github.com/znznzna/edgeprint.git
```

更新するときは、`edgeprint.lrplugin` フォルダを新しい zip のものに置き換えて（clone した場合は `git pull` して）、プラグインマネージャーで「プラグインを再読み込み」を押します。
更新でファイルが増えて「Could not load toolkit script」と出たときは、Lightroom Classic を再起動してください（再読み込みでは新しいファイルを読み込みません）。
プリセットはプラグインのフォルダの外にあるので、更新しても消えません。

## 使い方

1. ライブラリで写真を選ぶ
2. 「ライブラリ → プラグインエクストラ → Edgeprint…」を開く
3. レンズを選ぶ（なければ「新規…」で追加）。必要なら F 値とシャッター速度を入力する
4. フィルム写真なら、「フィルム」の「設定…」でカメラ・フィルム・スキャナーを選ぶ。EI と現像はロールごとに入力する
5. 「N 枚に書き込む」を押す

<img src="docs/images/film.png" width="460" alt="フィルムの詳細: カメラ、フィルム、EI、現像、スキャナー">

「ライブラリ → プラグインエクストラ → Edgeprint: 前回と同じ内容で書き込む」は、ダイアログを開かずに、選んでいる写真へ前回と同じ内容を書き込みます。
macOS なら「システム設定 → キーボード → キーボードショートカット → アプリのショートカット」で、メニュー名をそのまま入力すればショートカットキーを割り当てられます。

### 書き込む内容

| 入力 | タグ |
|---|---|
| レンズ | `LensModel`・`XMP-aux:Lens`・`LensMake`・`LensSerialNumber`・`FocalLength`・`FocalLengthIn35mmFormat`・`MaxApertureValue`・`LensInfo` |
| この 1 枚 | `FNumber`・`ApertureValue`・`ExposureTime` |
| カメラ（フィルム） | `Make`・`Model` |
| フィルム | `ISO`・`ExposureIndex`（EI）・`UserComment` = `Film: …; EI: …; Developer: …; Scanner: …`（注） |
| Lightroom | キーワード `Film > <フィルム名>`（オフにできます） |

（注）`UserComment` は、フィルムを選んで書き込むたびに全体を作り直します。
そのため EI・現像・スキャナーを書くにはフィルムを選ぶ必要があり、空欄の項目は `UserComment` から消えます。

空欄の項目は書き込まないので、ファイルにある値がそのまま残ります。

例外は `LensMake` だけです。
Leica M10 などのボディは、電子接点のないレンズでも自分のメーカー名をここに入れます。
そのため、メーカーが空のレンズプリセットで書き込むと `LensMake` を消します。

ファイルはその場で書き換えるので、Finder のタグなどのファイル属性は残ります。
`_original` のバックアップは、プラグインマネージャーでオンにしない限り残しません。
途中で抜けるかもしれないドライブに書き込むなら、オンにしておくと安心です。
バックアップをオンにすると、exiftool は元のファイルを `<ファイル>_original` に名前を変えて残します。
そのため Finder のタグは、書き換えたファイルではなく、このバックアップ側に残ります。

書き込む前に Lightroom のメタデータを各ファイルへ保存させるので、まだファイルに保存していない変更（レーティングやキーワード）も、読み直したときに失われません。
30 秒たっても Lightroom が保存を終えないファイルは飛ばして、そのことを知らせます。少し待ってから、もう一度書き込んでください。

### プリセット

「ライブラリ → プラグインエクストラ → Edgeprint: プリセットを管理…」（Edgeprint のダイアログとプラグインマネージャーからも開けます）で、すべてのプリセットを表で編集できます。
種類ごとのタブに分かれていて、メーカー順に並びます。
セルをその場で直す・「削除」にチェックする・一番下の空の行に入力して追加する、をまとめて行い「保存」を押します。
名前の重複や、数字が入るべき欄の入力ミスがあれば、行番号つきで知らせて、入力を残したまま表を開き直します。

<img src="docs/images/presets.png" width="720" alt="プリセットの管理: レンズのプリセットを表で編集">

レンズ・カメラ・フィルム・スキャナーのプルダウンは、メーカーが全部同じでなければ、メーカーごとの見出しで区切られます（メーカーが空のものは「メーカーなし」にまとまります）。

プリセットは 1 つの JSON ファイルに保存されます。

- macOS: `~/Library/Application Support/Adobe/Lightroom/Edgeprint/presets.json`
- Windows: `%APPDATA%\Adobe\Lightroom\Edgeprint\presets.json`

プラグインマネージャーに、このフォルダを開くボタンがあります。
1 つ前の内容は `presets.json.bak` として残ります。

### LensTagger からの移行

「プラグインマネージャー → Edgeprint →『LensTagger から取り込む…』」（macOS）で、Lightroom の環境設定にある LensTagger のレンズとフィルムのプリセットを読み込みます。
「.ltpreset ファイルから取り込む…」なら、どの OS でも LensTagger から書き出したレンズのプリセットを取り込めます。

取り込むときは、次のように整理します。

- フィルムのプリセットはカメラとフィルムに分け、カメラのモデル名に入っていたフィルム名は取り除きます（`M6 / Kodak Portra400` → カメラ `Leica M6`、フィルム `Kodak Portra 400`）
- 大文字小文字・空白・記号だけが違う表記ゆれは、1 つにまとめます
- レンズのプリセットに保存されていた F 値とシャッター速度は捨てます

LensTagger で書き込み済みの写真は変更しません。

## 制限

- 各社の RAW（ARW・CR3・NEF など）は、RAW 本体に書き込み、それが成功して `.xmp` サイドカーがあれば、サイドカーにも書き込みます。動作を確認したのは Sony の ARW です。サイドカーの中で Lightroom が独自に書く `exif:LensMake` は、Lightroom が次にメタデータを保存したときに更新されます
- ズームレンズ: 焦点距離はレンズのプリセットに含まれます
- Windows: パス・引用符・`exiftool.exe` には対応していますが、動作は未確認です。報告を歓迎します
- ファイルの読み直しには、Lightroom の公式ドキュメントにない `saveMetadata` / `readMetadata` を使っています。
  使えない環境では、「メタデータ → メタデータをファイルから読み込む」を実行するよう案内します

## 開発

Lightroom がなくても動く部分（JSON・exiftool の引数づくり・プリセット・LensTagger の取り込み・exiftool の出力の解析）は Lua 5.1 だけで書いてあり、LuaJIT でテストします。

```sh
brew install luajit exiftool
.claude/verify.sh        # ユニットテスト
.claude/verify.sh full   # + 実際の exiftool を使う結合テスト
```

設計メモ: [docs/plans/design.md](docs/plans/design.md)（英語）

Edgeprint は独自に実装したもので、LensTagger のコードは含んでいません。

## ライセンス

MIT

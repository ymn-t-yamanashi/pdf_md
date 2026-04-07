# pdf_md

PDF を Markdown に変換する CLI です。ページ番号、`evidence_id`、段組み注記を保持し、図中文字は利用可能な場合に OCR で抽出します。

## Build

```bash
mix build_pdf_md
```

ビルド後はカレントディレクトリに `pdf_md` が生成されます。

## Install

```bash
mix install_pdf_md
```

既定では `~/.local/bin/pdf_md` にインストールします。別の場所に入れる場合は次を使います。

```bash
mix install_pdf_md /path/to/bin
```

## Usage

```bash
./pdf_md
./pdf_md fixtures/sample.pdf
```

引数なしならカレントディレクトリの `.pdf` を 1 ファイルずつ変換します。出力ファイル名は入力ファイル名の拡張子を `.md` に置き換えたものです。

## Requirements

- `pdftotext`
- `pdfimages` または `pdftoppm`
- `tesseract` があれば図中文字 OCR を実行
- `ollama` が動いていれば Markdown 整形を実行

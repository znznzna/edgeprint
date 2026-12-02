#!/bin/sh
# Edgeprint 検証契約
#   fast : 全ファイルのコンパイル + 単体テスト（Stop hook が機械的に強制する）
#   full : fast + 本物の exiftool を使う結合テスト（コミット前に実行する）
set -eu

MODE="${1:-fast}"
cd "$(dirname "$0")/.."

LUAJIT="${LUAJIT:-luajit}"
command -v "$LUAJIT" >/dev/null 2>&1 || LUAJIT=/opt/homebrew/bin/luajit

if [ "$MODE" = "full" ]; then
  echo "== unit + integration =="
  "$LUAJIT" tests/run.lua all
else
  echo "== unit =="
  "$LUAJIT" tests/run.lua unit
fi

echo "verify.sh $MODE: OK"

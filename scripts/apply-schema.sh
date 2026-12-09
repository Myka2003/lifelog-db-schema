#!/usr/bin/env bash
# 按序幂等执行 db/schema/*.sql（表结构）。用法: DATABASE_URL=... bash scripts/apply-schema.sh
# 顺序由文件名前缀决定（00_core_time < 00_media < 01_asset）。全部 IF NOT EXISTS / ON CONFLICT，可重跑。
set -euo pipefail
: "${DATABASE_URL:?DATABASE_URL 未设置；CI 里从 Secrets[PII constructed]，本地从 ~/.config/glance/neon.url 读}"
shopt -s nullglob
files=(db/schema/*.sql)
if [ ${#files[@]} -eq 0 ]; then echo "没有 db/schema/*.sql"; exit 1; fi
for f in "${files[@]}"; do
  echo "== apply $f"
  psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f "$f"
done
echo "schema apply done: ${#files[@]} file(s)"

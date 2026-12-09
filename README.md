# lifelog-db-schema

Lifelog 数据底座的 schema 与种子数据真源（Neon Postgres）。

## 边界

- **本仓库拥有数据模型**：`db/schema/`、`db/seed/`、`docs/`。
- **Glance 容器只是无状态消费者**（`/tmp/glance-repo` → `chenmingkai.com`）：不定义 schema、不存真源，只读 serving 视图渲染。
- 附件（二进制）不在本仓库：封面等存 Neon Object Storage `public_read` 桶 `lifelog-covers`，关系只落在 `core.asset`（见 `db/schema/01_asset.sql` 与数据模型文档第 2.1 节）。

## 结构

- `db/schema/00_media.sql` — 四层最小集（raw/core/media）
- `db/schema/01_asset.sql` — 附件层 `core.asset` + serving 视图（由 `cover_url` 回填）
- `db/seed/` — 种子导入（豆瓣影视/音乐/游戏/读书，幂等）
- `docs/2026-12-02-lifelog-data-model.md` — 四层结构与第 2.1 节附件规则

## 重建

空库按序执行 `db/schema/*.sql`，再按序执行 `db/seed/*.sql`。全部幂等（`IF NOT EXISTS` / `ON CONFLICT`），源端改了只追加不覆盖。

## 密钥

连接串、S3 密钥、Viewer Token 一律走本地 secret store / 环境变量，不进 git。

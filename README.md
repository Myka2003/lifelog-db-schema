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
- `db/queries/` — 第④层派生查询（只读 SELECT，如热力图日聚合 `media-heat-daily.sql` / `activity-heat-daily.sql`，喂通用组件契约）
- `docs/2026-12-02-lifelog-data-model.md` — 四层结构与第 2.1 节附件规则

## 重建

空库按序执行 `db/schema/*.sql`，再按序执行 `db/seed/*.sql`。全部幂等（`IF NOT EXISTS` / `ON CONFLICT`），源端改了只追加不覆盖。

## 密钥

连接串、S3 密钥、Viewer Token 一律走本地 secret store / 环境变量，不进 git。

## IaC 与部署（推 main 自动对齐）

- 桶结构由 `neon.ts` 声明（仅 `lifelog-covers: public_read`），`neon config plan` 是 dry-run，
  `neon deploy` 是 apply。本地已 `neon link`（`.neon` 不进 git）。
- 表结构由 `db/schema/*.sql` 按序幂等执行（`bash scripts/apply-schema.sh`）。
- `.github/workflows/deploy.yml`：推 `main` 且改到 `neon.ts`/`db/schema/**` 时触发
  （先桶后表）。需在 GitHub Secrets 配置 `NEON_API_KEY` 与 `DATABASE_URL`；
  封面二进制不在流水线内（单独同步到桶）。


## 设计标准

- Glance UI 设计标准（字号/颜色/间距/组件）：`docs/2026-12-09-glance-ui-design-standard.md`
  —— 本仓库只拥有数据模型；该文档约束所有消费方（含 Glance 容器、未来 Evidence/Next.js）的展示层。

# lifelog-db-schema

Lifelog 数据底座的 schema 与种子数据真源（Neon Postgres）。

**第一原则：[Raw First](docs/raw-first.md)**。先保存可验证、可重放的来源原件，再处理。Raw 不限于 SQL，任何下游用途都不能替代原件。

## 边界

- **本仓库拥有数据模型**：`db/schema/`、`db/seed/`、`docs/`。
- **[Glance 站点](https://github.com/Myka2003/glance) 只是无状态消费者**：通过 [lifelog-query](https://github.com/Myka2003/lifelog-query) 执行只读查询，不定义 schema、不存真源。现有查询包含 serving 视图和部分底表，不要求 Grafana。
- 附件（二进制）不在本仓库：封面等存 Neon Object Storage `public_read` 桶 `lifelog-covers`，关系只落在 `core.asset`（见 `db/schema/01_asset.sql` 与数据模型文档第 2.1 节）。

## 结构

- `db/schema/00_media.sql` — 四层最小集（raw/core/media）
- `db/schema/01_asset.sql` — 附件层 `core.asset` + serving 视图（由 `cover_url` 回填）
- `db/schema/02_ranking.sql` — 豆列排行与展示顺序，不把位次混入评分
- `db/roles/glance-public.sql` — 一次性初始化公开查询端只读角色，**不在自动部署流程内**；需先验证访问范围、授权和现有角色
- `db/serving/public-health.sql` — 健康体育的 7 个公开图表视图。依赖已存在的活动、轨迹、睡眠数据及受限角色，单独在隔离分支验收后应用。按日、周或相对分钟展示，无地点名、绝对坐标、设备、会话标识或原始 JSON。抽稀轨迹仍可能因形状被识别。授权仅限视图，不能给公开端底表权限。
- `scripts/export-public-covers.mjs` — 只读导出已关联的公开封面；用隔离目录生成原键、发布文件、同源映射和逐文件 SHA-256
- `db/seed/` — 种子导入（豆瓣影视/音乐/游戏/读书，幂等）
- `db/queries/` — 第④层派生查询（只读 SELECT，如热力图日聚合 `media-heat-daily.sql` / `activity-heat-daily.sql`，喂通用组件契约）
- `docs/2026-12-02-lifelog-data-model.md` — 四层结构与第 2.1 节附件规则

## 重建

先在隔离分支核对角色和权限，再按序验证 `db/schema/*.sql` 与 `db/seed/*.sql`。`01_asset.sql` 的回填依赖已有的 Neon 封面地址，空库先建表再导入种子并不会自动补齐封面对象和关系。

**不要把 Git 仓库当作整库备份。** 排行表结构不包含实际排行数据，已跟踪的迁移还未覆盖全部活动和轨迹结构。恢复前应另核 `core.ranking`、`activity.session`、`geo.day_points`、`geo.track_points`、附件对象和只读授权，并用实际查询验收。

## 公开封面发布

在能加载 `@neondatabase/serverless` 的 Node 环境运行 `READER_FILE=<受限只读连接文件> node scripts/export-public-covers.mjs <仓库外的新私有目录>`。输出 `assets/` 保留原键，`release/` 使用实际格式扩展名，两者为硬链接，不要原地改写。切换前在输出目录运行：

```sh
sha256sum -c index.sha256 &&
  (cd assets && sha256sum -c ../SHA256SUMS) &&
  (cd release && sha256sum -c ../release.sha256)
```

仅把 `release/` 下已验收的文件提供给站点，`assets.json` 交给查询服务。保留上一版和原桶；这不是整桶备份。

## 密钥

连接串、S3 密钥和查询令牌一律走本地密钥管理器或环境变量，不进 Git。站点不持有数据库写权限。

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

# Engineering / GitHub

> 2026-12-30 起，日历使用 [profile.v2](2026-12-30-profile-and-signals.md)；owned.v1 是兼容的历史口径，也是目录刷新依赖。以下内容不代表新版日历的仓库范围。

## owned.v1

公开的是**入选个人仓库的每日活动量**，不是全账号 GitHub contributions、工时或生产力。全账号日历不能可靠排除组织，按仓库拆分的贡献接口也不保证包含私有活动。源端只读经核定的个人非 fork 仓库，工作、用途混合、归属不确定、未审核的新仓均不自动纳入。上线后公开日总量可与公众已知活动比较推测私有活动，不能保证匿名。

- 计入：每个入选仓的建仓时间一次、当前默认分支可达的本人提交（作者时间）、本人创建的 Issue/PR、本人提交的 PR Review；按上海自然日，按仓库、活动类型和事件 ID 去重。不同仓同一提交分别计。评审不含待提交项；删除、换默认分支、历史修订可使当前值减少。历史年中最长连续活跃只在年内计算。只到最后成功抓取日，未来及采集失败不补零。
- 私有：GitHub 不变节点 ID 是键，不用名称。外部同步器送入的是精简事件信封，不是 GitHub 全量原文；每个仓的不同版本以内容哈希存入 raw.external_event，保留 ID、类型和源端时间，不拉标题/代码/消息。engineering.contribution_day 按版本保留稀疏事实。repository 指针和 account 水位只在整批成功时切换；相同内容不重复写入。project 与 repository 多对多，项目不要求有仓，不从仓名推测，也不自动公开。新来源应使用独立身份、授权范围和版本。
- 公开：serving.engineering_github_heat(d,w,wd,n,s0,lb) 仅日期、周、周内索引和总数；s0=n，lb 为空，周以周一起算、每年预留54周。serving.engineering_github_years(y,total,active,longest,through) 仅据日值推导。无仓库、账号、活动类型或可见性字段。预载仅约一年数百行、一个年度行，不按事件 JOIN 传出底表；站点浏览不触发 GitHub 或额外 Neon 读取。

## 首次部署（owner，直连 TLS，先在隔离分支）

1. 前置 00_media.sql、serving 和既有受限读角色。按顺序用 psql -X -v ON_ERROR_STOP=1 -f 执行 db/schema/03_engineering.sql、db/serving/public-engineering.sql。仅在空工程域的测试分支执行 db/tests/engineering.sql（事务回滚，含闰日、跨年、重放、失败、修正与撤权）。主库只执行已验证的新增文件；不因工程变更触发旧对象桶工作流。
2. 分别执行 db/roles/engineering-ingest.sql（从受限 stdin 读单行64位随机十六进制密码）和 db/roles/engineering-scope.sql（stdin 单行 JSON，ID 和本地白名单一致）。专用写账号只有同步函数权限；不要把 owner URI 交给任务。检查 reader 不可读 raw/engineering，writer 不可直读或改表。
3. 首次全量写入后核对仓库范围、时间、重复、私仓纳入、排除项和汇总。默认 public_days=false。仅在获授权后 owner 按 source 和 account_id 精确启用 public_days，并校验两个视图。新仓需手工审定、修改数据库登记和同步清单。撤权先设 approved=false 并刷新公开快照和站点缓存；紧急下架同时关闭边缘路由。不得盲目覆盖或删除原件。
4. 新 query 先于站点发布。站点只使用命名查询，SQL 样例见 db/queries/engineering-github-*.sql。失败先回退站点、路由和 query，再撤回新增授权；保留历史和原有服务。

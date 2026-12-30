# Life Log 数据模型：四层结构与观测建模

> [Raw First](raw-first.md) 优先。下文的 raw 表只是可能的存储或索引方式，不要求原件入 SQL；是否保存原件以回读校验和可重放性为准。

> 归档日期：2026-12-02
> 来源：外部方案（第二轮）＋ 与本地真实数据的核对结论
> 状态：**已落地（2026-12-09 核对）**。四层最小集 + `core.metric/observation` 已建表并导入；附件层见第 2.1 节。
> 相关文档：`2026-12-02-glance-tty-and-widget-protocol.md`

## 一、这一轮解决的核心问题

前两版方案只有「身份」和「事件」两类结构。体检、油量、里程、住址、学历这五类数据用那两类放不进去，于是出现两种糟糕的应对：

- 塞进**用户资料表**的几十个字段 → 第一次搬家，历史就被覆盖
- 塞进**通用 EAV 表** → 无法约束、无法跨年比较、无法判断异常

这一轮的答案是：**正式建模两个新类型 —— 观测（observation）和状态区间（context_interval）。**

## 二、四类数据的判定口诀

| 你在记什么 | 该用什么 | 口诀 |
|---|---|---|
| 一个东西、一个作品 | `core.entity` | 会被反复引用、有稳定名字 |
| 某个时刻的一个数值 | `core.observation` | 有值、有单位、有时刻 |
| 一段时间内的状态 | `core.context_interval` | 会变，且你需要知道「当时是什么」 |
| 一次行为 | 各域事件表 | 有起止，通常还要写明细 |

**「现在是什么」用字段；「曾经是什么、什么时候变的」用区间。**

学历可以存成当前值，但「2014-09 到 2018-06 在 X 大学读 Y 专业」必须是区间。住址、职业、电话号码同理 —— 只存一个字段，第一次变更就丢历史。

## 三、四层结构

> 注：下图为目标形态；当前代码已落地 ①②③ 与派生视图（② 中含 `core.asset`，见 2.1 节），`core.context_interval` 与 `health.*` 仍未建（无数据不占位）。

```
① 原始层    raw.external_event · ingest.file
            进来的先原样落地，不改写、不急解释

② 中枢      core.entity     身份
            core.metric     指标注册表
            core.observation 观测（主体 + 指标 + 时刻 + 值 + 单位）
            core.context_interval  状态区间

③ 域事件    diet.meal · activity.session · vehicle.fill · media.consume
            一行一次行为

④ 派生层    day_timeline · day_metrics · media_daily · vehicle_stats
            只读，可整层重建
```

**新增数据源通常只动第 ①、③ 层；只有出现一种全新的「量」，才需要动第 ② 层。**

### 2.1 附件层（`core.asset`）—— 二进制不进身份表

四层解决的是「事实怎么存」，附件解决的是「文件存在哪」：封面这类二进制**不是作品的身份属性**，直塞 `core.entity.cover_url` 会让换存储后端时动身份表，违背「数据是真源、展示可替换」。

落位：在 ② 中枢下单开 `core.asset`（附件关系表，与 `media.consume` 同为关系表思路）：

| 字段 | 含义 |
|---|---|
| `entity_id` + `role` | 附件归属与角色（`cover`，以后可加 `poster/backdrop`）；PK=(entity_id, role) |
| `storage` | `neon` / `local` / `external`，换后端只改这一列 |
| `bucket` + `object_key` | 桶内定位（如 `film/27045860.jpg`）；`storage=external` 时改填 `external_url` |
| `content_hash` / `mime` | 内容指纹与类型，供去重与校验（回填时按现状可空，后续抓取管线补齐） |

```sql
create table core.asset (
  entity_id    text not null references core.entity(id) on delete cascade,
  role         text not null default 'cover',
  storage      text not null default 'neon',
  bucket       text,
  object_key   text,
  external_url text,
  content_hash text,
  mime         text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  primary key (entity_id, role)
);
```

边界（与无状态消费者划分）：

- **本仓库**拥有 `core.asset` 定义与回填逻辑（`db/schema/01_asset.sql`，幂等可重跑）；`raw.external_event.payload` 里永远保留源站原始 URL 作原件。
- **serving 视图**（`serving.work_cover`）把 `object_key` 拼成公开 URL，是可整层 DROP 重建的派生层；`core.entity.cover_url` 仅作过渡便利字段，不再是真源。
- **Glance 容器**（`chenmingkai.com`）只是消费者：SQL 读视图的 `cover_url` 渲染 `<img>`，不定义 schema、不存图片。换 Evidence/Next.js 时 `core.asset` 一行不动。
- Neon 分支语义天然对齐：分支 copy-on-write 时桶对象与 `asset` 行同分支自洽，删分支即删该分支附件视图。


## 四、关于「不是又回到 EAV 了吗」的自我回答

这个质疑必须正面回答，因为前两轮我自己反对过通用表。

**区别在于对象不同：**

- **EAV 反模式**：把「实体的各种属性」塞进 `(key, value)`。土豆的热量、电影的评价、车的位置共处一表，无法约束、无法索引、查询要类型断言。
- **观测表**：它的结构本身就是统一的 —— 主体 + 指标 + 时刻 + 值 + 单位 + 来源。这不是伪装的万能表，而是**一个已经定型的事实类型**。体重、HbA1c、里程、油价都在这个形状里，没有任何一个是硬塞的。

判据：如果加一个字段会让某类数据行的这一列永远为 NULL，那就是硬塞；观测表的五个字段对所有指标都成立，所以不是。

## 五、新核心表

```sql
create table core.metric (
  id     text primary key,   -- 'body.weight' / 'lab.hba1c' / 'vehicle.odometer'
  domain text not null,      -- body / lab / vehicle / media
  unit   text not null,      -- kg / % / mmol/L / km
  note   text
);

create table core.observation (
  id          bigint generated always as identity primary key,
  subject_id  text not null references core.entity(id),   -- person:me / asset:car-1
  metric_id   text not null references core.metric(id),
  observed_at timestamptz not null,
  period      tstzrange,                                 -- 区间型指标
  value       numeric not null,
  unit        text not null,
  source      text not null,
  report_id   uuid references health.report(id),          -- 体检项挂报告
  ref_low     numeric,
  ref_high    numeric,
  quality     text,                                      -- measured / self_reported / device_estimated
  unique (subject_id, metric_id, observed_at, source)     -- 同步幂等
);
```

三条硬性规则：

1. **指标必须先注册。** 血红蛋白用 `g/L`、血糖用 `mmol/L`，都要在 `metric` 里固定。否则「一个数值」无法跨年比较，也无法判断异常。
2. **参考区间随报告保存，不挂在指标上。** 同一项检查，三年前的正常值和现在不同。挂到 `metric` 上就会改写历史。所以 `ref_low` / `ref_high` 在观测行上，是快照。
3. **文本结论不进观测表。** 「肝胆胰脾未见异常」不是数值，记在 `health.report` 的结论字段。这是通用表的边界。

## 六、四块新内容的落位与陷阱

| 内容 | 放哪 | 关键陷阱 |
|---|---|---|
| **个人资料**（学校、专业、住址、职业） | `core.entity` 记学校/单位（`class='org'`、`'place'`），`context_interval` 记时间段 | 不要做成一张「用户资料表」的几十个字段，那张表一改，历史就没了 |
| **体检** | `health.report`（报告本体 + 原件）+ `core.observation`（各项指标）+ 报告内文本结论 | 参考区间属于报告，不属于指标 |
| **车** | `core.entity`（`class='asset'`）+ `vehicle.fill`（加油事件）+ `core.observation`（里程、油量、位置） | 「现在在哪」是带时间的位置观测，不是车的字段；里程是累计计数器，不是增量 |
| **媒体**（Kodi / B站 / 网易云） | `raw.external_event`（全量先落原始层）+ `media.consume`（超阈值行为）+ 日聚合 | 3 秒划过的记录不算一次观看，否则统计被噪声淹没 |

### 车的三个数必须分开

- **加油是一次事件**：`vehicle.fill(vehicle_id, filled_at, liters, amount, odometer_km)`。里程是**当时的快照**。
- **里程是累计读数**，不是增量。区间里程用两次读数相减。所以 `odometer_km` 不能做唯一键，还要处理换表/清零后的负差值。
- **油量不必手填**，由加油记录和油耗推算。手填「还剩半箱」既不准确也无法核对。
- **「现在在哪」是位置观测**：`subject_id='asset:car-1'`，`metric_id='vehicle.position'`，带时间。设成 `current_location` 字段就答不了「昨天下午车在哪」。
- **油耗用满箱法**：下一次加满补进去的量，就是上一段跑掉的油。

```
128,430 km 加满 45 L
128,910 km 加满 42 L   → 第 1 段 480 km / 42 L = 8.75 L/100km
129,402 km 加满 48 L
```

## 七、未来数据的落地判定（五问）

1. 有稳定身份、会被反复引用吗？→ `core.entity`
2. 是「某时刻的一个数值」吗？→ `core.observation`（先注册 metric）
3. 是有起止、且需要知道「当时是什么状态」吗？→ `core.context_interval`
4. 是一次行为吗？→ 域事件表 + 明细表
5. 是别人系统提供的原始数据、语义还不确定吗？→ 先进 `raw`，不要急着建核心表

## 八、四条同步工程规则（比选表更容易出错）

| 问题 | 必须有 |
|---|---|
| 同一条记录被同步两遍 | `unique (source, external_id)` 或观测表的唯一键 |
| 源端删了或改了记录 | `deleted_at` + `content_hash`，并规定补录窗口。否则源端删掉的一条播放记录会在库里永远存在 |
| 时区混乱 | 全部 `timestamptz`；`local_date` 在导入时冻结，不重算 |
| 噪声被当成信号 | 明确阈值。例如播放记录要求 `watched_s >= 30` 才写核心库，其余留 raw |

**每条新数据源上线，除建表外必须附一份「落地契约」**：字段映射表、幂等键、阈值、以及三条验收查询（行数一致 / 孤儿引用为 0 / 重复为 0）。建完表不等于接好。

## 九、必须提前决定的分级

**体检报告、身份证、住址、病历，和观影记录不该同一套权限。**

建议把最敏感的放进独立 schema 或独立库（`health_private` + 行级安全），只允许应用角色访问；`media`、`activity` 可放宽。

**这个问题不提前定，以后收紧极难**，因为表之间已通过外键连在一起。

这也直接连回 `2026-12-02-glance-tty-and-widget-protocol.md` 里那条结论：Glance 目前整站公开、配置在公开仓库、content 接口匿名 200。敏感数据在决定进 Glance 之前，必须先解决这个问题。

## 十、建议顺序（每步可验收）

1. **扩 `core.entity` 的 class**，加入 `core.metric`、`core.observation`、`health.report`，先只导入一份体检报告
2. **把 `context_interval` 泛化**，录入学校、住址两条区间，跑一次「2016 年我在哪」的查询
3. **加 `vehicle.fill`**，录 3 次加油，算出一段油耗并与小票核对
4. **最后才接媒体流**，先只存 raw，挑 1 天人工核对，确认阈值后才写 `media.consume`

第 2 步的 as-of 查询是这套结构里最能验证「区间建模对不对」的一条：

```sql
-- 2016 年我在哪
select dimension, value, period
from core.context_interval
where dimension = 'residence'
  and period @> timestamptz '2016-06-01 00:00+08'
order by lower(period) desc
limit 1;
```

---

## 附：与本地真实数据的对照（本次核对）

这些是本地已有的文件，可用于后续验证模型是否够用：

| 文件 | 内容 | 对模型的检验点 |
|---|---|---|
| `diet-daily-summary.csv` | 16 天日汇总 | 有 11 天无明细 → 需要「外部汇总作为既成事实」的落位 |
| `diet-items-detail.csv` | 196 行事件日志 | 只有 5 天有数字宏量；`line` 有 37 组重复；`item_ref` 5 种前缀 |
| `diet-unlogged-1125-1202.csv` | 待审队列 | `ledger_state` 全为「未落账」，含口径冲突 |
| `douban-film-2026-full.csv` | 78 部观影 + 评分 + 短评 | 天然映射到 `core.entity(class='work')` + `media.review`；`subject_id` 是现成的 `external_id` |

**未决问题（上一轮提出、仍未回答）：**

1. `diet-daily-summary.csv` 里那 11 天只有汇总没有明细的数据，可信吗？（决定它是「既成事实」还是「应丢弃」）
2. `obj:` 前缀（`food-goose`、`drink-chagee-…`）引用的物体卡在哪？没有它，`item_catalog` 只有 key 没有营养值。

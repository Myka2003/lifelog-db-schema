# Glance UI 设计标准（本站落地规范）

> 2026-12-30 修订：[档案布局与原语](superpowers/specs/2026-12-30-archive-design.md) 优先于下文历史页面与宽度约定。领域统一 1200px 主区，1440px 记录库，正文 760px；总览 / 精选 / 预览纵向分节。旧卡片参数仅用于旧模板，不约束新集合。

> 依据：上游源码实测（`internal/glance/static/css/{main,site,widgets,utils}.css`）
> + 本站线上 `bundle.css` 变量核对（2026-12-09）。
> 适用范围：`chenmingkai.com` 全部页面（Home / 文娱 / 健康体育）。
> 原则：**只用原生类与原生变量，不发明新字号、不硬编码颜色、不裸写尺寸。**
> 违反本规范的 PR 视为风格错误，合并前必须改回原生写法。

---

## 一、根与字号阶梯（唯一合法字号来源）

根字号 `html { font-size: 10px }`，即 **1rem = 10px**。字号只能取下面 7 档，
通过 `.size-h*` / `.size-base` 类使用，禁止在自定义 CSS 里写任意 `rem/px` 字号。

| 类 | 变量 | 实际 px | 规范用途 |
|---|---|---|---|
| `.size-h1` | `--font-size-h1: 1.7rem` | 17px | 仅时钟大数字、月份标题 |
| `.size-h2` | `--font-size-h2: 1.6rem` | 16px | 头部大数字（均分、温度） |
| `.size-h3` | `--font-size-h3: 1.5rem` | 15px | **条目标题默认**（monitor/RSS 同级） |
| `.size-h4` | `--font-size-h4: 1.4rem` | 14px | 卡头、数字统计块 |
| `.size-base` | `--font-size-base: 1.3rem` | 13px | 正文（与 body 默认一致） |
| `.size-h5` | `--font-size-h5: 1.2rem` | 12px | 短评、次级正文 |
| `.size-h6` | `--font-size-h6: 1.1rem` | 11px | **元信息最小档**（副行、图例、计数标签） |

正文基线：`body { font-size: 1.3rem; line-height: 1.6; font-family: 'JetBrains Mono', monospace }`。

**禁止清单**（本站已踩过的坑，禁止再犯）：
- `font-size: 0.8rem`（8px）/ `0.85rem`（8.5px）—— 比最小档 `h6=11px` 还小，
  这是“字小、不成画风”的直接原因。自定义组件一律用上表映射，选不到就用 `h6`。
- 在模板里写内联 `style="font-size:…"` 绕过阶梯。

## 二、颜色（只用语义变量）

| 语义 | 变量 | 用法 |
|---|---|---|
| 最高对比标题 | `var(--color-text-highlight)` / `.color-highlight` | 条目标题、大数字 |
| 正文 | `var(--color-text-paragraph)` / `.color-paragraph` | 短评、说明文字 |
| 基准正文 | `var(--color-text-base)` / `.color-base`（body 默认） | 一般文字 |
| 弱化元信息 | `var(--color-text-subdue)` / `.color-subdue` | 副行、计数、图例 |
| 主色/正向 | `var(--color-primary)` / `.color-primary`（`--color-positive` 指向它） | 星星亮档、链接高亮 |
| 负向 | `var(--color-negative)` / `.color-negative` | 错误、未达标 |
| 分隔线 | `var(--color-separator)` | 列表分隔、边框 |
| 卡片面 | `var(--color-widget-background)` + `var(--color-widget-content-border)` | 卡片底色与边框 |
| 页面底 | `var(--color-background)` | 全局背景 |

禁止：硬编码 hex/rgb 作为常规文字/边框色（业务数据色如热力图 palette 除外，
必须集中注释说明来源）；禁止用 `opacity` 代替语义灰阶（星星暗档用 `text-subdue`）。

## 三、间距与容器（只用原生变量，禁止裸 px 凑数）

| 场景 | 原生变量 | 值（桌面） |
|---|---|---|
| widget 间距 | `--widget-gap` | 23px（移动 15px） |
| 卡片内边距 | `--widget-content-padding` = 15px × 17px | 移动：10px × 10px |
| 卡头下边距 | `.widget-header { margin-bottom: 0.9rem }` | 9px |
| 列表条目间隔 | `.list` 默认 `2×--list-half-gap`；带分隔 `.list-with-separator` 为半距 + 1px 顶线 | 见 utils.css |
| 圆角 | `--border-radius` | 5px（封面/格子可另用 2px/6px 并注释） |
| 页面最大宽 | `.content-bounds 1600px` / `wide 1920px` / `slim 1100px` | 页面级 `width:` 决定 |

自定义尺寸（封面框、格子）必须写清推导依据（见第五节），且与字号阶梯无关时
优先用 `em/rem` 相对值或容器变量，不写一次性 px 魔法数。

## 四、组件规范（条目长相以原生 monitor/RSS 为准）

### 4.1 作品条目（文娱四卡共用，禁止每卡自创版式）

```
[封面]  中文名                     (.size-h3 .color-highlight, 单行截断)
        Original Title • 2019 • 创作者 • 平台   (.list-horizontal-text .size-h6 .color-subdue)
        短评（单行截断）          ★★★★☆          (.size-h5 + 星组件)
```

- 标题必须 `size-h3`；副行必须 `list-horizontal-text + size-h6`，空项不渲染
  （分隔符 `•` 由原生 `::after` 生成，模板不要手写 `·` 拼接）。
- 评价行与副行**行高恒定**（`min-height` 占位），有无值都不塌陷——
  这是本规范对“高度参差”的唯一合法解法，不靠条件渲染增减行。
- 截断只用 `.text-truncate`（单行）/ `.text-truncate-2-lines`，不要自写 ellipsis。

### 4.2 数字统计块（头部/底部）

大数字 `size-h2` 或 `size-h4` + `.color-highlight`，标签 `size-h6` + `.color-subdue`，
参照 DNS Stats / Weather 的「数字在上、标签在下」两行结构；禁止把数字和单位
挤在同一自定义小字号里。

#### 4.2.1 可组合摘要（档案版）

统计不塞进热力图，也不把领域首页做成 KPI 方阵。独立的 Metric 数字支持一项或多项、单位和下钻；Distribution 为同一分母给出分段条或环、完整图例、精确计数与占比；Ranking 为有序行，允许日期、文本或数值，不把相对第一名的长度当成份额。以 5:7 对齐精选，窄屏纵排；计数等宽数字、标签用原生字号，颜色引用双主题系列。键盘与触控都能使用图例，不能只靠颜色、悬停或动画。

数据口径见 [档案摘要对账](../db/queries/archive-insights.sql)。每次随既有公开快照生成，不基于首屏、前五名或当前日历年。点击带筛选的数字或类别直接进入同口径记录库；记录库不重复展示总览。空态、0 和缺失不同；显示百分数独立四舍五入，图形按原始分数绘制。

#### 4.2.2 库内导航与分析

概览只预览少量列表。列表目录和作品库是平级入口；目录 → 一个列表 → 作品详情。列表标题与前五封面属于一个链接，按列表身份而不是标题合并。目录可搜索标题或成员、按规模排序；单列表默认按原排名，分类、搜索、重置不应意外退出列表。详情、目录状态和返回位置可恢复。只使用已公开且有可见成员的列表，不把预览三项当作全集。

时间线、月历和统计只在进入记录库后按需装载。Sparkline / Comparison / Progress / Histogram / Treemap / Timeline / Calendar 接受独立等长列，容器适配，图形必须有文字等价项。时间轴按记录当地日，不把同日不同场次合并成一条。统计以可见记录为限：文娱每次经历、运动每场、工程每个有日期的公开仓库；不以作品数、工时、私仓活动或代码量替代。进度表达已知覆盖率，绝不假造目标。没有分母时不推算增长百分比。见 [对账 SQL](../db/queries/archive-library.sql)。

### 4.3 星星

- 5 颗固定，**几分亮几颗**（`ge` 逐颗判断）；亮=`color-positive`，暗=`text-subdue`。
- 星字号走 `.lifelog-work-stars` 唯一定义（关联标题行高），头部均分旁的角标星
  用 `0.62em` 相对单位，禁止另写裸字号。
- 模板禁止用不存在的函数拼星（Glance 模板函数见 `widget-custom-api.go` FuncMap：
  `slice/le` 不存在，比较用 `ge/gt/lt/eq/ne`，算术 `add/sub/mul/div/mod` 均为**二元**）。

### 4.4 热力图

- 骨架与体育页同源（`glance-heatmap` 通用模板）：`preserveAspectRatio="xMidYMin meet"`
  等比方格、不拉伸变形；月份 `1月…12月`、星期 `一/三/五` 中文短标签。
- 悬停双通道：Glance popover（`data-popover-type/text`）为主、原生 `<title>` 兜底；
  多行浮层走 `.lifelog-heat-wrap` + popover `:has()` 规则，禁止在 SVG 内嵌 div 载体
  （曾导致整图不可见）。
- 颜色：单系列用绿色阶梯；多系列用模板 8 色轮转（列序即色序），领域页只保留年份、日格、轴标签与单日提示。
  统计、口径说明与分类图不得附着在日历里；窄屏保持最近日期可见。

### 4.5 容器与页面

- 页面用 `pages[].name` 分域（Home / 文娱 / 健康体育），`width: wide` 只给整屏热力页；
  新大块（域）= 新页面，不在旧页继续堆卡。
- Glance 是**无状态消费者**：展示层只读 serving 视图/聚合查询，不定义 schema；
  字段/视图变更先改数据底座仓库（`lifelog-db-schema`），再改这里的模板/样式。

## 五、本站自定义 CSS 的合规写法

`config/assets/app.css` 是唯一允许放自定义样式的地方，且每条规则必须能回答
“对应哪一条原生变量/组件”。 currently 合规的自定义仅限三类：

1. PWA 外壳（去选择/去滚动条）：不碰字号与配色，合规。
2. 作品行结构（`.lifelog-work-*`）：布局尺寸可用 `px/em`（封面框、行高），
   **字号与颜色必须回退到第一节/第二节的原生变量与类**；
   任何 `font-size: 0.x rem` 小于 `h6` 的写法视为违规，合并前改掉。
3. 热力图浮层与格子（`.lifelog-heat-*` / `.lifelog-pop-*`）：沿用仓库 `heatmap.css`，
   业务色集中在模板 palette 一处注释。

新增自定义样式时先自问：能不能用已有原生类（`size-*` / `color-*` / `list-*` /
`flex/gap-*/text-truncate`）拼出来？能拼就不要新写；必须新写时，注释标明
“对应原生变量 X / 组件 Y”。

## 六、验收清单（每次改 UI 后逐项核）

- [ ] 字号：全文只有 `size-h1…h6/base` + body 默认，无裸 `0.x rem` 小于 11px
- [ ] 颜色：只有语义变量/类，无硬编码 hex（palette 除外且已注释）
- [ ] 条目：标题 `h3`、副行 `size-h6` 分隔列表、评价行恒高占位
- [ ] 星星：5 颗按 `ge` 点亮，无 `slice/le` 等不存在的模板函数
- [ ] 热力：中文标签、等比方格、悬停双通道、无 SVG 内 div
- [ ] 页面：新域走新 `pages[]`，不堆旧页；模板只读派生视图
- [ ] 线上实测：目标页内容接口 20 条/格数正常、0 widget-error、封面/星星可见

## 七、与上游的关系

- 主题色（`--bgh/--bgs/--bgl/--cm`）仍由 Glance `theme:` 决定，本规范不另起炉灶；
  本站当前未设 `theme` 段（用上游默认深色），如需换肤只改 `glance.yml: theme`，
  不改本文的类/变量用法。
- 上游升级时先看 `main.css` 变量表是否变化，再回改本文第二节数值；
  类名（`size-*`/`color-*`/`list-*`）以 `utils.css` 为准。

### 4.6 列表预览与海报墙的宽度三档（2026-12-10 定，对应 Glance 原生列宽）

Glance 原生只有页面宽三档（`slim 1100 / default 1600 / wide 1920`）与列宽两档
（`small` 定宽 300px、`full` 剩余宽），需要整宽时放 `head-widgets`（不进列，占页面整宽，如 Home 的 Grid Hero）；列表保持 `small` 列，不把热力图压进半宽。

| 档 | 落点 | 海报尺寸 | 用途 |
|---|---|---|---|
| 预览 | `small` 列（300px） | 70px（Letterboxd `-p70`）叠放拼条 | 列表入口：标题+条数，点开去墙 |
| 强调 | `full` 列内限宽卡 | 150px（`-p150`） | 精选列表强调区（需要时加） |
| 墙 | `full` 列网格 | 约 118px+ 自适应多列 | 展开后的全部条目（默认最新 36） |

- 列表预览与海报墙**分两处**：预览在 `small` 列、墙在 `full` 列的 `group` 标签下；
  不再把列表条塞进墙的同一个 tab 里（Group 子组件标题会被强制隐藏，层级表达不清）。
- 拼条封面始终只取前 5 张（`lt/c0..c4/ln/la/lu`），见数据仓
  `db/queries/list-strip.sql`；模板见独立仓 `glance-list-strip`。列表 widget 一律 `frameless: true`（boardless，原生）。
- 描边用细白内描边（`inset 0 0 0 1px var(--color-widget-background-highlight)`），
  阴影只保留叠放右投影一层，禁止粗灰 `border` + 重双层阴影。

### 4.7 尺寸体系（2026-12-10 补：容器宽决定一切，海报按宽缩放）

尺寸不是视口魔法数，是 widget 容器宽的函数。上游 `.widget-content` 是
`container-type: inline-size; container-name: widget` 的容器，`@container widget`
在其后代生效；自定义容器（如 list-strip）必须挂在祖先节点上，元素不能查自己。

| 容器宽（widget 内容区） | 海报宽 | 圆角 | 落点 |
|---|---|---|---|
| >1100px | 约 150px（8 列上限） | 5px | 海报墙桌面（Letterboxd `-p150` 标准宽） |
| 651~1100px | 约 118px | 4px | 海报墙中档（列数浮动） |
| ≤650px | 两列约 168px | 5px | 海报墙手机档（原生 cards-grid ≤650 同为 2 列） |
| small 列（300px，内容 266px） | 列表小图 74px 叠放 / Review 封面 54×81 | 小图 2~3px 流体 | 列表条、Review 行 |
| >420px（手机全宽列） | 列表海报 98px | 流体 | 列表条手机档 |

- 圆角按海报宽缩放：大图 5px、小图 2~3px，写 `clamp(2px, Ncqw, 上限)` 流体值，
  禁止一套弧度从全宽通吃到 small（小图上会变成球，宽图上又方）。Letterboxd 的
  `--poster-border-radius-clamped` 就是这个思路：比例 × 宽度、上下限钳制。
- 字号全档不变（h6 海报文、h3 Review 标题、h2 头部数字）；≤550px 根字号 9.4px 是
  上游行为（h6≈10.3px），不额外放大。
- 页面三档不变：`slim 1100 / default 1600 / wide 1920`；需要整宽用 `head-widgets`。
- **标准高度**：固定分页时每页行数定死（海报墙 3 行），墙体 `min-height` 按
  三行计算（`3×(海报高+meta 行高)+2×行距`），末页不足不塌陷、切页不跳高。
  行高 = 海报高（宽×1.5）+ meta 高（只留星行时约 21px，三行时约 54px）。

### 4.8 动态与交互（无 JS 优先，已有件别重造）

| 件 | 机制 | 用在哪 |
|---|---|---|
| 列切换（二级页感） | ≤1190px 时底部圆点 radio + `:has()` 只显示选中列；默认 = 第一个 `full` 列 | 文娱/健康体育手机端两列互斥 |
| 组标签 | `group` 的 button + JS 切换（原生） | 海报墙四媒介 |
| 展开/收起 | `.collapsible-container` + `.expand-toggle-button`（Show more） | 长列表/网格 |
| 分页/切换 | radio + `:has()` + `nth-child` 切片（服务端取满，CSS 分页） | 海报墙上下页、热力年份 |
| 悬停选中 | 海报卡 `::before` 遮罩渐暗（`.28`，200ms）；不按 `(hover:hover)` 门控（无头/部分桌面会上报 hover:none 误杀） | 海报墙卡片 |
| 跨 widget 跳转 | 列表点击 → 外部脚本委托点击目标 group 标签（`document.head` 加载，见 4.9） | 列表 → 海报墙 |

- 页面内容是 JS `fetch` 后 `innerHTML` 注入的：**widget 模板里的内联 `<script>` 永远不执行**。
  需要脚本时放 `config/assets/*.js`，经 `document.head` 引入（`defer`），
  document 级委托在注入前就注册、注入后仍有效。
- 触屏没有 hover 指针，不用 `(hover:hover)` 门控；焦点可见用 `:focus-visible` 同款暗色。
- 动画只用已有的：列淡入（`columnEntrance`）、组内容方向滑动（`.3s`）、
  展开项 staggered 延迟（`20ms/40ms` 递增），不新发明关键帧。

### 4.9 Bleed 安全区（boardless 时内容不能贴边）

`frameless: true` 只去掉 widget 边框/底板，会连带去掉内边距——内容直接贴到列边，
看起来比有框时更挤。补法是**透明留白（bleed）**，不是把边框画回来：

- 横向：在 strip 外层 `padding-inline: var(--widget-content-horizontal-padding)`
  （桌面 17px / 手机 10px，随上游变量自动缩放），不写负 margin 魔法数。
  负 margin 曾试过（`margin-inline:-17px`），会被容器宽计算抵消（海报按 22% 反推贴回原点），已废弃。
- 纵向：`padding-block` 小值（如 4px）让海报阴影不贴标题行；标题行本身有
  `.widget-header` 的 9px 下边距隔开。
- 验收：首张海报的 x 应与标题文字 x、与上方卡片框线内缘同一条线（差 ≤2px 为阴影环）。
  桌面实测：列表首图 x 与标题文字同列、距列左缘 17px；未补 bleed 时是 0~1px（贴边）。

### 4.10 主题（深/浅双套，数据色必须双套）

上游机制：`theme:` 段不设 = 默认深色（背景亮度 9%）+ 内置浅色预设（`default-light`，
背景 95%、对比倍率 1.3、文字饱和 0.5）。切换靠右上角选择器 + cookie `theme`（两年）；
`<html data-scheme="light|dark">` 由选中预设决定，CSS 用 `:root[data-scheme="light"]` 分套。
全站不设 `theme:` 自定义色，不关选择器。

- 语义色（文字/背景/边框/星星）本来就随 scheme 变，自定义组件只用语义变量即可双套成立。
- **数据色必须双套**：热力空日/阶梯色、多系列轮转色、折线/堆叠/详情曲线色，
  抽成 `--lifelog-*` 变量（深色默认一版、浅色一版收饱和提对比），模板只写
  `fill="var(--lifelog-…)"`，不再写死 hex（SVG fill 支持 CSS 变量）。
  浅色下空日格 `#161b22`（深砖黑）是第一个翻车点——浅底上必须换浅灰。
- 阴影/白环按 scheme 分：浅色下黑影减淡（.6→.18、双层影→.08/.12），
  白环 `rgba(255,255,255,…)` 在白底上消失，浅色改走 `var(--color-widget-content-border)`。
- 海报细白边变量 `--lifelog-frame-w/c` 两组件共用一份（部署侧调色板里定义一次）；
  只写引用不写定义时变量为空、整条 `box-shadow` 被丢弃（曾发生）。

### 4.11 组件标准（每个组件仓的交付物）

组件 = 独立仓 `Myka2003/glance-*`，与部署仓 `Myka2003/glance`（无状态消费者）分离；
业务 SQL 只进数据底座 `db/queries/`，通用仓保持中性（占位数据源/示例帧）。

每个组件仓必须包含：

| 文件 | 要求 |
|---|---|
| `*-template.txt` | 参数化模板（占位：标题/看板链接/数据源/refId），无业务表名 |
| `*.css` | 样式并入 `theme.custom-css-file`；字号 h 档、颜色语义变量、尺寸按容器宽分档 |
| `*.yml` | 已上线版完整示例（真实 Grafana 数据源），注释写清契约与依赖 |
| `sql/example-*.sql` | 中性列序示例（列序即契约），注释提醒 `LIMIT` 与取满策略 |
| `README.md` | 契约（帧列序）、快速接入五步、设计原则、尺寸/分页/高度标准 |

组件间的通用约定：

- **契约帧列序固定**：海报墙/Review 共用 `t/o/y/cr/pf/s/cm/u/cov`，列表条
  `lt/c0..c4/ln/la/lu`（始终 5 张封面，不扩 10）。改列序先改数据仓查询再改模板。
- **同契约两种版式**：条目行（Review，窄列、标题+评分+短评成段）↔ 海报墙（网格、
  只留星行）。同一份数据按场景选版式，不为新场景复制一套 SQL。
- **列表 ↔ 海报墙跳转**：列表点击经 `pw-jump.js` 委托切组标签（见 4.8），
  豆列直达取消，条目页入口保留在墙内海报点击。
- **分页只做前端切片**：Glance 无查询参数，服务端取满（墙 LIMIT 72），
  radio 页码按容器断点切片（桌面 24/页、手机 6/页）；禁止为分页拆多个 widget。
- **验收**：改组件后桌面 + 390px 各一遍，查 0 `widget-error`、条数/图数与 SQL 一致、
  无横向溢出、切页高度不变；截图先查代理再怀疑布局（本机代理会拦图床，空框≠布局坏）。

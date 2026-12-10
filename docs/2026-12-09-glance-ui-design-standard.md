# Glance UI 设计标准（本站落地规范）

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
- 颜色：单系列用绿色阶梯；多系列用模板 8 色轮转（列序即色序），业务图例写在
  卡片底部一行说明，不在格子上叠加文字。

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

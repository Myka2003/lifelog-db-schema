# Glance 网页宠物：可行性与开源方案

> 归档日期：2026-12-02
> 目标：让一只宠物在 `chenmingkai.com`（Glance v0.8.8）上自由活动——在卡片之间跑动、爬上卡片边缘、藏到卡片背后探出半个脑袋。
> 性质：外部方案记录 + 核实结论。**核实部分见第二节，未实测部分明确标注。**

## 一、结论摘要

1. **技术路径成立。** Glance 在配置里就有 `document.head` 这个字段（`internal/glance/config.go:44-45`，`Head template.HTML`），可以把 `<script>` / `<link>` 注入每个页面的 `<head>`，不需要改 Glance 源码。
2. **必须用注入，不能用 iframe。** 上一轮讨论的 grid hero 是 iframe 方案，但 iframe 有独立的文档和裁切边界 —— 宠物会被关在盒子里，既出不来，也感知不到外部卡片的位置。
3. **有现成开源项目可二改**，但都是「全屏自由活动」的通用桌宠，**没有一个原生支持「与页面卡片发生碰撞与躲藏」**，这部分需要自己写（预估 60 行左右）。
4. **主要风险不在实现，在交互侵入性**：宠物是全局浮层，处理不好会挡住链接点击、拖慢滚动、在手机上遮挡内容。

---

## 二、核实结果

### 2.1 Glance 的注入点（已核实）

`docs/configuration.md` 有 `document.head` 段；`internal/glance/config.go` 中：

```go
Document struct {
    Head template.HTML `yaml:"head"`
}
```

配置形态：

```yaml
document:
  head: |
    <script src="/assets/pet.js" defer></script>
```

这是官方支持的字段，不是 hack。**未实测**：本轮未在 v0.8.8 二进制上跑过注入验证。

### 2.2 开源项目（GitHub API 实测，2026-12-02）

| 项目 | Stars | 语言 | 最近推送 | 定位 |
|---|---|---|---|---|
| `adryd325/oneko.js` | **1358** | JavaScript | 2026-11-12 | 极简追光标小猫，经典 oneko 的网页版 |
| `lars-rooij/webmeji` | 55 | JavaScript | 2026-09-16 | 网页版 Shimeji（桌宠全套动作：走、坐、跳、被拖拽） |
| `JOhnsonKC201/pixelpets` | 13 | JavaScript | 2026-11-27 | 像素猫狗，互动较丰富 |
| `welltilln/desksprite` | 7 | JavaScript | 2026-07-03 | 零依赖单文件，个人主页用 |

**共同局限：** 都是「宠物在视口内自由活动」，没有「与页面元素碰撞、附着、躲藏」的逻辑。那部分要自己加。

---

## 三、实现方案

### 3.1 为什么不用 iframe

| iframe（grid hero 的做法） | 注入 head（宠物该用的做法） |
|---|---|
| 有独立 document，看不到外部 DOM | 与页面同一文档，能 `querySelector` |
| 被父容器裁切，跑不出去 | 全视口活动 |
| 无法感知卡片位置 | 能读每张卡片的 `getBoundingClientRect()` |
| 适合「一块固定的展示内容」 | 适合「到处活动的东西」 |

**结论：宠物必须用 `document.head` 注入。**

### 3.2 分层：宠物自己渲染，不占布局

```
document
├── .page-columns  (Glance 原有内容)
└── #pet-layer     (fixed, inset:0, pointer-events:none, z-index 高)
    └── .pet       (position:absolute, pointer-events:auto 仅图片区域)
```

- 容器 `pointer-events:none`，避免挡住页面所有点击
- 只有宠物自身图像 `pointer-events:auto`，可以被抓着拖
- 不用 `cursor` 改动，不劫持滚动

### 3.3 「爬上卡片」：把卡片上边缘当成平台

```js
// 每帧（或节流到 ~30fps）重新取，别只取一次
const platforms = [...document.querySelectorAll('.widget')]
  .map(el => el.getBoundingClientRect())
  .filter(r => r.width > 0 && r.height > 0)
  .map(r => ({top: r.top, left: r.left, right: r.right}));
```

宠物下落时，若脚底与某平台 `top` 相交且在水平范围内，则落地。

**关键坑（上一轮讨论提到过，这里再确认一次）：** Glance 首页是空壳 + JS 异步拉 `/api/pages/<页面>/content/` 填充的。所以：

- 页面刚加载时 `.widget` 可能为 0 个
- 卡片会陆续插入、图片加载后会改变高度
- **必须每帧重算，或用 `MutationObserver` + `ResizeObserver` 触发重算**

### 3.4 「躲到卡片后面」：只靠 z-index

```css
.widget { position: relative; z-index: 10; }   /* 卡片基准层 */
#pet-layer { z-index: 9999; }                   /* 宠物默认在最上 */
.pet.is-hiding { z-index: 5; }                  /* 低于卡片 → 视觉上钻到后面 */
```

把宠物的 `z-index` 降到低于卡片，它就会「走进」卡片后面消失；再让它侧向移出 15px 停住，就形成「探出半个脑袋」的效果。

**注意：** 这要求卡片背景不透明。Glance 默认卡片有背景色，但换主题后若背景半透明，躲藏会失效——需要在 `custom-css-file` 里确保卡片背景为实色。

### 3.5 建议的降级与边界

- **手机端默认关闭**：小屏上宠物会遮挡内容，收益远低于干扰
- **`prefers-reduced-motion` 时静止**（和 grid hero 一致的原则）
- **页面不可见时停止动画**（`document.hidden`）
- **可一键隐藏**：加一个很小的开关，存 `localStorage`

---

## 四、风险清单

| 风险 | 说明 | 缓解 |
|---|---|---|
| 挡住链接点击 | 全屏浮层若忘了 `pointer-events:none` | 容器设为 none，仅图像区域 auto |
| 拖慢滚动 | 每帧 `querySelectorAll` + `getBoundingClientRect` 触发重排 | 节流到 30fps；缓存元素列表，只在 MutationObserver 触发时重查 |
| 卡片高度变化（图片加载完） | 宠物悬空或穿模 | `ResizeObserver` 监听卡片 |
| 手机遮挡内容 | 小屏空间本来紧张 | 默认不启用，或仅在宽屏启用 |
| 与 PWA / 主题冲突 | 换主题后卡片背景变透明 | 在 custom CSS 里锁定卡片背景 |
| 配置注入失败 | `document.head` 内容非法可能影响全站 | 注入内容保持最小；先本地验证再上线 |

---

## 五、下一步（若要做）

1. 先本地验证 `document.head` 注入在 v0.8.8 上生效（未实测项）
2. 用 `oneko.js` 做最小验证：一行 `<script>` 让它跑起来，确认不干扰点击
3. 再替换成自写脚本，实现平台碰撞 + z-index 躲藏
4. 手机端、减少动效、不可见暂停这三条边界一起做进去

**与 grid hero 的关系：** 两者是独立的。grid hero 是 `head-widgets` 里的 iframe（一块固定画面），宠物是 `document.head` 注入的全局浮层。代码可以复用同一套「可见性暂停 / 减少动效」约定，但不应合并到同一个仓库 —— 职责不同。

---

## 附录：核实命令

```bash
# 确认 Glance 支持 document.head
rg -n 'document:' -A3 /tmp/glance-upstream/docs/configuration.md
rg -n 'Head ' /tmp/glance-upstream/internal/glance/config.go

# 确认开源项目活跃度
for r in adryd325/oneko.js lars-rooij/webmeji welltilln/desksprite JOhnsonKC201/pixelpets; do
  curl -s "https://api.github.com/repos/$r" | grep -o '"stargazers_count":[0-9]*'
done
```

**未实测：** 本轮未在运行中的 Glance v0.8.8 上验证 `document.head` 注入的实际效果，也未测试任何宠物项目在其上的运行情况。以上结论基于配置字段与源码结构，实施前应先做一次本地注入验证。

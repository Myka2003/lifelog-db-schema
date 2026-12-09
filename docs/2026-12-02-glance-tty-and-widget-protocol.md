# Glance 的 TTY 兼容性与「多端 Widget 协议」评估

> 归档日期：2026-12-02
> 对象：`chenmingkai.com`（Glance v0.8.8，Vercel 容器）+ 计划中的数据层（Neon + Next.js API）
> 性质：外部架构建议的核实记录与结论。**本文所有「实测」均可在附录命令中复现；未实测的部分已明确标注。**

## 结论摘要

1. **「Glance 绑死浏览器、脱离浏览器就不行」这个判断成立。** 首页 `/` 确实是一个空壳，真实内容由前端 JS 异步从 `/api/pages/<页面>/content/` 拉取。没有 TUI 模式，也没有对外暴露的 JSON API。
2. **但它推荐的「统一 layout/capabilities 协议 + 各端一套通用渲染器」是过早抽象**，在当前规模下（1 个真实 widget、2 个潜在消费端）会先付出设计成本，再发现一半枚举用不上。
3. **那份分析漏掉了一个远比 TTY 兼容性严重的问题：Glance 现在是完全公开的，配置也在公开仓库里。** 任何放进去的个人数据（心率、睡眠、情绪、时间线）都是匿名可读的公开内容。这一点在它整篇讨论里完全没提。

---

## 一、被归档的那份分析说了什么

它主张：

- Glance 在浏览器内很灵活（响应式、可换主题、可自定义 CSS），但脱离浏览器就不行；
- 首页是空壳，内容在 `/api/pages/<页面>/content/`；
- 想在 TTY 看，有四条路：直连 content 接口（`w3m`）、用现代终端浏览器（Chawan / Browsh / Cage）、换用 `wtfutil` / `Sampler` 这类原生 TUI 仪表盘、或者把数据层独立出去各端自消费；
- 架构上主张：Widget 不要管 UI，统一吐「语义化 JSON」（`layout: tree|metrics|list|media` + `capabilities`），然后每个端只写一套通用渲染器，做到「写一次 Widget，多端自动适配」。

## 二、核实结果

| # | 说法 | 核实手段 | 结果 |
|---|---|---|---|
| 1 | 首页是空壳 | `curl https://www.chenmingkai.com/` | **成立**：7971 B，含 `page-content` 容器 1 个，`widget-type-*` 标记 **0 个**，无 `<noscript>` 兜底 |
| 2 | 内容在 content 接口 | `curl .../api/pages/home/content/` | **成立**：25255 B，含 `clock` / `weather` / `hacker-news` / `rss` / `iframe` 五类 widget |
| 3 | 没有 JSON API | 探测 `/api/pages`、`/api/health`、`/api/config` | **成立**：全部 404 |
| 4 | 没有 TUI 模式 | 上游文档 widget 清单 + 源码结构 | **成立**：无终端渲染路径 |
| 5 | `custom-api` 是「万能模块」，可以吐结构化数据 | 读 `docs/configuration.md` | **部分不成立**：它用 **Go `html/template` + gjson** 在服务端拼 HTML 片段。它消费 JSON，但不对外产出 JSON |
| 6 | 相对时间（「3 小时前」）靠前端 JS 算 | 在 content 接口返回体里查时间节点 | **成立**：服务端只输出 `<li data-dynamic-relative-time="1796147550"></li>`（空标签），文本由 JS 填充；`1.2k points` 这类则是服务端渲染 |

## 三、成立的部分

- **首页空壳 + content 接口**这个机制描述准确。这决定了两件事：文本浏览器打开 `/` 基本看不到东西；而直连 content 接口能看到全部文字内容，代价是多列布局塌成一条竖排流水、折叠与相对时间失效。
- **「数据与展示分离」的原则正确。** 数据放在自己的数据库和 API 里，Glance 只是其中一个消费端，这个方向没有疑问。

## 四、不成立或夸大的部分

### 4.1 `custom-api` 不是数据出口

它拉取 JSON 后在服务端渲染成 HTML 塞进 widget。所以「Glance 端写一段通用循环模板按 depth 缩进」——那仍然是在写 Go 模板，不是通用渲染器。把 `custom-api` 当成多端协议的一环是误读。

### 4.2 「统一 layout/capabilities 协议」是过早抽象

当前事实：

- 真实存在的 widget：1 个（grid hero，且它本身就是自包含静态页，不参与数据协议）；
- 真实存在的消费端：1 个（Glance 网页）；
- 计划中的消费端：1 个（TTY），且频率预计很低。

在这个规模下定义 `tree | metrics | list | media` 四类原语加 `capabilities` 白名单，是在给尚不存在的客户端设计接口。等真有 5 个 widget 时，当初猜的枚举大概率要重写。

### 4.3 「写一次逻辑，多端自动适配」在实践中基本不成立

树在网页上靠 hover + 点击展开，在 TTY 上靠 j/k + Enter；指标卡在网页上是进度环，在 TTY 上是 `[████░░] 62%`。这不是「同一份数据换皮肤」，而是**交互模型不同**。真正能复用的只有数据本身，展示层必然各写一遍。这个成本省不掉，也不该假设能省掉。

## 五、它漏掉的风险（重要）

Glance 当前状态，均已核实：

| 项 | 事实 |
|---|---|
| 仓库可见性 | `Myka2003/glance` **public** |
| 配置位置 | `config/glance.yml` 提交在公开仓库里，Vercel 用它构建镜像 |
| 鉴权 | 配置中**没有 `auth` 段**，整站公开 |
| content 接口 | 匿名 `GET /api/pages/home/content/` → **200** |

后果有两条：

1. **任何放进 Glance 的个人数据都是公开的。** 心率、睡眠、情绪、人生时间线，只要渲染进 Glance 页面，任何人拿到域名就能读，连页面都不用打开（直接打 content 接口）。
2. **`custom-api` 的 `url` 是明文写在 `glance.yml` 里的。** 如果为了拉私有 API 在 URL 里塞 token 或签名参数，那个 token 会同时进入公开 Git 历史和公开镜像层。

这比「TTY 看不到」严重得多。TTY 只是不方便，这个是泄露。

## 六、建议的顺序

1. **先定隐私边界。** 时间线数据要不要公开？
   - 要公开 → Glance 加一张 `custom-api` 卡片即可，半天的事。
   - 要私密 → Glance 是**整站鉴权**（`auth.users` 非空才要求 `secret-key`），做不到单页隔离。要么给整站加登录，要么把私密页放到独立项目（类似 grid hero 已拆出去的做法）。
2. **再建数据层。** Neon 建表 + 一个只读 JSON 端点。**只定义业务语义**（events / nodes / parents），不要定义 `layout` 枚举。
3. **最后才谈多端。** 网页端和 TTY 端各自直接消费那份 JSON。TTY 先用 `curl | jq` 或 `glow`；真觉得不够，再写 TUI。等真有 5 个 widget、2 个真客户端时，再回头看要不要收敛协议——那时你才知道该收敛成什么。

## 七、未决问题

**时间线上的内容，是「给所有人看的」，还是「只给自己看的」？**

这个答案决定后面是「Glance 加一张 custom-api 卡片」（半天）还是「先做鉴权 / 拆独立站」（完全不同的工程量）。其余都可以之后优化。

---

## 附录：可复现命令

```bash
# 1. 首页是否空壳
curl -s https://www.chenmingkai.com/ | wc -c
curl -s https://www.chenmingkai.com/ | grep -c 'widget-type-'      # 期望 0
curl -s https://www.chenmingkai.com/ | grep -c 'page-content'      # 期望 1
curl -s https://www.chenmingkai.com/ | grep -c 'noscript'          # 期望 0

# 2. 内容接口
curl -s https://www.chenmingkai.com/api/pages/home/content/ | wc -c
curl -s https://www.chenmingkai.com/api/pages/home/content/ \
  | grep -o 'widget-type-[a-z-]*' | sort -u

# 3. 无 JSON API
for p in /api/pages /api/health /api/config; do
  echo "$p -> $(curl -s -o /dev/null -w '%{http_code}' "https://www.chenmingkai.com$p")"
done

# 4. 匿名可读（隐私风险）
curl -s -o /dev/null -w '%{http_code}\n' https://www.chenmingkai.com/api/pages/home/content/

# 5. 仓库可见性
curl -s https://api.github.com/repos/Myka2003/glance | grep -o '"private": [a-z]*'
```

未实测项：本机未安装 `w3m` / `lynx` / `elinks`，故「文本浏览器打开首页是否白屏」是由结构推断（无 widget 标记、无 noscript），未做端到端验证。若需要，可在装好文本浏览器后补一条实测。

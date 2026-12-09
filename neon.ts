// Lifelog 数据底座 IaC —— 只声明本仓库拥有的部分（桶结构）。
// 注意：auth / realtime 是线上分支现存配置（Vercel Marketplace 注入），
// 本文件不声明它们，避免 plan 把它们当成“要删除的产品服务”误报；
// 将来若要把 auth/realtime 也纳入 IaC，单独加字段并走 plan 确认。
import { defineConfig } from "@neon/config/v1";

export default defineConfig({
  buckets: {
    // 封面二进制（1240 张）。private/public_read 建桶时定死、之后不可改。
    "lifelog-covers": { access: "public_read" },
  },
});

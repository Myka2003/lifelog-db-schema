# 独立的工程日历、运动传感器与公开投影

工程：profile.v2 把当前账号可见的个人、组织仓库纳入本人日活动（含私有）。清单取分页 user/repos，GraphQL viewer / owner / repository ID 逐个核对；只按作者 ID 取默认分支、按 authoredDate 记日，另计本人 Issue、PR、已提交评审和本人非 fork 仓建仓。跨仓按活动类型和 ID 去重。组织建仓、其他成员活动、非默认分支独有提交、不可见仓不计。不是 GitHub 官方个人资料口径。新增范围只在工作站形成总量，profile.v2 日汇总不含逐仓或逐事件数据，不是 [Raw First](raw-first.md) 所指的来源原件。旧 owned.v1 原审核集与公开仓卡片互不扩大；总量仍有被关联推测的可能。撤权关闭 account.public_days 后须刷新快照和缓存。

运动：activity.signal_version 保存有来源的时序及派生摘要，signal_current 指向一个版本，GPS 仅作轨迹签名。保留 activity.session、raw 与未匹配场次。按活动描述符取 Garmin 心率、速度、海拔、距离，起点取同流时间戳差，不将设备墙钟当绝对 UTC。Zepp 匹配上海本地整分钟、窗口内不重叠、有效唯一读数占比至少 80%、至少两点、最长间隔 120 秒。通过 Intervals 取 ZEPP 源摘要时只接收精确同秒、同类、唯一、时长差不超过 max(60 秒,5%)、合理心率且与可比采样均值差不超过 15 的候选；虚拟跑和骑行类型冲突不自动合并。关联与分钟匹配是推导，不是原生事实。公开只走原登记项目，显示相对分钟，分钟数据最多 20 点、录制数据最多 64 点。分钟峰值不等于设备最高心率。稳定 UUID 不变。

部署：隔离分支验证 db/schema/05_profile.sql、06_signals.sql → db/queries/rebuild-signals.sql（私有离线批，导入或修订后重跑）→ 专用角色首次发布 profile → db/serving/public-profile.sql 与 public-archive.sql → 新版查询。首次执行 profile 前先授予专用角色 EXECUTE，安装视图前需有完整成功批次。分支测试 db/tests/{archive,signals}.sql。不要重放原 public-engineering.sql 覆盖正在使用的 profile 投影；旧版只在明确回退时使用。回退先恢复 query，再恢复旧热图、同步任务和上个运动视图定义；追加字段需保持兼容，不删原始数据。

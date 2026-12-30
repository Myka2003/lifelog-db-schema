-- Explicit public portfolio, not a mirror of the GitHub account. No private identifiers.
BEGIN;
INSERT INTO engineering.repository_card (source,repository_id,slug,language,created_on,summary)
SELECT 'github',v.node_id,v.slug,v.lang,v.created::date,v.summary
FROM (VALUES
  ('R_kgDOWUolFA','diypresso-two-twin','HTML','2026-12-15','Diypresso Two 的数字孪生实验。'),
  ('R_kgDOWCe25Q','glance','JavaScript','2026-12-01','个人站点与可视化组件的装配、主题和发布。'),
  ('R_kgDOWOAWEQ','glance-activity-detail','JavaScript','2026-12-10','运动时序图与联动游标。'),
  ('R_kgDOWMmspQ','glance-heatmap','CSS','2026-12-09','多系列年度日历与活动热力。'),
  ('R_kgDOWNz9YA','glance-line','JavaScript','2026-12-10','支持缺失值的折线图。'),
  ('R_kgDOWN1LCg','glance-list-strip','CSS','2026-12-10','用叠放封面预览收藏列表。'),
  ('R_kgDOWN01CA','glance-poster-wall','CSS','2026-12-10','支持分页与容器响应的作品海报墙。'),
  ('R_kgDOWMwPoA','glance-rating-card','CSS','2026-12-09','作品封面、星级和短评。'),
  ('R_kgDOWNz9vA','glance-stackbar','JavaScript','2026-12-10','用于睡眠等阶段指标的堆叠图。'),
  ('R_kgDOWDqrug','grid-hero','JavaScript','2026-12-02','以时间、网格和色彩生成首页画面。'),
  ('R_kgDOUjgwOw','knowledge-cache','Python','2026-09-21','知识缓存工具。'),
  ('R_kgDOWMnQPA','lifelog-db-schema','PLpgSQL','2026-12-09','个人历史的结构化存储、数据关系与公开视图。'),
  ('R_kgDOWPAY1w','lifelog-query','JavaScript','2026-12-11','面向个人站点的受限查询与内存快照。'),
  ('R_kgDOTvktKQ','linux-touchpad-gestures','Rust','2026-08-06','Linux 触控板手势工具。'),
  ('R_kgDOTe2DhA','pi-dpi','TypeScript','2026-07-21','Pi 工具扩展。'),
  ('R_kgDOTs1d2A','pi-read-tool-attach','TypeScript','2026-08-03','Pi 的文件读取及附件工具。'),
  ('R_kgDOTbEdkA','rogue-world','Rust','2026-07-17','Rust 游戏实验。'),
  ('R_kgDOWN1HcA','track-vector','CSS','2026-12-10','把运动轨迹转成归一化的矢量封面。'),
  ('R_kgDOUU5-8w','zoxy','Nix','2026-09-10','Nix 配置工程。')
) v(node_id,slug,lang,created,summary)
JOIN engineering.repository r ON r.source='github' AND r.repository_id=v.node_id AND r.approved AND NOT r.is_private
ON CONFLICT (source,repository_id) DO UPDATE SET slug=excluded.slug,language=excluded.language,summary=excluded.summary;
INSERT INTO engineering.project(id,title,summary) VALUES
  ('project:lifelog','Lifelog','从个人数据底座到 Glance 的可视化档案。'),
  ('project:grid-hero','Grid Hero','可独立运行的生成式网格画布。'),
  ('project:diypresso','Diypresso Two','咖啡机数字孪生。')
ON CONFLICT (id) DO UPDATE SET title=excluded.title,summary=excluded.summary;
INSERT INTO engineering.project_repository(project_id,source,repository_id)
SELECT v.id,c.source,c.repository_id FROM (VALUES
  ('project:lifelog','glance'),
  ('project:lifelog','lifelog-db-schema'),
  ('project:lifelog','lifelog-query'),
  ('project:lifelog','grid-hero'),
  ('project:lifelog','glance-activity-detail'),
  ('project:lifelog','glance-heatmap'),
  ('project:lifelog','glance-line'),
  ('project:lifelog','glance-list-strip'),
  ('project:lifelog','glance-poster-wall'),
  ('project:lifelog','glance-rating-card'),
  ('project:lifelog','glance-stackbar'),
  ('project:lifelog','track-vector'),
  ('project:grid-hero','grid-hero'),
  ('project:diypresso','diypresso-two-twin')
) v(id,slug) JOIN engineering.repository_card c ON c.slug=v.slug ON CONFLICT DO NOTHING;
COMMIT;

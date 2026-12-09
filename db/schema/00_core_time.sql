-- Lifelog 数据底座 · 模块 0.5：时间序列中枢（metric / observation）
-- 与线上 Neon 库一致：observation 只保留 8 列（无 period/ref_low/ref_high/report_id），
-- 区间型与报告型数据等真有数据再扩展，避免空列占位（见数据模型文档第五节的演进说明）。

create schema if not exists core;

-- 指标注册表：先注册后记录，同一指标的单位/口径固定，跨年可比。
create table if not exists core.metric (
  id     text primary key,   -- 'body.weight' / 'lab.hba1c' / 'vehicle.odometer'
  domain text not null,      -- body / lab / vehicle / media / activity ...
  unit   text not null,      -- kg / % / mmol/L / km
  note   text
);

-- 观测：主体 + 指标 + 时刻 + 值 + 单位 + 来源。
-- 唯一键 (subject_id, metric_id, observed_at, source) 保证同步幂等。
create table if not exists core.observation (
  id          bigint generated always as identity primary key,
  subject_id  text        not null references core.entity(id),   -- person:me / asset:car-1
  metric_id   text        not null references core.metric(id),
  observed_at timestamptz not null,
  value       numeric     not null,
  unit        text        not null,
  source      text        not null,
  quality     text check (quality in ('measured','self_reported','device_estimated')),
  unique (subject_id, metric_id, observed_at, source)
);

create index if not exists core_observation_subject_time_idx on core.observation (subject_id, observed_at desc);
create index if not exists core_observation_metric_time_idx  on core.observation (metric_id, observed_at desc);

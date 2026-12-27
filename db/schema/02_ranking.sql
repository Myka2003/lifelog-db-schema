-- Lifelog 数据底座 · 模块 2：排行关系（core.ranking）
-- 哲学：排行是「我的选择顺序」，评分是「我的评价」，分开存（media.review 不动）。
-- 一行 = 某个豆列里的一个位次；顺序即页面 .pos，改排行只改 rank 不动 entity。
-- 幂等：IF NOT EXISTS + unique(doulist_id, entity_id)，重跑安全。

create schema if not exists core;

create table if not exists core.ranking (
  doulist_id    text not null,
  doulist_title text,
  medium        text not null check (medium in ('film','series','book','music','game')),
  entity_id     text not null references core.entity(id) on delete cascade,
  rank          int  not null,
  note          text,
  created_at    timestamptz not null default now(),
  unique (doulist_id, entity_id)
);

create index if not exists core_ranking_list_rank on core.ranking (doulist_id, rank);
create index if not exists core_ranking_entity on core.ranking (entity_id);

comment on table core.ranking is '排行关系：豆列顺序（选择），与个人评分（media.review）分离';
comment on column core.ranking.rank is '豆列页面 .pos 位次（1 起），即「最爱」排序';

-- 只读端口：Grafana/Glance 经 grafanareader 读排行（与 serving 同策略）。
grant select on core.ranking to grafanareader;

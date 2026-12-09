-- Lifelog 数据底座 · 模块 1：媒体（影视/音乐/游戏/读书）
-- 依据 docs/2026-12-02-lifelog-data-model.md 的四层结构（见第 2.1 节附件层补充）。
-- 本文件与线上 Neon 库保持一致；空库按序执行 00 -> 01 即可重建至当前形态。
-- 本文件只含四层最小集（raw / core.entity / media.*）；core.metric/observation
-- 见 00_core_time.sql（0.5 号），core.asset 见 01_asset.sql（附件层）。

create schema if not exists raw;
create schema if not exists core;
create schema if not exists media;

-- ① 原始层：进来的先原样落地，不改写、不解释。
--    content_hash 让同一份导出重跑幂等；源端改了内容会留下第二行而不是覆盖。
create table if not exists raw.external_event (
  id           bigint generated always as identity primary key,
  source       text        not null,
  kind         text        not null,
  external_id  text,
  payload      jsonb       not null,
  content_hash text        not null,
  fetched_at   timestamptz not null default now(),
  unique (source, kind, external_id, content_hash)
);

-- ② 中枢：身份。id 用带前缀的自然键，形如 work:douban:30368608。
--    class 沿用文档的取值域；媒体模块只会出现 'work'。
--    作品事实字段（中英名/年份/创作者/平台）直接放实体——四媒介通用，见数据模型文档。
--    封面 URL 是派生便利字段（cover_url），真源在 core.asset；见 01_asset.sql。
create table if not exists core.entity (
  id             text primary key,
  class          text not null check (class in ('person','org','place','asset','work')),
  title          text not null,
  original_title text,
  source         text,
  external_id    text,
  url            text,
  created_at     timestamptz not null default now(),
  release_date   date,
  creator        text,
  platform       text,
  cover_url      text,
  unique (source, external_id)
);

-- ③ 域事件：一次行为。
--    幂等键用 (subject_id, medium, consumed_at, source)，不是只用 subject_id ——
--    豆瓣允许二刷，二刷是同 subject_id 不同日期，只用 subject_id 会吞掉二刷。
create table if not exists media.consume (
  id           bigint generated always as identity primary key,
  subject_id   text not null references core.entity(id),
  medium       text not null check (medium in ('film','series','book','music','game')),
  consumed_at  timestamptz not null,
  local_date   date        not null,   -- 导入时冻结，不事后按服务器时区重算
  source       text not null,
  content_hash text,
  deleted_at   timestamptz,
  unique (subject_id, medium, consumed_at, source)
);

-- ④ 域事件明细：一次行为里我给了什么评价。
--    豆瓣的「看过」是用户断言，没有时长，所以 quality 只能是 self_reported。
create table if not exists media.review (
  id         bigint generated always as identity primary key,
  consume_id bigint not null references media.consume(id) on delete cascade,
  subject_id text   not null references core.entity(id),
  rating     numeric check (rating is null or (rating >= 1 and rating <= 5)),
  comment    text,
  quality    text not null default 'self_reported'
             check (quality in ('measured','self_reported','device_estimated')),
  source     text not null,
  unique (consume_id)
);

create index if not exists media_consume_local_date on media.consume (local_date desc);
create index if not exists media_consume_subject    on media.consume (subject_id);
create index if not exists media_review_subject     on media.review (subject_id);

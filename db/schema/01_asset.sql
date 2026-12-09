-- Lifelog 数据底座 · 模块 1.5：附件层（core.asset）
-- 哲学（见 docs/2026-12-02-lifelog-data-model.md 第 2.1 节）：
--   raw 存原件（外部 URL 在 payload 里），core.entity 存身份，core.asset 存附件在哪，
--   media.* 存行为，serving 视图是可整层重建的派生层。
-- 本文件幂等：重复执行无副作用；回填由文末 UPDATE 的 WHERE 守卫（仅 cover_url 像 Neon 且 asset 为空时）。

create schema if not exists core;
create schema if not exists serving;

-- 附件关系：一个实体可以有多个角色（cover/poster/backdrop…），本轮只落 cover。
create table if not exists core.asset (
  entity_id    text not null references core.entity(id) on delete cascade,
  role         text not null default 'cover'
               check (role in ('cover','poster','backdrop','thumbnail')),
  storage      text not null default 'neon'
               check (storage in ('neon','local','external')),
  bucket       text,
  object_key   text,
  external_url text,
  content_hash text,
  mime         text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  primary key (entity_id, role)
);

comment on table core.asset is '附件层：二进制存在哪（storage+bucket+object_key），外部直链存 external_url';
comment on column core.asset.object_key is '桶内 key，如 film/27045860.jpg；storage=external 时为空';

-- 回填：从 core.entity.cover_url（Neon 公开 URL）拆出 bucket/key。
-- 仅当 cover_url 指向紧邻的 Neon 桶且该 (entity,role) 尚无行时插入，重复执行安全。
insert into core.asset (entity_id, role, storage, bucket, object_key, external_url, mime)
select
  e.id,
  'cover',
  'neon',
  'lifelog-covers',
  substring(e.cover_url from position('/lifelog-covers/' in e.cover_url) + length('/lifelog-covers/')),
  null,
  'image/jpeg'
from core.entity e
where e.cover_url like 'https://%.storage.%/lifelog-covers/%'
on conflict (entity_id, role) do nothing;

-- 派生层（serving）：封面 URL 只在视图里拼接，删除视图可重建，entity/asset 不动。
create or replace view serving.work_cover as
select
  e.id            as entity_id,
  e.title,
  e.original_title,
  e.release_date,
  e.creator,
  e.platform,
  a.object_key,
  'https://br-lingering-queen-bi26in4t.storage.c-5.ap-southeast-1.aws.neon.tech/lifelog-covers/' || a.object_key as cover_url
from core.entity e
join core.asset a on a.entity_id = e.id and a.role = 'cover'
where a.storage = 'neon' and a.object_key is not null;

comment on view serving.work_cover is '派生视图：作品封面公开 URL（可整层 DROP 重建）';

-- grafanareader 只读端口（Grafana 数据源账号）：
-- 新 schema（serving）默认无 USAGE 时，Glance 经 Grafana 查询 recent 会整帧为空（stats 照常）。
-- 重建库时必须保留这一行；权限最小：仅 USAGE + SELECT on view。
grant usage on schema serving to grafanareader;
grant select on serving.work_cover to grafanareader;

-- serving 默认特权：将来新视图自动给 grafanareader SELECT + USAGE（防同类事故重演）。
-- 仅对 owner=neondb_owner 建的对象生效；重建库时按序执行自动带上。
alter default privileges for role neondb_owner in schema serving
  grant select on tables to grafanareader;
grant usage on schema serving to grafanareader;

-- 体育多系列日聚合（喂 glance-heatmap 通用模板；列序即颜色顺序：running/treadmill/strength/elliptical/other）
-- 输出列: d w wd n(当日总场次) s0..s4(各类型当日时长·分钟, opacity 锚点) lb(悬停明细, 每场两行)；other=cycling/hiking/walking/stair_stepper
-- 明细结构: 标题行[时分 名称] / 数据行[距离 时长 心率] / 热量行[千卡 点数 地点], 场间空行
-- 窗口：全历史自然年（min年周一 .. 今年年末周日），每年固定 53 周框架；通用模板见 Myka2003/glance-heatmap（lifelog-years 多面板）。
WITH win AS (
  SELECT (date_trunc('week', date_trunc('year', (SELECT min(local_date) FROM activity.session)))::date) AS start_d,
         ((date_trunc('week', date_trunc('year', CURRENT_DATE) + INTERVAL '1 year' - INTERVAL '1 day') + INTERVAL '6 days')::date) AS end_d
),
days AS (
  SELECT (w.start_d + g) AS d FROM win w, generate_series(0, 3000) g WHERE (w.start_d + g) <= w.end_d
)
SELECT days.d::text AS d,
       floor(((days.d - (SELECT start_d FROM win))::int) / 7) AS w,
       (extract(isodow FROM days.d)::int - 1) AS wd,
       coalesce(cnt.n, 0) AS n,
       coalesce(cnt.running, 0) AS s0,
       coalesce(cnt.treadmill, 0) AS s1,
       coalesce(cnt.strength, 0) AS s2,
       coalesce(cnt.elliptical, 0) AS s3,
       coalesce(cnt.other, 0) AS s4,
       coalesce(meta.label, '') AS lb
FROM days
LEFT JOIN (
  SELECT local_date,
    count(*) AS n,
    coalesce(sum(duration_s) FILTER (WHERE activity_type = 'running') / 60.0, 0) AS running,
    coalesce(sum(duration_s) FILTER (WHERE activity_type = 'treadmill_running') / 60.0, 0) AS treadmill,
    coalesce(sum(duration_s) FILTER (WHERE activity_type = 'strength_training') / 60.0, 0) AS strength,
    coalesce(sum(duration_s) FILTER (WHERE activity_type = 'elliptical') / 60.0, 0) AS elliptical,
    coalesce(sum(duration_s) FILTER (WHERE activity_type NOT IN ('running','treadmill_running','strength_training','elliptical')) / 60.0, 0) AS other
  FROM activity.session GROUP BY local_date
) cnt ON cnt.local_date = days.d
LEFT JOIN (
  SELECT s.local_date,
    string_agg(
      concat_ws(chr(10),
        to_char(s.started_at AT TIME ZONE 'Asia/Hong_Kong','HH24:MI') || '  ' ||
          coalesce(nullif(split_part(s.activity_name,' - ',2),''), s.activity_name, s.activity_type),
        concat_ws('   ',
          CASE WHEN s.distance_m > 0 THEN round(s.distance_m/1000.0,1)::text || ' km' END,
          CASE WHEN s.duration_s > 0 THEN round(s.duration_s/60)::text || ' 分钟' END,
          CASE WHEN s.avg_hr IS NOT NULL THEN '♥ ' || round(s.avg_hr)::text || '/' || round(s.max_hr)::text END),
        concat_ws('   ',
          CASE WHEN s.calories > 0 THEN s.calories::int::text || ' 千卡' END,
          CASE WHEN pts.n > 0 THEN pts.n::text || ' 点' END,
          s.location_name)),
      chr(10) || chr(10) ORDER BY s.started_at) AS label
  FROM activity.session s
  LEFT JOIN (SELECT session_id, count(*) AS n FROM geo.track_points GROUP BY session_id) pts
    ON pts.session_id = s.id
  GROUP BY s.local_date
) meta ON meta.local_date = days.d
ORDER BY days.d;

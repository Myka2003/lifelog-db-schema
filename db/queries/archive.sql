SELECT id,kind,title,original,year,creator,platform,url,cov,events,lists FROM serving.archive_media ORDER BY id;
SELECT id,kind,day,pos,meters,seconds,hr,peak,kcal,sig,samples FROM serving.archive_sport ORDER BY pos;
SELECT id,kind,title,summary,language,day,url,related FROM serving.archive_engineering ORDER BY day DESC NULLS LAST,title;

-- 09_demo_queries.sql
-- Rapor ve sunum için 14 demo sorgusu (DESIGN.md bölüm 15). Veriyi değiştirmez, yalnızca okur.
-- Her sorgunun üstünde hangi SQL özelliğini gösterdiği yazılıdır.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

-- 1. Bir yarışmanın canlı sıralaması (oylamadaki "Hamur İşi Şöleni").
-- SQL özelliği: VIEW kullanımı (v_live_ranking içinde ROW_NUMBER() OVER (PARTITION BY ...) window function'ı),
-- alt sorguyla yarışma seçimi, ORDER BY.
PRINT N'--- 1. Canlı sıralama: oylamadaki yarışma';
SELECT lr.live_rank, lr.username, lr.recipe_title, lr.public_vote_count, lr.public_avg_score, lr.jury_avg_score, lr.final_score
FROM dbo.v_live_ranking lr
WHERE lr.competition_id = (SELECT MIN(cs.competition_id) FROM dbo.v_competition_status cs WHERE cs.status = N'voting')
ORDER BY lr.live_rank;
GO

-- 2. Güncel sezon liderlik tablosu.
-- SQL özelliği: VIEW (v_season_standings: GROUP BY + SUM + RANK() window function), skaler alt sorgu
-- (bugünün tarihini içeren sezon), LEFT JOIN ile rank_points eşleşmesi view içinde.
PRINT N'--- 2. Güncel sezon liderlik tablosu';
SELECT ss.season_rank, ss.username, ss.is_active, ss.total_points, ss.competitions_count, ss.wins
FROM dbo.v_season_standings ss
WHERE ss.season_id = (SELECT s.season_id FROM dbo.seasons s
                      WHERE CAST(SYSDATETIME() AS DATE) BETWEEN s.start_date AND s.end_date)
ORDER BY ss.season_rank, ss.username;
GO

-- 3. Tüm zamanlar liderlik tablosu, ilk 10.
-- SQL özelliği: TOP (n) WITH TIES (10. sıradaki eşitler de listelenir), VIEW içinde RANK() ve koşullu toplama (SUM(CASE ...)).
PRINT N'--- 3. Tüm zamanlar liderlik tablosu (ilk 10, eşitlikler dahil)';
SELECT TOP (10) WITH TIES gl.global_rank, gl.username, gl.full_name, gl.is_active,
       gl.total_points, gl.competitions_count, gl.wins, gl.podiums
FROM dbo.v_global_leaderboard gl
ORDER BY gl.global_rank;
GO

-- 4. En çok favorilenen 10 tarif.
-- SQL özelliği: INNER JOIN (3 tablo), GROUP BY + COUNT, TOP (n); eşit sayıda favoride recipe_id sırayı belirler.
PRINT N'--- 4. En çok favorilenen 10 tarif';
SELECT TOP (10) r.recipe_id, r.title, u.username AS author, COUNT(*) AS favorite_count
FROM dbo.favorites f
JOIN dbo.recipes r ON r.recipe_id = f.recipe_id
JOIN dbo.users u   ON u.user_id = r.user_id
GROUP BY r.recipe_id, r.title, u.username
ORDER BY favorite_count DESC, r.recipe_id;
GO

-- 5. Hiç yarışmaya katılmamış aktif kullanıcılar.
-- SQL özelliği: NOT EXISTS ile ilişkili (correlated) alt sorgu; katılımcı entries → recipes üzerinden bulunur (entries'te user_id yok, 3NF).
PRINT N'--- 5. Hiç yarışmaya katılmamış aktif kullanıcılar';
SELECT u.user_id, u.username, u.full_name, rl.role_name
FROM dbo.users u
JOIN dbo.roles rl ON rl.role_id = u.role_id
WHERE u.is_active = 1
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.entries e
      JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
      WHERE r.user_id = u.user_id
  )
ORDER BY u.user_id;
GO

-- 6. Belirli bir malzemeyi içeren VE belirli bir etiketi taşıyan tarifler ("Nohut" + "vegan").
-- SQL özelliği: iki ayrı EXISTS alt sorgusu (M:N bağlantı tabloları üzerinden), metin karşılaştırması (Türkçe collation, büyük/küçük harf duyarsız).
PRINT N'--- 6. Nohut içeren vegan tarifler';
SELECT r.recipe_id, r.title, cat.category_name, cu.cuisine_name, r.total_time_min
FROM dbo.recipes r
JOIN dbo.categories cat   ON cat.category_id = r.category_id
LEFT JOIN dbo.cuisines cu ON cu.cuisine_id = r.cuisine_id
WHERE EXISTS (SELECT 1 FROM dbo.recipe_ingredients ri JOIN dbo.ingredients i ON i.ingredient_id = ri.ingredient_id
              WHERE ri.recipe_id = r.recipe_id AND i.ingredient_name = N'nohut')
  AND EXISTS (SELECT 1 FROM dbo.recipe_tags rt JOIN dbo.tags t ON t.tag_id = rt.tag_id
              WHERE rt.recipe_id = r.recipe_id AND t.tag_name = N'vegan')
ORDER BY r.recipe_id;
GO

-- 7. Her kategoride en yüksek final puanlı (kesinleşmiş) katılım.
-- SQL özelliği: CTE (WITH) + window function ROW_NUMBER() OVER (PARTITION BY kategori ORDER BY puan DESC), en iyiyi seçmek için rn = 1.
PRINT N'--- 7. Her kategoride en yüksek final puanlı katılım';
WITH ranked AS (
    SELECT cat.category_name, r.title, u.username, c.title AS competition_title, cr.final_score, cr.final_rank,
           ROW_NUMBER() OVER (PARTITION BY r.category_id ORDER BY cr.final_score DESC, cr.entry_id) AS rn
    FROM dbo.competition_results cr
    JOIN dbo.entries e      ON e.entry_id = cr.entry_id
    JOIN dbo.recipes r      ON r.recipe_id = e.recipe_id
    JOIN dbo.categories cat ON cat.category_id = r.category_id
    JOIN dbo.users u        ON u.user_id = r.user_id
    JOIN dbo.competitions c ON c.competition_id = cr.competition_id
)
SELECT category_name, title, username, competition_title, final_score, final_rank
FROM ranked
WHERE rn = 1
ORDER BY final_score DESC;
GO

-- 8. Jüri ile halk oyunun en çok ayrıştığı katılımlar.
-- SQL özelliği: hesaplanan ifadeler (iki puanı 0–100 ölçeğine çevirme), ABS(), CROSS APPLY ile ara sonucu adlandırma, TOP (n).
PRINT N'--- 8. Jüri ile halk oyunun en çok ayrıştığı katılımlar';
SELECT TOP (5) es.entry_id, c.title AS competition_title, r.title AS recipe_title, u.username,
       x.public_100, x.jury_100, ABS(x.public_100 - x.jury_100) AS difference,
       CASE WHEN x.jury_100 > x.public_100 THEN N'jüri daha çok beğendi' ELSE N'halk daha çok beğendi' END AS who_liked_more
FROM dbo.v_entry_scores es
JOIN dbo.recipes r      ON r.recipe_id = es.recipe_id
JOIN dbo.users u        ON u.user_id = es.user_id
JOIN dbo.competitions c ON c.competition_id = es.competition_id
CROSS APPLY (SELECT CAST(es.public_avg_score / 5 * 100 AS DECIMAL(5,2)) AS public_100,
                    CAST(es.jury_avg_score / 10 * 100 AS DECIMAL(5,2)) AS jury_100) x
WHERE es.public_avg_score IS NOT NULL
  AND es.jury_avg_score IS NOT NULL
ORDER BY difference DESC;
GO

-- 9. Bir kullanıcının (mehmet.kara) takip ettiklerinin son tarifleri: akış.
-- SQL özelliği: kendine bağlanan M:N ilişki (follows: users → users) üzerinden JOIN, yalnızca yayınlanmış tarifler, TOP + ORDER BY tarih.
PRINT N'--- 9. mehmet.kara için akış (takip ettiklerinin son tarifleri)';
SELECT TOP (10) author.username AS author, r.title, cat.category_name, r.created_at
FROM dbo.users me
JOIN dbo.follows f       ON f.follower_id = me.user_id
JOIN dbo.users author    ON author.user_id = f.followed_id
JOIN dbo.recipes r       ON r.user_id = author.user_id
JOIN dbo.categories cat  ON cat.category_id = r.category_id
WHERE me.username = N'mehmet.kara'
  AND r.is_published = 1
ORDER BY r.created_at DESC;
GO

-- 10. Kategoriye göre ortalama toplam süre ve tarif sayısı (en az 3 tarifi olan kategoriler).
-- SQL özelliği: GROUP BY + AVG/COUNT/MIN/MAX, HAVING ile grup filtresi, hesaplanan sütun (total_time_min).
PRINT N'--- 10. Kategoriye göre ortalama toplam süre (en az 3 tarif)';
SELECT cat.category_name,
       COUNT(*)                                          AS recipe_count,
       CAST(AVG(CAST(r.total_time_min AS DECIMAL(7,2))) AS DECIMAL(7,1)) AS avg_total_min,
       MIN(r.total_time_min)                             AS min_total_min,
       MAX(r.total_time_min)                             AS max_total_min
FROM dbo.recipes r
JOIN dbo.categories cat ON cat.category_id = r.category_id
WHERE r.is_published = 1
GROUP BY cat.category_name
HAVING COUNT(*) >= 3
ORDER BY avg_total_min DESC;
GO

-- 11. Bir kullanıcının (ayse.yilmaz) rozetleri ve yarışma geçmişi.
-- SQL özelliği: LEFT JOIN (yarışmaya bağlı olmayan rozetlerde competition_id NULL), CTE ile kullanıcı seçimi,
-- LEFT JOIN ile kesinleşmemiş katılımlarda sonuç NULL; COALESCE ile durum metni.
PRINT N'--- 11a. ayse.yilmaz rozetleri';
WITH me AS (SELECT user_id FROM dbo.users WHERE username = N'ayse.yilmaz')
SELECT b.badge_name, b.description, c.title AS earned_in, ub.awarded_at
FROM me
JOIN dbo.user_badges ub     ON ub.user_id = me.user_id
JOIN dbo.badges b           ON b.badge_id = ub.badge_id
LEFT JOIN dbo.competitions c ON c.competition_id = ub.competition_id
ORDER BY ub.awarded_at, b.badge_id;

PRINT N'--- 11b. ayse.yilmaz yarışma geçmişi';
WITH me AS (SELECT user_id FROM dbo.users WHERE username = N'ayse.yilmaz')
SELECT s.season_name, c.title AS competition_title, r.title AS recipe_title, e.submitted_at,
       COALESCE(CAST(cr.final_rank AS NVARCHAR(10)), N'kesinleşmedi') AS final_rank,
       cr.final_score,
       ISNULL(rp.points, 0) AS season_points
FROM me
JOIN dbo.recipes r      ON r.user_id = me.user_id
JOIN dbo.entries e      ON e.recipe_id = r.recipe_id
JOIN dbo.competitions c ON c.competition_id = e.competition_id
JOIN dbo.seasons s      ON s.season_id = c.season_id
LEFT JOIN dbo.competition_results cr ON cr.entry_id = e.entry_id
LEFT JOIN dbo.rank_points rp         ON rp.rank_position = cr.final_rank
ORDER BY e.submitted_at;
GO

-- 12. Yarışma durumlarına göre yarışma sayıları.
-- SQL özelliği: tarihlerden hesaplanan durum (v_competition_status içinde CASE + SYSDATETIME()), GROUP BY + COUNT + SUM.
PRINT N'--- 12. Durumlara göre yarışma sayıları';
SELECT cs.status, COUNT(*) AS competition_count, SUM(cs.entry_count) AS total_entries
FROM dbo.v_competition_status cs
GROUP BY cs.status
ORDER BY CASE cs.status WHEN N'upcoming' THEN 1 WHEN N'open' THEN 2 WHEN N'voting' THEN 3 WHEN N'closed' THEN 4 ELSE 5 END;
GO

-- 13. Topluluğun en çok takip edilen 10 kullanıcısı ve profil istatistikleri.
-- SQL özelliği: VIEW (v_user_stats: her sayım ayrı ilişkili alt sorguyla, JOIN çoğaltması olmadan), TOP (n) WITH TIES.
PRINT N'--- 13. En çok takip edilen 10 kullanıcı (profil istatistikleri)';
SELECT TOP (10) WITH TIES us.username, us.role_name, us.is_active, us.follower_count, us.following_count,
       us.published_recipe_count, us.favorites_received, us.entry_count, us.badge_count
FROM dbo.v_user_stats us
ORDER BY us.follower_count DESC;
GO

-- 14. Kesinleşmemiş yarışmalarda jüri puanlama ilerlemesi: kesinleştirmeden önce eksik jüri puanı var mı?
-- SQL özelliği: VIEW üzerine VIEW (v_judging_progress, v_competition_status'u kullanır), CROSS JOIN ile kriter sayısı,
-- LEFT JOIN + ISNULL ile hiç puan vermemiş jüriler, yüzde hesabı.
PRINT N'--- 14. Kesinleşmemiş yarışmalarda jüri puanlama ilerlemesi';
SELECT jp.competition_id, jp.competition_title, jp.status, jp.judge_username,
       jp.expected_scores, jp.given_scores, jp.missing_scores, jp.completion_pct
FROM dbo.v_judging_progress jp
WHERE jp.status <> N'finalized'
ORDER BY jp.competition_id, jp.judge_username;
GO

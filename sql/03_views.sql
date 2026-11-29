-- 03_views.sql
-- 8 view: yarışma durumu, katılım puanları, canlı sıralama, sezon ve tüm zamanlar liderlik tabloları, tarif özeti,
-- kullanıcı istatistikleri ve jüri puanlama ilerlemesi.
-- Puanlama formülü yalnızca v_entry_scores içinde yazılır (DESIGN.md bölüm 8 ve 9); diğer view'lar ve prosedürler onu kullanır.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

-- v_competition_status: her yarışmanın tarihlerden hesaplanan durumu ve katılım sayısı.
-- Durumlar: upcoming (başvuru başlamadı), open (başvuruda), voting (oylamada), closed (oylama bitti, kesinleşmedi), finalized.
-- Dönem sınırları trigger'larla aynıdır: başlangıç dahil, bitiş hariç.
CREATE OR ALTER VIEW dbo.v_competition_status
AS
SELECT
    c.competition_id,
    c.season_id,
    s.season_name,
    c.title,
    c.theme,
    c.category_id,
    c.submission_start,
    c.submission_end,
    c.voting_end,
    c.jury_weight,
    c.max_entries,
    c.is_finalized,
    CAST(CASE
        WHEN c.is_finalized = 1                   THEN N'finalized'
        WHEN SYSDATETIME() < c.submission_start   THEN N'upcoming'
        WHEN SYSDATETIME() < c.submission_end     THEN N'open'
        WHEN SYSDATETIME() < c.voting_end         THEN N'voting'
        ELSE N'closed'
    END AS NVARCHAR(10)) AS status,
    (SELECT COUNT(*) FROM dbo.entries e WHERE e.competition_id = c.competition_id) AS entry_count
FROM dbo.competitions c
JOIN dbo.seasons s ON s.season_id = c.season_id;
GO

-- v_entry_scores: her katılımın halk oyu ortalaması (1–5), kriter ağırlıklı jüri ortalaması (1–10) ve 0–100 final puanı.
-- Oylar ve jüri puanları ayrı ayrı gruplanıp birleştirilir; böylece JOIN satırları çoğaltmaz.
-- final_score yuvarlanmamış ortalamalardan hesaplanır ve 2 ondalığa yuvarlanır.
CREATE OR ALTER VIEW dbo.v_entry_scores
AS
SELECT
    e.entry_id,
    e.competition_id,
    e.recipe_id,
    r.user_id,
    e.submitted_at,
    ISNULL(v.vote_count, 0)                         AS public_vote_count,
    CAST(ROUND(v.avg_score, 2) AS DECIMAL(4,2))     AS public_avg_score,
    CAST(ROUND(j.avg_score, 2) AS DECIMAL(4,2))     AS jury_avg_score,
    CAST(ROUND(
        CASE
            WHEN v.avg_score IS NULL AND j.avg_score IS NULL THEN 0
            WHEN j.avg_score IS NULL THEN v.avg_score / 5 * 100
            WHEN v.avg_score IS NULL THEN j.avg_score / 10 * 100
            ELSE c.jury_weight * (j.avg_score / 10 * 100)
               + (1 - c.jury_weight) * (v.avg_score / 5 * 100)
        END, 2) AS DECIMAL(5,2))                    AS final_score
FROM dbo.entries e
JOIN dbo.recipes r      ON r.recipe_id = e.recipe_id
JOIN dbo.competitions c ON c.competition_id = e.competition_id
LEFT JOIN (
    -- Halk oyu: sayı ve ortalama (TINYINT ortalaması tamsayıya yuvarlanmasın diye DECIMAL'e çevrilir).
    SELECT vo.entry_id,
           COUNT(*)                                  AS vote_count,
           AVG(CAST(vo.score AS DECIMAL(9,4)))       AS avg_score
    FROM dbo.votes vo
    GROUP BY vo.entry_id
) v ON v.entry_id = e.entry_id
LEFT JOIN (
    -- Jüri: tüm judge_scores satırları üzerinden kriter ağırlıklı ortalama.
    SELECT js.entry_id,
           SUM(js.score * jc.weight) / SUM(jc.weight) AS avg_score
    FROM dbo.judge_scores js
    JOIN dbo.judging_criteria jc ON jc.criterion_id = js.criterion_id
    GROUP BY js.entry_id
) j ON j.entry_id = e.entry_id;
GO

-- v_live_ranking: v_entry_scores + yarışma içindeki canlı sıra + tarif başlığı ve kullanıcı adı.
-- Sıralama: final_score ↓, public_vote_count ↓, submitted_at ↑, entry_id ↑. ROW_NUMBER her dereceyi tekil yapar.
CREATE OR ALTER VIEW dbo.v_live_ranking
AS
SELECT
    es.entry_id,
    es.competition_id,
    es.recipe_id,
    r.title    AS recipe_title,
    es.user_id,
    u.username,
    es.submitted_at,
    es.public_vote_count,
    es.public_avg_score,
    es.jury_avg_score,
    es.final_score,
    ROW_NUMBER() OVER (
        PARTITION BY es.competition_id
        ORDER BY es.final_score DESC, es.public_vote_count DESC, es.submitted_at ASC, es.entry_id ASC
    ) AS live_rank
FROM dbo.v_entry_scores es
JOIN dbo.recipes r ON r.recipe_id = es.recipe_id
JOIN dbo.users u   ON u.user_id = es.user_id;
GO

-- v_season_standings: sezon × kullanıcı liderlik tablosu, yalnızca kesinleşmiş sonuçlardan.
-- Puan rank_points tablosundan gelir (eşleşme yoksa 0). Pasif kullanıcılar görünür, is_active ile işaretlenir.
CREATE OR ALTER VIEW dbo.v_season_standings
AS
SELECT
    agg.season_id,
    s.season_name,
    agg.user_id,
    u.username,
    u.is_active,
    agg.total_points,
    agg.competitions_count,
    agg.wins,
    RANK() OVER (PARTITION BY agg.season_id ORDER BY agg.total_points DESC) AS season_rank
FROM (
    SELECT
        c.season_id,
        r.user_id,
        SUM(ISNULL(rp.points, 0))                          AS total_points,
        COUNT(DISTINCT cr.competition_id)                  AS competitions_count,
        SUM(CASE WHEN cr.final_rank = 1 THEN 1 ELSE 0 END) AS wins
    FROM dbo.competition_results cr
    JOIN dbo.entries e      ON e.entry_id = cr.entry_id
    JOIN dbo.recipes r      ON r.recipe_id = e.recipe_id
    JOIN dbo.competitions c ON c.competition_id = cr.competition_id
    LEFT JOIN dbo.rank_points rp ON rp.rank_position = cr.final_rank
    GROUP BY c.season_id, r.user_id
) agg
JOIN dbo.seasons s ON s.season_id = agg.season_id
JOIN dbo.users u   ON u.user_id = agg.user_id;
GO

-- v_global_leaderboard: kullanıcı bazında tüm zamanlar liderlik tablosu (kesinleşmiş sonuçlar).
-- Toplam puan, yarışma sayısı, birincilik, podyum (ilk 3) ve genel sıra. Pasif kullanıcılar is_active ile işaretlenir.
CREATE OR ALTER VIEW dbo.v_global_leaderboard
AS
SELECT
    agg.user_id,
    u.username,
    u.full_name,
    u.is_active,
    agg.total_points,
    agg.competitions_count,
    agg.wins,
    agg.podiums,
    RANK() OVER (ORDER BY agg.total_points DESC) AS global_rank
FROM (
    SELECT
        r.user_id,
        SUM(ISNULL(rp.points, 0))                           AS total_points,
        COUNT(DISTINCT cr.competition_id)                   AS competitions_count,
        SUM(CASE WHEN cr.final_rank = 1  THEN 1 ELSE 0 END) AS wins,
        SUM(CASE WHEN cr.final_rank <= 3 THEN 1 ELSE 0 END) AS podiums
    FROM dbo.competition_results cr
    JOIN dbo.entries e ON e.entry_id = cr.entry_id
    JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
    LEFT JOIN dbo.rank_points rp ON rp.rank_position = cr.final_rank
    GROUP BY r.user_id
) agg
JOIN dbo.users u ON u.user_id = agg.user_id;
GO

-- v_recipe_overview: tarif özeti; yazar, kategori, mutfak, süre, zorluk, favori ve (silinmemiş) yorum sayısı, etiketler.
-- Sayımlar alt sorgularla yapılır, böylece favori/yorum/etiket JOIN'leri birbirini çoğaltmaz.
CREATE OR ALTER VIEW dbo.v_recipe_overview
AS
SELECT
    r.recipe_id,
    r.title,
    r.user_id,
    u.username     AS author_username,
    r.category_id,
    cat.category_name,
    r.cuisine_id,
    cu.cuisine_name,
    r.total_time_min,
    r.difficulty,
    r.servings,
    r.is_published,
    r.created_at,
    (SELECT COUNT(*) FROM dbo.favorites f WHERE f.recipe_id = r.recipe_id) AS favorite_count,
    (SELECT COUNT(*) FROM dbo.comments cm
      WHERE cm.recipe_id = r.recipe_id AND cm.is_deleted = 0)              AS comment_count,
    (SELECT STRING_AGG(t.tag_name, N', ') WITHIN GROUP (ORDER BY t.tag_name)
       FROM dbo.recipe_tags rt
       JOIN dbo.tags t ON t.tag_id = rt.tag_id
      WHERE rt.recipe_id = r.recipe_id)                                    AS tags
FROM dbo.recipes r
JOIN dbo.users u           ON u.user_id = r.user_id
JOIN dbo.categories cat    ON cat.category_id = r.category_id
LEFT JOIN dbo.cuisines cu  ON cu.cuisine_id = r.cuisine_id;
GO

-- v_user_stats: kullanıcı profil istatistikleri; yayınlanmış/taslak tarif, takipçi/takip, aldığı favori, (silinmemiş) yorum,
-- katılım, verdiği oy ve rozet sayısı. Sayımlar ayrı alt sorgularla yapılır, böylece JOIN'ler birbirini çoğaltmaz.
-- Pasif kullanıcılar da listelenir, is_active ile işaretlenir.
CREATE OR ALTER VIEW dbo.v_user_stats
AS
SELECT
    u.user_id,
    u.username,
    u.full_name,
    rl.role_name,
    u.is_active,
    u.created_at,
    (SELECT COUNT(*) FROM dbo.recipes r
      WHERE r.user_id = u.user_id AND r.is_published = 1)                  AS published_recipe_count,
    (SELECT COUNT(*) FROM dbo.recipes r
      WHERE r.user_id = u.user_id AND r.is_published = 0)                  AS draft_recipe_count,
    (SELECT COUNT(*) FROM dbo.follows f WHERE f.followed_id = u.user_id)    AS follower_count,
    (SELECT COUNT(*) FROM dbo.follows f WHERE f.follower_id = u.user_id)    AS following_count,
    (SELECT COUNT(*) FROM dbo.favorites fv
       JOIN dbo.recipes r ON r.recipe_id = fv.recipe_id
      WHERE r.user_id = u.user_id)                                          AS favorites_received,
    (SELECT COUNT(*) FROM dbo.comments cm
      WHERE cm.user_id = u.user_id AND cm.is_deleted = 0)                   AS comment_count,
    (SELECT COUNT(*) FROM dbo.entries e
       JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
      WHERE r.user_id = u.user_id)                                          AS entry_count,
    (SELECT COUNT(*) FROM dbo.votes v WHERE v.voter_id = u.user_id)         AS votes_cast,
    (SELECT COUNT(*) FROM dbo.user_badges ub WHERE ub.user_id = u.user_id)  AS badge_count
FROM dbo.users u
JOIN dbo.roles rl ON rl.role_id = u.role_id;
GO

-- v_judging_progress: yarışma × jüri bazında puanlama ilerlemesi.
-- Beklenen puan sayısı = yarışmanın katılım sayısı × kriter sayısı; verilen = jürinin o yarışmadaki judge_scores satırları.
-- Oylama dönemindeki ya da kesinleşmeyi bekleyen yarışmalarda eksik jüri puanlarını kesinleştirmeden önce görmek için kullanılır.
CREATE OR ALTER VIEW dbo.v_judging_progress
AS
SELECT
    cs.competition_id,
    cs.title                                          AS competition_title,
    cs.status,
    cj.judge_id,
    u.username                                        AS judge_username,
    cs.entry_count * k.criteria_count                 AS expected_scores,
    ISNULL(g.given_scores, 0)                         AS given_scores,
    cs.entry_count * k.criteria_count - ISNULL(g.given_scores, 0) AS missing_scores,
    CAST(CASE WHEN cs.entry_count * k.criteria_count = 0 THEN 0
              ELSE 100.0 * ISNULL(g.given_scores, 0) / (cs.entry_count * k.criteria_count)
         END AS DECIMAL(4,1))                         AS completion_pct
FROM dbo.v_competition_status cs
JOIN dbo.competition_judges cj ON cj.competition_id = cs.competition_id
JOIN dbo.users u               ON u.user_id = cj.judge_id
CROSS JOIN (SELECT COUNT(*) AS criteria_count FROM dbo.judging_criteria) k
LEFT JOIN (
    -- Jürinin yarışmadaki puan sayısı (judge_scores'ta competition_id yok, entries üzerinden bulunur).
    SELECT e.competition_id, js.judge_id, COUNT(*) AS given_scores
    FROM dbo.judge_scores js
    JOIN dbo.entries e ON e.entry_id = js.entry_id
    GROUP BY e.competition_id, js.judge_id
) g ON g.competition_id = cs.competition_id
   AND g.judge_id = cj.judge_id;
GO

PRINT N'8 view oluşturuldu.';
GO

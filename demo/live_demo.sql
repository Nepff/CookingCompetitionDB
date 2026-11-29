-- live_demo.sql
-- Sunum script'i: "Meze ve Salata Günleri" (yarışma 8, closed) canlı olarak kesinleştirilir ve sonuçları gösterilir.
-- DİKKAT: Veriyi kalıcı olarak değiştirir (yarışma 8 kesinleşir, rozetler verilir). run_all.ps1 bu dosyayı ÇALIŞTIRMAZ.
-- Tekrar göstermek için veritabanını run_all.ps1 ile yeniden kurun.
-- Çalıştırma: sqlcmd -S localhost\EBY2100005689 -E -C -b -f 65001 -i demo\live_demo.sql   (ya da SSMS'te adım adım)

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

-- Yarışma 8 zaten kesinleşmişse demo tekrar çalışmaz; veritabanını yeniden kurmak gerekir.
IF EXISTS (SELECT 1 FROM dbo.competitions WHERE competition_id = 8 AND is_finalized = 1)
BEGIN
    RAISERROR(N'Yarışma 8 zaten kesinleşmiş. Demoyu tekrar göstermek için run_all.ps1 ile veritabanını yeniden kurun.', 16, 1);
    SET NOEXEC ON;
END;
GO

/* ---------------------------------------------------------------------
   Adım 1: Yarışma 8'in durumu: oylama bitti ama henüz kesinleşmedi (closed)
   --------------------------------------------------------------------- */
PRINT N'=== Adım 1: Yarışma 8 oylaması bitti, durumu closed';
SELECT competition_id, title, status, entry_count, submission_end, voting_end, is_finalized
FROM dbo.v_competition_status
WHERE competition_id = 8;
GO

/* ---------------------------------------------------------------------
   Adım 2: Canlı sıralama (v_live_ranking: formül v_entry_scores içinde, sıra ROW_NUMBER ile)
   --------------------------------------------------------------------- */
PRINT N'=== Adım 2: Canlı sıralama (henüz resmi değil)';
SELECT live_rank, username, recipe_title, public_vote_count, public_avg_score, jury_avg_score, final_score
FROM dbo.v_live_ranking
WHERE competition_id = 8
ORDER BY live_rank;

PRINT N'Kesinleşmeden önce competition_results tablosunda bu yarışmaya ait satır sayısı:';
SELECT COUNT(*) AS result_rows FROM dbo.competition_results WHERE competition_id = 8;
GO

/* ---------------------------------------------------------------------
   Adım 3: Kesinleştirme. Tek transaction: sonuçları dondurur, is_finalized = 1, rozetleri verir, sonucu döndürür.
   --------------------------------------------------------------------- */
PRINT N'=== Adım 3: EXEC dbo.usp_finalize_competition @competition_id = 8';
EXEC dbo.usp_finalize_competition @competition_id = 8;
GO

/* ---------------------------------------------------------------------
   Adım 4: Sonuçlar artık resmi: durum finalized, competition_results dolu, sezon puanları rank_points'ten
   --------------------------------------------------------------------- */
PRINT N'=== Adım 4: Resmi sonuçlar ve kazanılan sezon puanları';
SELECT cs.status, cr.final_rank, u.username, r.title AS recipe_title, cr.final_score, ISNULL(rp.points, 0) AS season_points
FROM dbo.competition_results cr
JOIN dbo.v_competition_status cs ON cs.competition_id = cr.competition_id
JOIN dbo.entries e ON e.entry_id = cr.entry_id
JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
JOIN dbo.users u   ON u.user_id = r.user_id
LEFT JOIN dbo.rank_points rp ON rp.rank_position = cr.final_rank
WHERE cr.competition_id = 8
ORDER BY cr.final_rank;
GO

/* ---------------------------------------------------------------------
   Adım 5: Bu yarışmada verilen rozetler (kullanıcıda zaten olan rozet tekrar verilmez)
   --------------------------------------------------------------------- */
PRINT N'=== Adım 5: Yarışma 8''de verilen rozetler';
SELECT u.username, b.badge_name, b.description
FROM dbo.user_badges ub
JOIN dbo.users u  ON u.user_id = ub.user_id
JOIN dbo.badges b ON b.badge_id = ub.badge_id
WHERE ub.competition_id = 8
ORDER BY b.badge_id, u.username;
GO

/* ---------------------------------------------------------------------
   Adım 6: Güncel sezon sıralaması (yarışma 8'in puanları eklendi)
   --------------------------------------------------------------------- */
PRINT N'=== Adım 6: Güncel sezon liderlik tablosu (ilk 10)';
SELECT TOP (10) season_rank, username, is_active, total_points, competitions_count, wins
FROM dbo.v_season_standings
WHERE season_id = (SELECT season_id FROM dbo.seasons WHERE CAST(SYSDATETIME() AS DATE) BETWEEN start_date AND end_date)
ORDER BY season_rank, username;
GO

/* ---------------------------------------------------------------------
   Adım 7: İş kuralı gösterimi: kullanıcı kendi katılımına oy veremez (trg_votes_validate, 50020)
   mehmet.kara, oylamadaki "Hamur İşi Şöleni" yarışmasındaki kendi Su böreği katılımına oy vermeyi dener.
   --------------------------------------------------------------------- */
PRINT N'=== Adım 7: mehmet.kara kendi katılımına oy vermeyi deniyor';
DECLARE @voter INT = (SELECT user_id FROM dbo.users WHERE username = N'mehmet.kara');
DECLARE @entry INT = (SELECT e.entry_id
                      FROM dbo.entries e
                      JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
                      JOIN dbo.v_competition_status cs ON cs.competition_id = e.competition_id
                      WHERE r.user_id = @voter AND cs.status = N'voting');
IF @entry IS NULL
    PRINT N'Gösterim atlandı: mehmet.kara''nın oylamadaki bir yarışmada katılımı bulunamadı.';
ELSE
BEGIN
    BEGIN TRY
        EXEC dbo.usp_cast_vote @voter_id = @voter, @entry_id = @entry, @score = 5;
        PRINT N'BEKLENMEDİK: oy kabul edildi.';
    END TRY
    BEGIN CATCH
        SELECT ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;
        -- Yalnızca 50020 beklenen hatadır; başka bir hata ayrıca belirtilir.
        IF ERROR_NUMBER() = 50020
            PRINT CONCAT(N'Beklenen hata alındı: ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
        ELSE
            PRINT CONCAT(N'BEKLENMEDİK hata: ', ERROR_NUMBER(), N' - ', ERROR_MESSAGE());
    END CATCH;
END;
GO

SET NOEXEC OFF;
GO

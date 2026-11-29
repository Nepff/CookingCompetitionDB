-- 08_tests.sql
-- Örnek verili veritabanında (06 + 07 sonrası) çalışan testler:
--   * Bölüm 7'deki her hata kodu için bir negatif test (beklenen ERROR_NUMBER() ile PASS/FAIL), ayrıca CHECK/PK/FK kısıt testleri.
--   * Pozitif testler: açık bir transaction içinde işlem yapılır, sonuç doğrulanır, ardından ROLLBACK edilir.
--   * Negatif testler de transaction içinde çalışır; hata beklenirken işlem başarılı olsa bile ROLLBACK edilir.
--   * Başta ve sonda tüm tabloların satır sayısı ve içerik sağlaması (checksum) karşılaştırılır: veri değişmemiş olmalı.
-- Geri alınan INSERT'ler identity sayaçlarını ilerletir; sayaçlar sonda testten önceki değerlerine geri alınır.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

/* =====================================================================
   0. Hazırlık: sonuç tablosu, veri anlık görüntüsü ve test yardımcıları
   ===================================================================== */

IF OBJECT_ID(N'tempdb..#results')  IS NOT NULL DROP TABLE #results;
IF OBJECT_ID(N'tempdb..#snapshot') IS NOT NULL DROP TABLE #snapshot;
IF OBJECT_ID(N'tempdb..#final')    IS NOT NULL DROP TABLE #final;

CREATE TABLE #results (id INT IDENTITY, grp NVARCHAR(20), test NVARCHAR(200), outcome NVARCHAR(10), detail NVARCHAR(400));

-- Her tablonun satır sayısı, içerik sağlaması ve identity sayacı; phase = N'önce' / N'sonra'.
CREATE TABLE #snapshot (phase NVARCHAR(10), table_name SYSNAME, row_count BIGINT, content_checksum INT, ident_current DECIMAL(38,0));

-- usp_finalize_competition sonuç kümesini yakalamak için.
CREATE TABLE #final (final_rank INT, entry_id INT, recipe_id INT, recipe_title NVARCHAR(150), user_id INT, username NVARCHAR(30),
                     public_vote_count INT, public_avg_score DECIMAL(4,2), jury_avg_score DECIMAL(4,2), final_score DECIMAL(5,2));
GO

-- Tüm kullanıcı tablolarının anlık görüntüsünü alır (dinamik SQL, sys.tables üzerinden).
CREATE OR ALTER PROCEDURE #take_snapshot @phase NVARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @sql NVARCHAR(MAX) = N'';
    SELECT @sql += N'INSERT #snapshot SELECT @phase, N''' + t.name + N''', COUNT_BIG(*), CHECKSUM_AGG(BINARY_CHECKSUM(*)), '
                 + N'IDENT_CURRENT(N''dbo.' + t.name + N''') FROM dbo.' + QUOTENAME(t.name) + N';' + CHAR(10)
    FROM sys.tables t
    WHERE t.is_ms_shipped = 0;
    EXEC sys.sp_executesql @sql, N'@phase NVARCHAR(10)', @phase = @phase;
END;
GO

-- Negatif test: SQL'i bir transaction içinde çalıştırır, beklenen hata kodunu doğrular, her durumda geri alır.
CREATE OR ALTER PROCEDURE #expect_error @grp NVARCHAR(20), @test NVARCHAR(200), @code INT, @sql NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC sys.sp_executesql @sql;
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT #results (grp, test, outcome, detail) VALUES (@grp, @test, N'FAIL', N'Hata bekleniyordu, oluşmadı (işlem geri alındı)');
    END TRY
    BEGIN CATCH
        DECLARE @n INT = ERROR_NUMBER(), @m NVARCHAR(4000) = ERROR_MESSAGE();
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT #results (grp, test, outcome, detail)
        VALUES (@grp, @test, CASE WHEN @n = @code THEN N'PASS' ELSE N'FAIL' END, CONCAT(@n, N': ', @m));
    END CATCH;
END;
GO

-- Pozitif test: SQL'i açık bir transaction içinde çalıştırır ve sonunda ROLLBACK eder.
-- SQL içindeki doğrulamalar başarısız olursa THROW 51000 ile test FAIL olur.
CREATE OR ALTER PROCEDURE #expect_ok @grp NVARCHAR(20), @test NVARCHAR(200), @sql NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC sys.sp_executesql @sql;
        ROLLBACK TRANSACTION;
        INSERT #results (grp, test, outcome, detail) VALUES (@grp, @test, N'PASS', N'işlem geri alındı');
    END TRY
    BEGIN CATCH
        DECLARE @n INT = ERROR_NUMBER(), @m NVARCHAR(4000) = ERROR_MESSAGE();
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT #results (grp, test, outcome, detail) VALUES (@grp, @test, N'FAIL', CONCAT(@n, N': ', @m));
    END CATCH;
END;
GO

-- Başlangıç anlık görüntüsü.
EXEC #take_snapshot @phase = N'önce';
GO

/* =====================================================================
   1. Negatif testler: her hata kodu için bir test
   Örnek veri: yarışma 1–4 kesinleşmiş, 5 oylamada (jüri 4, 5), 6 başvuruda (jüri 4, 7; sınır 8; 5 katılım),
   7 başlamadı (jüri 5, 6), 8 oylaması bitti ama kesinleşmedi (closed). Kullanıcı 29 ve 30 pasif.
   ===================================================================== */

-- trg_competitions_validate
EXEC #expect_error N'yarışma', N'50001 admin olmayan kullanıcı yarışma oluşturamaz', 50001,
 N'INSERT INTO dbo.competitions (season_id, created_by, title, theme, submission_start, submission_end, voting_end)
   VALUES (2, 8, N''Yetkisiz'', N''t'', SYSDATETIME(), DATEADD(DAY, 5, SYSDATETIME()), DATEADD(DAY, 10, SYSDATETIME()));';
EXEC #expect_error N'yarışma', N'50002 yarışma tarihleri sezon dışında (2026 Bahar sezonuna bugünün tarihi)', 50002,
 N'INSERT INTO dbo.competitions (season_id, created_by, title, theme, submission_start, submission_end, voting_end)
   VALUES (1, 1, N''Sezon dışı'', N''t'', SYSDATETIME(), DATEADD(DAY, 5, SYSDATETIME()), DATEADD(DAY, 10, SYSDATETIME()));';
EXEC #expect_error N'yarışma', N'50003 kesinleşmiş yarışma değiştirilemez', 50003,
 N'UPDATE dbo.competitions SET title = N''Yeni başlık'' WHERE competition_id = 1;';

-- trg_seasons_validate
EXEC #expect_error N'sezon', N'50004 güncel sezonla çakışan sezon', 50004,
 N'INSERT INTO dbo.seasons (season_name, start_date, end_date)
   VALUES (N''Çakışan sezon'', CAST(SYSDATETIME() AS DATE), DATEADD(DAY, 10, CAST(SYSDATETIME() AS DATE)));';
EXEC #expect_error N'sezon', N'50005 sezonu daraltmak yarışma 7''yi dışarıda bırakır', 50005,
 N'UPDATE dbo.seasons SET end_date = DATEADD(DAY, 10, CAST(SYSDATETIME() AS DATE)) WHERE season_id = 2;';

-- trg_entries_validate
EXEC #expect_error N'katılım', N'50010 oylamadaki yarışmaya katılım (usp_submit_entry)', 50010,
 N'EXEC dbo.usp_submit_entry @competition_id = 5, @recipe_id = 33;';
EXEC #expect_error N'katılım', N'50011 taslak tarif katılamaz', 50011,
 N'EXEC dbo.usp_submit_entry @competition_id = 6, @recipe_id = 41;';
EXEC #expect_error N'katılım', N'50012 pasif kullanıcının tarifi katılamaz', 50012,
 N'EXEC dbo.usp_submit_entry @competition_id = 6, @recipe_id = 6;';
EXEC #expect_error N'katılım', N'50013 kullanıcı yarışmaya ikinci tarifle katılamaz', 50013,
 N'EXEC dbo.usp_submit_entry @competition_id = 6, @recipe_id = 12;';
EXEC #expect_error N'katılım', N'50014 tarif yarışmanın kategorisinde değil (geçici tatlı yarışmasına çorba)', 50014,
 N'INSERT INTO dbo.competitions (season_id, created_by, category_id, title, theme, submission_start, submission_end, voting_end)
   VALUES (2, 1, 5, N''Geçici tatlı yarışması'', N''t'', DATEADD(DAY, -1, SYSDATETIME()), DATEADD(DAY, 5, SYSDATETIME()), DATEADD(DAY, 10, SYSDATETIME()));
   DECLARE @c INT = SCOPE_IDENTITY();
   INSERT INTO dbo.entries (competition_id, recipe_id) VALUES (@c, 1);';
EXEC #expect_error N'katılım', N'50015 yarışmanın jürisi katılamaz', 50015,
 N'EXEC dbo.usp_submit_entry @competition_id = 6, @recipe_id = 31;';
EXEC #expect_error N'katılım', N'50016 max_entries aşılamaz (tek ifadede 4 katılım, 5 + 4 > 8)', 50016,
 N'INSERT INTO dbo.entries (competition_id, recipe_id) VALUES (6, 1), (6, 2), (6, 7), (6, 8);';
EXEC #expect_error N'katılım', N'50017 kesinleşmiş yarışmaya katılım eklenemez', 50017,
 N'INSERT INTO dbo.entries (competition_id, recipe_id, submitted_at) VALUES (1, 13, ''2026-03-10T12:00:00'');';

-- trg_votes_validate
EXEC #expect_error N'oy', N'50020 kullanıcı kendi katılımına oy veremez', 50020,
 N'EXEC dbo.usp_cast_vote @voter_id = 9, @entry_id = 501, @score = 5;';
EXEC #expect_error N'oy', N'50021 başvurudaki yarışmada oy verilemez', 50021,
 N'EXEC dbo.usp_cast_vote @voter_id = 8, @entry_id = 601, @score = 5;';
EXEC #expect_error N'oy', N'50022 pasif kullanıcı oy veremez', 50022,
 N'EXEC dbo.usp_cast_vote @voter_id = 30, @entry_id = 502, @score = 4;';
EXEC #expect_error N'oy', N'50023 yarışmanın jürisi halk oyu kullanamaz', 50023,
 N'EXEC dbo.usp_cast_vote @voter_id = 4, @entry_id = 502, @score = 4;';
EXEC #expect_error N'oy', N'50024 kesinleşmiş yarışmada oy değiştirilemez', 50024,
 N'UPDATE dbo.votes SET score = 1 WHERE entry_id = 101;';

-- trg_competition_judges_validate
EXEC #expect_error N'jüri', N'50030 katılımcı jüri olamaz', 50030,
 N'INSERT INTO dbo.competition_judges (competition_id, judge_id) VALUES (5, 9);';
EXEC #expect_error N'jüri', N'50031 pasif kullanıcı jüri olamaz', 50031,
 N'INSERT INTO dbo.competition_judges (competition_id, judge_id) VALUES (7, 30);';
EXEC #expect_error N'jüri', N'50032 kesinleşmiş yarışmaya jüri atanamaz', 50032,
 N'INSERT INTO dbo.competition_judges (competition_id, judge_id) VALUES (1, 10);';

-- trg_judge_scores_validate
EXEC #expect_error N'jüri puanı', N'50035 atanmamış jüri puan veremez', 50035,
 N'EXEC dbo.usp_score_entry @judge_id = 6, @entry_id = 502, @criterion_id = 1, @score = 8;';
EXEC #expect_error N'jüri puanı', N'50036 başvurudaki yarışmada jüri puanı verilemez', 50036,
 N'EXEC dbo.usp_score_entry @judge_id = 4, @entry_id = 601, @criterion_id = 1, @score = 8;';
EXEC #expect_error N'jüri puanı', N'50037 kesinleşmiş yarışmada jüri puanı değiştirilemez', 50037,
 N'UPDATE dbo.judge_scores SET score = 1 WHERE entry_id = 101;';

-- trg_comments_validate
EXEC #expect_error N'yorum', N'50040 başka tarifteki yoruma yanıt verilemez', 50040,
 N'DECLARE @p INT = (SELECT MIN(comment_id) FROM dbo.comments WHERE recipe_id <> 2);
   INSERT INTO dbo.comments (recipe_id, user_id, parent_comment_id, content) VALUES (2, 8, @p, N''Yanlış yere yanıt'');';

-- usp_finalize_competition
EXEC #expect_error N'kesinleştirme', N'50050 oylama bitmeden kesinleştirilemez', 50050,
 N'EXEC dbo.usp_finalize_competition @competition_id = 5;';
EXEC #expect_error N'kesinleştirme', N'50051 yarışma zaten kesinleşmiş', 50051,
 N'EXEC dbo.usp_finalize_competition @competition_id = 1;';
EXEC #expect_error N'kesinleştirme', N'50052 yarışma bulunamadı', 50052,
 N'EXEC dbo.usp_finalize_competition @competition_id = 9999;';

-- usp_deactivate_user
EXEC #expect_error N'kullanıcı', N'50060 kullanıcı zaten pasif', 50060,
 N'EXEC dbo.usp_deactivate_user @user_id = 29;';

-- trg_recipes_validate (tarif 1 yalnızca kesinleşmiş yarışma 1'de; tarif 26 oylamadaki yarışma 5'te, kategori Hamur işi)
EXEC #expect_error N'tarif', N'50018 yarışmaya katılmış tarifin sahibi değiştirilemez', 50018,
 N'UPDATE dbo.recipes SET user_id = 9 WHERE recipe_id = 1;';
EXEC #expect_error N'tarif', N'50019 oylamadaki yarışmada katılımı olan tarif taslağa çekilemez', 50019,
 N'UPDATE dbo.recipes SET is_published = 0 WHERE recipe_id = 26;';
EXEC #expect_error N'tarif', N'50019 kategorili yarışmadaki tarif başka kategoriye taşınamaz', 50019,
 N'UPDATE dbo.recipes SET category_id = 2 WHERE recipe_id = 26;';

-- Silme kuralları (yarışma 1 kesinleşmiş; yarışma 5'te jüri 4 ve 5 puan verdi)
EXEC #expect_error N'silme', N'50024 kesinleşmiş yarışmanın oyu silinemez', 50024,
 N'DELETE FROM dbo.votes WHERE entry_id = 101;';
EXEC #expect_error N'silme', N'50037 kesinleşmiş yarışmanın jüri puanı silinemez', 50037,
 N'DELETE FROM dbo.judge_scores WHERE entry_id = 101;';
EXEC #expect_error N'silme', N'50032 kesinleşmiş yarışmanın jürisi çıkarılamaz', 50032,
 N'DELETE FROM dbo.competition_judges WHERE competition_id = 1 AND judge_id = 4;';
EXEC #expect_error N'silme', N'50033 puan vermiş jüri yarışmadan çıkarılamaz', 50033,
 N'DELETE FROM dbo.competition_judges WHERE competition_id = 5 AND judge_id = 4;';
GO

/* =====================================================================
   2. Kısıt testleri (bölüm 7'de "—" kodlu kurallar: CHECK, PK, FK)
   ===================================================================== */

EXEC #expect_error N'kısıt', N'CHECK: halk oyu 1–5 arasında olmalı', 547,
 N'EXEC dbo.usp_cast_vote @voter_id = 8, @entry_id = 502, @score = 6;';
EXEC #expect_error N'kısıt', N'CHECK: jüri puanı 1–10 arasında olmalı', 547,
 N'EXEC dbo.usp_score_entry @judge_id = 4, @entry_id = 502, @criterion_id = 1, @score = 11;';
EXEC #expect_error N'kısıt', N'PK: bir kullanıcı bir katılıma tek oy verir', 2627,
 N'INSERT INTO dbo.votes (voter_id, entry_id, score)
   SELECT TOP (1) v.voter_id, v.entry_id, 3 FROM dbo.votes v JOIN dbo.entries e ON e.entry_id = v.entry_id WHERE e.competition_id = 5;';
EXEC #expect_error N'kısıt', N'CHECK: kullanıcı kendini takip edemez', 547,
 N'INSERT INTO dbo.follows (follower_id, followed_id) VALUES (8, 8);';
EXEC #expect_error N'kısıt', N'CHECK: yarışma tarihleri sıralı olmalı', 547,
 N'INSERT INTO dbo.competitions (season_id, created_by, title, theme, submission_start, submission_end, voting_end)
   VALUES (2, 1, N''Ters tarih'', N''t'', DATEADD(DAY, 5, SYSDATETIME()), SYSDATETIME(), DATEADD(DAY, 10, SYSDATETIME()));';
EXEC #expect_error N'kısıt', N'FK (NO ACTION): yarışmaya katılmış tarif silinemez', 547,
 N'DELETE FROM dbo.recipes WHERE recipe_id = 1;';
EXEC #expect_error N'kısıt', N'CHECK: yorum kendisine yanıt olamaz', 547,
 N'UPDATE dbo.comments SET parent_comment_id = comment_id WHERE comment_id = (SELECT MIN(comment_id) FROM dbo.comments);';
EXEC #expect_error N'kısıt', N'CHECK: tarif başlığı boş olamaz', 547,
 N'UPDATE dbo.recipes SET title = N''   '' WHERE recipe_id = 41;';
EXEC #expect_error N'kısıt', N'CHECK: yarışma başlığı boş olamaz', 547,
 N'INSERT INTO dbo.competitions (season_id, created_by, title, theme, submission_start, submission_end, voting_end)
   VALUES (2, 1, N'''', N''t'', DATEADD(DAY, 20, SYSDATETIME()), DATEADD(DAY, 25, SYSDATETIME()), DATEADD(DAY, 30, SYSDATETIME()));';
GO

/* =====================================================================
   3. Pozitif testler (her biri açık transaction içinde, sonunda ROLLBACK)
   ===================================================================== */

EXEC #expect_ok N'pozitif', N'usp_submit_entry: başvurudaki yarışmaya katılım, yeni entry_id döner',
 N'DECLARE @ids TABLE (entry_id INT);
   INSERT INTO @ids EXEC dbo.usp_submit_entry @competition_id = 6, @recipe_id = 1;
   IF NOT EXISTS (SELECT 1 FROM @ids i JOIN dbo.entries e ON e.entry_id = i.entry_id WHERE e.competition_id = 6 AND e.recipe_id = 1)
       THROW 51000, N''Yeni katılım bulunamadı.'', 1;
   IF (SELECT entry_count FROM dbo.v_competition_status WHERE competition_id = 6) <> 6
       THROW 51000, N''Katılım sayısı 6 olmalı.'', 1;';

EXEC #expect_ok N'pozitif', N'usp_cast_vote: yeni oy eklenir, tekrar çağrıda güncellenir',
 N'IF EXISTS (SELECT 1 FROM dbo.votes WHERE voter_id = 3 AND entry_id = 502) DELETE FROM dbo.votes WHERE voter_id = 3 AND entry_id = 502;
   EXEC dbo.usp_cast_vote @voter_id = 3, @entry_id = 502, @score = 2;
   EXEC dbo.usp_cast_vote @voter_id = 3, @entry_id = 502, @score = 5;
   IF (SELECT COUNT(*) FROM dbo.votes WHERE voter_id = 3 AND entry_id = 502) <> 1 THROW 51000, N''Tek oy olmalı.'', 1;
   IF (SELECT score FROM dbo.votes WHERE voter_id = 3 AND entry_id = 502) <> 5 THROW 51000, N''Puan 5 olmalı.'', 1;';

EXEC #expect_ok N'pozitif', N'çok satırlı geçerli oy INSERT (aynı ifadede 2 oy)',
 N'DELETE FROM dbo.votes WHERE voter_id IN (1, 2) AND entry_id = 503;
   INSERT INTO dbo.votes (voter_id, entry_id, score) VALUES (1, 503, 4), (2, 503, 3);
   IF (SELECT COUNT(*) FROM dbo.votes WHERE voter_id IN (1, 2) AND entry_id = 503) <> 2 THROW 51000, N''2 oy olmalı.'', 1;';

EXEC #expect_ok N'pozitif', N'usp_score_entry: jüri puanı güncellenir, v_entry_scores değişir',
 N'DECLARE @before DECIMAL(4,2) = (SELECT jury_avg_score FROM dbo.v_entry_scores WHERE entry_id = 506);
   EXEC dbo.usp_score_entry @judge_id = 4, @entry_id = 506, @criterion_id = 1, @score = 10;
   EXEC dbo.usp_score_entry @judge_id = 5, @entry_id = 506, @criterion_id = 1, @score = 10;
   IF (SELECT jury_avg_score FROM dbo.v_entry_scores WHERE entry_id = 506) <= @before
       THROW 51000, N''Jüri ortalaması artmalıydı.'', 1;';

EXEC #expect_ok N'pozitif', N'yaşam döngüsü: geçmiş tarihli yarışma, katılım, oy, jüri, kesinleştirme ve rozet',
 N'INSERT INTO dbo.competitions (season_id, created_by, category_id, title, theme, submission_start, submission_end, voting_end)
   VALUES (2, 1, 1, N''Test çorba yarışması'', N''t'', DATEADD(DAY, -30, SYSDATETIME()), DATEADD(DAY, -20, SYSDATETIME()), DATEADD(DAY, -10, SYSDATETIME()));
   DECLARE @c INT = SCOPE_IDENTITY();
   INSERT INTO dbo.competition_judges (competition_id, judge_id) VALUES (@c, 6);
   INSERT INTO dbo.entries (competition_id, recipe_id, submitted_at) VALUES
     (@c, 3, DATEADD(DAY, -29, SYSDATETIME())), (@c, 4, DATEADD(DAY, -28, SYSDATETIME())), (@c, 5, DATEADD(DAY, -27, SYSDATETIME()));
   INSERT INTO dbo.votes (voter_id, entry_id, score, voted_at)
   SELECT u.v, e.entry_id, CASE e.recipe_id WHEN 4 THEN 5 WHEN 3 THEN 4 ELSE 2 END, DATEADD(DAY, -15, SYSDATETIME())
   FROM dbo.entries e CROSS JOIN (VALUES (13), (14), (15)) u(v) WHERE e.competition_id = @c;
   INSERT INTO dbo.judge_scores (judge_id, entry_id, criterion_id, score, scored_at)
   SELECT 6, e.entry_id, jc.criterion_id, CASE e.recipe_id WHEN 4 THEN 9 WHEN 3 THEN 7 ELSE 5 END, DATEADD(DAY, -15, SYSDATETIME())
   FROM dbo.entries e CROSS JOIN dbo.judging_criteria jc WHERE e.competition_id = @c;
   INSERT INTO #final EXEC dbo.usp_finalize_competition @competition_id = @c;
   IF (SELECT COUNT(*) FROM #final) <> 3 THROW 51000, N''3 sonuç satırı dönmeli.'', 1;
   IF (SELECT username FROM #final WHERE final_rank = 1) <> N''ali.ozturk'' THROW 51000, N''Birinci ali.ozturk olmalı.'', 1;
   IF (SELECT final_score FROM #final WHERE final_rank = 1) <> 95.00 THROW 51000, N''Birincinin puanı 95.00 olmalı.'', 1;
   IF (SELECT is_finalized FROM dbo.competitions WHERE competition_id = @c) <> 1 THROW 51000, N''Yarışma kesinleşmiş olmalı.'', 1;
   IF NOT EXISTS (SELECT 1 FROM dbo.user_badges ub JOIN dbo.badges b ON b.badge_id = ub.badge_id
                  WHERE ub.user_id = 11 AND b.badge_name = N''İlk zafer'' AND ub.competition_id = @c)
       THROW 51000, N''ali.ozturk İlk zafer rozetini bu yarışmada almalı.'', 1;
   IF NOT EXISTS (SELECT 1 FROM dbo.v_season_standings WHERE season_id = 2 AND user_id = 11 AND total_points = 25)
       THROW 51000, N''Sezon tablosunda ali.ozturk 25 puan almalı.'', 1;';

EXEC #expect_ok N'pozitif', N'usp_finalize_competition: closed durumdaki yarışma 8 kesinleşir',
 N'IF (SELECT status FROM dbo.v_competition_status WHERE competition_id = 8) <> N''closed'' THROW 51000, N''Yarışma 8 closed olmalı.'', 1;
   INSERT INTO #final EXEC dbo.usp_finalize_competition @competition_id = 8;
   IF (SELECT COUNT(*) FROM #final) <> 5 THROW 51000, N''5 sonuç satırı dönmeli.'', 1;
   IF (SELECT status FROM dbo.v_competition_status WHERE competition_id = 8) <> N''finalized'' THROW 51000, N''Yarışma 8 finalized olmalı.'', 1;
   IF (SELECT COUNT(*) FROM dbo.competition_results WHERE competition_id = 8) <> 5 THROW 51000, N''competition_results 5 satır olmalı.'', 1;';

EXEC #expect_ok N'pozitif', N'usp_deactivate_user: aktif kullanıcı pasifleşir, liderlikte görünmeye devam eder',
 N'EXEC dbo.usp_deactivate_user @user_id = 8;
   IF (SELECT is_active FROM dbo.users WHERE user_id = 8) <> 0 THROW 51000, N''Kullanıcı pasif olmalı.'', 1;
   IF NOT EXISTS (SELECT 1 FROM dbo.v_global_leaderboard WHERE user_id = 8 AND is_active = 0)
       THROW 51000, N''Pasif kullanıcı liderlikte is_active = 0 ile görünmeli.'', 1;';

EXEC #expect_ok N'pozitif', N'trg_recipes_set_updated_at: çok satırlı UPDATE yalnızca güncellenen satırları işaretler',
 N'UPDATE dbo.recipes SET servings = servings WHERE recipe_id IN (1, 2, 3);
   IF (SELECT COUNT(*) FROM dbo.recipes WHERE recipe_id IN (1, 2, 3) AND updated_at IS NOT NULL) <> 3
       THROW 51000, N''3 tarifte updated_at dolu olmalı.'', 1;
   IF EXISTS (SELECT 1 FROM dbo.recipes WHERE recipe_id NOT IN (1, 2, 3) AND updated_at IS NOT NULL)
       THROW 51000, N''Diğer tariflerde updated_at NULL kalmalı.'', 1;';

EXEC #expect_ok N'pozitif', N'trg_comments_validate: aynı tarifteki yoruma yanıt',
 N'DECLARE @p INT = (SELECT MIN(comment_id) FROM dbo.comments WHERE recipe_id = 1);
   INSERT INTO dbo.comments (recipe_id, user_id, parent_comment_id, content) VALUES (1, 9, @p, N''Katılıyorum!'');';

EXEC #expect_ok N'pozitif', N'ON DELETE CASCADE: yarışmaya katılmamış tarif silinince adım, malzeme, etiket, favori ve yorumları silinir',
 N'-- Yarışmaya katılmamış ve yorumu olan ilk tarifi seçer; yoruma bir yanıt ekler (yanıt zinciri de aynı DELETE içinde silinmeli).
   DECLARE @r INT = (SELECT MIN(r.recipe_id) FROM dbo.recipes r
                     WHERE NOT EXISTS (SELECT 1 FROM dbo.entries e WHERE e.recipe_id = r.recipe_id)
                       AND EXISTS (SELECT 1 FROM dbo.comments c WHERE c.recipe_id = r.recipe_id));
   IF @r IS NULL THROW 51000, N''Uygun tarif bulunamadı.'', 1;
   DECLARE @p INT = (SELECT MIN(comment_id) FROM dbo.comments WHERE recipe_id = @r);
   INSERT INTO dbo.comments (recipe_id, user_id, parent_comment_id, content) VALUES (@r, 3, @p, N''Yanıt'');
   DELETE FROM dbo.recipes WHERE recipe_id = @r;
   IF EXISTS (SELECT 1 FROM dbo.recipe_steps WHERE recipe_id = @r) OR EXISTS (SELECT 1 FROM dbo.recipe_ingredients WHERE recipe_id = @r)
      OR EXISTS (SELECT 1 FROM dbo.recipe_tags WHERE recipe_id = @r) OR EXISTS (SELECT 1 FROM dbo.favorites WHERE recipe_id = @r)
      OR EXISTS (SELECT 1 FROM dbo.comments WHERE recipe_id = @r)
       THROW 51000, N''Bağlı satırlar silinmeliydi.'', 1;';

EXEC #expect_ok N'pozitif', N'v_competition_status: her durumdan en az bir yarışma var',
 N'IF (SELECT COUNT(DISTINCT status) FROM dbo.v_competition_status) <> 5 THROW 51000, N''5 durumun hepsi görünmeli.'', 1;';

EXEC #expect_ok N'pozitif', N'competition_results kesinleşme anındaki v_live_ranking ile aynı',
 N'IF EXISTS (SELECT entry_id, final_rank, final_score FROM dbo.competition_results
              EXCEPT SELECT entry_id, live_rank, final_score FROM dbo.v_live_ranking)
       THROW 51000, N''Sonuçlar canlı sıralamayla uyuşmuyor.'', 1;';

EXEC #expect_ok N'pozitif', N'trg_recipes_validate: yalnızca kesinleşmiş yarışmaya katılmış tarifin kategorisi ve yayın durumu değişebilir',
 N'UPDATE dbo.recipes SET category_id = 2, is_published = 0 WHERE recipe_id = 1;
   IF NOT EXISTS (SELECT 1 FROM dbo.recipes WHERE recipe_id = 1 AND category_id = 2 AND is_published = 0)
       THROW 51000, N''Tarif 1 güncellenmeliydi.'', 1;';

EXEC #expect_ok N'pozitif', N'kesinleşmemiş yarışmada oy silinebilir (trg_votes_validate DELETE)',
 N'DECLARE @before INT = (SELECT COUNT(*) FROM dbo.votes WHERE entry_id = 501);
   DELETE FROM dbo.votes
   WHERE entry_id = 501 AND voter_id = (SELECT MIN(voter_id) FROM dbo.votes WHERE entry_id = 501);
   IF (SELECT COUNT(*) FROM dbo.votes WHERE entry_id = 501) <> @before - 1 THROW 51000, N''Bir oy silinmeliydi.'', 1;';

EXEC #expect_ok N'pozitif', N'v_user_stats: sayımlar tablolarla tutarlı',
 N'IF (SELECT COUNT(*) FROM dbo.v_user_stats) <> (SELECT COUNT(*) FROM dbo.users)
       THROW 51000, N''Her kullanıcı için bir satır olmalı.'', 1;
   IF (SELECT SUM(published_recipe_count + draft_recipe_count) FROM dbo.v_user_stats) <> (SELECT COUNT(*) FROM dbo.recipes)
       THROW 51000, N''Tarif sayıları tutmuyor.'', 1;
   IF (SELECT SUM(follower_count) FROM dbo.v_user_stats) <> (SELECT COUNT(*) FROM dbo.follows)
      OR (SELECT SUM(following_count) FROM dbo.v_user_stats) <> (SELECT COUNT(*) FROM dbo.follows)
       THROW 51000, N''Takip sayıları tutmuyor.'', 1;
   IF (SELECT SUM(favorites_received) FROM dbo.v_user_stats) <> (SELECT COUNT(*) FROM dbo.favorites)
       THROW 51000, N''Favori sayıları tutmuyor.'', 1;
   IF (SELECT SUM(entry_count) FROM dbo.v_user_stats) <> (SELECT COUNT(*) FROM dbo.entries)
      OR (SELECT SUM(votes_cast) FROM dbo.v_user_stats) <> (SELECT COUNT(*) FROM dbo.votes)
      OR (SELECT SUM(badge_count) FROM dbo.v_user_stats) <> (SELECT COUNT(*) FROM dbo.user_badges)
       THROW 51000, N''Katılım, oy ya da rozet sayıları tutmuyor.'', 1;';

EXEC #expect_ok N'pozitif', N'v_judging_progress: oylamadaki yarışma 5 tam puanlanmış, başvurudaki yarışma 6 hiç puanlanmamış',
 N'IF (SELECT COUNT(*) FROM dbo.v_judging_progress WHERE competition_id = 5) <> 2
       THROW 51000, N''Yarışma 5 için 2 jüri satırı olmalı.'', 1;
   IF EXISTS (SELECT 1 FROM dbo.v_judging_progress
              WHERE competition_id = 5 AND (expected_scores <> 24 OR given_scores <> 24 OR missing_scores <> 0 OR completion_pct <> 100.0))
       THROW 51000, N''Yarışma 5: her jüri 6 katılım × 4 kriter = 24 puanı vermiş olmalı.'', 1;
   IF EXISTS (SELECT 1 FROM dbo.v_judging_progress
              WHERE competition_id = 6 AND (expected_scores <> 20 OR given_scores <> 0 OR completion_pct <> 0))
       THROW 51000, N''Yarışma 6: 5 katılım × 4 kriter = 20 beklenen, 0 verilen olmalı.'', 1;';
GO

/* =====================================================================
   4. Identity sayaçlarını geri al ve veriyi karşılaştır
   ===================================================================== */

-- Geri alınan INSERT'lerin ilerlettiği identity sayaçlarını testten önceki değerlerine döndürür.
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'DBCC CHECKIDENT (N''dbo.' + s.table_name + N''', RESEED, ' + CAST(s.ident_current AS NVARCHAR(40)) + N') WITH NO_INFOMSGS;' + CHAR(10)
FROM #snapshot s
WHERE s.phase = N'önce' AND s.ident_current IS NOT NULL;
EXEC sys.sp_executesql @sql;

EXEC #take_snapshot @phase = N'sonra';

-- Her tablo için önce/sonra satır sayısı, içerik sağlaması ve identity sayacı aynı olmalı.
INSERT #results (grp, test, outcome, detail)
SELECT N'veri', CONCAT(N'Veri değişmedi: ', b.table_name),
       CASE WHEN b.row_count = a.row_count
             AND ISNULL(b.content_checksum, 0) = ISNULL(a.content_checksum, 0)
             AND ISNULL(b.ident_current, -1) = ISNULL(a.ident_current, -1) THEN N'PASS' ELSE N'FAIL' END,
       CONCAT(N'satır ', b.row_count, N' → ', a.row_count,
              CASE WHEN ISNULL(b.content_checksum, 0) <> ISNULL(a.content_checksum, 0) THEN N', içerik değişti' ELSE N'' END,
              CASE WHEN ISNULL(b.ident_current, -1) <> ISNULL(a.ident_current, -1)
                   THEN CONCAT(N', identity ', b.ident_current, N' → ', a.ident_current) ELSE N'' END)
FROM #snapshot b
JOIN #snapshot a ON a.table_name = b.table_name AND a.phase = N'sonra'
WHERE b.phase = N'önce';
GO

/* =====================================================================
   5. Özet
   ===================================================================== */

SELECT id, grp AS grup, outcome AS sonuc, test, detail AS ayrinti
FROM #results
WHERE grp <> N'veri' OR outcome = N'FAIL'
ORDER BY id;

SELECT b.table_name AS tablo, b.row_count AS satir_once, a.row_count AS satir_sonra,
       CASE WHEN b.row_count = a.row_count AND ISNULL(b.content_checksum, 0) = ISNULL(a.content_checksum, 0) THEN N'aynı' ELSE N'FARKLI' END AS durum
FROM #snapshot b
JOIN #snapshot a ON a.table_name = b.table_name AND a.phase = N'sonra'
WHERE b.phase = N'önce'
ORDER BY b.table_name;

SELECT grp AS grup, SUM(CASE WHEN outcome = N'PASS' THEN 1 ELSE 0 END) AS pass,
       SUM(CASE WHEN outcome = N'FAIL' THEN 1 ELSE 0 END) AS fail
FROM #results
GROUP BY grp
ORDER BY MIN(id);

IF EXISTS (SELECT 1 FROM #results WHERE outcome = N'FAIL')
    RAISERROR(N'08_tests.sql: başarısız test var.', 16, 1);
ELSE
    PRINT N'08_tests.sql: tüm testler PASS, veri değişmedi.';
GO

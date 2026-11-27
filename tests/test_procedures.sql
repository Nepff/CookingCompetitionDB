-- test_procedures.sql
-- 05_procedures.sql için testler: upsert davranışı, trigger hatalarının prosedürden geçmesi, kesinleştirme sonuçları ve rozet kuralları
-- (eşitlikte sıraya göre tek kişi, oy/jüri yoksa rozet yok, Usta şef 3. birincilikte), prosedür hata kodları 50050–50052 ve 50060.
-- BOŞ bir veritabanında çalıştırılır (02–05 kurulu, örnek veri yok). Testten sonra tests/cleanup_test_data.sql ile temizlenir.
-- Çalıştırma: sqlcmd -S localhost\EBY2100005689 -E -C -b -f 65001 -i tests\test_procedures.sql
USE CookingCompetitionDB;
SET NOCOUNT ON;
GO
IF OBJECT_ID(N'tempdb..#results') IS NOT NULL DROP TABLE #results;
CREATE TABLE #results (id INT IDENTITY, test NVARCHAR(200), outcome NVARCHAR(10), detail NVARCHAR(400));
-- usp_finalize_competition sonuç kümesini yakalamak için (ekrana basılmasın, kontrol edilebilsin).
IF OBJECT_ID(N'tempdb..#final') IS NOT NULL DROP TABLE #final;
CREATE TABLE #final (final_rank INT, entry_id INT, recipe_id INT, recipe_title NVARCHAR(150), user_id INT, username NVARCHAR(30),
                     public_vote_count INT, public_avg_score DECIMAL(4,2), jury_avg_score DECIMAL(4,2), final_score DECIMAL(5,2));
IF OBJECT_ID(N'tempdb..#ids') IS NOT NULL DROP TABLE #ids;
CREATE TABLE #ids (entry_id INT);
GO
CREATE OR ALTER PROCEDURE #expect_error @test NVARCHAR(200), @code INT, @sql NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        EXEC sys.sp_executesql @sql;
        INSERT #results(test,outcome,detail) VALUES (@test,N'FAIL',N'Hata bekleniyordu, oluşmadı');
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        INSERT #results(test,outcome,detail)
        VALUES (@test, CASE WHEN ERROR_NUMBER()=@code THEN N'PASS' ELSE N'FAIL' END, CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE()));
    END CATCH
END;
GO
CREATE OR ALTER PROCEDURE #expect_ok @test NVARCHAR(200), @sql NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        EXEC sys.sp_executesql @sql;
        INSERT #results(test,outcome,detail) VALUES (@test,N'PASS',N'');
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        INSERT #results(test,outcome,detail) VALUES (@test,N'FAIL',CONCAT(ERROR_NUMBER(),N': ',ERROR_MESSAGE()));
    END CATCH
END;
GO
CREATE OR ALTER PROCEDURE #expect_value @test NVARCHAR(200), @expected NVARCHAR(400), @sql NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @v NVARCHAR(400);
    EXEC sys.sp_executesql @sql, N'@v NVARCHAR(400) OUTPUT', @v = @v OUTPUT;
    INSERT #results(test,outcome,detail)
    VALUES (@test, CASE WHEN @v = @expected THEN N'PASS' ELSE N'FAIL' END, CONCAT(N'beklenen ', @expected, N', gelen ', ISNULL(@v, N'NULL')));
END;
GO

/* ---------------- FIXTURE ---------------- */
SET IDENTITY_INSERT dbo.roles ON;
INSERT dbo.roles(role_id,role_name) VALUES (1,N'user'),(2,N'moderator'),(3,N'admin');
SET IDENTITY_INSERT dbo.roles OFF;

SET IDENTITY_INSERT dbo.users ON;
INSERT dbo.users(user_id,role_id,username,email,password_hash,full_name) VALUES
 (1,3,N'admin1',N'a1@x.com',N'h',N'Admin'),
 (3,1,N'ayse',N'u3@x.com',N'h',N'Ayşe'),
 (4,1,N'mehmet',N'u4@x.com',N'h',N'Mehmet'),
 (5,1,N'zeynep',N'u5@x.com',N'h',N'Zeynep'),
 (6,1,N'ali',N'u6@x.com',N'h',N'Ali'),
 (7,1,N'juri7',N'u7@x.com',N'h',N'Jüri'),
 (9,1,N'fatma',N'u9@x.com',N'h',N'Fatma');
SET IDENTITY_INSERT dbo.users OFF;

SET IDENTITY_INSERT dbo.badges ON;
INSERT dbo.badges(badge_id,badge_name,description) VALUES
 (1,N'İlk zafer',N'Bir yarışmada birinci ol'),
 (2,N'Podyum',N'Bir yarışmada ilk 3''e gir'),
 (3,N'Halkın seçimi',N'Bir yarışmada en çok halk oyunu al'),
 (4,N'Jürinin gözdesi',N'Bir yarışmada en yüksek jüri ortalamasını al'),
 (5,N'Usta şef',N'Toplam 3 birincilik kazan');
SET IDENTITY_INSERT dbo.badges OFF;

SET IDENTITY_INSERT dbo.categories ON;
INSERT dbo.categories(category_id,category_name) VALUES (1,N'Çorba');
SET IDENTITY_INSERT dbo.categories OFF;

SET IDENTITY_INSERT dbo.recipes ON;
INSERT dbo.recipes(recipe_id,user_id,category_id,title,prep_time_min,cook_time_min,servings,difficulty) VALUES
 (3,3,1,N'Mercimek çorbası',10,20,4,N'easy'),
 (4,4,1,N'Ezogelin',15,25,4,N'easy'),
 (5,5,1,N'Yayla çorbası',10,30,4,N'medium'),
 (6,6,1,N'Tarhana',5,15,4,N'easy');
SET IDENTITY_INSERT dbo.recipes OFF;

SET IDENTITY_INSERT dbo.seasons ON;
INSERT dbo.seasons(season_id,season_name,start_date,end_date) VALUES
 (1,N'Test sezonu',DATEADD(DAY,-100,CAST(SYSDATETIME() AS DATE)),DATEADD(DAY,100,CAST(SYSDATETIME() AS DATE)));
SET IDENTITY_INSERT dbo.seasons OFF;

-- K1..K3 kapandı (kesinleştirilecek), K4 oylamada, K5 başvuruda.
SET IDENTITY_INSERT dbo.competitions ON;
INSERT dbo.competitions(competition_id,season_id,created_by,title,theme,submission_start,submission_end,voting_end) VALUES
 (1,1,1,N'K1',N't',DATEADD(DAY,-60,SYSDATETIME()),DATEADD(DAY,-50,SYSDATETIME()),DATEADD(DAY,-45,SYSDATETIME())),
 (2,1,1,N'K2',N't',DATEADD(DAY,-44,SYSDATETIME()),DATEADD(DAY,-40,SYSDATETIME()),DATEADD(DAY,-35,SYSDATETIME())),
 (3,1,1,N'K3',N't',DATEADD(DAY,-34,SYSDATETIME()),DATEADD(DAY,-30,SYSDATETIME()),DATEADD(DAY,-25,SYSDATETIME())),
 (4,1,1,N'K4',N't',DATEADD(DAY,-10,SYSDATETIME()),DATEADD(DAY,-2,SYSDATETIME()),DATEADD(DAY,5,SYSDATETIME())),
 (5,1,1,N'K5',N't',DATEADD(DAY,-5,SYSDATETIME()),DATEADD(DAY,5,SYSDATETIME()),DATEADD(DAY,10,SYSDATETIME()));
SET IDENTITY_INSERT dbo.competitions OFF;

INSERT dbo.competition_judges(competition_id,judge_id) VALUES (1,7),(2,7),(4,7),(5,7);

SET IDENTITY_INSERT dbo.judging_criteria ON;
INSERT dbo.judging_criteria(criterion_id,criterion_name,weight) VALUES (1,N'Lezzet',0.40),(2,N'Sunum',0.25),(3,N'Yaratıcılık',0.20),(4,N'Uygulanabilirlik',0.15);
SET IDENTITY_INSERT dbo.judging_criteria OFF;

-- Katılımlar: entry_id = yarışma*10 + kullanıcı.
SET IDENTITY_INSERT dbo.entries ON;
INSERT dbo.entries(entry_id,competition_id,recipe_id,submitted_at) VALUES
 (13,1,3,DATEADD(DAY,-59,SYSDATETIME())),(14,1,4,DATEADD(DAY,-59,SYSDATETIME())),(15,1,5,DATEADD(DAY,-59,SYSDATETIME())),
 (23,2,3,DATEADD(DAY,-43,SYSDATETIME())),(24,2,4,DATEADD(DAY,-43,SYSDATETIME())),(25,2,5,DATEADD(DAY,-43,SYSDATETIME())),
 (33,3,3,DATEADD(DAY,-33,SYSDATETIME())),(34,3,4,DATEADD(DAY,-33,SYSDATETIME())),
 (43,4,3,DATEADD(DAY,-9,SYSDATETIME())),(44,4,4,DATEADD(DAY,-9,SYSDATETIME()));
SET IDENTITY_INSERT dbo.entries OFF;

-- K1: ayse oy 5,5 (2 oy) jüri 9 -> 95.00 #1 | zeynep oy 3 (1 oy) jüri 10 -> 80.00 #2 | mehmet oy 4,4 (2 oy) jüri 6 -> 70.00 #3.
-- Halkın seçimi: ayse ile mehmet 2 oyda eşit -> sırası iyi olan ayse. Jürinin gözdesi: zeynep.
INSERT dbo.votes(voter_id,entry_id,score,voted_at) VALUES
 (6,13,5,DATEADD(DAY,-49,SYSDATETIME())),(9,13,5,DATEADD(DAY,-49,SYSDATETIME())),
 (6,14,4,DATEADD(DAY,-49,SYSDATETIME())),(9,14,4,DATEADD(DAY,-49,SYSDATETIME())),
 (6,15,3,DATEADD(DAY,-49,SYSDATETIME()));
INSERT dbo.judge_scores(judge_id,entry_id,criterion_id,score,scored_at)
SELECT 7, x.entry_id, jc.criterion_id, x.score, DATEADD(DAY,-49,SYSDATETIME())
FROM (VALUES (13,9),(14,6),(15,10)) x(entry_id,score) CROSS JOIN dbo.judging_criteria jc;

-- K2: hiç oy yok, yalnız jüri: ayse 10 -> 100 #1, mehmet 8 -> 80 #2, zeynep 7 -> 70 #3. Halkın seçimi verilmez; Jürinin gözdesi ayse.
INSERT dbo.judge_scores(judge_id,entry_id,criterion_id,score,scored_at)
SELECT 7, x.entry_id, jc.criterion_id, x.score, DATEADD(DAY,-39,SYSDATETIME())
FROM (VALUES (23,10),(24,8),(25,7)) x(entry_id,score) CROSS JOIN dbo.judging_criteria jc;

-- K3: jüri yok, yalnız oy: ayse 5 (1 oy) -> 100 #1, mehmet 4,4 (2 oy) -> 80 #2. Halkın seçimi mehmet; Jürinin gözdesi verilmez.
-- ayse'nin 3. birinciliği -> Usta şef.
INSERT dbo.votes(voter_id,entry_id,score,voted_at) VALUES
 (6,33,5,DATEADD(DAY,-29,SYSDATETIME())),
 (6,34,4,DATEADD(DAY,-29,SYSDATETIME())),(9,34,4,DATEADD(DAY,-29,SYSDATETIME()));
GO

/* ---------------- usp_submit_entry ---------------- */
EXEC #expect_ok N'usp_submit_entry: geçerli katılım', N'INSERT #ids EXEC dbo.usp_submit_entry @competition_id = 5, @recipe_id = 3;';
EXEC #expect_value N'usp_submit_entry: dönen entry_id tabloda K5/r3 kaydı', N'1',
 N'SELECT @v = CAST(COUNT(*) AS NVARCHAR) FROM #ids i JOIN dbo.entries e ON e.entry_id = i.entry_id WHERE e.competition_id = 5 AND e.recipe_id = 3;';
EXEC #expect_error N'usp_submit_entry: trigger hatası geçer (50013 aynı kullanıcı)', 50013,
 N'INSERT INTO dbo.recipes(user_id,category_id,title,prep_time_min,cook_time_min,servings,difficulty) VALUES (3,1,N''İkinci tarif'',5,5,2,N''easy'');
   DECLARE @r INT = SCOPE_IDENTITY(); EXEC dbo.usp_submit_entry @competition_id = 5, @recipe_id = @r;';
EXEC #expect_error N'usp_submit_entry: trigger hatası geçer (50010 oylamadaki yarışma)', 50010,
 N'EXEC dbo.usp_submit_entry @competition_id = 4, @recipe_id = 5;';
EXEC #expect_error N'usp_submit_entry: jüri katılamaz (50015)', 50015,
 N'INSERT INTO dbo.recipes(user_id,category_id,title,prep_time_min,cook_time_min,servings,difficulty) VALUES (7,1,N''Jüri tarifi'',5,5,2,N''easy'');
   DECLARE @r INT = SCOPE_IDENTITY(); EXEC dbo.usp_submit_entry @competition_id = 5, @recipe_id = @r;';
EXEC #expect_value N'usp_submit_entry: hatadan sonra açık transaction yok', N'0', N'SELECT @v = CAST(@@TRANCOUNT AS NVARCHAR);';

/* ---------------- usp_cast_vote ---------------- */
EXEC #expect_ok N'usp_cast_vote: yeni oy (INSERT yolu)', N'EXEC dbo.usp_cast_vote @voter_id = 6, @entry_id = 43, @score = 2;';
EXEC #expect_ok N'usp_cast_vote: aynı oy tekrar (UPDATE yolu)', N'EXEC dbo.usp_cast_vote @voter_id = 6, @entry_id = 43, @score = 5;';
EXEC #expect_value N'usp_cast_vote: tek satır, puan 5', N'1/5',
 N'SELECT @v = CONCAT(COUNT(*), N''/'', MAX(score)) FROM dbo.votes WHERE voter_id = 6 AND entry_id = 43;';
EXEC #expect_error N'usp_cast_vote: kendi katılımına oy (50020)', 50020, N'EXEC dbo.usp_cast_vote @voter_id = 3, @entry_id = 43, @score = 5;';
EXEC #expect_error N'usp_cast_vote: jüri oy veremez (50023)', 50023, N'EXEC dbo.usp_cast_vote @voter_id = 7, @entry_id = 43, @score = 5;';
EXEC #expect_error N'usp_cast_vote: kesinleşmemiş ama kapanmış yarışma (50021)', 50021, N'EXEC dbo.usp_cast_vote @voter_id = 9, @entry_id = 13, @score = 1;';
EXEC #expect_error N'usp_cast_vote: puan aralık dışı (CHECK, 547)', 547, N'EXEC dbo.usp_cast_vote @voter_id = 9, @entry_id = 43, @score = 6;';

/* ---------------- usp_score_entry ---------------- */
EXEC #expect_ok N'usp_score_entry: yeni puan (INSERT yolu)', N'EXEC dbo.usp_score_entry @judge_id = 7, @entry_id = 43, @criterion_id = 1, @score = 4;';
EXEC #expect_ok N'usp_score_entry: aynı puan tekrar (UPDATE yolu)', N'EXEC dbo.usp_score_entry @judge_id = 7, @entry_id = 43, @criterion_id = 1, @score = 9;';
EXEC #expect_value N'usp_score_entry: tek satır, puan 9', N'1/9',
 N'SELECT @v = CONCAT(COUNT(*), N''/'', MAX(score)) FROM dbo.judge_scores WHERE judge_id = 7 AND entry_id = 43 AND criterion_id = 1;';
EXEC #expect_error N'usp_score_entry: atanmamış jüri (50035)', 50035, N'EXEC dbo.usp_score_entry @judge_id = 9, @entry_id = 43, @criterion_id = 1, @score = 5;';
EXEC #expect_error N'usp_score_entry: başvuru dönemindeki katılım (50036)', 50036,
 N'DECLARE @e INT = (SELECT entry_id FROM #ids); EXEC dbo.usp_score_entry @judge_id = 7, @entry_id = @e, @criterion_id = 1, @score = 5;';

/* ---------------- usp_finalize_competition: hata kodları ---------------- */
EXEC #expect_error N'usp_finalize: yarışma yok (50052)', 50052, N'EXEC dbo.usp_finalize_competition @competition_id = 999;';
EXEC #expect_error N'usp_finalize: oylama sürüyor (50050)', 50050, N'EXEC dbo.usp_finalize_competition @competition_id = 4;';
EXEC #expect_error N'usp_finalize: başvuru döneminde (50050)', 50050, N'EXEC dbo.usp_finalize_competition @competition_id = 5;';
EXEC #expect_value N'usp_finalize: hatalı çağrılar hiçbir şey yazmadı', N'0/0',
 N'SELECT @v = CONCAT((SELECT COUNT(*) FROM dbo.competition_results), N''/'', (SELECT COUNT(*) FROM dbo.competitions WHERE is_finalized = 1));';

/* ---------------- usp_finalize_competition: K1 ---------------- */
EXEC #expect_ok N'usp_finalize: K1 kesinleşti', N'INSERT #final EXEC dbo.usp_finalize_competition @competition_id = 1;';
EXEC #expect_value N'K1: dönen sonuç listesi (sıra:kullanıcı:puan)', N'1:ayse:95.00|2:zeynep:80.00|3:mehmet:70.00',
 N'SELECT @v = STRING_AGG(CONCAT(final_rank, N'':'', username, N'':'', final_score), N''|'') WITHIN GROUP (ORDER BY final_rank) FROM #final;';
EXEC #expect_value N'K1: competition_results ve is_finalized', N'3/1',
 N'SELECT @v = CONCAT((SELECT COUNT(*) FROM dbo.competition_results WHERE competition_id = 1), N''/'', (SELECT CAST(is_finalized AS INT) FROM dbo.competitions WHERE competition_id = 1));';
EXEC #expect_value N'K1: rozetler (eşitlikte Halkın seçimi sıraya göre ayse)', N'ayse:Halkın seçimi:1|ayse:İlk zafer:1|ayse:Podyum:1|mehmet:Podyum:1|zeynep:Jürinin gözdesi:1|zeynep:Podyum:1',
 N'SELECT @v = STRING_AGG(CONCAT(u.username, N'':'', b.badge_name, N'':'', ub.competition_id), N''|'') WITHIN GROUP (ORDER BY u.username, b.badge_name)
   FROM dbo.user_badges ub JOIN dbo.users u ON u.user_id = ub.user_id JOIN dbo.badges b ON b.badge_id = ub.badge_id;';
EXEC #expect_error N'usp_finalize: K1 tekrar (50051)', 50051, N'EXEC dbo.usp_finalize_competition @competition_id = 1;';
EXEC #expect_error N'K1 kesinleştikten sonra oy değiştirilemez (50024)', 50024, N'UPDATE dbo.votes SET score = 1 WHERE entry_id = 13;';

/* ---------------- usp_finalize_competition: K2 ve K3 ---------------- */
TRUNCATE TABLE #final;
EXEC #expect_ok N'usp_finalize: K2 kesinleşti', N'INSERT #final EXEC dbo.usp_finalize_competition @competition_id = 2;';
EXEC #expect_value N'K2: sonuç (oy yok, yalnız jüri)', N'1:ayse:100.00|2:mehmet:80.00|3:zeynep:70.00',
 N'SELECT @v = STRING_AGG(CONCAT(final_rank, N'':'', username, N'':'', final_score), N''|'') WITHIN GROUP (ORDER BY final_rank) FROM #final;';
EXEC #expect_value N'K2: Halkın seçimi verilmedi (hiç oy yok)', N'0',
 N'SELECT @v = CAST(COUNT(*) AS NVARCHAR) FROM dbo.user_badges ub JOIN dbo.badges b ON b.badge_id = ub.badge_id WHERE ub.competition_id = 2 AND b.badge_name = N''Halkın seçimi'';';
TRUNCATE TABLE #final;
EXEC #expect_ok N'usp_finalize: K3 kesinleşti', N'INSERT #final EXEC dbo.usp_finalize_competition @competition_id = 3;';
EXEC #expect_value N'K3: sonuç (jüri yok, yalnız oy)', N'1:ayse:100.00|2:mehmet:80.00',
 N'SELECT @v = STRING_AGG(CONCAT(final_rank, N'':'', username, N'':'', final_score), N''|'') WITHIN GROUP (ORDER BY final_rank) FROM #final;';
EXEC #expect_value N'Tüm rozetler: ilk kazanıldığı yarışmayla, Usta şef K3''te', N'ayse:Halkın seçimi:1|ayse:İlk zafer:1|ayse:Jürinin gözdesi:2|ayse:Podyum:1|ayse:Usta şef:3|mehmet:Halkın seçimi:3|mehmet:Podyum:1|zeynep:Jürinin gözdesi:1|zeynep:Podyum:1',
 N'SELECT @v = STRING_AGG(CONCAT(u.username, N'':'', b.badge_name, N'':'', ub.competition_id), N''|'') WITHIN GROUP (ORDER BY u.username, b.badge_name)
   FROM dbo.user_badges ub JOIN dbo.users u ON u.user_id = ub.user_id JOIN dbo.badges b ON b.badge_id = ub.badge_id;';
EXEC #expect_value N'Sezon liderlik tablosu (rank_points boş -> puanlar 0, birincilik sayıları)', N'ayse:3:3|mehmet:3:0|zeynep:2:0',
 N'SELECT @v = STRING_AGG(CONCAT(username, N'':'', competitions_count, N'':'', wins), N''|'') WITHIN GROUP (ORDER BY username) FROM dbo.v_season_standings;';

/* ---------------- usp_deactivate_user ---------------- */
EXEC #expect_ok N'usp_deactivate_user: aktif kullanıcı', N'EXEC dbo.usp_deactivate_user @user_id = 6;';
EXEC #expect_value N'usp_deactivate_user: is_active = 0', N'0', N'SELECT @v = CAST(CAST(is_active AS INT) AS NVARCHAR) FROM dbo.users WHERE user_id = 6;';
EXEC #expect_error N'usp_deactivate_user: zaten pasif (50060)', 50060, N'EXEC dbo.usp_deactivate_user @user_id = 6;';
EXEC #expect_error N'usp_deactivate_user: kullanıcı yok (50060)', 50060, N'EXEC dbo.usp_deactivate_user @user_id = 999;';
EXEC #expect_error N'Pasif kullanıcı oy veremez (50022)', 50022, N'EXEC dbo.usp_cast_vote @voter_id = 6, @entry_id = 44, @score = 3;';
EXEC #expect_value N'Pasif kullanıcının geçmiş oyu korunur', N'1', N'SELECT @v = CAST(COUNT(*) AS NVARCHAR) FROM dbo.votes WHERE voter_id = 6 AND entry_id = 43;';
GO

/* ---------------- ÖZET ---------------- */
SELECT id, outcome, test, detail FROM #results ORDER BY id;
SELECT outcome, COUNT(*) AS n FROM #results GROUP BY outcome;
IF EXISTS (SELECT 1 FROM #results WHERE outcome = N'FAIL') RAISERROR(N'Başarısız test var.', 16, 1);
GO

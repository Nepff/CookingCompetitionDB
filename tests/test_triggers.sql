-- test_triggers.sql
-- 04_triggers.sql için kapsamlı testler: her trigger hata kodu için tek satırlı ve çok satırlı negatif testler,
-- ayrıca geçerli işlemlerin geçtiğini doğrulayan pozitif testler. Çok satırlı negatif testlerden sonra hiçbir satırın eklenmediği sayılır.
-- BOŞ bir veritabanında çalıştırılır (02–04 kurulu, örnek veri yok). Fixture verisi kalıcıdır; testten sonra
-- tests/cleanup_test_data.sql ile silinir. Trigger'daki THROW dış transaction'ı da geri aldığı için testler tek transaction'a sarılamaz.
-- Çalıştırma: sqlcmd -S localhost\EBY2100005689 -E -C -b -f 65001 -i tests\test_triggers.sql
USE CookingCompetitionDB;
SET NOCOUNT ON;
GO
IF OBJECT_ID(N'tempdb..#results') IS NOT NULL DROP TABLE #results;
CREATE TABLE #results (id INT IDENTITY, test NVARCHAR(200), outcome NVARCHAR(10), detail NVARCHAR(400));
GO
-- Beklenen hata kodunu doğrular.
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
        VALUES (@test, CASE WHEN ERROR_NUMBER()=@code THEN N'PASS' ELSE N'FAIL' END,
                CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE()));
    END CATCH
END;
GO
-- İfadenin hatasız çalıştığını doğrular.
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
-- Bir sorgunun döndürdüğü tek sayının beklenen değer olduğunu doğrular.
CREATE OR ALTER PROCEDURE #expect_value @test NVARCHAR(200), @expected INT, @sql NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @v INT;
    EXEC sys.sp_executesql @sql, N'@v INT OUTPUT', @v = @v OUTPUT;
    INSERT #results(test,outcome,detail)
    VALUES (@test, CASE WHEN @v=@expected THEN N'PASS' ELSE N'FAIL' END, CONCAT(N'beklenen ',@expected,N', gelen ',@v));
END;
GO

/* ---------------- FIXTURE (geçerli veri; trigger'ları geçmesi de pozitif testtir) ---------------- */
SET IDENTITY_INSERT dbo.roles ON;
INSERT dbo.roles(role_id,role_name) VALUES (1,N'user'),(2,N'moderator'),(3,N'admin');
SET IDENTITY_INSERT dbo.roles OFF;

SET IDENTITY_INSERT dbo.users ON;
INSERT dbo.users(user_id,role_id,username,email,password_hash,full_name,is_active) VALUES
 (1,3,N'admin1',N'a1@x.com',N'h',N'Admin Bir',1),
 (2,3,N'admin2',N'a2@x.com',N'h',N'Pasif Admin',0),
 (3,1,N'ayse',N'u3@x.com',N'h',N'Ayşe',1),
 (4,1,N'mehmet',N'u4@x.com',N'h',N'Mehmet',1),
 (5,1,N'zeynep',N'u5@x.com',N'h',N'Zeynep',1),
 (6,1,N'ali',N'u6@x.com',N'h',N'Ali',1),
 (7,1,N'juri7',N'u7@x.com',N'h',N'Jüri Yedi',1),
 (8,1,N'pasif8',N'u8@x.com',N'h',N'Pasif Kullanıcı',0),
 (9,1,N'fatma',N'u9@x.com',N'h',N'Fatma',1),
 (10,1,N'emre',N'u10@x.com',N'h',N'Emre',1),
 (11,3,N'admin11',N'a11@x.com',N'h',N'Admin On Bir',1);
SET IDENTITY_INSERT dbo.users OFF;

SET IDENTITY_INSERT dbo.categories ON;
INSERT dbo.categories(category_id,category_name) VALUES (1,N'Çorba'),(2,N'Tatlı');
SET IDENTITY_INSERT dbo.categories OFF;

SET IDENTITY_INSERT dbo.recipes ON;
INSERT dbo.recipes(recipe_id,user_id,category_id,title,prep_time_min,cook_time_min,servings,difficulty,is_published) VALUES
 (1,3,1,N'Mercimek çorbası',10,20,4,N'easy',1),
 (2,4,1,N'Ezogelin',15,25,4,N'easy',1),
 (3,5,1,N'Yayla çorbası',10,30,4,N'medium',1),
 (4,6,2,N'Sütlaç',10,40,6,N'medium',1),
 (5,3,1,N'Tarhana',5,15,4,N'easy',1),
 (6,4,1,N'Taslak çorba',5,5,2,N'easy',0),
 (7,8,1,N'Pasif kullanıcının çorbası',5,10,2,N'easy',1),
 (8,7,1,N'Jürinin çorbası',5,10,2,N'easy',1),
 (9,9,1,N'Domates çorbası',10,20,4,N'easy',1),
 (10,10,1,N'Düğün çorbası',20,40,6,N'hard',1);
SET IDENTITY_INSERT dbo.recipes OFF;

SET IDENTITY_INSERT dbo.seasons ON;
INSERT dbo.seasons(season_id,season_name,start_date,end_date) VALUES
 (1,N'Test sezonu',DATEADD(DAY,-100,CAST(SYSDATETIME() AS DATE)),DATEADD(DAY,100,CAST(SYSDATETIME() AS DATE)));
SET IDENTITY_INSERT dbo.seasons OFF;

SET IDENTITY_INSERT dbo.competitions ON;
INSERT dbo.competitions(competition_id,season_id,created_by,category_id,title,theme,submission_start,submission_end,voting_end,max_entries) VALUES
 (1,1,1,NULL,N'C1 başvuruda',N't',DATEADD(DAY,-5,SYSDATETIME()),DATEADD(DAY,5,SYSDATETIME()),DATEADD(DAY,10,SYSDATETIME()),3),
 (2,1,1,1,   N'C2 oylamada', N't',DATEADD(DAY,-10,SYSDATETIME()),DATEADD(DAY,-2,SYSDATETIME()),DATEADD(DAY,5,SYSDATETIME()),NULL),
 (3,1,1,NULL,N'C3 kesinleşecek',N't',DATEADD(DAY,-30,SYSDATETIME()),DATEADD(DAY,-20,SYSDATETIME()),DATEADD(DAY,-10,SYSDATETIME()),NULL),
 (4,1,1,2,   N'C4 tatlı başvuruda',N't',DATEADD(DAY,-5,SYSDATETIME()),DATEADD(DAY,5,SYSDATETIME()),DATEADD(DAY,10,SYSDATETIME()),NULL),
 (5,1,11,NULL,N'C5 kapandı',N't',DATEADD(DAY,-30,SYSDATETIME()),DATEADD(DAY,-20,SYSDATETIME()),DATEADD(DAY,-10,SYSDATETIME()),NULL);
SET IDENTITY_INSERT dbo.competitions OFF;

INSERT dbo.competition_judges(competition_id,judge_id) VALUES (1,7),(2,7),(3,7),(4,7);

SET IDENTITY_INSERT dbo.entries ON;
INSERT dbo.entries(entry_id,competition_id,recipe_id,submitted_at) VALUES
 (1,2,1,DATEADD(DAY,-9,SYSDATETIME())),
 (2,2,2,DATEADD(DAY,-9,SYSDATETIME())),
 (3,3,3,DATEADD(DAY,-29,SYSDATETIME()));
SET IDENTITY_INSERT dbo.entries OFF;

SET IDENTITY_INSERT dbo.judging_criteria ON;
INSERT dbo.judging_criteria(criterion_id,criterion_name,weight) VALUES (1,N'Lezzet',0.40),(2,N'Sunum',0.25),(3,N'Yaratıcılık',0.20),(4,N'Uygulanabilirlik',0.15);
SET IDENTITY_INSERT dbo.judging_criteria OFF;

SET IDENTITY_INSERT dbo.comments ON;
INSERT dbo.comments(comment_id,recipe_id,user_id,content) VALUES (1,1,4,N'Çok güzel olmuş'),(2,2,3,N'Ellerine sağlık');
SET IDENTITY_INSERT dbo.comments OFF;

-- C3'ü kesinleştir (is_finalized 0 -> 1 izinli).
UPDATE dbo.competitions SET is_finalized = 1 WHERE competition_id = 3;
GO

/* ---------------- recipes: updated_at ---------------- */
EXEC #expect_ok N'recipes: tek satır UPDATE', N'UPDATE dbo.recipes SET servings = 5 WHERE recipe_id = 1;';
EXEC #expect_value N'recipes: tek satır updated_at dolu', 1, N'SELECT @v = COUNT(*) FROM dbo.recipes WHERE recipe_id = 1 AND updated_at IS NOT NULL;';
EXEC #expect_ok N'recipes: çok satırlı UPDATE (3 tarif)', N'UPDATE dbo.recipes SET servings = servings WHERE recipe_id IN (2,3,4);';
EXEC #expect_value N'recipes: çok satırlıda 4 tarif dolu (1,2,3,4)', 4, N'SELECT @v = COUNT(*) FROM dbo.recipes WHERE updated_at IS NOT NULL;';
EXEC #expect_value N'recipes: güncellenmeyenler NULL kaldı', 6, N'SELECT @v = COUNT(*) FROM dbo.recipes WHERE updated_at IS NULL;';

/* ---------------- seasons: 50004 ---------------- */
EXEC #expect_error N'50004 tek satır: mevcut sezonla çakışma', 50004,
 N'INSERT dbo.seasons(season_name,start_date,end_date) VALUES (N''Çakışan'',DATEADD(DAY,50,CAST(SYSDATETIME() AS DATE)),DATEADD(DAY,200,CAST(SYSDATETIME() AS DATE)));';
EXEC #expect_error N'50004 tek satır: ortak sınır günü', 50004,
 N'INSERT dbo.seasons(season_name,start_date,end_date) VALUES (N''Sınır'',DATEADD(DAY,100,CAST(SYSDATETIME() AS DATE)),DATEADD(DAY,200,CAST(SYSDATETIME() AS DATE)));';
EXEC #expect_error N'50004 çok satırlı: aynı ifadedeki iki sezon birbiriyle çakışıyor', 50004,
 N'INSERT dbo.seasons(season_name,start_date,end_date) VALUES (N''2030 Bahar'',''2030-01-01'',''2030-06-30''),(N''2030 Yaz'',''2030-06-01'',''2030-12-31'');';
EXEC #expect_value N'50004 çok satırlı: hiçbir satır eklenmedi', 1, N'SELECT @v = COUNT(*) FROM dbo.seasons;';
EXEC #expect_ok N'seasons: çok satırlı geçerli INSERT (çakışmasız iki sezon)',
 N'INSERT dbo.seasons(season_name,start_date,end_date) VALUES (N''2031 Bahar'',''2031-01-01'',''2031-06-30''),(N''2031 Güz'',''2031-07-01'',''2031-12-31'');';
EXEC #expect_error N'50004 UPDATE: sezonu diğerine kaydırma', 50004,
 N'UPDATE dbo.seasons SET start_date = ''2031-06-15'' WHERE season_name = N''2031 Güz'';';

/* ---------------- competitions: 50001, 50002, 50003 ---------------- */
EXEC #expect_error N'50001 tek satır: pasif admin', 50001,
 N'INSERT dbo.competitions(season_id,created_by,title,theme,submission_start,submission_end,voting_end) VALUES (1,2,N''X'',N''t'',SYSDATETIME(),DATEADD(DAY,1,SYSDATETIME()),DATEADD(DAY,2,SYSDATETIME()));';
EXEC #expect_error N'50001 tek satır: admin olmayan kullanıcı', 50001,
 N'INSERT dbo.competitions(season_id,created_by,title,theme,submission_start,submission_end,voting_end) VALUES (1,3,N''X'',N''t'',SYSDATETIME(),DATEADD(DAY,1,SYSDATETIME()),DATEADD(DAY,2,SYSDATETIME()));';
EXEC #expect_error N'50001 çok satırlı: 1 geçerli + 1 admin olmayan', 50001,
 N'INSERT dbo.competitions(season_id,created_by,title,theme,submission_start,submission_end,voting_end) VALUES
   (1,1,N''Geçerli'',N''t'',SYSDATETIME(),DATEADD(DAY,1,SYSDATETIME()),DATEADD(DAY,2,SYSDATETIME())),
   (1,4,N''Geçersiz'',N''t'',SYSDATETIME(),DATEADD(DAY,1,SYSDATETIME()),DATEADD(DAY,2,SYSDATETIME()));';
EXEC #expect_value N'50001 çok satırlı: geçerli satır da eklenmedi', 5, N'SELECT @v = COUNT(*) FROM dbo.competitions;';
EXEC #expect_error N'50002 tek satır: sezon dışı tarih', 50002,
 N'INSERT dbo.competitions(season_id,created_by,title,theme,submission_start,submission_end,voting_end) VALUES (1,1,N''X'',N''t'',DATEADD(DAY,90,SYSDATETIME()),DATEADD(DAY,95,SYSDATETIME()),DATEADD(DAY,120,SYSDATETIME()));';
EXEC #expect_error N'50002 çok satırlı: 1 geçerli + 1 sezon öncesi', 50002,
 N'INSERT dbo.competitions(season_id,created_by,title,theme,submission_start,submission_end,voting_end) VALUES
   (1,1,N''Geçerli'',N''t'',SYSDATETIME(),DATEADD(DAY,1,SYSDATETIME()),DATEADD(DAY,2,SYSDATETIME())),
   (1,1,N''Erken'',N''t'',DATEADD(DAY,-150,SYSDATETIME()),DATEADD(DAY,1,SYSDATETIME()),DATEADD(DAY,2,SYSDATETIME()));';
EXEC #expect_error N'50002 UPDATE: voting_end sezon dışına', 50002,
 N'UPDATE dbo.competitions SET voting_end = DATEADD(DAY,150,SYSDATETIME()) WHERE competition_id = 1;';
EXEC #expect_error N'50003 tek satır: kesinleşmiş yarışmanın başlığı', 50003,
 N'UPDATE dbo.competitions SET title = N''Yeni'' WHERE competition_id = 3;';
EXEC #expect_error N'50003: is_finalized 1 -> 0 geri alınamaz', 50003,
 N'UPDATE dbo.competitions SET is_finalized = 0 WHERE competition_id = 3;';
EXEC #expect_error N'50003 çok satırlı: C1 + C3 birlikte', 50003,
 N'UPDATE dbo.competitions SET theme = N''Değişti'' WHERE competition_id IN (1,3);';
EXEC #expect_value N'50003 çok satırlı: C1 değişmedi', 0, N'SELECT @v = COUNT(*) FROM dbo.competitions WHERE theme = N''Değişti'';';
EXEC #expect_ok N'competitions: çok satırlı geçerli INSERT (2 yarışma)',
 N'INSERT dbo.competitions(season_id,created_by,title,theme,submission_start,submission_end,voting_end) VALUES
   (1,1,N''Pozitif A'',N''t'',DATEADD(DAY,20,SYSDATETIME()),DATEADD(DAY,30,SYSDATETIME()),DATEADD(DAY,40,SYSDATETIME())),
   (1,11,N''Pozitif B'',N''t'',DATEADD(DAY,20,SYSDATETIME()),DATEADD(DAY,30,SYSDATETIME()),DATEADD(DAY,40,SYSDATETIME()));';
EXEC #expect_ok N'competitions: kesinleşmiş yarışmada değişmeyen UPDATE izinli', N'UPDATE dbo.competitions SET title = title WHERE competition_id = 3;';
EXEC #expect_ok N'competitions: yaratıcısı pasifleşen yarışma kesinleştirilebilir',
 N'UPDATE dbo.users SET is_active = 0 WHERE user_id = 11; UPDATE dbo.competitions SET is_finalized = 1 WHERE competition_id = 5;';

/* ---------------- seasons: 50005 (sezon içindeki yarışmalar dışarıda kalamaz) ---------------- */
-- Sezon 1: bugün-100 .. bugün+100. İçindeki yarışmalar: C1 voting_end +10g, C3 ve C5 (kesinleşmiş) submission_start -30g.
EXEC #expect_error N'50005 tek satır: bitişi C1 voting_end öncesine çekme', 50005,
 N'UPDATE dbo.seasons SET end_date = DATEADD(DAY,7,CAST(SYSDATETIME() AS DATE)) WHERE season_id = 1;';
EXEC #expect_error N'50005 tek satır: kesinleşmiş C3/C5 dışarıda kalacak şekilde başlangıcı ileri alma', 50005,
 N'UPDATE dbo.seasons SET start_date = DATEADD(DAY,-15,CAST(SYSDATETIME() AS DATE)) WHERE season_id = 1;';
EXEC #expect_error N'50005 çok satırlı: 1 geçerli (2031 Güz) + 1 hatalı (sezon 1)', 50005,
 N'UPDATE dbo.seasons
     SET end_date = CASE WHEN season_id = 1 THEN DATEADD(DAY,7,CAST(SYSDATETIME() AS DATE)) ELSE ''2031-12-30'' END
   WHERE season_id = 1 OR season_name = N''2031 Güz'';';
EXEC #expect_value N'50005 çok satırlı: 2031 Güz değişmedi', 1, N'SELECT @v = COUNT(*) FROM dbo.seasons WHERE season_name = N''2031 Güz'' AND end_date = ''2031-12-31'';';
EXEC #expect_ok N'seasons: çok satırlı geçerli UPDATE (sezon 1 daraltma + 2031 Güz)',
 N'UPDATE dbo.seasons
     SET start_date = CASE WHEN season_id = 1 THEN DATEADD(DAY,-31,CAST(SYSDATETIME() AS DATE)) ELSE start_date END,
         end_date   = CASE WHEN season_id = 1 THEN end_date ELSE ''2031-12-30'' END
   WHERE season_id = 1 OR season_name = N''2031 Güz'';';

/* ---------------- entries: 50010–50017 ---------------- */
EXEC #expect_error N'50017 tek satır: kesinleşmiş yarışmaya katılım', 50017,
 N'INSERT dbo.entries(competition_id,recipe_id,submitted_at) VALUES (3,9,DATEADD(DAY,-25,SYSDATETIME()));';
EXEC #expect_error N'50017 UPDATE: kesinleşmiş yarışmadaki katılım', 50017,
 N'UPDATE dbo.entries SET submitted_at = DATEADD(DAY,-28,SYSDATETIME()) WHERE entry_id = 3;';
EXEC #expect_error N'50010 tek satır: oylama dönemindeki yarışmaya (varsayılan zaman)', 50010,
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (2,9);';
EXEC #expect_error N'50010 tek satır: gelecek tarihli submitted_at', 50010,
 N'INSERT dbo.entries(competition_id,recipe_id,submitted_at) VALUES (1,9,DATEADD(DAY,1,SYSDATETIME()));';
EXEC #expect_error N'50011 tek satır: taslak tarif', 50011,
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (1,6);';
EXEC #expect_error N'50012 tek satır: pasif kullanıcının tarifi', 50012,
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (1,7);';
EXEC #expect_error N'50014 tek satır: yanlış kategori', 50014,
 N'INSERT dbo.entries(competition_id,recipe_id,submitted_at) VALUES (2,4,DATEADD(DAY,-8,SYSDATETIME()));';
EXEC #expect_error N'50015 tek satır: jürinin tarifi', 50015,
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (1,8);';
EXEC #expect_error N'50013 tek satır: kullanıcının ikinci tarifi', 50013,
 N'INSERT dbo.entries(competition_id,recipe_id,submitted_at) VALUES (2,5,DATEADD(DAY,-8,SYSDATETIME()));';
EXEC #expect_error N'50013 çok satırlı: aynı kullanıcının iki tarifi aynı ifadede', 50013,
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (1,1),(1,5);';
EXEC #expect_value N'50013 çok satırlı: hiçbir satır eklenmedi', 0, N'SELECT @v = COUNT(*) FROM dbo.entries WHERE competition_id = 1;';
EXEC #expect_error N'50016 çok satırlı: 4 katılım, sınır 3', 50016,
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (1,2),(1,3),(1,9),(1,10);';
EXEC #expect_value N'50016 çok satırlı: hiçbir satır eklenmedi', 0, N'SELECT @v = COUNT(*) FROM dbo.entries WHERE competition_id = 1;';
EXEC #expect_error N'50011 çok satırlı: 2 geçerli + 1 taslak', 50011,
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (1,2),(1,3),(1,6);';
EXEC #expect_ok N'entries: çok satırlı geçerli INSERT (3 katılım, sınıra kadar)',
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (1,2),(1,3),(1,9);';
EXEC #expect_error N'50016 tek satır: 4. katılım', 50016,
 N'INSERT dbo.entries(competition_id,recipe_id) VALUES (1,10);';

/* ---------------- votes: 50020–50024 ---------------- */
EXEC #expect_error N'50024 tek satır: kesinleşmiş yarışmada oy', 50024,
 N'INSERT dbo.votes(voter_id,entry_id,score,voted_at) VALUES (9,3,5,DATEADD(DAY,-15,SYSDATETIME()));';
EXEC #expect_error N'50021 tek satır: başvuru dönemindeki yarışmada oy', 50021,
 N'INSERT dbo.votes(voter_id,entry_id,score) SELECT 10, entry_id, 4 FROM dbo.entries WHERE competition_id = 1 AND recipe_id = 2;';
EXEC #expect_error N'50021 tek satır: gelecek tarihli voted_at', 50021,
 N'INSERT dbo.votes(voter_id,entry_id,score,voted_at) VALUES (9,1,5,DATEADD(DAY,1,SYSDATETIME()));';
EXEC #expect_error N'50022 tek satır: pasif kullanıcı', 50022,
 N'INSERT dbo.votes(voter_id,entry_id,score) VALUES (8,1,5);';
EXEC #expect_error N'50023 tek satır: jüri halk oyu kullanamaz', 50023,
 N'INSERT dbo.votes(voter_id,entry_id,score) VALUES (7,1,5);';
EXEC #expect_error N'50020 tek satır: kendi katılımına oy', 50020,
 N'INSERT dbo.votes(voter_id,entry_id,score) VALUES (3,1,5);';
EXEC #expect_error N'50020 çok satırlı: 2 geçerli + 1 kendi katılımı', 50020,
 N'INSERT dbo.votes(voter_id,entry_id,score) VALUES (5,1,4),(6,1,5),(3,1,5);';
EXEC #expect_value N'50020 çok satırlı: hiçbir oy eklenmedi', 0, N'SELECT @v = COUNT(*) FROM dbo.votes;';
EXEC #expect_error N'50022 çok satırlı: geçerli + pasif', 50022,
 N'INSERT dbo.votes(voter_id,entry_id,score) VALUES (5,1,4),(8,2,3);';
EXEC #expect_ok N'votes: çok satırlı geçerli INSERT (6 oy)',
 N'INSERT dbo.votes(voter_id,entry_id,score) VALUES (5,1,4),(6,1,5),(9,1,3),(5,2,2),(6,2,4),(10,2,5);';
EXEC #expect_ok N'votes: çok satırlı geçerli UPDATE (oy değiştirme)', N'UPDATE dbo.votes SET score = 5, voted_at = SYSDATETIME() WHERE voter_id IN (5,6);';
EXEC #expect_error N'50021 UPDATE: voted_at oylama dönemi öncesine', 50021,
 N'UPDATE dbo.votes SET voted_at = DATEADD(DAY,-5,SYSDATETIME()) WHERE voter_id = 9;';
EXEC #expect_error N'50020 UPDATE: oyu kendi katılımına taşıma', 50020,
 N'UPDATE dbo.votes SET voter_id = 4 WHERE voter_id = 10 AND entry_id = 2;';

/* ---------------- competition_judges: 50030–50032 ---------------- */
EXEC #expect_error N'50032 tek satır: kesinleşmiş yarışmaya jüri', 50032,
 N'INSERT dbo.competition_judges(competition_id,judge_id) VALUES (3,10);';
EXEC #expect_error N'50031 tek satır: pasif jüri', 50031,
 N'INSERT dbo.competition_judges(competition_id,judge_id) VALUES (1,8);';
EXEC #expect_error N'50030 tek satır: katılımcı jüri olamaz', 50030,
 N'INSERT dbo.competition_judges(competition_id,judge_id) VALUES (2,3);';
EXEC #expect_error N'50030 çok satırlı: 1 geçerli + 1 katılımcı', 50030,
 N'INSERT dbo.competition_judges(competition_id,judge_id) VALUES (2,10),(2,4);';
EXEC #expect_value N'50030 çok satırlı: geçerli jüri de eklenmedi', 0, N'SELECT @v = COUNT(*) FROM dbo.competition_judges WHERE judge_id = 10;';
EXEC #expect_ok N'competition_judges: çok satırlı geçerli INSERT', N'INSERT dbo.competition_judges(competition_id,judge_id) VALUES (4,10),(4,6);';

/* ---------------- judge_scores: 50035–50037 ---------------- */
EXEC #expect_error N'50037 tek satır: kesinleşmiş yarışmada puan', 50037,
 N'INSERT dbo.judge_scores(judge_id,entry_id,criterion_id,score,scored_at) VALUES (7,3,1,8,DATEADD(DAY,-15,SYSDATETIME()));';
EXEC #expect_error N'50036 tek satır: başvuru dönemindeki yarışmada puan', 50036,
 N'INSERT dbo.judge_scores(judge_id,entry_id,criterion_id,score) SELECT 7, entry_id, 1, 8 FROM dbo.entries WHERE competition_id = 1 AND recipe_id = 2;';
EXEC #expect_error N'50036 tek satır: gelecek tarihli scored_at', 50036,
 N'INSERT dbo.judge_scores(judge_id,entry_id,criterion_id,score,scored_at) VALUES (7,1,1,8,DATEADD(HOUR,1,SYSDATETIME()));';
EXEC #expect_error N'50035 tek satır: atanmamış jüri', 50035,
 N'INSERT dbo.judge_scores(judge_id,entry_id,criterion_id,score) VALUES (9,1,1,8);';
EXEC #expect_error N'50035 çok satırlı: geçerli + atanmamış', 50035,
 N'INSERT dbo.judge_scores(judge_id,entry_id,criterion_id,score) VALUES (7,1,1,8),(10,1,1,7);';
EXEC #expect_value N'50035 çok satırlı: hiçbir puan eklenmedi', 0, N'SELECT @v = COUNT(*) FROM dbo.judge_scores;';
EXEC #expect_ok N'judge_scores: çok satırlı geçerli INSERT (2 katılım × 4 kriter)',
 N'INSERT dbo.judge_scores(judge_id,entry_id,criterion_id,score) SELECT 7, e.entry_id, jc.criterion_id, 7 FROM dbo.entries e CROSS JOIN dbo.judging_criteria jc WHERE e.competition_id = 2;';
EXEC #expect_value N'judge_scores: 8 satır eklendi', 8, N'SELECT @v = COUNT(*) FROM dbo.judge_scores;';
EXEC #expect_error N'50036 çok satırlı UPDATE: scored_at geleceğe', 50036,
 N'UPDATE dbo.judge_scores SET scored_at = DATEADD(DAY,1,SYSDATETIME()) WHERE criterion_id IN (1,2);';

/* ---------------- comments: 50040 ---------------- */
EXEC #expect_error N'50040 tek satır: başka tarifteki yoruma yanıt', 50040,
 N'INSERT dbo.comments(recipe_id,user_id,parent_comment_id,content) VALUES (2,5,1,N''Yanlış yer'');';
EXEC #expect_error N'50040 çok satırlı: 1 geçerli + 1 hatalı yanıt', 50040,
 N'INSERT dbo.comments(recipe_id,user_id,parent_comment_id,content) VALUES (1,5,1,N''Doğru''),(1,6,2,N''Yanlış'');';
EXEC #expect_value N'50040 çok satırlı: hiçbir yorum eklenmedi', 2, N'SELECT @v = COUNT(*) FROM dbo.comments;';
EXEC #expect_ok N'comments: çok satırlı geçerli INSERT (yanıt + ana yorum)',
 N'INSERT dbo.comments(recipe_id,user_id,parent_comment_id,content) VALUES (1,5,1,N''Katılıyorum''),(2,6,NULL,N''Yeni yorum'');';
EXEC #expect_error N'50040 UPDATE: yanıtı başka tarife taşıma', 50040,
 N'UPDATE dbo.comments SET recipe_id = 3 WHERE parent_comment_id = 1;';

/* ---------------- recipes: 50018, 50019 (katıldıktan sonra tarif güncellemeleri) ---------------- */
-- Bu noktada: tarif 1 (ayse) C2'de (oylamada, kategori Çorba); tarif 3 (zeynep) C3'te (kesinleşmiş) ve C1'de (başvuruda);
-- tarif 9 (fatma) C1'de (kategorisiz); tarif 4 ve 5'in katılımı yok.
EXEC #expect_error N'50018 tek satır: katılımı olan tarifin sahibi değiştirilemez', 50018,
 N'UPDATE dbo.recipes SET user_id = 6 WHERE recipe_id = 3;';
EXEC #expect_error N'50018 çok satırlı: katılımsız tarif + katılımlı tarif', 50018,
 N'UPDATE dbo.recipes SET user_id = 10 WHERE recipe_id IN (4, 1);';
EXEC #expect_value N'50018 çok satırlı: katılımsız tarifin sahibi de değişmedi', 6, N'SELECT @v = user_id FROM dbo.recipes WHERE recipe_id = 4;';
EXEC #expect_error N'50019 tek satır: oylamadaki yarışmada katılımı olan tarif taslağa çekilemez', 50019,
 N'UPDATE dbo.recipes SET is_published = 0 WHERE recipe_id = 1;';
EXEC #expect_error N'50019 tek satır: kategorili yarışmadaki tarif başka kategoriye taşınamaz', 50019,
 N'UPDATE dbo.recipes SET category_id = 2 WHERE recipe_id = 1;';
EXEC #expect_error N'50019 çok satırlı: katılımsız tarif + başvurudaki tarif taslağa', 50019,
 N'UPDATE dbo.recipes SET is_published = 0 WHERE recipe_id IN (5, 9);';
EXEC #expect_value N'50019 çok satırlı: katılımsız tarif de yayında kaldı', 1, N'SELECT @v = CAST(is_published AS INT) FROM dbo.recipes WHERE recipe_id = 5;';
EXEC #expect_ok N'recipes: kategorisiz yarışmadaki tarifin kategorisi değişebilir', N'UPDATE dbo.recipes SET category_id = 2 WHERE recipe_id = 9;';
EXEC #expect_ok N'recipes: katılımsız tarifin sahibi, kategorisi ve yayın durumu değişebilir',
 N'UPDATE dbo.recipes SET user_id = 10, category_id = 1, is_published = 0 WHERE recipe_id = 4;';

/* ---------------- silme: 50032, 50033 ve kesinleşmemiş yarışmada silme ---------------- */
-- C2'de jüri 7'nin 8 puanı var; C3 kesinleşmiş (jüri 7); C4'te jüri 6 ve 10'un puanı yok.
EXEC #expect_error N'50032 DELETE: kesinleşmiş yarışmanın jürisi çıkarılamaz', 50032,
 N'DELETE dbo.competition_judges WHERE competition_id = 3 AND judge_id = 7;';
EXEC #expect_error N'50033 DELETE: puan vermiş jüri çıkarılamaz', 50033,
 N'DELETE dbo.competition_judges WHERE competition_id = 2 AND judge_id = 7;';
EXEC #expect_error N'50033 çok satırlı DELETE: puansız jüri + puan vermiş jüri', 50033,
 N'DELETE dbo.competition_judges WHERE (competition_id = 4 AND judge_id = 6) OR (competition_id = 2 AND judge_id = 7);';
EXEC #expect_value N'50033 çok satırlı: puansız jüri de çıkarılmadı', 1, N'SELECT @v = COUNT(*) FROM dbo.competition_judges WHERE competition_id = 4 AND judge_id = 6;';
EXEC #expect_ok N'competition_judges: puan vermemiş jüri çıkarılabilir', N'DELETE dbo.competition_judges WHERE competition_id = 4 AND judge_id = 6;';
EXEC #expect_ok N'votes: kesinleşmemiş yarışmada oy silinebilir', N'DELETE dbo.votes WHERE voter_id = 9 AND entry_id = 1;';
EXEC #expect_value N'votes: oy silindi', 0, N'SELECT @v = COUNT(*) FROM dbo.votes WHERE voter_id = 9 AND entry_id = 1;';
GO

/* ---------------- ÖZET ---------------- */
SELECT id, outcome, test, detail FROM #results ORDER BY id;
SELECT outcome, COUNT(*) AS n FROM #results GROUP BY outcome;
IF EXISTS (SELECT 1 FROM #results WHERE outcome = N'FAIL') RAISERROR(N'Başarısız test var.', 16, 1);
GO

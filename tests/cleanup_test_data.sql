-- cleanup_test_data.sql
-- Test verisini siler (FK sırasıyla) ve identity sayaçlarını sıfırlar. Yalnızca test veritabanında, testlerden sonra çalıştırılır.
-- Kesinleşmiş test yarışmalarının oyları, jüri puanları ve jürileri trigger'larca silinemez (50024, 50037, 50032);
-- bu yüzden bu üç tablonun doğrulama trigger'ları silme süresince kapatılır ve sonda yeniden açılır.
-- Script yarıda hata verirse trigger'lar kapalı kalabilir; bu durumda veritabanını run_all.ps1 ile baştan kurun.
USE CookingCompetitionDB;
SET NOCOUNT ON;
ALTER TABLE dbo.votes              DISABLE TRIGGER trg_votes_validate;
ALTER TABLE dbo.judge_scores       DISABLE TRIGGER trg_judge_scores_validate;
ALTER TABLE dbo.competition_judges DISABLE TRIGGER trg_competition_judges_validate;
DELETE dbo.competition_results; DELETE dbo.judge_scores; DELETE dbo.votes; DELETE dbo.user_badges;
DELETE dbo.entries; DELETE dbo.competition_judges; DELETE dbo.competitions; DELETE dbo.seasons;
DELETE dbo.judging_criteria; DELETE dbo.rank_points;
UPDATE dbo.comments SET parent_comment_id = NULL WHERE parent_comment_id IS NOT NULL;
DELETE dbo.comments; DELETE dbo.favorites; DELETE dbo.recipe_tags; DELETE dbo.recipe_ingredients; DELETE dbo.recipe_steps;
DELETE dbo.recipes; DELETE dbo.follows; DELETE dbo.badges; DELETE dbo.users; DELETE dbo.roles;
DELETE dbo.tags; DELETE dbo.ingredients; DELETE dbo.units; DELETE dbo.cuisines; DELETE dbo.categories;
ALTER TABLE dbo.votes              ENABLE TRIGGER trg_votes_validate;
ALTER TABLE dbo.judge_scores       ENABLE TRIGGER trg_judge_scores_validate;
ALTER TABLE dbo.competition_judges ENABLE TRIGGER trg_competition_judges_validate;
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'DBCC CHECKIDENT (N''dbo.' + t.name + N''', RESEED, 0) WITH NO_INFOMSGS;'
FROM sys.identity_columns ic JOIN sys.tables t ON t.object_id = ic.object_id WHERE ic.last_value IS NOT NULL;
EXEC sys.sp_executesql @sql;
-- Kapatılan trigger'ların yeniden açıldığını doğrular (açık değilse script hata verir, run_all.ps1 durur).
IF EXISTS (SELECT 1 FROM sys.triggers WHERE parent_class = 1 AND is_disabled = 1)
    RAISERROR(N'Kapalı trigger kaldı.', 16, 1);
SELECT SUM(p.rows) AS total_rows_left FROM sys.partitions p JOIN sys.tables t ON t.object_id = p.object_id WHERE p.index_id IN (0,1);

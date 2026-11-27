-- 07_finalize_seed.sql
-- Oylaması bitmiş örnek yarışmaları usp_finalize_competition ile kronolojik sırayla kesinleştirir.
-- Sıra önemlidir: rozetlerin ilk kazanıldığı yarışma ve "Usta şef" (3. birincilik) bu sıraya göre belirlenir.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

-- Geçmiş sezon "2026 Bahar".
PRINT N'--- 1: Bahar Çorbaları';
EXEC dbo.usp_finalize_competition @competition_id = 1;
GO
PRINT N'--- 2: Zeytinyağlı Ustaları';
EXEC dbo.usp_finalize_competition @competition_id = 2;
GO

-- Güncel sezonun kapanmış yarışmaları.
PRINT N'--- 3: Anneannemin Ana Yemekleri';
EXEC dbo.usp_finalize_competition @competition_id = 3;
GO
PRINT N'--- 4: Şerbetli ve Sütlü Tatlılar';
EXEC dbo.usp_finalize_competition @competition_id = 4;
GO

PRINT N'4 yarışma kesinleştirildi.';
GO

-- 02_indexes.sql
-- Sık JOIN edilen FK sütunlarına nonclustered indeksler (DESIGN.md bölüm 12).
-- PK ve UNIQUE kısıtları kendi indekslerini zaten oluşturduğu için burada tekrar edilmez.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

/* Kullanıcılar modülü */

-- Rol bazında kullanıcı listeleme.
CREATE NONCLUSTERED INDEX ix_users_role_id ON dbo.users (role_id);
GO

-- "Beni kimler takip ediyor" sorguları (PK follower_id ile başladığı için ayrıca gerekir).
CREATE NONCLUSTERED INDEX ix_follows_followed_id ON dbo.follows (followed_id);
GO

-- Bir rozete sahip kullanıcıları bulma.
CREATE NONCLUSTERED INDEX ix_user_badges_badge_id ON dbo.user_badges (badge_id);
GO

-- Bir yarışmada verilen rozetler (canlı demo, kesinleştirme testleri, kullanıcı rozet geçmişi).
CREATE NONCLUSTERED INDEX ix_user_badges_competition_id ON dbo.user_badges (competition_id);
GO

/* Tarifler modülü */

-- Kullanıcının tarifleri, takip akışı ve katılımcı bulma (entries → recipes → users).
CREATE NONCLUSTERED INDEX ix_recipes_user_id ON dbo.recipes (user_id);
GO

-- Kategoriye göre tarif listeleme ve yarışma kategori kontrolü.
CREATE NONCLUSTERED INDEX ix_recipes_category_id ON dbo.recipes (category_id);
GO

-- Mutfağa göre tarif listeleme.
CREATE NONCLUSTERED INDEX ix_recipes_cuisine_id ON dbo.recipes (cuisine_id);
GO

-- Belirli bir malzemeyi içeren tarifleri bulma (PK recipe_id ile başlar).
CREATE NONCLUSTERED INDEX ix_recipe_ingredients_ingredient_id ON dbo.recipe_ingredients (ingredient_id);
GO

-- Belirli bir etiketi taşıyan tarifleri bulma (PK recipe_id ile başlar).
CREATE NONCLUSTERED INDEX ix_recipe_tags_tag_id ON dbo.recipe_tags (tag_id);
GO

-- Tarifin favori sayısı (PK user_id ile başlar).
CREATE NONCLUSTERED INDEX ix_favorites_recipe_id ON dbo.favorites (recipe_id);
GO

-- Tarifin yorumları ve cascade silme sırasında yorumların bulunması.
CREATE NONCLUSTERED INDEX ix_comments_recipe_id ON dbo.comments (recipe_id);
GO

-- Bir yorumun yanıtları ve self-FK kontrolü.
CREATE NONCLUSTERED INDEX ix_comments_parent_comment_id ON dbo.comments (parent_comment_id);
GO

-- Kullanıcının yorumları (v_user_stats yorum sayısı); is_deleted dahil edildiği için silinmemiş yorum sayımı indeksten yapılır.
CREATE NONCLUSTERED INDEX ix_comments_user_id ON dbo.comments (user_id) INCLUDE (is_deleted);
GO

/* Yarışmalar modülü */

-- Sezondaki yarışmalar ve sezon liderlik tablosu.
CREATE NONCLUSTERED INDEX ix_competitions_season_id ON dbo.competitions (season_id);
GO

-- Bir tarifin katıldığı yarışmalar (UQ competition_id ile başlar).
CREATE NONCLUSTERED INDEX ix_entries_recipe_id ON dbo.entries (recipe_id);
GO

-- Katılım başına oy sayısı ve ortalaması; score dahil edildiği için tabloya dönmeden hesaplanır.
CREATE NONCLUSTERED INDEX ix_votes_entry_id ON dbo.votes (entry_id) INCLUDE (score);
GO

-- Bir kullanıcının jüri olduğu yarışmalar (PK competition_id ile başlar).
CREATE NONCLUSTERED INDEX ix_competition_judges_judge_id ON dbo.competition_judges (judge_id);
GO

-- Katılım başına ağırlıklı jüri ortalaması; criterion_id ve score dahil edildiği için kapsayan indekstir.
CREATE NONCLUSTERED INDEX ix_judge_scores_entry_id ON dbo.judge_scores (entry_id) INCLUDE (criterion_id, score);
GO

PRINT N'18 indeks oluşturuldu.';
GO

-- 01_tables.sql
-- 25 tabloyu ve tüm kısıtlarını (PK, FK, UQ, CHECK, DEFAULT) bağımlılık sırasıyla oluşturur.
-- Tasarım kaynağı: DESIGN.md bölüm 3 ve 6. Kısıt adları DESIGN.md 3.1 kalıbına uyar.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

/* =====================================================================
   KULLANICILAR MODÜLÜ
   ===================================================================== */

-- roles: kullanıcı rolleri (user, moderator, admin).
CREATE TABLE dbo.roles (
    role_id     INT IDENTITY(1,1) NOT NULL,
    role_name   NVARCHAR(30)      NOT NULL,
    description NVARCHAR(200)     NULL,
    CONSTRAINT pk_roles PRIMARY KEY (role_id),
    CONSTRAINT uq_roles_role_name UNIQUE (role_name)
);
GO

-- users: platform kullanıcıları. Fiziksel silme yok, is_active = 0 ile soft delete yapılır.
CREATE TABLE dbo.users (
    user_id           INT IDENTITY(1,1) NOT NULL,
    role_id           INT               NOT NULL,
    username          NVARCHAR(30)      NOT NULL,
    email             NVARCHAR(254)     NOT NULL,
    password_hash     NVARCHAR(255)     NOT NULL,
    full_name         NVARCHAR(100)     NOT NULL,
    bio               NVARCHAR(500)     NULL,
    profile_image_url NVARCHAR(500)     NULL,
    is_active         BIT               NOT NULL CONSTRAINT df_users_is_active  DEFAULT (1),
    created_at        DATETIME2(0)      NOT NULL CONSTRAINT df_users_created_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_users PRIMARY KEY (user_id),
    CONSTRAINT fk_users_roles FOREIGN KEY (role_id) REFERENCES dbo.roles (role_id),
    CONSTRAINT uq_users_username UNIQUE (username),
    CONSTRAINT uq_users_email UNIQUE (email),
    CONSTRAINT ck_users_username_length CHECK (LEN(username) >= 3),
    CONSTRAINT ck_users_email_format CHECK (email LIKE N'%_@_%._%')
);
GO

-- follows: kullanıcının kullanıcıyı takip etmesi (kendine bağlanan M:N). Kendini takip yasak.
CREATE TABLE dbo.follows (
    follower_id INT          NOT NULL,
    followed_id INT          NOT NULL,
    followed_at DATETIME2(0) NOT NULL CONSTRAINT df_follows_followed_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_follows PRIMARY KEY (follower_id, followed_id),
    CONSTRAINT fk_follows_users_follower FOREIGN KEY (follower_id) REFERENCES dbo.users (user_id),
    CONSTRAINT fk_follows_users_followed FOREIGN KEY (followed_id) REFERENCES dbo.users (user_id),
    CONSTRAINT ck_follows_not_self CHECK (follower_id <> followed_id)
);
GO

-- badges: rozet tanımları.
CREATE TABLE dbo.badges (
    badge_id    INT IDENTITY(1,1) NOT NULL,
    badge_name  NVARCHAR(50)      NOT NULL,
    description NVARCHAR(200)     NOT NULL,
    icon_url    NVARCHAR(500)     NULL,
    CONSTRAINT pk_badges PRIMARY KEY (badge_id),
    CONSTRAINT uq_badges_badge_name UNIQUE (badge_name)
);
GO

/* =====================================================================
   TARİFLER MODÜLÜ
   ===================================================================== */

-- categories: tarif kategorileri (çorba, ana yemek, tatlı...).
CREATE TABLE dbo.categories (
    category_id   INT IDENTITY(1,1) NOT NULL,
    category_name NVARCHAR(50)      NOT NULL,
    CONSTRAINT pk_categories PRIMARY KEY (category_id),
    CONSTRAINT uq_categories_category_name UNIQUE (category_name)
);
GO

-- cuisines: mutfaklar (Türk, İtalyan...).
CREATE TABLE dbo.cuisines (
    cuisine_id   INT IDENTITY(1,1) NOT NULL,
    cuisine_name NVARCHAR(50)      NOT NULL,
    CONSTRAINT pk_cuisines PRIMARY KEY (cuisine_id),
    CONSTRAINT uq_cuisines_cuisine_name UNIQUE (cuisine_name)
);
GO

-- recipes: tarifler. total_time_min saklanmayan hesaplanan sütundur; taslak (is_published = 0) yarışmaya katılamaz.
CREATE TABLE dbo.recipes (
    recipe_id      INT IDENTITY(1,1) NOT NULL,
    user_id        INT               NOT NULL,
    category_id    INT               NOT NULL,
    cuisine_id     INT               NULL,
    title          NVARCHAR(150)     NOT NULL,
    description    NVARCHAR(1000)    NULL,
    prep_time_min  SMALLINT          NOT NULL,
    cook_time_min  SMALLINT          NOT NULL,
    total_time_min AS (prep_time_min + cook_time_min),
    servings       TINYINT           NOT NULL,
    difficulty     NVARCHAR(10)      NOT NULL,
    image_url      NVARCHAR(500)     NULL,
    is_published   BIT               NOT NULL CONSTRAINT df_recipes_is_published DEFAULT (1),
    created_at     DATETIME2(0)      NOT NULL CONSTRAINT df_recipes_created_at   DEFAULT (SYSDATETIME()),
    updated_at     DATETIME2(0)      NULL,
    CONSTRAINT pk_recipes PRIMARY KEY (recipe_id),
    CONSTRAINT fk_recipes_users      FOREIGN KEY (user_id)     REFERENCES dbo.users (user_id),
    CONSTRAINT fk_recipes_categories FOREIGN KEY (category_id) REFERENCES dbo.categories (category_id),
    CONSTRAINT fk_recipes_cuisines   FOREIGN KEY (cuisine_id)  REFERENCES dbo.cuisines (cuisine_id),
    CONSTRAINT ck_recipes_prep_time_min CHECK (prep_time_min >= 0),
    CONSTRAINT ck_recipes_cook_time_min CHECK (cook_time_min >= 0),
    CONSTRAINT ck_recipes_servings      CHECK (servings BETWEEN 1 AND 50),
    CONSTRAINT ck_recipes_difficulty    CHECK (difficulty IN (N'easy', N'medium', N'hard')),
    CONSTRAINT ck_recipes_total_time    CHECK (prep_time_min + cook_time_min > 0),
    CONSTRAINT ck_recipes_title         CHECK (LEN(title) > 0)
);
GO

-- recipe_steps: tarifin sıralı hazırlanış adımları (zayıf varlık, kısmi anahtar step_no). Tarif silinince adımlar da silinir.
CREATE TABLE dbo.recipe_steps (
    recipe_id   INT            NOT NULL,
    step_no     TINYINT        NOT NULL,
    instruction NVARCHAR(1000) NOT NULL,
    CONSTRAINT pk_recipe_steps PRIMARY KEY (recipe_id, step_no),
    CONSTRAINT fk_recipe_steps_recipes FOREIGN KEY (recipe_id) REFERENCES dbo.recipes (recipe_id) ON DELETE CASCADE,
    CONSTRAINT ck_recipe_steps_step_no CHECK (step_no >= 1),
    CONSTRAINT ck_recipe_steps_instruction CHECK (LEN(instruction) > 0)
);
GO

-- units: ölçü birimleri (gram, su bardağı...).
CREATE TABLE dbo.units (
    unit_id      INT IDENTITY(1,1) NOT NULL,
    unit_name    NVARCHAR(30)      NOT NULL,
    abbreviation NVARCHAR(10)      NOT NULL,
    CONSTRAINT pk_units PRIMARY KEY (unit_id),
    CONSTRAINT uq_units_unit_name UNIQUE (unit_name),
    CONSTRAINT uq_units_abbreviation UNIQUE (abbreviation)
);
GO

-- ingredients: malzemeler.
CREATE TABLE dbo.ingredients (
    ingredient_id   INT IDENTITY(1,1) NOT NULL,
    ingredient_name NVARCHAR(100)     NOT NULL,
    CONSTRAINT pk_ingredients PRIMARY KEY (ingredient_id),
    CONSTRAINT uq_ingredients_ingredient_name UNIQUE (ingredient_name)
);
GO

-- recipe_ingredients: tarif–malzeme bağlantısı, miktar ve birimle (M:N). Tarif silinince satırlar da silinir.
CREATE TABLE dbo.recipe_ingredients (
    recipe_id     INT           NOT NULL,
    ingredient_id INT           NOT NULL,
    quantity      DECIMAL(8,2)  NOT NULL,
    unit_id       INT           NOT NULL,
    note          NVARCHAR(100) NULL,
    CONSTRAINT pk_recipe_ingredients PRIMARY KEY (recipe_id, ingredient_id),
    CONSTRAINT fk_recipe_ingredients_recipes     FOREIGN KEY (recipe_id)     REFERENCES dbo.recipes (recipe_id) ON DELETE CASCADE,
    CONSTRAINT fk_recipe_ingredients_ingredients FOREIGN KEY (ingredient_id) REFERENCES dbo.ingredients (ingredient_id),
    CONSTRAINT fk_recipe_ingredients_units       FOREIGN KEY (unit_id)       REFERENCES dbo.units (unit_id),
    CONSTRAINT ck_recipe_ingredients_quantity CHECK (quantity > 0)
);
GO

-- tags: etiketler (vegan, glutensiz...).
CREATE TABLE dbo.tags (
    tag_id   INT IDENTITY(1,1) NOT NULL,
    tag_name NVARCHAR(40)      NOT NULL,
    CONSTRAINT pk_tags PRIMARY KEY (tag_id),
    CONSTRAINT uq_tags_tag_name UNIQUE (tag_name)
);
GO

-- recipe_tags: tarif–etiket bağlantısı (M:N). Tarif ya da etiket silinince bağlantı da silinir.
CREATE TABLE dbo.recipe_tags (
    recipe_id INT NOT NULL,
    tag_id    INT NOT NULL,
    CONSTRAINT pk_recipe_tags PRIMARY KEY (recipe_id, tag_id),
    CONSTRAINT fk_recipe_tags_recipes FOREIGN KEY (recipe_id) REFERENCES dbo.recipes (recipe_id) ON DELETE CASCADE,
    CONSTRAINT fk_recipe_tags_tags    FOREIGN KEY (tag_id)    REFERENCES dbo.tags (tag_id) ON DELETE CASCADE
);
GO

-- favorites: kullanıcıların kaydettiği tarifler (M:N). Tarif silinince favori kaydı da silinir.
CREATE TABLE dbo.favorites (
    user_id   INT          NOT NULL,
    recipe_id INT          NOT NULL,
    saved_at  DATETIME2(0) NOT NULL CONSTRAINT df_favorites_saved_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_favorites PRIMARY KEY (user_id, recipe_id),
    CONSTRAINT fk_favorites_users   FOREIGN KEY (user_id)   REFERENCES dbo.users (user_id),
    CONSTRAINT fk_favorites_recipes FOREIGN KEY (recipe_id) REFERENCES dbo.recipes (recipe_id) ON DELETE CASCADE
);
GO

-- comments: tarif yorumları ve yanıtları (kendine bağlanan 1:N). Fiziksel silme yerine is_deleted = 1 kullanılır.
-- Bir yorum kendisine yanıt olamaz (ck_comments_parent_not_self); başka tarifteki yoruma yanıtı trg_comments_validate engeller.
CREATE TABLE dbo.comments (
    comment_id        INT IDENTITY(1,1) NOT NULL,
    recipe_id         INT               NOT NULL,
    user_id           INT               NOT NULL,
    parent_comment_id INT               NULL,
    content           NVARCHAR(1000)    NOT NULL,
    is_deleted        BIT               NOT NULL CONSTRAINT df_comments_is_deleted DEFAULT (0),
    created_at        DATETIME2(0)      NOT NULL CONSTRAINT df_comments_created_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_comments PRIMARY KEY (comment_id),
    CONSTRAINT fk_comments_recipes         FOREIGN KEY (recipe_id)         REFERENCES dbo.recipes (recipe_id) ON DELETE CASCADE,
    CONSTRAINT fk_comments_users           FOREIGN KEY (user_id)           REFERENCES dbo.users (user_id),
    CONSTRAINT fk_comments_comments_parent FOREIGN KEY (parent_comment_id) REFERENCES dbo.comments (comment_id),
    CONSTRAINT ck_comments_content CHECK (LEN(content) > 0),
    CONSTRAINT ck_comments_parent_not_self CHECK (parent_comment_id <> comment_id)
);
GO

/* =====================================================================
   YARIŞMALAR MODÜLÜ
   ===================================================================== */

-- seasons: yarışma sezonları. Çakışma kontrolü trg_seasons_validate ile yapılır.
CREATE TABLE dbo.seasons (
    season_id   INT IDENTITY(1,1) NOT NULL,
    season_name NVARCHAR(50)      NOT NULL,
    start_date  DATE              NOT NULL,
    end_date    DATE              NOT NULL,
    CONSTRAINT pk_seasons PRIMARY KEY (season_id),
    CONSTRAINT uq_seasons_season_name UNIQUE (season_name),
    CONSTRAINT ck_seasons_dates CHECK (start_date < end_date)
);
GO

-- competitions: yarışmalar. Durum saklanmaz, tarihlerden hesaplanır; is_finalized yalnızca kesinleştirme prosedürüyle 1 olur.
CREATE TABLE dbo.competitions (
    competition_id   INT IDENTITY(1,1) NOT NULL,
    season_id        INT               NOT NULL,
    created_by       INT               NOT NULL,
    category_id      INT               NULL,
    title            NVARCHAR(150)     NOT NULL,
    theme            NVARCHAR(150)     NOT NULL,
    description      NVARCHAR(2000)    NULL,
    submission_start DATETIME2(0)      NOT NULL,
    submission_end   DATETIME2(0)      NOT NULL,
    voting_end       DATETIME2(0)      NOT NULL,
    jury_weight      DECIMAL(3,2)      NOT NULL CONSTRAINT df_competitions_jury_weight  DEFAULT (0.50),
    max_entries      SMALLINT          NULL,
    is_finalized     BIT               NOT NULL CONSTRAINT df_competitions_is_finalized DEFAULT (0),
    created_at       DATETIME2(0)      NOT NULL CONSTRAINT df_competitions_created_at   DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_competitions PRIMARY KEY (competition_id),
    CONSTRAINT fk_competitions_seasons    FOREIGN KEY (season_id)   REFERENCES dbo.seasons (season_id),
    CONSTRAINT fk_competitions_users      FOREIGN KEY (created_by)  REFERENCES dbo.users (user_id),
    CONSTRAINT fk_competitions_categories FOREIGN KEY (category_id) REFERENCES dbo.categories (category_id),
    CONSTRAINT ck_competitions_jury_weight CHECK (jury_weight BETWEEN 0 AND 1),
    CONSTRAINT ck_competitions_max_entries CHECK (max_entries > 0),
    CONSTRAINT ck_competitions_dates CHECK (submission_start < submission_end AND submission_end < voting_end),
    CONSTRAINT ck_competitions_title CHECK (LEN(title) > 0),
    CONSTRAINT ck_competitions_theme CHECK (LEN(theme) > 0)
);
GO

-- user_badges: kullanıcıların kazandığı rozetler (M:N). competition_id, rozetin ilk kazanıldığı yarışmadır.
CREATE TABLE dbo.user_badges (
    user_id        INT          NOT NULL,
    badge_id       INT          NOT NULL,
    competition_id INT          NULL,
    awarded_at     DATETIME2(0) NOT NULL CONSTRAINT df_user_badges_awarded_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_user_badges PRIMARY KEY (user_id, badge_id),
    CONSTRAINT fk_user_badges_users        FOREIGN KEY (user_id)        REFERENCES dbo.users (user_id),
    CONSTRAINT fk_user_badges_badges       FOREIGN KEY (badge_id)       REFERENCES dbo.badges (badge_id),
    CONSTRAINT fk_user_badges_competitions FOREIGN KEY (competition_id) REFERENCES dbo.competitions (competition_id)
);
GO

-- entries: bir tarifin bir yarışmaya katılımı. Katılımcı kullanıcı recipes.user_id üzerinden bulunur (3NF).
CREATE TABLE dbo.entries (
    entry_id       INT IDENTITY(1,1) NOT NULL,
    competition_id INT               NOT NULL,
    recipe_id      INT               NOT NULL,
    submitted_at   DATETIME2(0)      NOT NULL CONSTRAINT df_entries_submitted_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_entries PRIMARY KEY (entry_id),
    CONSTRAINT fk_entries_competitions FOREIGN KEY (competition_id) REFERENCES dbo.competitions (competition_id),
    CONSTRAINT fk_entries_recipes      FOREIGN KEY (recipe_id)      REFERENCES dbo.recipes (recipe_id),
    CONSTRAINT uq_entries_competition_id_recipe_id UNIQUE (competition_id, recipe_id),
    CONSTRAINT uq_entries_competition_id_entry_id  UNIQUE (competition_id, entry_id)
);
GO

-- votes: halk oyları, 1–5 (kullanıcı–katılım M:N). PK sayesinde bir kullanıcı bir katılıma tek oy verir.
CREATE TABLE dbo.votes (
    voter_id INT          NOT NULL,
    entry_id INT          NOT NULL,
    score    TINYINT      NOT NULL,
    voted_at DATETIME2(0) NOT NULL CONSTRAINT df_votes_voted_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_votes PRIMARY KEY (voter_id, entry_id),
    CONSTRAINT fk_votes_users   FOREIGN KEY (voter_id) REFERENCES dbo.users (user_id),
    CONSTRAINT fk_votes_entries FOREIGN KEY (entry_id) REFERENCES dbo.entries (entry_id),
    CONSTRAINT ck_votes_score CHECK (score BETWEEN 1 AND 5)
);
GO

-- competition_judges: yarışmaya atanan jüri üyeleri (M:N).
CREATE TABLE dbo.competition_judges (
    competition_id INT          NOT NULL,
    judge_id       INT          NOT NULL,
    assigned_at    DATETIME2(0) NOT NULL CONSTRAINT df_competition_judges_assigned_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_competition_judges PRIMARY KEY (competition_id, judge_id),
    CONSTRAINT fk_competition_judges_competitions FOREIGN KEY (competition_id) REFERENCES dbo.competitions (competition_id),
    CONSTRAINT fk_competition_judges_users        FOREIGN KEY (judge_id)       REFERENCES dbo.users (user_id)
);
GO

-- judging_criteria: jüri kriterleri ve göreli ağırlıkları.
CREATE TABLE dbo.judging_criteria (
    criterion_id   INT IDENTITY(1,1) NOT NULL,
    criterion_name NVARCHAR(50)      NOT NULL,
    weight         DECIMAL(4,2)      NOT NULL,
    description    NVARCHAR(200)     NULL,
    CONSTRAINT pk_judging_criteria PRIMARY KEY (criterion_id),
    CONSTRAINT uq_judging_criteria_criterion_name UNIQUE (criterion_name),
    CONSTRAINT ck_judging_criteria_weight CHECK (weight > 0)
);
GO

-- judge_scores: jüri puanları, 1–10 (jüri × katılım × kriter üçlü ilişkisi).
CREATE TABLE dbo.judge_scores (
    judge_id     INT          NOT NULL,
    entry_id     INT          NOT NULL,
    criterion_id INT          NOT NULL,
    score        TINYINT      NOT NULL,
    scored_at    DATETIME2(0) NOT NULL CONSTRAINT df_judge_scores_scored_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_judge_scores PRIMARY KEY (judge_id, entry_id, criterion_id),
    CONSTRAINT fk_judge_scores_users            FOREIGN KEY (judge_id)     REFERENCES dbo.users (user_id),
    CONSTRAINT fk_judge_scores_entries          FOREIGN KEY (entry_id)     REFERENCES dbo.entries (entry_id),
    CONSTRAINT fk_judge_scores_judging_criteria FOREIGN KEY (criterion_id) REFERENCES dbo.judging_criteria (criterion_id),
    CONSTRAINT ck_judge_scores_score CHECK (score BETWEEN 1 AND 10)
);
GO

/* =====================================================================
   SIRALAMA MODÜLÜ
   ===================================================================== */

-- competition_results: kesinleşmiş yarışma sonuçlarının anlık görüntüsü (bilinçli denormalizasyon).
-- Bileşik FK, competition_id değerinin katılımın gerçek yarışmasıyla tutarlı olmasını garanti eder. Yalnızca usp_finalize_competition yazar.
CREATE TABLE dbo.competition_results (
    entry_id          INT          NOT NULL,
    competition_id    INT          NOT NULL,
    public_vote_count INT          NOT NULL,
    public_avg_score  DECIMAL(4,2) NULL,
    jury_avg_score    DECIMAL(4,2) NULL,
    final_score       DECIMAL(5,2) NOT NULL,
    final_rank        INT          NOT NULL,
    finalized_at      DATETIME2(0) NOT NULL CONSTRAINT df_competition_results_finalized_at DEFAULT (SYSDATETIME()),
    CONSTRAINT pk_competition_results PRIMARY KEY (entry_id),
    CONSTRAINT fk_competition_results_entries FOREIGN KEY (entry_id) REFERENCES dbo.entries (entry_id),
    CONSTRAINT fk_competition_results_entries_competition FOREIGN KEY (competition_id, entry_id)
        REFERENCES dbo.entries (competition_id, entry_id),
    CONSTRAINT uq_competition_results_competition_id_final_rank UNIQUE (competition_id, final_rank),
    CONSTRAINT ck_competition_results_public_vote_count CHECK (public_vote_count >= 0),
    CONSTRAINT ck_competition_results_final_score CHECK (final_score BETWEEN 0 AND 100),
    CONSTRAINT ck_competition_results_final_rank CHECK (final_rank >= 1)
);
GO

-- rank_points: dereceye göre sezon puanı tablosu (lookup). FK yok; tabloda olmayan dereceler 0 puan alır.
CREATE TABLE dbo.rank_points (
    rank_position TINYINT  NOT NULL,
    points        SMALLINT NOT NULL,
    CONSTRAINT pk_rank_points PRIMARY KEY (rank_position),
    CONSTRAINT ck_rank_points_rank_position CHECK (rank_position >= 1),
    CONSTRAINT ck_rank_points_points CHECK (points > 0)
);
GO

PRINT N'25 tablo oluşturuldu.';
GO

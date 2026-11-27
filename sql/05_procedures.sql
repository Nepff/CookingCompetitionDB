-- 05_procedures.sql
-- 5 stored procedure: katılım, oy, jüri puanı, yarışmayı kesinleştirme ve kullanıcıyı pasifleştirme (DESIGN.md bölüm 10).
-- Hepsi SET NOCOUNT ON, TRY/CATCH ve transaction kalıbını kullanır; hata olursa ROLLBACK yapıp hatayı THROW ile çağırana iletir.
-- İş kurallarını trigger'lar uygular; prosedürler kuralları tekrar etmez, trigger hatası (500xx) olduğu gibi çağırana geçer.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

/* =====================================================================
   usp_submit_entry
   ===================================================================== */

-- Bir tarifi bir yarışmaya katar (submitted_at varsayılan = şimdi) ve yeni entry_id değerini sonuç kümesi olarak döndürür.
-- Başvuru dönemi, taslak tarif, jüri, max_entries gibi kuralları trg_entries_validate uygular.
CREATE OR ALTER PROCEDURE dbo.usp_submit_entry
    @competition_id INT,
    @recipe_id      INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @new TABLE (entry_id INT NOT NULL);

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO dbo.entries (competition_id, recipe_id)
        OUTPUT inserted.entry_id INTO @new (entry_id)
        VALUES (@competition_id, @recipe_id);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT entry_id FROM @new;
END;
GO

/* =====================================================================
   usp_cast_vote
   ===================================================================== */

-- Halk oyu verir: kullanıcının bu katılıma oyu varsa puanı ve zamanı günceller, yoksa yeni oy ekler (upsert).
-- UPDLOCK + HOLDLOCK, aynı anda gelen iki çağrının ikisinin de INSERT yolunu seçmesini önler. Kuralları trg_votes_validate uygular.
CREATE OR ALTER PROCEDURE dbo.usp_cast_vote
    @voter_id INT,
    @entry_id INT,
    @score    TINYINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF EXISTS (SELECT 1 FROM dbo.votes WITH (UPDLOCK, HOLDLOCK)
                   WHERE voter_id = @voter_id AND entry_id = @entry_id)
            UPDATE dbo.votes
            SET score = @score,
                voted_at = SYSDATETIME()
            WHERE voter_id = @voter_id
              AND entry_id = @entry_id;
        ELSE
            INSERT INTO dbo.votes (voter_id, entry_id, score)
            VALUES (@voter_id, @entry_id, @score);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* =====================================================================
   usp_score_entry
   ===================================================================== */

-- Jüri puanı verir: jüri × katılım × kriter için puan varsa günceller, yoksa ekler (upsert).
-- Jüri ataması ve oylama dönemi kurallarını trg_judge_scores_validate uygular.
CREATE OR ALTER PROCEDURE dbo.usp_score_entry
    @judge_id     INT,
    @entry_id     INT,
    @criterion_id INT,
    @score        TINYINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF EXISTS (SELECT 1 FROM dbo.judge_scores WITH (UPDLOCK, HOLDLOCK)
                   WHERE judge_id = @judge_id AND entry_id = @entry_id AND criterion_id = @criterion_id)
            UPDATE dbo.judge_scores
            SET score = @score,
                scored_at = SYSDATETIME()
            WHERE judge_id = @judge_id
              AND entry_id = @entry_id
              AND criterion_id = @criterion_id;
        ELSE
            INSERT INTO dbo.judge_scores (judge_id, entry_id, criterion_id, score)
            VALUES (@judge_id, @entry_id, @criterion_id, @score);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* =====================================================================
   usp_finalize_competition
   ===================================================================== */

-- Oylaması bitmiş bir yarışmayı tek transaction içinde kesinleştirir:
-- 1) kontroller (50052 yok, 50051 zaten kesinleşmiş, 50050 oylama sürüyor), 2) v_live_ranking'den competition_results'a yazar,
-- 3) is_finalized = 1, 4) rozetleri verir (kullanıcıda yoksa), 5) sonuç listesini döndürür.
CREATE OR ALTER PROCEDURE dbo.usp_finalize_competition
    @competition_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @is_finalized BIT,
            @voting_end   DATETIME2(0);

    -- Bu yarışmanın sonuçları; rozet kuralları bu tablo üzerinden hesaplanır.
    DECLARE @results TABLE (
        entry_id          INT          NOT NULL PRIMARY KEY,
        user_id           INT          NOT NULL,
        final_rank        INT          NOT NULL,
        public_vote_count INT          NOT NULL,
        jury_avg_score    DECIMAL(4,2) NULL
    );

    -- Verilecek rozetler (kullanıcı, rozet adı).
    DECLARE @awards TABLE (
        user_id    INT          NOT NULL,
        badge_name NVARCHAR(50) NOT NULL
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1) Kontroller. UPDLOCK + HOLDLOCK, aynı yarışmanın aynı anda iki kez kesinleştirilmesini engeller.
        SELECT @is_finalized = is_finalized,
               @voting_end   = voting_end
        FROM dbo.competitions WITH (UPDLOCK, HOLDLOCK)
        WHERE competition_id = @competition_id;

        IF @voting_end IS NULL
            THROW 50052, N'Yarışma bulunamadı.', 1;
        IF @is_finalized = 1
            THROW 50051, N'Yarışma zaten kesinleşmiş.', 1;
        IF SYSDATETIME() < @voting_end
            THROW 50050, N'Oylama bitmeden yarışma kesinleştirilemez.', 1;

        -- 2) Canlı sıralamayı resmi sonuç olarak dondurur (formül v_entry_scores içinde, burada kopyalanmaz).
        INSERT INTO dbo.competition_results
            (entry_id, competition_id, public_vote_count, public_avg_score, jury_avg_score, final_score, final_rank)
        SELECT entry_id, competition_id, public_vote_count, public_avg_score, jury_avg_score, final_score, live_rank
        FROM dbo.v_live_ranking
        WHERE competition_id = @competition_id;

        -- 3) Yarışmayı kesinleşmiş olarak işaretler (trg_competitions_validate yalnızca 0 → 1 geçişine izin verir).
        UPDATE dbo.competitions
        SET is_finalized = 1
        WHERE competition_id = @competition_id;

        -- 4) Rozetler.
        INSERT INTO @results (entry_id, user_id, final_rank, public_vote_count, jury_avg_score)
        SELECT cr.entry_id, r.user_id, cr.final_rank, cr.public_vote_count, cr.jury_avg_score
        FROM dbo.competition_results cr
        JOIN dbo.entries e ON e.entry_id = cr.entry_id
        JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
        WHERE cr.competition_id = @competition_id;

        -- İlk zafer: birinci.
        INSERT INTO @awards (user_id, badge_name)
        SELECT user_id, N'İlk zafer' FROM @results WHERE final_rank = 1;

        -- Podyum: ilk 3.
        INSERT INTO @awards (user_id, badge_name)
        SELECT user_id, N'Podyum' FROM @results WHERE final_rank <= 3;

        -- Halkın seçimi: en çok oy (sayı) alan; eşitlikte final sıralamada en iyi olan; hiç oy yoksa verilmez.
        INSERT INTO @awards (user_id, badge_name)
        SELECT TOP (1) user_id, N'Halkın seçimi'
        FROM @results
        WHERE public_vote_count > 0
        ORDER BY public_vote_count DESC, final_rank ASC;

        -- Jürinin gözdesi: en yüksek jüri ortalaması; eşitlikte final sıralamada en iyi olan; jüri puanı yoksa verilmez.
        INSERT INTO @awards (user_id, badge_name)
        SELECT TOP (1) user_id, N'Jürinin gözdesi'
        FROM @results
        WHERE jury_avg_score IS NOT NULL
        ORDER BY jury_avg_score DESC, final_rank ASC;

        -- Usta şef: bu yarışmanın birincisi; tüm zamanlardaki birincilik sayısı (bu yarışma dahil) >= 3 ve rozet kullanıcıda yok.
        INSERT INTO @awards (user_id, badge_name)
        SELECT res.user_id, N'Usta şef'
        FROM @results res
        WHERE res.final_rank = 1
          AND (SELECT COUNT(*)
               FROM dbo.competition_results cr
               JOIN dbo.entries e ON e.entry_id = cr.entry_id
               JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
               WHERE r.user_id = res.user_id
                 AND cr.final_rank = 1) >= 3
          AND NOT EXISTS (
              SELECT 1
              FROM dbo.user_badges ub
              JOIN dbo.badges b ON b.badge_id = ub.badge_id
              WHERE ub.user_id = res.user_id
                AND b.badge_name = N'Usta şef'
          );

        -- Kullanıcıda olmayan rozetleri bu yarışma adına verir (her rozet kullanıcı başına bir kez, PK bunu da garanti eder).
        INSERT INTO dbo.user_badges (user_id, badge_id, competition_id)
        SELECT DISTINCT a.user_id, b.badge_id, @competition_id
        FROM @awards a
        JOIN dbo.badges b ON b.badge_name = a.badge_name
        WHERE NOT EXISTS (
            SELECT 1
            FROM dbo.user_badges ub
            WHERE ub.user_id = a.user_id
              AND ub.badge_id = b.badge_id
        );

        -- 5) Sonuç listesi.
        SELECT cr.final_rank,
               cr.entry_id,
               e.recipe_id,
               r.title AS recipe_title,
               r.user_id,
               u.username,
               cr.public_vote_count,
               cr.public_avg_score,
               cr.jury_avg_score,
               cr.final_score
        FROM dbo.competition_results cr
        JOIN dbo.entries e ON e.entry_id = cr.entry_id
        JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
        JOIN dbo.users u   ON u.user_id = r.user_id
        WHERE cr.competition_id = @competition_id
        ORDER BY cr.final_rank;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* =====================================================================
   usp_deactivate_user
   ===================================================================== */

-- Kullanıcıyı pasifleştirir (soft delete: is_active = 0). Kullanıcı yoksa ya da zaten pasifse 50060.
-- Kullanıcının geçmiş tarifleri, oyları ve sonuçları korunur; liderlik tablolarında is_active = 0 ile görünmeye devam eder.
CREATE OR ALTER PROCEDURE dbo.usp_deactivate_user
    @user_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.users
        SET is_active = 0
        WHERE user_id = @user_id
          AND is_active = 1;

        IF @@ROWCOUNT = 0
            THROW 50060, N'Kullanıcı bulunamadı ya da zaten pasif.', 1;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

PRINT N'5 prosedür oluşturuldu.';
GO

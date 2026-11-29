-- 04_triggers.sql
-- Başka tabloya bakmayı gerektiren iş kurallarını uygulayan 9 AFTER trigger (DESIGN.md bölüm 7 ve 11).
-- Hepsi set-based: SQL Server trigger'ı ifade başına bir kez çalıştırır, bu yüzden kontroller inserted/deleted tablolarının tamamı üzerinde yapılır.
-- Kural ihlalinde THROW işlemi (ve tüm ifadeyi) geri alır; çok satırlı bir ifadede tek bir hatalı satır bile tüm ifadeyi iptal eder.
-- votes, judge_scores ve competition_judges trigger'ları DELETE'i de izler: kesinleşmiş yarışmanın oyları, jüri puanları ve jürisi silinemez.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

/* =====================================================================
   trg_recipes_set_updated_at
   ===================================================================== */

-- Güncellenen tariflerin updated_at sütununu şu anki zamana çeker (yalnızca o ifadede güncellenen satırlar).
-- Trigger kendi UPDATE'iyle yeniden tetiklenmesin diye iç içe çağrıda hemen çıkar.
CREATE OR ALTER TRIGGER dbo.trg_recipes_set_updated_at
ON dbo.recipes
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;

    UPDATE r
    SET updated_at = SYSDATETIME()
    FROM dbo.recipes r
    JOIN inserted i ON i.recipe_id = r.recipe_id;
END;
GO

/* =====================================================================
   trg_recipes_validate
   ===================================================================== */

-- Katılım kuralları tarif katıldıktan sonra da geçerli kalsın diye tarif güncellemelerini denetler.
-- 50018: Yarışmaya katılmış (kesinleşmişler dahil) tarifin sahibi değiştirilemez. Katılımcı recipes.user_id üzerinden bulunduğu için
--        sahip değişirse sonuçlar, rozet geçmişi ve liderlik tabloları başka kullanıcıya geçerdi; 50013 ve 50015 de atlatılabilirdi.
-- 50019: Kesinleşmemiş bir yarışmada katılımı olan tarif taslağa çekilemez (50011'in aynası) ve kategorisi,
--        yarışmanın kategorisi tanımlıysa ondan farklı yapılamaz (50014'ün aynası).
-- updated_at güncellemesi (trg_recipes_set_updated_at) bu trigger'ı iç içe tetikler; değişen sütun olmadığı için kontroller geçer.
CREATE OR ALTER TRIGGER dbo.trg_recipes_validate
ON dbo.recipes
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- 50018: sahibi değişen ve en az bir katılımı olan tarif.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.recipe_id = i.recipe_id
        WHERE i.user_id <> d.user_id
          AND EXISTS (SELECT 1 FROM dbo.entries e WHERE e.recipe_id = i.recipe_id)
    )
        THROW 50018, N'Yarışmaya katılmış tarifin sahibi değiştirilemez.', 1;

    -- 50019: güncellenen tarifin kesinleşmemiş bir yarışmadaki katılımı artık 50011 ya da 50014 kuralına uymuyorsa.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e      ON e.recipe_id = i.recipe_id
        JOIN dbo.competitions c ON c.competition_id = e.competition_id
        WHERE c.is_finalized = 0
          AND (i.is_published = 0
               OR (c.category_id IS NOT NULL AND i.category_id <> c.category_id))
    )
        THROW 50019, N'Kesinleşmemiş yarışmada katılımı olan tarif taslağa çekilemez ve yarışmanın kategorisi dışına taşınamaz.', 1;
END;
GO

/* =====================================================================
   trg_seasons_validate
   ===================================================================== */

-- 50004: Sezonlar tarih olarak çakışamaz. İki sezon en az bir ortak günü paylaşıyorsa çakışır (bitiş günü dahil).
-- AFTER trigger tabloyu yeni satırlarla birlikte gördüğü için aynı ifadede eklenen sezonların birbiriyle çakışması da yakalanır.
-- 50005: Sezon tarihleri, içindeki bir yarışmayı (kesinleşmişler dahil) sezon dışında bırakacak şekilde değiştirilemez.
CREATE OR ALTER TRIGGER dbo.trg_seasons_validate
ON dbo.seasons
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.seasons s
          ON s.season_id <> i.season_id
         AND i.start_date <= s.end_date
         AND s.start_date <= i.end_date
    )
        THROW 50004, N'Sezonlar tarih olarak çakışamaz.', 1;

    -- 50005: sezonun yeni tarihleri, içindeki bir yarışmanın tarihlerini kapsamıyorsa (50002 ile aynı sınırlar).
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.competitions c ON c.season_id = i.season_id
        WHERE c.submission_start < CAST(i.start_date AS DATETIME2(0))
           OR c.voting_end > DATEADD(DAY, 1, CAST(i.end_date AS DATETIME2(0)))
    )
        THROW 50005, N'Sezon tarihleri, içindeki bir yarışmayı sezon dışında bırakacak şekilde değiştirilemez.', 1;
END;
GO

/* =====================================================================
   trg_competitions_validate
   ===================================================================== */

-- 50003: Kesinleşmiş yarışmanın hiçbir sütunu değiştirilemez (yalnızca is_finalized 0 → 1 geçişine izin verilir).
-- 50001: Yarışmayı yalnızca aktif bir admin oluşturabilir. Ekleme anında ve created_by değiştiğinde kontrol edilir;
--        böylece yaratıcısı sonradan pasifleşen bir yarışma yine kesinleştirilebilir.
-- 50002: Yarışma tarihleri sezon içinde olmalı (sezonun bitiş günü tamamen dahil). Eklemede ve sezon/tarih değiştiğinde kontrol edilir.
CREATE OR ALTER TRIGGER dbo.trg_competitions_validate
ON dbo.competitions
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- 50003: önceki hali kesinleşmiş olan satırda herhangi bir sütun değiştiyse (EXCEPT, NULL'ları da doğru karşılaştırır).
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.competition_id = i.competition_id
        WHERE d.is_finalized = 1
          AND EXISTS (
              SELECT i.season_id, i.created_by, i.category_id, i.title, i.theme, i.description,
                     i.submission_start, i.submission_end, i.voting_end, i.jury_weight,
                     i.max_entries, i.is_finalized, i.created_at
              EXCEPT
              SELECT d.season_id, d.created_by, d.category_id, d.title, d.theme, d.description,
                     d.submission_start, d.submission_end, d.voting_end, d.jury_weight,
                     d.max_entries, d.is_finalized, d.created_at
          )
    )
        THROW 50003, N'Kesinleşmiş yarışma değiştirilemez.', 1;

    -- 50001: yeni eklenen ya da yaratıcısı değişen satırlarda yaratıcı aktif bir admin değilse.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.competition_id = i.competition_id
        WHERE (d.competition_id IS NULL OR d.created_by <> i.created_by)
          AND NOT EXISTS (
              SELECT 1
              FROM dbo.users u
              JOIN dbo.roles r ON r.role_id = u.role_id
              WHERE u.user_id = i.created_by
                AND u.is_active = 1
                AND r.role_name = N'admin'
          )
    )
        THROW 50001, N'Yarışmayı yalnızca aktif bir admin oluşturabilir.', 1;

    -- 50002: yeni eklenen ya da sezonu/tarihleri değişen satırlarda tarihler sezon aralığının dışındaysa.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.seasons s ON s.season_id = i.season_id
        LEFT JOIN deleted d ON d.competition_id = i.competition_id
        WHERE (d.competition_id IS NULL
               OR d.season_id <> i.season_id
               OR d.submission_start <> i.submission_start
               OR d.voting_end <> i.voting_end)
          AND (i.submission_start < CAST(s.start_date AS DATETIME2(0))
               OR i.voting_end > DATEADD(DAY, 1, CAST(s.end_date AS DATETIME2(0))))
    )
        THROW 50002, N'Yarışma tarihleri sezon tarihleri içinde olmalı.', 1;
END;
GO

/* =====================================================================
   trg_entries_validate
   ===================================================================== */

-- Katılım kuralları 50010–50017. Kontrol sırası: önce kesinleşme (50017), sonra satır bazlı kurallar,
-- en son eklemeden sonraki toplam duruma bakan kurallar (50013 kullanıcı başına tek tarif, 50016 max_entries).
CREATE OR ALTER TRIGGER dbo.trg_entries_validate
ON dbo.entries
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- 50017: yeni ya da eski yarışma kesinleşmişse (UPDATE ile katılımı kesinleşmiş yarışmadan çıkarmak da yasak).
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.competitions c ON c.competition_id = i.competition_id WHERE c.is_finalized = 1)
       OR EXISTS (SELECT 1 FROM deleted d JOIN dbo.competitions c ON c.competition_id = d.competition_id WHERE c.is_finalized = 1)
        THROW 50017, N'Kesinleşmiş yarışmaya katılım eklenemez veya değiştirilemez.', 1;

    -- 50010: submitted_at başvuru döneminde olmalı (başlangıç dahil, bitiş hariç) ve gelecekte olmamalı.
    -- "Şu an" sütunla aynı hassasiyete (saniye) yuvarlanır; yoksa varsayılan SYSDATETIME() yukarı yuvarlandığında kayıt gelecekte sayılırdı.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.competitions c ON c.competition_id = i.competition_id
        WHERE i.submitted_at <  c.submission_start
           OR i.submitted_at >= c.submission_end
           OR i.submitted_at >  CAST(SYSDATETIME() AS DATETIME2(0))
    )
        THROW 50010, N'Katılım yalnızca başvuru döneminde yapılabilir.', 1;

    -- 50011: taslak tarif katılamaz.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.recipes r ON r.recipe_id = i.recipe_id
        WHERE r.is_published = 0
    )
        THROW 50011, N'Yalnızca yayınlanmış tarif yarışmaya katılabilir.', 1;

    -- 50012: tarifin sahibi aktif olmalı.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.recipes r ON r.recipe_id = i.recipe_id
        JOIN dbo.users u   ON u.user_id = r.user_id
        WHERE u.is_active = 0
    )
        THROW 50012, N'Tarif sahibi aktif bir kullanıcı olmalı.', 1;

    -- 50014: yarışmanın kategorisi tanımlıysa tarif o kategoride olmalı.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.competitions c ON c.competition_id = i.competition_id
        JOIN dbo.recipes r      ON r.recipe_id = i.recipe_id
        WHERE c.category_id IS NOT NULL
          AND r.category_id <> c.category_id
    )
        THROW 50014, N'Tarif, yarışmanın kategorisinde olmalı.', 1;

    -- 50015: tarif sahibi o yarışmanın jüri üyesi olamaz.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.recipes r ON r.recipe_id = i.recipe_id
        JOIN dbo.competition_judges cj
          ON cj.competition_id = i.competition_id
         AND cj.judge_id = r.user_id
    )
        THROW 50015, N'Yarışmanın jüri üyesi o yarışmaya katılamaz.', 1;

    -- 50013: etkilenen yarışmalarda bir kullanıcının birden fazla katılımı varsa (aynı ifadede eklenen satırlar dahil).
    IF EXISTS (
        SELECT 1
        FROM dbo.entries e
        JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
        WHERE e.competition_id IN (SELECT competition_id FROM inserted)
        GROUP BY e.competition_id, r.user_id
        HAVING COUNT(*) > 1
    )
        THROW 50013, N'Bir kullanıcı bir yarışmaya en fazla bir tarifle katılabilir.', 1;

    -- 50016: etkilenen yarışmalarda katılım sayısı max_entries sınırını aşıyorsa.
    IF EXISTS (
        SELECT 1
        FROM dbo.competitions c
        JOIN dbo.entries e ON e.competition_id = c.competition_id
        WHERE c.competition_id IN (SELECT competition_id FROM inserted)
          AND c.max_entries IS NOT NULL
        GROUP BY c.competition_id, c.max_entries
        HAVING COUNT(*) > c.max_entries
    )
        THROW 50016, N'Yarışmanın katılım sınırı (max_entries) aşılamaz.', 1;
END;
GO

/* =====================================================================
   trg_votes_validate
   ===================================================================== */

-- Halk oyu kuralları 50020–50024. Önce kesinleşme (50024), sonra dönem, aktiflik, jüri ve kendi katılımı kontrolleri.
-- DELETE'te yalnızca 50024 çalışır (inserted boştur): kesinleşmiş yarışmanın oyu silinirse canlı puanlar resmi sonuçtan ayrışırdı.
CREATE OR ALTER TRIGGER dbo.trg_votes_validate
ON dbo.votes
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    -- 50024: yeni ya da eski (silinen dahil) katılımın yarışması kesinleşmişse.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e      ON e.entry_id = i.entry_id
        JOIN dbo.competitions c ON c.competition_id = e.competition_id
        WHERE c.is_finalized = 1
    )
    OR EXISTS (
        SELECT 1
        FROM deleted d
        JOIN dbo.entries e      ON e.entry_id = d.entry_id
        JOIN dbo.competitions c ON c.competition_id = e.competition_id
        WHERE c.is_finalized = 1
    )
        THROW 50024, N'Kesinleşmiş yarışmada oy eklenemez, değiştirilemez veya silinemez.', 1;

    -- 50021: voted_at oylama döneminde olmalı (submission_end dahil, voting_end hariç) ve gelecekte olmamalı.
    -- "Şu an" DATETIME2(0) hassasiyetine yuvarlanır (50010 notuna bakınız).
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e      ON e.entry_id = i.entry_id
        JOIN dbo.competitions c ON c.competition_id = e.competition_id
        WHERE i.voted_at <  c.submission_end
           OR i.voted_at >= c.voting_end
           OR i.voted_at >  CAST(SYSDATETIME() AS DATETIME2(0))
    )
        THROW 50021, N'Oy yalnızca oylama döneminde verilebilir.', 1;

    -- 50022: oy veren aktif olmalı.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.users u ON u.user_id = i.voter_id
        WHERE u.is_active = 0
    )
        THROW 50022, N'Oy veren aktif bir kullanıcı olmalı.', 1;

    -- 50023: oy veren o yarışmanın jüri üyesi olamaz.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e ON e.entry_id = i.entry_id
        JOIN dbo.competition_judges cj
          ON cj.competition_id = e.competition_id
         AND cj.judge_id = i.voter_id
    )
        THROW 50023, N'Yarışmanın jüri üyesi o yarışmada halk oyu kullanamaz.', 1;

    -- 50020: kullanıcı kendi tarifiyle yapılan katılıma oy veremez.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e ON e.entry_id = i.entry_id
        JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
        WHERE r.user_id = i.voter_id
    )
        THROW 50020, N'Kullanıcı kendi katılımına oy veremez.', 1;
END;
GO

/* =====================================================================
   trg_competition_judges_validate
   ===================================================================== */

-- Jüri atama kuralları 50030–50033: kesinleşmiş yarışmanın jürisi değişmez, jüri aktif olmalı, katılımcı jüri olamaz,
-- puan vermiş jüri yarışmadan çıkarılamaz. DELETE'te yalnızca 50032 ve 50033 çalışır (inserted boştur).
CREATE OR ALTER TRIGGER dbo.trg_competition_judges_validate
ON dbo.competition_judges
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    -- 50032: yeni ya da eski (silinen dahil) yarışma kesinleşmişse.
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.competitions c ON c.competition_id = i.competition_id WHERE c.is_finalized = 1)
       OR EXISTS (SELECT 1 FROM deleted d JOIN dbo.competitions c ON c.competition_id = d.competition_id WHERE c.is_finalized = 1)
        THROW 50032, N'Kesinleşmiş yarışmanın jürisine ekleme, değişiklik veya çıkarma yapılamaz.', 1;

    -- 50031: jüri aktif olmalı.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.users u ON u.user_id = i.judge_id
        WHERE u.is_active = 0
    )
        THROW 50031, N'Jüri aktif bir kullanıcı olmalı.', 1;

    -- 50030: jüri o yarışmaya tarifiyle katılmış olamaz.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e ON e.competition_id = i.competition_id
        JOIN dbo.recipes r ON r.recipe_id = e.recipe_id
        WHERE r.user_id = i.judge_id
    )
        THROW 50030, N'O yarışmaya katılımı olan kullanıcı jüri olamaz.', 1;

    -- 50033: çıkarılan (ya da UPDATE ile taşınan) jürinin o yarışmada puanı varsa ve jüri artık o yarışmaya atanmış değilse.
    -- 50035'in aynası: aksi halde atanmamış bir jürinin puanları final puana katılmaya devam ederdi.
    IF EXISTS (
        SELECT 1
        FROM deleted d
        JOIN dbo.entries e       ON e.competition_id = d.competition_id
        JOIN dbo.judge_scores js ON js.entry_id = e.entry_id
                                AND js.judge_id = d.judge_id
        WHERE NOT EXISTS (
            SELECT 1
            FROM dbo.competition_judges cj
            WHERE cj.competition_id = d.competition_id
              AND cj.judge_id = d.judge_id
        )
    )
        THROW 50033, N'Puan vermiş jüri yarışmadan çıkarılamaz.', 1;
END;
GO

/* =====================================================================
   trg_judge_scores_validate
   ===================================================================== */

-- Jüri puanı kuralları 50035–50037: kesinleşmiş yarışmada puan yok, yalnızca oylama döneminde, yalnızca atandığı yarışmada.
-- judge_scores tablosunda competition_id yok (3NF); yarışmaya entries üzerinden ulaşılır.
-- DELETE'te yalnızca 50037 çalışır (inserted boştur).
CREATE OR ALTER TRIGGER dbo.trg_judge_scores_validate
ON dbo.judge_scores
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    -- 50037: yeni ya da eski (silinen dahil) katılımın yarışması kesinleşmişse.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e      ON e.entry_id = i.entry_id
        JOIN dbo.competitions c ON c.competition_id = e.competition_id
        WHERE c.is_finalized = 1
    )
    OR EXISTS (
        SELECT 1
        FROM deleted d
        JOIN dbo.entries e      ON e.entry_id = d.entry_id
        JOIN dbo.competitions c ON c.competition_id = e.competition_id
        WHERE c.is_finalized = 1
    )
        THROW 50037, N'Kesinleşmiş yarışmada jüri puanı eklenemez, değiştirilemez veya silinemez.', 1;

    -- 50036: scored_at oylama döneminde olmalı (oy kuralıyla aynı) ve gelecekte olmamalı.
    -- "Şu an" DATETIME2(0) hassasiyetine yuvarlanır (50010 notuna bakınız).
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e      ON e.entry_id = i.entry_id
        JOIN dbo.competitions c ON c.competition_id = e.competition_id
        WHERE i.scored_at <  c.submission_end
           OR i.scored_at >= c.voting_end
           OR i.scored_at >  CAST(SYSDATETIME() AS DATETIME2(0))
    )
        THROW 50036, N'Jüri puanı yalnızca oylama döneminde verilebilir.', 1;

    -- 50035: jüri, katılımın yarışmasına atanmış olmalı.
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.entries e ON e.entry_id = i.entry_id
        WHERE NOT EXISTS (
            SELECT 1
            FROM dbo.competition_judges cj
            WHERE cj.competition_id = e.competition_id
              AND cj.judge_id = i.judge_id
        )
    )
        THROW 50035, N'Jüri yalnızca atandığı yarışmadaki katılımları puanlayabilir.', 1;
END;
GO

/* =====================================================================
   trg_comments_validate
   ===================================================================== */

-- 50040: Yanıt, aynı tarifteki bir yoruma verilmeli (parent_comment_id doluysa üst yorumun tarifi aynı olmalı).
CREATE OR ALTER TRIGGER dbo.trg_comments_validate
ON dbo.comments
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.comments p ON p.comment_id = i.parent_comment_id
        WHERE p.recipe_id <> i.recipe_id
    )
        THROW 50040, N'Yanıt, aynı tarifteki bir yoruma verilmeli.', 1;
END;
GO

PRINT N'9 trigger oluşturuldu.';
GO

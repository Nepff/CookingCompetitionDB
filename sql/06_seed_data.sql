-- 06_seed_data.sql
-- Örnek veri (DESIGN.md bölüm 14). Trigger'lar KAPATILMADAN eklenir; tüm veri iş kurallarına uyar.
-- Ana tablolarda açık ID'ler kullanılır (SET IDENTITY_INSERT), böylece demo her kurulumda aynıdır.
-- Zaman senaryosu: "2026 Bahar" sabit tarihli geçmiş sezondur; güncel sezon ve yarışmaları script'in çalıştığı güne göre hesaplanır.
-- Not: Güncel sezon bugün-75 gün ile bugün+60 gün arasıdır; script 14.09.2026'dan önce çalıştırılırsa "2026 Bahar" ile çakışır (50004).
-- Yarışmaların kesinleştirilmesi 07_finalize_seed.sql dosyasındadır.

USE CookingCompetitionDB;
SET NOCOUNT ON;
GO

-- Boş olmayan veritabanına ikinci kez yüklemeyi engeller (açık ID'ler çakışırdı).
IF EXISTS (SELECT 1 FROM dbo.users)
BEGIN
    RAISERROR(N'Veritabanında zaten veri var. Örnek veri yalnızca boş veritabanına yüklenir (önce 00–05 çalıştırın).', 16, 1);
    SET NOEXEC ON;
END;
GO

/* =====================================================================
   1. Lookup tabloları: roller, kategoriler, mutfaklar, birimler, malzemeler, etiketler, rozetler, kriterler, puan tablosu
   ===================================================================== */

-- Roller.
SET IDENTITY_INSERT dbo.roles ON;
INSERT INTO dbo.roles (role_id, role_name, description) VALUES
 (1, N'user',      N'Tarif paylaşan, yarışmalara katılan ve oy veren standart kullanıcı'),
 (2, N'moderator', N'Yorum ve içerikleri denetleyen kullanıcı'),
 (3, N'admin',     N'Sezon ve yarışma oluşturan yönetici');
SET IDENTITY_INSERT dbo.roles OFF;

-- Tarif kategorileri.
SET IDENTITY_INSERT dbo.categories ON;
INSERT INTO dbo.categories (category_id, category_name) VALUES
 (1, N'Çorba'), (2, N'Ana yemek'), (3, N'Zeytinyağlı'), (4, N'Hamur işi'),
 (5, N'Tatlı'), (6, N'Salata'), (7, N'Meze'), (8, N'Kahvaltılık');
SET IDENTITY_INSERT dbo.categories OFF;

-- Mutfaklar.
SET IDENTITY_INSERT dbo.cuisines ON;
INSERT INTO dbo.cuisines (cuisine_id, cuisine_name) VALUES
 (1, N'Türk'), (2, N'İtalyan'), (3, N'Fransız'), (4, N'Meksika'),
 (5, N'Japon'), (6, N'Hint'), (7, N'Yunan'), (8, N'Orta Doğu');
SET IDENTITY_INSERT dbo.cuisines OFF;

-- Ölçü birimleri.
SET IDENTITY_INSERT dbo.units ON;
INSERT INTO dbo.units (unit_id, unit_name, abbreviation) VALUES
 (1, N'gram', N'g'), (2, N'kilogram', N'kg'), (3, N'mililitre', N'ml'), (4, N'litre', N'lt'),
 (5, N'su bardağı', N'sb'), (6, N'çay bardağı', N'çb'), (7, N'yemek kaşığı', N'yk'), (8, N'tatlı kaşığı', N'tk'),
 (9, N'çay kaşığı', N'çk'), (10, N'adet', N'ad'), (11, N'diş', N'dş'), (12, N'tutam', N'ttm');
SET IDENTITY_INSERT dbo.units OFF;

-- Malzemeler.
SET IDENTITY_INSERT dbo.ingredients ON;
INSERT INTO dbo.ingredients (ingredient_id, ingredient_name) VALUES
 (1, N'Kırmızı mercimek'), (2, N'Soğan'), (3, N'Havuç'), (4, N'Patates'), (5, N'Tereyağı'),
 (6, N'Zeytinyağı'), (7, N'Ayçiçek yağı'), (8, N'Un'), (9, N'Tuz'), (10, N'Karabiber'),
 (11, N'Pul biber'), (12, N'Kimyon'), (13, N'Kuru nane'), (14, N'Domates'), (15, N'Domates salçası'),
 (16, N'Biber salçası'), (17, N'Sarımsak'), (18, N'Patlıcan'), (19, N'Kıyma'), (20, N'Yeşil biber'),
 (21, N'Sivri biber'), (22, N'Maydanoz'), (23, N'Limon'), (24, N'Yoğurt'), (25, N'Yumurta'),
 (26, N'Süt'), (27, N'Toz şeker'), (28, N'Pirinç'), (29, N'Bulgur'), (30, N'Nohut'),
 (31, N'Kuru fasulye'), (32, N'Tarhana'), (33, N'Pirinç unu'), (34, N'Nişasta'), (35, N'Vanilya'),
 (36, N'Tarçın'), (37, N'Ceviz'), (38, N'Antep fıstığı'), (39, N'Kabak'), (40, N'Taze fasulye'),
 (41, N'Enginar'), (42, N'Dereotu'), (43, N'Tavuk göğsü'), (44, N'Kuzu eti'), (45, N'Dana eti'),
 (46, N'Beyaz peynir'), (47, N'Kaşar peyniri'), (48, N'Yufka'), (49, N'Makarna'), (50, N'İrmik'),
 (51, N'Tahin'), (52, N'Kuru üzüm'), (53, N'Bal kabağı'), (54, N'Ispanak'), (55, N'Mantar'),
 (56, N'Salatalık'), (57, N'Marul'), (58, N'Nar ekşisi'), (59, N'Sumak'), (60, N'Kekik'),
 (61, N'Su'), (62, N'Kabartma tozu'), (63, N'Kuru maya'), (64, N'Susam'), (65, N'Zeytin'),
 (66, N'Krema'), (67, N'Aşurelik buğday'), (68, N'Üzüm pekmezi');
SET IDENTITY_INSERT dbo.ingredients OFF;

-- Etiketler.
SET IDENTITY_INSERT dbo.tags ON;
INSERT INTO dbo.tags (tag_id, tag_name) VALUES
 (1, N'vegan'), (2, N'vejetaryen'), (3, N'glutensiz'), (4, N'pratik'), (5, N'bütçe dostu'), (6, N'geleneksel'),
 (7, N'acılı'), (8, N'fırında'), (9, N'çocuklara uygun'), (10, N'yüksek protein'), (11, N'şekersiz'), (12, N'kış yemeği');
SET IDENTITY_INSERT dbo.tags OFF;

-- Rozetler: ilk 5'i usp_finalize_competition tarafından isimle verilir (DESIGN.md 6.4), son 2'si elle verilir.
SET IDENTITY_INSERT dbo.badges ON;
INSERT INTO dbo.badges (badge_id, badge_name, description) VALUES
 (1, N'İlk zafer',         N'Bir yarışmada birinci ol'),
 (2, N'Podyum',            N'Bir yarışmada ilk 3''e gir'),
 (3, N'Halkın seçimi',     N'Bir yarışmada en çok halk oyunu al'),
 (4, N'Jürinin gözdesi',   N'Bir yarışmada en yüksek jüri ortalamasını al'),
 (5, N'Usta şef',          N'Toplam 3 yarışma birinciliğine ulaş'),
 (6, N'Topluluk yıldızı',  N'Yorumları ve paylaşımlarıyla topluluğa katkı sağla (moderatör verir)'),
 (7, N'Kurucu üye',        N'Platformun ilk kullanıcılarından ol');
SET IDENTITY_INSERT dbo.badges OFF;

-- Jüri kriterleri ve göreli ağırlıkları (DESIGN.md 6.22).
SET IDENTITY_INSERT dbo.judging_criteria ON;
INSERT INTO dbo.judging_criteria (criterion_id, criterion_name, weight, description) VALUES
 (1, N'Lezzet',           0.40, N'Tat dengesi, pişme derecesi ve baharat kullanımı'),
 (2, N'Sunum',            0.25, N'Tabağın görünüşü ve servis'),
 (3, N'Yaratıcılık',      0.20, N'Tarife getirilen özgün yorum'),
 (4, N'Uygulanabilirlik', 0.15, N'Tarifin evde kolayca tekrarlanabilmesi');
SET IDENTITY_INSERT dbo.judging_criteria OFF;

-- Dereceye göre sezon puanı (DESIGN.md 6.25). 10'dan sonraki dereceler 0 puan alır.
INSERT INTO dbo.rank_points (rank_position, points) VALUES
 (1, 25), (2, 18), (3, 15), (4, 12), (5, 10), (6, 8), (7, 6), (8, 4), (9, 2), (10, 1);
GO

/* =====================================================================
   2. Kullanıcılar ve takip ilişkileri
   ===================================================================== */

-- 30 kullanıcı: 2 admin, 1 moderatör, 4 şef (jüri olarak atanır), 23 kullanıcı.
-- recep.altun dosyanın sonunda usp_deactivate_user ile pasifleştirilir (geçmiş sonuçları liderlikte is_active = 0 ile görünür);
-- leyla.baran baştan pasiftir. password_hash örnek veridir, gerçek bir hash değildir.
SET IDENTITY_INSERT dbo.users ON;
INSERT INTO dbo.users (user_id, role_id, username, email, password_hash, full_name, bio, is_active, created_at)
SELECT v.user_id, v.role_id, v.username, v.username + N'@ornek.com', N'$2b$12$ORNEKVERI.gercek.hash.degildir',
       v.full_name, v.bio, v.is_active, DATEADD(DAY, v.user_id, CAST('2026-01-01T10:00:00' AS DATETIME2(0)))
FROM (VALUES
 (1,  3, N'selin.aydin',   N'Selin Aydın',    N'Platform yöneticisi.', 1),
 (2,  3, N'burak.demir',   N'Burak Demir',    N'Yarışma koordinatörü.', 1),
 (3,  2, N'deniz.yildiz',  N'Deniz Yıldız',   N'Moderatör. Yorumlarınızı okuyorum.', 1),
 (4,  1, N'sef.kerem',     N'Kerem Özkan',    N'20 yıllık aşçı, Anadolu mutfağı.', 1),
 (5,  1, N'sef.elif',      N'Elif Arslan',    N'Pastane şefi, Orta Doğu mutfağı meraklısı.', 1),
 (6,  1, N'sef.murat',     N'Murat Çelik',    N'Ege mutfağı ve zeytinyağlılar.', 1),
 (7,  1, N'sef.gulsen',    N'Gülşen Koç',     N'Hamur işleri ve tatlılar.', 1),
 (8,  1, N'ayse.yilmaz',   N'Ayşe Yılmaz',    N'Ev yemeklerini seven üç çocuk annesi.', 1),
 (9,  1, N'mehmet.kara',   N'Mehmet Kara',    N'Hafta sonu aşçısı.', 1),
 (10, 1, N'zeynep.sahin',  N'Zeynep Şahin',   N'Sebze yemekleri ve çorbalar.', 1),
 (11, 1, N'ali.ozturk',    N'Ali Öztürk',     NULL, 1),
 (12, 1, N'fatma.dogan',   N'Fatma Doğan',    N'Geleneksel tatlılar.', 1),
 (13, 1, N'emre.aksoy',    N'Emre Aksoy',     NULL, 1),
 (14, 1, N'hatice.polat',  N'Hatice Polat',   N'Börek ve gözleme ustası.', 1),
 (15, 1, N'mustafa.erdem', N'Mustafa Erdem',  NULL, 1),
 (16, 1, N'elif.kurt',     N'Elif Kurt',      N'Öğrenci, pratik tarifler.', 1),
 (17, 1, N'hasan.tekin',   N'Hasan Tekin',    NULL, 1),
 (18, 1, N'merve.gunes',   N'Merve Güneş',    N'Vegan mutfak.', 1),
 (19, 1, N'oguz.bulut',    N'Oğuz Bulut',     NULL, 1),
 (20, 1, N'sevgi.acar',    N'Sevgi Acar',     NULL, 1),
 (21, 1, N'cem.yalcin',    N'Cem Yalçın',     N'Et yemekleri.', 1),
 (22, 1, N'nurhan.ates',   N'Nurhan Ateş',    NULL, 1),
 (23, 1, N'ibrahim.sen',   N'İbrahim Şen',    NULL, 1),
 (24, 1, N'esra.kilic',    N'Esra Kılıç',     N'Kahvaltı ve salatalar.', 1),
 (25, 1, N'kaan.aslan',    N'Kaan Aslan',     NULL, 1),
 (26, 1, N'derya.cetin',   N'Derya Çetin',    NULL, 1),
 (27, 1, N'tolga.uysal',   N'Tolga Uysal',    N'Kayseri mantısı tutkunu.', 1),
 (28, 1, N'gamze.ozdemir', N'Gamze Özdemir',  NULL, 1),
 (29, 1, N'recep.altun',   N'Recep Altun',    N'Düğün yemekleri.', 1),
 (30, 1, N'leyla.baran',   N'Leyla Baran',    NULL, 0)
) AS v (user_id, role_id, username, full_name, bio, is_active);
SET IDENTITY_INSERT dbo.users OFF;

-- Takip ilişkileri (52 satır). ayse.yilmaz ve sef.kerem en çok takip edilenler.
INSERT INTO dbo.follows (follower_id, followed_id, followed_at)
SELECT f.follower_id, f.followed_id, DATEADD(DAY, (f.follower_id * 3 + f.followed_id) % 120, CAST('2026-02-01T12:00:00' AS DATETIME2(0)))
FROM (VALUES
 (9,8),(10,8),(11,8),(12,8),(13,8),(14,8),(18,8),(20,8),(22,8),(24,8),(26,8),(28,8),
 (8,4),(9,4),(15,4),(16,4),(17,4),(19,4),(21,4),(23,4),
 (10,9),(9,10),(11,10),(12,13),(13,12),(14,15),(15,14),(16,17),(17,16),(18,19),(19,18),
 (20,21),(21,20),(22,23),(23,22),(24,25),(25,24),(26,27),(27,26),(28,29),(29,28),
 (30,8),(5,8),(6,8),(7,4),(3,1),(1,2),(2,1),(25,8),(27,5),(9,5),(10,6)
) AS f (follower_id, followed_id);

-- Elle verilen rozetler (yarışmaya bağlı değil, competition_id NULL).
INSERT INTO dbo.user_badges (user_id, badge_id, competition_id, awarded_at) VALUES
 (1, 7, NULL, '2026-01-02T09:00:00'),
 (2, 7, NULL, '2026-01-03T09:00:00'),
 (3, 7, NULL, '2026-01-04T09:00:00'),
 (10, 6, NULL, '2026-06-15T18:00:00'),
 (24, 6, NULL, '2026-07-01T18:00:00');
GO

/* =====================================================================
   3. Tarifler, adımlar, malzemeler, etiketler
   ===================================================================== */

-- 42 tarif (2'si taslak). created_at, tarif numarasına göre 2026 başından itibaren 5'er gün arayla.
SET IDENTITY_INSERT dbo.recipes ON;
INSERT INTO dbo.recipes (recipe_id, user_id, category_id, cuisine_id, title, description, prep_time_min, cook_time_min,
                         servings, difficulty, is_published, created_at)
SELECT v.recipe_id, v.user_id, v.category_id, v.cuisine_id, v.title, v.description, v.prep, v.cook, v.servings, v.difficulty,
       v.is_published, DATEADD(DAY, v.recipe_id * 5, CAST('2026-01-10T14:00:00' AS DATETIME2(0)))
FROM (VALUES
 -- Çorbalar
 (1,  8, 1, 1, N'Mercimek çorbası',        N'Tereyağlı, kimyonlu klasik süzme mercimek çorbası.',      10, 30,  4, N'easy',   1),
 (2,  9, 1, 1, N'Ezogelin çorbası',        N'Bulgurlu, naneli Gaziantep usulü ezogelin.',              15, 35,  4, N'easy',   1),
 (3, 10, 1, 1, N'Yayla çorbası',           N'Yoğurtlu, pirinçli ve naneli.',                           10, 25,  4, N'medium', 1),
 (4, 11, 1, 1, N'Tarhana çorbası',         N'Ev tarhanasıyla kış çorbası.',                             5, 20,  4, N'easy',   1),
 (5, 12, 1, 1, N'Domates çorbası',         N'Sütlü, kremamsı domates çorbası.',                        10, 25,  4, N'easy',   1),
 (6, 29, 1, 1, N'Düğün çorbası',           N'Kuzu etli, terbiyeli düğün çorbası.',                     20, 60,  6, N'hard',   1),
 -- Zeytinyağlılar
 (7, 13, 3, 1, N'Zeytinyağlı enginar',     N'Havuç ve patatesli, dereotlu enginar.',                   30, 40,  4, N'medium', 1),
 (8, 14, 3, 1, N'Zeytinyağlı taze fasulye',N'Domatesli, soğuk servis edilen taze fasulye.',            15, 45,  4, N'easy',   1),
 (9, 15, 3, 1, N'İmam bayıldı',            N'Bol soğanlı ve sarımsaklı zeytinyağlı patlıcan.',         25, 50,  4, N'medium', 1),
 (10,16, 3, 1, N'Zeytinyağlı kabak',       N'Pirinçli, dereotlu hafif bir yaz yemeği.',                15, 30,  4, N'easy',   1),
 (11,17, 3, 1, N'Zeytinyağlı nohut',       N'Havuçlu, salçalı vegan nohut yemeği.',                    15, 60,  4, N'easy',   1),
 (12,10, 3, 1, N'Zeytinyağlı ıspanak',     N'Pirinçli ve limonlu ıspanak.',                            10, 20,  4, N'easy',   1),
 -- Ana yemekler
 (13, 8, 2, 1, N'Karnıyarık',              N'Kıymalı, fırında patlıcan yemeği.',                       30, 45,  4, N'medium', 1),
 (14, 9, 2, 1, N'Hünkâr beğendi',          N'Beğendi yatağında kuzu eti.',                             30, 60,  4, N'hard',   1),
 (15,18, 2, 1, N'Kuru fasulye',            N'Etli, salçalı kuru fasulye.',                             15, 90,  6, N'easy',   1),
 (16,19, 2, 1, N'İçli köfte',              N'Cevizli iç harçlı, kızartma içli köfte.',                 60, 30,  6, N'hard',   1),
 (17,20, 2, 1, N'Tavuk sote',              N'Mantarlı ve biberli pratik tavuk sote.',                  15, 25,  4, N'easy',   1),
 (18,21, 2, 1, N'Etli nohut',              N'Tereyağlı, dana etli nohut.',                             15, 75,  6, N'medium', 1),
 (19,29, 2, 1, N'Fırında kuzu tandır',     N'Sarımsaklı ve kekikli, ağır ateşte kuzu kol.',            20,180,  6, N'hard',   1),
 -- Tatlılar
 (20, 8, 5, 1, N'Fırın sütlaç',            N'Üstü kızarmış, vanilyalı fırın sütlaç.',                  10, 45,  6, N'medium', 1),
 (21,22, 5, 1, N'İrmik helvası',           N'Sütlü, fıstıklı irmik helvası.',                           5, 25,  6, N'easy',   1),
 (22,23, 5, 1, N'Revani',                  N'Limonlu şerbetli irmik tatlısı.',                         20, 35,  8, N'medium', 1),
 (23,24, 5, 1, N'Şekerpare',               N'Tereyağlı, şerbetli kurabiye tatlısı.',                   25, 30,  8, N'medium', 1),
 (24,12, 5, 1, N'Aşure',                   N'Buğdaylı, kuru meyveli geleneksel aşure.',                30,120, 10, N'hard',   1),
 (25,13, 5, 1, N'Kabak tatlısı',           N'Tahin ve cevizle servis edilen bal kabağı tatlısı.',      15, 50,  6, N'easy',   1),
 -- Hamur işleri
 (26, 9, 4, 1, N'Su böreği',               N'Haşlanmış yufka katlarıyla peynirli su böreği.',          60, 50,  8, N'hard',   1),
 (27,14, 4, 1, N'Ispanaklı gözleme',       N'Sacda pişen ıspanaklı ve peynirli gözleme.',              30, 20,  4, N'medium', 1),
 (28,25, 4, 1, N'Peynirli poğaça',         N'Yumuşacık, susamlı poğaça.',                              30, 25, 12, N'easy',   1),
 (29,26, 4, 1, N'Lahmacun',                N'İnce hamurlu, acılı ev lahmacunu.',                       40, 15,  6, N'medium', 1),
 (30,27, 4, 1, N'Kayseri mantısı',         N'Minik bohçalar, sarımsaklı yoğurt ve tereyağlı sos.',     90, 20,  4, N'hard',   1),
 (31, 7, 4, 1, N'Ispanaklı kol böreği',    N'Sütlü harçlı, çıtır kol böreği.',                         30, 40,  6, N'medium', 1),
 -- Sokak lezzetleri ve diğerleri
 (32,10, 2, 1, N'Tantuni',                 N'Sumaklı soğanla dürüm tantuni.',                          20, 15,  4, N'medium', 1),
 (33,11, 4, 1, N'Ev yapımı simit',         N'Pekmezli ve susamlı çıtır simit.',                        30, 25,  8, N'medium', 1),
 (34,18, 7, 1, N'Etsiz çiğ köfte',         N'Nar ekşili, marulla servis edilen vegan çiğ köfte.',      40,  0,  6, N'medium', 1),
 (35,28, 2, 1, N'Kumpir',                  N'Tereyağlı ve kaşarlı fırın patates.',                     10, 60,  2, N'easy',   1),
 (36, 5, 7, 8, N'Falafel',                 N'Nohut ve maydanozla çıtır falafel.',                      20, 15,  4, N'medium', 1),
 (37, 3, 7, 8, N'Humus',                   N'Tahinli, limonlu nohut ezmesi.',                          15,  0,  4, N'easy',   1),
 (38,24, 6, 7, N'Yunan salatası',          N'Beyaz peynirli ve zeytinli salata.',                      15,  0,  2, N'easy',   1),
 (39,24, 8, 1, N'Menemen',                 N'Soğansız, tereyağlı menemen.',                             5, 10,  2, N'easy',   1),
 (40,26, 6, NULL, N'Kısır',                N'Nar ekşili bulgur salatası.',                             20,  0,  6, N'easy',   1),
 -- Taslaklar (yarışmaya katılamaz)
 (41,15, 8, 1, N'Mücver',                  N'Taslak: ölçüler henüz deneniyor.',                        15, 20,  4, N'easy',   0),
 (42,19, 2, 2, N'Fettuccine Alfredo denemesi', NULL,                                                   10, 15,  2, N'medium', 0)
) AS v (recipe_id, user_id, category_id, cuisine_id, title, description, prep, cook, servings, difficulty, is_published);
SET IDENTITY_INSERT dbo.recipes OFF;

-- Hazırlanış adımları (tarif başına 4–6).
INSERT INTO dbo.recipe_steps (recipe_id, step_no, instruction) VALUES
 (1,1,N'Mercimeği bol suda yıkayıp süzün.'),
 (1,2,N'Tereyağında soğanı ve havucu kavurun.'),
 (1,3,N'Mercimeği ve sıcak suyu ekleyip mercimekler dağılana kadar pişirin.'),
 (1,4,N'Blenderdan geçirin, tuz ve kimyonla tatlandırın.'),
 (1,5,N'Üzerine kızdırılmış tereyağı gezdirerek servis edin.'),
 (2,1,N'Soğanı yağda pembeleşene kadar kavurun, salçayı ekleyin.'),
 (2,2,N'Yıkanmış mercimek, bulgur ve pirinci ekleyip karıştırın.'),
 (2,3,N'Sıcak suyu ilave edip kısık ateşte 30 dakika pişirin.'),
 (2,4,N'Naneyi ve tuzu ekleyip 5 dakika daha kaynatın.'),
 (3,1,N'Pirinci suyla haşlayın.'),
 (3,2,N'Yoğurt, un ve yumurta sarısını çırparak terbiyeyi hazırlayın.'),
 (3,3,N'Terbiyeyi çorbanın sıcak suyuyla ılıtıp tencereye ekleyin, sürekli karıştırın.'),
 (3,4,N'Kaynayınca tereyağında kızdırılmış naneyi gezdirin.'),
 (4,1,N'Tarhanayı bir bardak soğuk suda 10 dakika bekletin.'),
 (4,2,N'Tereyağında salçayı kavurun.'),
 (4,3,N'Tarhanayı ve kalan suyu ekleyip topaklanmaması için karıştırarak pişirin.'),
 (4,4,N'Tuz ve naneyle tatlandırıp sıcak servis edin.'),
 (5,1,N'Tereyağında unu kokusu çıkana kadar kavurun.'),
 (5,2,N'Rendelenmiş domatesleri ekleyip 10 dakika pişirin.'),
 (5,3,N'Suyu ekleyip kaynatın, ardından sütü azar azar ilave edin.'),
 (5,4,N'Tuzunu ayarlayıp üzerine rendelenmiş kaşar serperek servis edin.'),
 (6,1,N'Kuzu etini suyla haşlayın, suyunu süzün ve eti didikleyin.'),
 (6,2,N'Tereyağında unu kavurup et suyunu ekleyin.'),
 (6,3,N'Yoğurt, yumurta ve limon suyuyla terbiyeyi hazırlayıp çorbaya ekleyin.'),
 (6,4,N'Didiklenmiş eti ilave edip birkaç taşım kaynatın.'),
 (6,5,N'Pul biberli tereyağı sosunu gezdirerek servis edin.'),
 (7,1,N'Enginarları limonlu suda bekletin.'),
 (7,2,N'Havuç ve patatesi küp küp doğrayın.'),
 (7,3,N'Enginarları tencereye dizin, sebzeleri ortalarına yerleştirin.'),
 (7,4,N'Zeytinyağı, limon, şeker, tuz ve suyu ekleyip kısık ateşte pişirin.'),
 (7,5,N'Soğuyunca dereotu serperek servis edin.'),
 (8,1,N'Fasulyelerin uçlarını alıp ikiye bölün.'),
 (8,2,N'Zeytinyağında soğanı kavurun, domatesleri ekleyin.'),
 (8,3,N'Fasulyeleri, şekeri ve tuzu ekleyip kapağı kapalı pişirin.'),
 (8,4,N'Oda sıcaklığında servis edin.'),
 (9,1,N'Patlıcanları alacalı soyup tuzlu suda bekletin.'),
 (9,2,N'Patlıcanları zeytinyağında hafifçe kızartın.'),
 (9,3,N'Soğan, sarımsak ve domatesle iç harcı hazırlayın.'),
 (9,4,N'Patlıcanları yarıp harcı doldurun.'),
 (9,5,N'Az suyla kısık ateşte 30 dakika pişirin, soğuk servis edin.'),
 (10,1,N'Kabakları yarım ay şeklinde doğrayın.'),
 (10,2,N'Soğanı zeytinyağında kavurun.'),
 (10,3,N'Kabak, pirinç ve az su ekleyip pirinçler yumuşayana kadar pişirin.'),
 (10,4,N'Dereotu ekleyip ocaktan alın.'),
 (11,1,N'Bir gece önceden ıslatılan nohutları haşlayın.'),
 (11,2,N'Soğan ve havucu zeytinyağında kavurun, salçayı ekleyin.'),
 (11,3,N'Nohutları ve suyu ekleyip kısık ateşte 40 dakika pişirin.'),
 (11,4,N'Tuzunu ayarlayıp ılık servis edin.'),
 (12,1,N'Ispanakları iyice yıkayıp iri doğrayın.'),
 (12,2,N'Soğanı zeytinyağında kavurun, pirinci ekleyin.'),
 (12,3,N'Ispanakları ve az su ekleyip 15 dakika pişirin.'),
 (12,4,N'Limon suyu gezdirerek servis edin.'),
 (13,1,N'Patlıcanları alacalı soyup kızartın.'),
 (13,2,N'Soğan ve kıymayı kavurun, biber, domates ve salçayı ekleyin.'),
 (13,3,N'Patlıcanların ortasını yarıp kıymalı harcı doldurun.'),
 (13,4,N'Üzerine domates ve biber dilimleri yerleştirin.'),
 (13,5,N'Az salçalı suyla 180 derecede 30 dakika pişirin.'),
 (14,1,N'Eti soğanla kavurup salça ve suyla yumuşayana kadar pişirin.'),
 (14,2,N'Patlıcanları közleyip kabuklarını soyun ve doğrayın.'),
 (14,3,N'Tereyağında unu kavurup sütü ekleyerek beşamel yapın.'),
 (14,4,N'Patlıcan ve kaşarı beşamele ekleyip beğendiyi hazırlayın.'),
 (14,5,N'Beğendinin üzerine eti koyarak servis edin.'),
 (15,1,N'Fasulyeleri bir gece önceden ıslatın.'),
 (15,2,N'Eti ve soğanı tereyağında kavurun.'),
 (15,3,N'Salçaları ekleyip kavurmaya devam edin.'),
 (15,4,N'Fasulyeleri ve sıcak suyu ekleyip kısık ateşte 1,5 saat pişirin.'),
 (16,1,N'Bulguru az sıcak suyla ıslatıp kıymanın yarısı ve baharatla yoğurun.'),
 (16,2,N'Kalan kıymayı soğan ve cevizle kavurarak iç harcı hazırlayın.'),
 (16,3,N'Dış hamurdan parçalar alıp elinizle çukurlaştırın.'),
 (16,4,N'İç harcı doldurup uçlarını kapatın.'),
 (16,5,N'Kızgın yağda kızartın.'),
 (17,1,N'Tavukları kuşbaşı doğrayın.'),
 (17,2,N'Tavukları zeytinyağında suyunu çekene kadar soteleyin.'),
 (17,3,N'Soğan, biber ve mantarı ekleyin.'),
 (17,4,N'Domatesleri ve kekiği ekleyip 10 dakika pişirin.'),
 (18,1,N'Nohutları ıslatıp haşlayın.'),
 (18,2,N'Eti ve soğanı tereyağında kavurun.'),
 (18,3,N'Salçayı ekleyip kavurun.'),
 (18,4,N'Nohutları ve suyu ekleyip kısık ateşte pişirin.'),
 (19,1,N'Kuzu kolu sarımsak, kekik ve zeytinyağıyla marine edip bir gece bekletin.'),
 (19,2,N'Fırın kabına patatesleri dizin, eti üzerine koyun.'),
 (19,3,N'Kabın ağzını kapatıp 160 derecede 3 saat pişirin.'),
 (19,4,N'Kapağı açıp üzerini 15 dakika kızartın.'),
 (20,1,N'Pirinci suyla yumuşayana kadar haşlayın.'),
 (20,2,N'Sütü ve şekeri ekleyip kaynatın.'),
 (20,3,N'Pirinç ununu az sütle açıp tencereye ekleyin, vanilyayı ilave edin.'),
 (20,4,N'Kaselere paylaştırıp fırının üst ızgarasında üzerini kızartın.'),
 (21,1,N'İrmiği tereyağında renk alana kadar kavurun.'),
 (21,2,N'Fıstıkları ekleyip kavurmaya devam edin.'),
 (21,3,N'Süt, su ve şekeri kaynatıp irmiğe ekleyin.'),
 (21,4,N'Kapağı kapalı demlendirip sıcak servis edin.'),
 (22,1,N'Şerbeti hazırlayıp soğumaya bırakın.'),
 (22,2,N'Yumurta ve şekeri köpük köpük çırpın.'),
 (22,3,N'Yoğurt, irmik, un ve kabartma tozunu ekleyip karıştırın.'),
 (22,4,N'Yağlanmış tepside 180 derecede 30 dakika pişirin.'),
 (22,5,N'Sıcak revaniye soğuk şerbeti dökün.'),
 (23,1,N'Şerbeti kaynatıp limonu ekleyin ve soğutun.'),
 (23,2,N'Tereyağı, yumurta ve şekeri karıştırın.'),
 (23,3,N'Un, irmik ve kabartma tozunu ekleyip yumuşak bir hamur yoğurun.'),
 (23,4,N'Ceviz büyüklüğünde parçalar koparıp tepsiye dizin.'),
 (23,5,N'Pişen şekerparelere soğuk şerbeti dökün.'),
 (24,1,N'Buğdayı bir gece önceden ıslatıp haşlayın.'),
 (24,2,N'Haşlanmış nohut ve fasulyeyi ekleyin.'),
 (24,3,N'Şekeri ve kuru üzümü ekleyip koyulaşana kadar pişirin.'),
 (24,4,N'Kaselere paylaştırın.'),
 (24,5,N'Soğuyunca ceviz ve tarçınla süsleyin.'),
 (25,1,N'Bal kabağını dilimleyip tencereye dizin.'),
 (25,2,N'Üzerine şekeri serpip bir gece bekletin.'),
 (25,3,N'Az su ekleyip kısık ateşte pişirin.'),
 (25,4,N'Soğuyunca tahin ve ceviz ile servis edin.'),
 (26,1,N'Un, yumurta ve tuzla sert bir hamur yoğurun, bezelere ayırın.'),
 (26,2,N'Bezeleri ince açıp kaynar suda haşlayın, soğuk suya alın.'),
 (26,3,N'Haşlanan yufkaları tereyağı sürerek tepsiye serin, arasına peynirli harcı koyun.'),
 (26,4,N'Üzerine eritilmiş tereyağı gezdirin.'),
 (26,5,N'180 derecede üzeri kızarana kadar pişirin.'),
 (27,1,N'Un, su ve tuzla yumuşak bir hamur yoğurup dinlendirin.'),
 (27,2,N'Ispanak, soğan ve peyniri karıştırarak iç harcı hazırlayın.'),
 (27,3,N'Bezeleri açıp harcı yarısına yayın ve kapatın.'),
 (27,4,N'Sacda ya da tavada tereyağı sürerek iki yüzünü pişirin.'),
 (28,1,N'Yoğurt, yağ ve bir yumurtayı karıştırın.'),
 (28,2,N'Un ve kabartma tozunu ekleyip ele yapışmayan bir hamur yoğurun.'),
 (28,3,N'Parçalara bölüp peynirli harçla doldurun.'),
 (28,4,N'Üzerine yumurta sarısı sürüp susam serpin, 180 derecede pişirin.'),
 (29,1,N'Un, maya ve suyla hamuru yoğurup mayalandırın.'),
 (29,2,N'Kıyma, soğan, domates, salça ve maydanozu robottan geçirin.'),
 (29,3,N'Hamuru çok ince açıp harcı yayın.'),
 (29,4,N'Çok sıcak fırında 5–6 dakika pişirin.'),
 (30,1,N'Un, yumurta ve suyla sert bir hamur yoğurup dinlendirin.'),
 (30,2,N'Hamuru ince açıp küçük kareler kesin.'),
 (30,3,N'Her kareye kıymalı harç koyup bohça şeklinde kapatın.'),
 (30,4,N'Mantıları tuzlu suda haşlayın.'),
 (30,5,N'Sarımsaklı yoğurt ve pul biberli tereyağı ile servis edin.'),
 (31,1,N'Ispanak ve soğanı kavurarak iç harcı hazırlayın.'),
 (31,2,N'Süt, yağ ve yumurtayı çırparak sosu hazırlayın.'),
 (31,3,N'Yufkalara sos sürüp harcı yerleştirin ve rulo yapın.'),
 (31,4,N'Ruloları tepsiye sarmal şeklinde dizip 180 derecede pişirin.'),
 (32,1,N'Eti ince şeritler halinde doğrayın.'),
 (32,2,N'Eti az suyla haşlayıp ardından yağda soteleyin.'),
 (32,3,N'Soğanı sumak ve maydanozla ovun.'),
 (32,4,N'Lavaşa et, domates ve soğanı koyup dürüm yapın.'),
 (33,1,N'Un, maya, tuz ve suyla hamuru yoğurup mayalandırın.'),
 (33,2,N'Hamuru parçalara bölüp ince uzun şeritler yapın ve burgu şeklinde birleştirin.'),
 (33,3,N'Simitleri sulandırılmış pekmeze, ardından susama batırın.'),
 (33,4,N'200 derecede kızarana kadar pişirin.'),
 (34,1,N'Bulguru sıcak suyla ıslatıp dinlendirin.'),
 (34,2,N'Rendelenmiş soğan, salçalar ve baharatları ekleyin.'),
 (34,3,N'Hamur kıvamına gelene kadar 20 dakika yoğurun.'),
 (34,4,N'Nar ekşisini ekleyip şekil verin, marulla servis edin.'),
 (35,1,N'Patatesleri yıkayıp folyoya sarın.'),
 (35,2,N'200 derecede 1 saat pişirin.'),
 (35,3,N'Patatesleri ortadan kesip içini tereyağı ve kaşarla ezin.'),
 (35,4,N'Zeytin ve dilediğiniz garnitürlerle doldurun.'),
 (36,1,N'Islatılmış nohutları süzün; haşlamayın.'),
 (36,2,N'Nohut, soğan, sarımsak, maydanoz ve baharatları robottan geçirin.'),
 (36,3,N'Karışımı buzdolabında 30 dakika dinlendirin.'),
 (36,4,N'Ceviz büyüklüğünde toplar yapıp kızgın yağda kızartın.'),
 (37,1,N'Haşlanmış nohutların kabuklarını mümkün olduğunca ayıklayın.'),
 (37,2,N'Nohut, tahin, limon suyu ve sarımsağı robottan geçirin.'),
 (37,3,N'Kıvamını az soğuk suyla ayarlayın.'),
 (37,4,N'Üzerine zeytinyağı ve kimyon gezdirerek servis edin.'),
 (38,1,N'Domates ve salatalığı iri doğrayın.'),
 (38,2,N'Mor soğanı halka halka kesin.'),
 (38,3,N'Zeytin ve küp beyaz peyniri ekleyin.'),
 (38,4,N'Zeytinyağı ve kekik gezdirip servis edin.'),
 (39,1,N'Biberleri tereyağında yumuşayana kadar kavurun.'),
 (39,2,N'Rendelenmiş domatesi ekleyip suyunu çektirin.'),
 (39,3,N'Yumurtaları kırıp hafifçe karıştırın.'),
 (39,4,N'Tuz ve pul biberle tatlandırıp sıcak servis edin.'),
 (40,1,N'Bulguru sıcak suyla ıslatıp demlendirin.'),
 (40,2,N'Salçayı ekleyip iyice yoğurun.'),
 (40,3,N'İnce doğranmış maydanoz ve naneyi ekleyin.'),
 (40,4,N'Nar ekşisi ve zeytinyağıyla tatlandırıp marul yapraklarıyla servis edin.'),
 (41,1,N'Kabakları rendeleyip suyunu iyice sıkın.'),
 (41,2,N'Yumurta, un, peynir ve dereotunu ekleyip karıştırın.'),
 (41,3,N'Kızgın yağa kaşık kaşık dökün.'),
 (41,4,N'İki yüzü kızarınca kağıt havluya alın.'),
 (42,1,N'Makarnayı tuzlu suda haşlayın.'),
 (42,2,N'Tereyağını eritip kremayı ekleyin.'),
 (42,3,N'Rendelenmiş peyniri sosa ekleyip eritin.'),
 (42,4,N'Makarnayı sosla karıştırıp karabiber serperek servis edin.');

-- Tarif malzemeleri (tarif başına 5–8). Birimler: 1 g, 2 kg, 3 ml, 4 lt, 5 sb, 6 çb, 7 yk, 8 tk, 9 çk, 10 adet, 11 diş, 12 tutam.
INSERT INTO dbo.recipe_ingredients (recipe_id, ingredient_id, quantity, unit_id, note) VALUES
 (1,1,1.5,5,NULL),(1,2,1,10,N'doğranmış'),(1,3,1,10,N'rendelenmiş'),(1,5,2,7,NULL),(1,61,2,4,NULL),(1,12,1,9,NULL),(1,9,1,8,NULL),
 (2,1,1,5,NULL),(2,29,0.5,5,N'köftelik'),(2,28,2,7,NULL),(2,2,1,10,NULL),(2,15,1,7,NULL),(2,13,1,7,NULL),(2,61,2,4,NULL),(2,9,1,8,NULL),
 (3,24,1.5,5,NULL),(3,28,0.5,5,NULL),(3,25,1,10,N'sarısı'),(3,8,2,7,NULL),(3,13,1,7,NULL),(3,5,1,7,NULL),(3,61,1.5,4,NULL),
 (4,32,4,7,NULL),(4,15,1,7,NULL),(4,5,1,7,NULL),(4,61,1,4,NULL),(4,9,1,9,NULL),(4,13,1,9,NULL),
 (5,14,5,10,N'rendelenmiş'),(5,8,2,7,NULL),(5,5,2,7,NULL),(5,26,1,5,NULL),(5,61,1,4,NULL),(5,9,1,8,NULL),
 (6,44,300,1,N'kemikli'),(6,8,2,7,NULL),(6,24,1,5,NULL),(6,25,1,10,NULL),(6,23,0.5,10,N'suyu'),(6,5,2,7,NULL),(6,11,1,9,NULL),(6,61,2,4,NULL),
 (7,41,4,10,NULL),(7,3,1,10,N'küp doğranmış'),(7,4,1,10,N'küp doğranmış'),(7,6,1,6,NULL),(7,23,1,10,NULL),(7,42,2,12,NULL),(7,27,1,8,NULL),(7,9,1,8,NULL),
 (8,40,500,1,NULL),(8,14,2,10,NULL),(8,2,1,10,NULL),(8,6,1,6,NULL),(8,27,1,8,NULL),(8,9,1,8,NULL),
 (9,18,4,10,NULL),(9,2,2,10,N'piyazlık'),(9,17,4,11,NULL),(9,14,2,10,NULL),(9,22,2,12,NULL),(9,6,1,6,NULL),(9,27,1,8,NULL),
 (10,39,4,10,NULL),(10,2,1,10,NULL),(10,28,2,7,NULL),(10,42,2,12,NULL),(10,6,0.5,6,NULL),(10,9,1,8,NULL),
 (11,30,2,5,N'bir gece önceden ıslatılmış'),(11,2,1,10,NULL),(11,3,1,10,NULL),(11,15,1,7,NULL),(11,6,1,6,NULL),(11,61,3,5,NULL),(11,9,1,8,NULL),
 (12,54,500,1,NULL),(12,2,1,10,NULL),(12,28,2,7,NULL),(12,6,0.5,6,NULL),(12,23,0.5,10,NULL),(12,9,1,9,NULL),
 (13,18,4,10,NULL),(13,19,250,1,NULL),(13,2,1,10,NULL),(13,14,2,10,NULL),(13,20,2,10,NULL),(13,15,1,7,NULL),(13,7,1,5,N'kızartmak için'),(13,9,1,8,NULL),
 (14,44,500,1,N'kuşbaşı'),(14,18,4,10,N'közlenmiş'),(14,26,1.5,5,NULL),(14,8,2,7,NULL),(14,5,2,7,NULL),(14,47,50,1,N'rendelenmiş'),(14,15,1,7,NULL),(14,2,1,10,NULL),
 (15,31,2,5,NULL),(15,45,200,1,N'kuşbaşı'),(15,2,1,10,NULL),(15,15,1,7,NULL),(15,16,1,7,NULL),(15,5,1,7,NULL),(15,61,4,5,NULL),
 (16,29,2,5,N'ince'),(16,19,300,1,NULL),(16,2,2,10,NULL),(16,37,0.5,5,NULL),(16,8,2,7,NULL),(16,12,1,9,NULL),(16,11,1,8,NULL),(16,7,2,5,NULL),
 (17,43,500,1,NULL),(17,20,2,10,NULL),(17,14,2,10,NULL),(17,2,1,10,NULL),(17,55,200,1,NULL),(17,6,2,7,NULL),(17,60,1,9,NULL),
 (18,30,2,5,NULL),(18,45,250,1,NULL),(18,2,1,10,NULL),(18,15,1,7,NULL),(18,5,1,7,NULL),(18,61,4,5,NULL),
 (19,44,1.5,2,N'kol'),(19,17,6,11,NULL),(19,60,1,8,NULL),(19,6,3,7,NULL),(19,4,4,10,NULL),(19,9,1,8,NULL),(19,10,1,9,NULL),
 (20,26,1,4,NULL),(20,28,0.5,5,NULL),(20,27,1,5,NULL),(20,33,2,7,NULL),(20,35,1,10,N'paket'),(20,61,1,5,NULL),
 (21,50,1,5,NULL),(21,5,3,7,NULL),(21,26,1,5,NULL),(21,27,1,5,NULL),(21,61,1,5,NULL),(21,38,2,7,NULL),
 (22,50,1,5,NULL),(22,8,1,5,NULL),(22,25,3,10,NULL),(22,27,3,5,N'yarısı şerbet için'),(22,24,1,5,NULL),(22,62,1,10,N'paket'),(22,23,0.5,10,NULL),(22,61,3,5,NULL),
 (23,8,2,5,NULL),(23,50,2,7,NULL),(23,5,125,1,NULL),(23,25,1,10,NULL),(23,27,3,5,NULL),(23,62,1,8,NULL),(23,61,2.5,5,NULL),(23,23,0.5,10,NULL),
 (24,67,1,5,NULL),(24,30,0.5,5,N'haşlanmış'),(24,31,0.5,5,N'haşlanmış'),(24,27,2,5,NULL),(24,52,0.5,5,NULL),(24,37,0.5,5,NULL),(24,36,1,8,NULL),(24,61,3,4,NULL),
 (25,53,1,2,NULL),(25,27,1.5,5,NULL),(25,37,0.5,5,N'dövülmüş'),(25,51,2,7,NULL),(25,61,0.5,5,NULL),
 (26,8,4,5,NULL),(26,25,5,10,NULL),(26,46,300,1,NULL),(26,22,2,12,NULL),(26,5,150,1,NULL),(26,9,1,8,NULL),
 (27,8,3,5,NULL),(27,54,300,1,NULL),(27,46,150,1,NULL),(27,2,1,10,NULL),(27,61,1,5,NULL),(27,9,1,8,NULL),(27,5,2,7,NULL),
 (28,8,4,5,NULL),(28,24,1,5,NULL),(28,7,1,6,NULL),(28,25,2,10,NULL),(28,46,200,1,NULL),(28,62,1,10,N'paket'),(28,64,1,7,NULL),
 (29,8,3,5,NULL),(29,63,1,8,NULL),(29,19,250,1,NULL),(29,2,1,10,NULL),(29,14,2,10,NULL),(29,16,1,7,NULL),(29,22,2,12,NULL),(29,61,1,5,NULL),
 (30,8,3,5,NULL),(30,25,1,10,NULL),(30,19,200,1,NULL),(30,2,1,10,NULL),(30,24,2,5,NULL),(30,17,2,11,NULL),(30,5,2,7,NULL),(30,11,1,8,NULL),
 (31,48,3,10,NULL),(31,54,500,1,NULL),(31,2,1,10,NULL),(31,26,1,5,NULL),(31,7,1,6,NULL),(31,25,1,10,NULL),
 (32,45,400,1,N'ince doğranmış'),(32,14,2,10,NULL),(32,2,1,10,NULL),(32,22,2,12,NULL),(32,59,1,8,NULL),(32,11,1,8,NULL),(32,7,2,7,NULL),
 (33,8,4,5,NULL),(33,63,1,8,NULL),(33,64,1,5,NULL),(33,68,0.5,5,NULL),(33,61,1.5,5,NULL),(33,9,1,8,NULL),
 (34,29,2,5,N'çiğ köftelik'),(34,16,2,7,NULL),(34,15,1,7,NULL),(34,2,1,10,NULL),(34,58,2,7,NULL),(34,12,1,8,NULL),(34,11,2,7,NULL),(34,57,1,10,N'servis için'),
 (35,4,2,10,N'iri'),(35,5,2,7,NULL),(35,47,100,1,NULL),(35,65,10,10,NULL),(35,9,1,9,NULL),
 (36,30,2,5,N'ıslatılmış, haşlanmamış'),(36,2,1,10,NULL),(36,17,3,11,NULL),(36,22,3,12,NULL),(36,12,1,8,NULL),(36,7,2,5,N'kızartmak için'),(36,9,1,8,NULL),
 (37,30,2,5,N'haşlanmış'),(37,51,3,7,NULL),(37,23,1,10,NULL),(37,17,2,11,NULL),(37,6,2,7,NULL),(37,12,1,9,NULL),
 (38,14,2,10,NULL),(38,56,1,10,NULL),(38,46,150,1,NULL),(38,65,10,10,NULL),(38,2,0.5,10,N'mor'),(38,6,2,7,NULL),(38,60,1,9,NULL),
 (39,25,3,10,NULL),(39,14,2,10,NULL),(39,20,2,10,NULL),(39,5,1,7,NULL),(39,9,1,9,NULL),(39,11,1,9,NULL),
 (40,29,1.5,5,N'ince'),(40,15,1,7,NULL),(40,22,2,12,NULL),(40,58,2,7,NULL),(40,6,3,7,NULL),(40,57,1,10,NULL),(40,13,1,8,NULL),
 (41,39,3,10,N'rendelenmiş'),(41,25,2,10,NULL),(41,8,4,7,NULL),(41,46,100,1,NULL),(41,42,2,12,NULL),(41,7,1,5,NULL),
 (42,49,250,1,NULL),(42,5,2,7,NULL),(42,66,200,3,NULL),(42,47,50,1,NULL),(42,9,1,9,NULL),(42,10,1,9,NULL);

-- Tarif etiketleri.
INSERT INTO dbo.recipe_tags (recipe_id, tag_id) VALUES
 -- vegan
 (7,1),(8,1),(9,1),(10,1),(11,1),(12,1),(34,1),(36,1),(37,1),(40,1),
 -- vejetaryen
 (3,2),(4,2),(5,2),(20,2),(21,2),(22,2),(23,2),(25,2),(26,2),(27,2),(28,2),(31,2),(33,2),(35,2),(38,2),(39,2),(41,2),
 -- glutensiz
 (1,3),(7,3),(8,3),(9,3),(10,3),(11,3),(12,3),(13,3),(17,3),(19,3),(20,3),(37,3),(38,3),(39,3),
 -- pratik
 (1,4),(4,4),(17,4),(21,4),(35,4),(37,4),(39,4),
 -- bütçe dostu
 (1,5),(2,5),(4,5),(15,5),(18,5),(33,5),(40,5),
 -- geleneksel
 (2,6),(6,6),(14,6),(15,6),(16,6),(19,6),(20,6),(24,6),(26,6),(30,6),
 -- acılı
 (29,7),(32,7),(34,7),
 -- fırında
 (13,8),(19,8),(20,8),(22,8),(26,8),(28,8),(31,8),
 -- çocuklara uygun
 (3,9),(5,9),(21,9),(28,9),(35,9),
 -- yüksek protein
 (15,10),(17,10),(18,10),(19,10),(36,10),
 -- şekersiz
 (1,11),(37,11),
 -- kış yemeği
 (4,12),(15,12),(18,12),(24,12);
GO

/* =====================================================================
   4. Favoriler ve yorumlar (kurala bağlı, ID'lerden hesaplanan sabit seçim)
   ===================================================================== */

-- Favoriler: yayınlanmış tariflerde, kullanıcı kendi tarifini favorilemez.
-- Genel seçim (u*11 + r*5) % 19 = 0; ayrıca bazı tarifler daha popüler olsun diye ek kurallar.
INSERT INTO dbo.favorites (user_id, recipe_id, saved_at)
SELECT u.user_id, r.recipe_id, DATEADD(DAY, (u.user_id + r.recipe_id) % 60, r.created_at)
FROM dbo.users u
CROSS JOIN dbo.recipes r
WHERE r.is_published = 1
  AND r.user_id <> u.user_id
  AND (   (u.user_id * 11 + r.recipe_id * 5) % 19 = 0
       OR (r.recipe_id IN (1, 13, 20) AND u.user_id % 4 = 0)
       OR (r.recipe_id IN (9, 36, 37) AND u.user_id % 6 = 1));

-- Ana yorumlar: (u*13 + r*7) % 23 = 0 olan kullanıcı–tarif çiftleri; metin 12 cümlelik havuzdan seçilir.
-- comment_id açıkça verilir (ROW_NUMBER), yanıtlar bu numaralara bağlanır.
SET IDENTITY_INSERT dbo.comments ON;
INSERT INTO dbo.comments (comment_id, recipe_id, user_id, parent_comment_id, content, is_deleted, created_at)
SELECT ROW_NUMBER() OVER (ORDER BY r.recipe_id, u.user_id),
       r.recipe_id, u.user_id, NULL,
       CHOOSE((u.user_id + r.recipe_id) % 12 + 1,
              N'Bugün denedim, ailece bayıldık. Ellerinize sağlık!',
              N'Ölçüler çok net, ilk denemede tuttu.',
              N'Biraz daha az tuz koydum, tam kıvamında oldu.',
              N'Annemin tarifine çok benziyor, çocukluğuma döndüm.',
              N'Pişirme süresini 10 dakika uzattım, daha iyi oldu.',
              N'Fotoğraftaki gibi görünmedi ama tadı harikaydı.',
              N'Misafirlere yaptım, tarifini istediler.',
              N'Bir dahakine biraz pul biber ekleyeceğim.',
              N'Hazırlanışı kolay, emeğinize sağlık.',
              N'Bu tarifi kaydettim, hafta sonu deneyeceğim.',
              N'Malzemelerin hepsi evde vardı, çok pratik.',
              N'Tereyağı yerine zeytinyağı kullandım, yine çok güzel oldu.'),
       0,
       DATEADD(HOUR, 24 + (u.user_id * r.recipe_id) % 400, r.created_at)
FROM dbo.users u
CROSS JOIN dbo.recipes r
WHERE r.is_published = 1
  AND r.user_id <> u.user_id
  AND (u.user_id * 13 + r.recipe_id * 7) % 23 = 0;

-- Yanıtlar: her 4. ana yoruma tarifin sahibi yanıt verir (aynı tarif, 50040 kuralına uyar).
DECLARE @max_comment INT = (SELECT MAX(comment_id) FROM dbo.comments);
INSERT INTO dbo.comments (comment_id, recipe_id, user_id, parent_comment_id, content, is_deleted, created_at)
SELECT @max_comment + ROW_NUMBER() OVER (ORDER BY c.comment_id),
       c.recipe_id, r.user_id, c.comment_id,
       CHOOSE(c.comment_id % 4 + 1,
              N'Çok teşekkür ederim, afiyet olsun!',
              N'Beğenmenize çok sevindim.',
              N'Güzel bir öneri, bir dahakine ben de öyle deneyeceğim.',
              N'Afiyet olsun, yeni tariflerimi de bekleriz.'),
       0,
       DATEADD(HOUR, 5, c.created_at)
FROM dbo.comments c
JOIN dbo.recipes r ON r.recipe_id = c.recipe_id
WHERE c.comment_id % 4 = 0;
SET IDENTITY_INSERT dbo.comments OFF;

-- Moderatörün kaldırdığı 3 yorum (soft delete; yanıt zinciri bozulmaz).
UPDATE dbo.comments SET is_deleted = 1 WHERE comment_id IN (7, 19, 31);
GO

/* =====================================================================
   5. Sezonlar ve yarışmalar
   ===================================================================== */

-- Sezon 1: sabit tarihli geçmiş sezon. Sezon 2: script'in çalıştığı güne göre (bugün-75 .. bugün+60).
-- Güncel sezonun adı orta noktasının yılı ve mevsiminden üretilir (örn. "2026 Güz").
DECLARE @today DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @mid   DATE = DATEADD(DAY, -7, @today);
DECLARE @current_name NVARCHAR(50) =
    CONCAT(YEAR(@mid) - CASE WHEN MONTH(@mid) IN (1, 2) THEN 1 ELSE 0 END, N' ',
           CASE WHEN MONTH(@mid) IN (12, 1, 2) THEN N'Kış'
                WHEN MONTH(@mid) IN (3, 4, 5)  THEN N'Bahar'
                WHEN MONTH(@mid) IN (6, 7, 8)  THEN N'Yaz'
                ELSE N'Güz' END);

SET IDENTITY_INSERT dbo.seasons ON;
INSERT INTO dbo.seasons (season_id, season_name, start_date, end_date) VALUES
 (1, N'2026 Bahar', '2026-03-01', '2026-06-30'),
 (2, @current_name, DATEADD(DAY, -75, @today), DATEADD(DAY, 60, @today));
SET IDENTITY_INSERT dbo.seasons OFF;

-- 8 yarışma. Güncel sezondakiler bugünün gece yarısına (@d0) göre hesaplanır:
-- 3 ve 4 kapanmış (07'de kesinleşecek), 5 oylamada, 6 başvuruda, 7 henüz başlamadı,
-- 8 oylaması 2 gün önce bitti ama kesinleştirilmedi (closed; sunumda usp_finalize_competition canlı gösterilebilir).
DECLARE @d0 DATETIME2(0) = CAST(@today AS DATETIME2(0));
SET IDENTITY_INSERT dbo.competitions ON;
INSERT INTO dbo.competitions (competition_id, season_id, created_by, category_id, title, theme, description,
                              submission_start, submission_end, voting_end, jury_weight, max_entries, created_at)
SELECT v.competition_id, v.season_id, v.created_by, v.category_id, v.title, v.theme, v.description,
       v.submission_start, v.submission_end, v.voting_end, v.jury_weight, v.max_entries,
       -- Oluşturulma: başvuru başlangıcından 10 gün önce, ama gelecekte değil.
       CASE WHEN DATEADD(DAY, -10, v.submission_start) < @d0 THEN DATEADD(DAY, -10, v.submission_start) ELSE @d0 END
FROM (VALUES
 (1, 1, 1, 1,    N'Bahar Çorbaları',           N'Mevsimin taze malzemeleriyle sıcak çorbalar',
     N'En sevdiğiniz çorba tarifiyle katılın.',
     CAST('2026-03-05T00:00:00' AS DATETIME2(0)), CAST('2026-03-25T00:00:00' AS DATETIME2(0)), CAST('2026-04-10T00:00:00' AS DATETIME2(0)), 0.50, NULL),
 (2, 1, 2, 3,    N'Zeytinyağlı Ustaları',      N'Ege mutfağından hafif ve sağlıklı zeytinyağlılar',
     N'Jüri ağırlığı bu yarışmada %60.',
     CAST('2026-04-20T00:00:00' AS DATETIME2(0)), CAST('2026-05-15T00:00:00' AS DATETIME2(0)), CAST('2026-06-01T00:00:00' AS DATETIME2(0)), 0.60, NULL),
 (3, 2, 1, 2,    N'Anneannemin Ana Yemekleri', N'Nesilden nesile aktarılan ev yemekleri',
     NULL, DATEADD(DAY, -70, @d0), DATEADD(DAY, -55, @d0), DATEADD(DAY, -45, @d0), 0.50, NULL),
 (4, 2, 2, 5,    N'Şerbetli ve Sütlü Tatlılar', N'Geleneksel Türk tatlıları',
     N'Halk oyu ağırlığı bu yarışmada %60.', DATEADD(DAY, -50, @d0), DATEADD(DAY, -35, @d0), DATEADD(DAY, -25, @d0), 0.40, 10),
 (5, 2, 1, 4,    N'Hamur İşi Şöleni',          N'Börek, gözleme, poğaça ve daha fazlası',
     NULL, DATEADD(DAY, -20, @d0), DATEADD(DAY, -5, @d0), DATEADD(DAY, 5, @d0), 0.50, NULL),
 (6, 2, 2, NULL, N'Sokak Lezzetleri',          N'Sokakta yediğimiz lezzetler evde',
     N'Kategori serbest, en fazla 8 katılım.', DATEADD(DAY, -5, @d0), DATEADD(DAY, 10, @d0), DATEADD(DAY, 20, @d0), 0.50, 8),
 (7, 2, 1, NULL, N'Yılbaşı Sofrası',           N'Yeni yıl sofrası için ana yemek ve mezeler',
     NULL, DATEADD(DAY, 15, @d0), DATEADD(DAY, 30, @d0), DATEADD(DAY, 45, @d0), 0.50, NULL),
 (8, 2, 2, NULL, N'Meze ve Salata Günleri',    N'Sofranın renkli başlangıçları',
     N'Oylama bitti, sonuçlar kesinleştirilmeyi bekliyor.', DATEADD(DAY, -30, @d0), DATEADD(DAY, -15, @d0), DATEADD(DAY, -2, @d0), 0.50, NULL)
) AS v (competition_id, season_id, created_by, category_id, title, theme, description,
        submission_start, submission_end, voting_end, jury_weight, max_entries);
SET IDENTITY_INSERT dbo.competitions OFF;
GO

/* =====================================================================
   6. Jüri atamaları ve katılımlar
   ===================================================================== */

-- Jüriler katılımlardan ÖNCE atanır (50015 / 50030 kuralları birbirinin aynası). Şefler 4–7 jüri olarak görev yapar.
INSERT INTO dbo.competition_judges (competition_id, judge_id, assigned_at)
SELECT j.competition_id, j.judge_id,
       CASE WHEN DATEADD(DAY, -3, c.submission_start) < SYSDATETIME() THEN DATEADD(DAY, -3, c.submission_start)
            ELSE CAST(SYSDATETIME() AS DATETIME2(0)) END
FROM (VALUES (1,4),(1,5),(2,6),(2,7),(3,4),(3,6),(3,7),(4,5),(4,7),(5,4),(5,5),(6,4),(6,7),(7,5),(7,6),(8,6),(8,7)) AS j (competition_id, judge_id)
JOIN dbo.competitions c ON c.competition_id = j.competition_id;

-- Katılımlar: entry_id = yarışma no × 100 + sıra. submitted_at = başvuru başlangıcı + verilen saat (dönem içinde, geçmişte).
SET IDENTITY_INSERT dbo.entries ON;
INSERT INTO dbo.entries (entry_id, competition_id, recipe_id, submitted_at)
SELECT v.entry_id, v.competition_id, v.recipe_id, DATEADD(HOUR, v.offset_hours, c.submission_start)
FROM (VALUES
 -- 1 Bahar Çorbaları
 (101,1,1,30),(102,1,2,52),(103,1,3,75),(104,1,4,98),(105,1,5,140),(106,1,6,200),
 -- 2 Zeytinyağlı Ustaları
 (201,2,7,20),(202,2,8,44),(203,2,9,70),(204,2,10,95),(205,2,11,130),(206,2,12,170),
 -- 3 Anneannemin Ana Yemekleri
 (301,3,13,15),(302,3,14,40),(303,3,15,66),(304,3,16,90),(305,3,17,120),(306,3,18,150),(307,3,19,190),
 -- 4 Şerbetli ve Sütlü Tatlılar
 (401,4,20,12),(402,4,21,36),(403,4,22,60),(404,4,23,85),(405,4,24,110),(406,4,25,160),
 -- 5 Hamur İşi Şöleni (oylamada)
 (501,5,26,10),(502,5,27,30),(503,5,28,50),(504,5,29,80),(505,5,30,120),(506,5,31,160),
 -- 6 Sokak Lezzetleri (başvuruda; tüm saatler bugünden önce)
 (601,6,32,10),(602,6,33,20),(603,6,34,30),(604,6,35,40),(605,6,36,50),
 -- 8 Meze ve Salata Günleri (oylama bitti, kesinleşmedi)
 (801,8,34,14),(802,8,36,38),(803,8,37,62),(804,8,38,96),(805,8,40,140)
) AS v (entry_id, competition_id, recipe_id, offset_hours)
JOIN dbo.competitions c ON c.competition_id = v.competition_id;
SET IDENTITY_INSERT dbo.entries OFF;
GO

/* =====================================================================
   7. Halk oyları ve jüri puanları
   ===================================================================== */

-- Her katılımın "kalite seviyesi": halk için 1–5, jüri için 1–10 temel puan. Oylar ve jüri puanları bu temelin
-- -1/0/+1 çevresinde, ID'lerden hesaplanan sabit bir sapmayla üretilir. Böylece sonuçlar her kurulumda aynıdır.
CREATE TABLE #quality (entry_id INT PRIMARY KEY, pub_base INT NOT NULL, jury_base INT NOT NULL);
INSERT INTO #quality (entry_id, pub_base, jury_base) VALUES
 (101,5,9),(102,4,7),(103,3,8),(104,3,6),(105,2,5),(106,4,9),
 (201,4,8),(202,3,7),(203,5,9),(204,3,5),(205,4,7),(206,2,6),
 (301,5,9),(302,4,9),(303,4,6),(304,3,7),(305,3,5),(306,2,6),(307,4,8),
 (401,5,9),(402,4,8),(403,4,7),(404,3,8),(405,3,6),(406,2,5),
 (501,4,8),(502,5,7),(503,3,6),(504,4,9),(505,3,8),(506,2,5),
 (801,4,8),(802,5,8),(803,4,7),(804,3,6),(805,3,7);

-- Halk oyları: oylaması başlamış yarışmalarda (1–5). Oy veren aktif olmalı, o yarışmanın jürisi ve katılımın sahibi olmamalı.
-- Her aday seçmen, (u*7 + e*3) % 10 < 3 ise oy verir. voted_at = başvuru bitişi + 2..61 saat (oylama dönemi içinde, geçmişte).
INSERT INTO dbo.votes (voter_id, entry_id, score, voted_at)
SELECT u.user_id, e.entry_id,
       CASE WHEN q.pub_base + (u.user_id + e.entry_id) % 3 - 1 > 5 THEN 5
            WHEN q.pub_base + (u.user_id + e.entry_id) % 3 - 1 < 1 THEN 1
            ELSE q.pub_base + (u.user_id + e.entry_id) % 3 - 1 END,
       DATEADD(HOUR, 2 + (u.user_id * 5 + e.entry_id) % 60, c.submission_end)
FROM #quality q
JOIN dbo.entries e      ON e.entry_id = q.entry_id
JOIN dbo.competitions c ON c.competition_id = e.competition_id
JOIN dbo.recipes r      ON r.recipe_id = e.recipe_id
CROSS JOIN dbo.users u
WHERE u.is_active = 1
  AND u.user_id <> r.user_id
  AND NOT EXISTS (SELECT 1 FROM dbo.competition_judges cj
                  WHERE cj.competition_id = e.competition_id AND cj.judge_id = u.user_id)
  AND (u.user_id * 7 + e.entry_id * 3) % 10 < 3;

-- Jüri puanları: oylaması başlamış her yarışmada her jüri × her katılım × 4 kriter (1–10).
-- scored_at = başvuru bitişi + 3..50 saat.
INSERT INTO dbo.judge_scores (judge_id, entry_id, criterion_id, score, scored_at)
SELECT cj.judge_id, e.entry_id, jc.criterion_id,
       CASE WHEN q.jury_base + (cj.judge_id + jc.criterion_id + e.entry_id) % 3 - 1 > 10 THEN 10
            WHEN q.jury_base + (cj.judge_id + jc.criterion_id + e.entry_id) % 3 - 1 < 1  THEN 1
            ELSE q.jury_base + (cj.judge_id + jc.criterion_id + e.entry_id) % 3 - 1 END,
       DATEADD(HOUR, 3 + (cj.judge_id * 7 + e.entry_id) % 48, c.submission_end)
FROM #quality q
JOIN dbo.entries e      ON e.entry_id = q.entry_id
JOIN dbo.competitions c ON c.competition_id = e.competition_id
JOIN dbo.competition_judges cj ON cj.competition_id = e.competition_id
CROSS JOIN dbo.judging_criteria jc;

DROP TABLE #quality;
GO

/* =====================================================================
   8. Hesabını kapatan kullanıcı
   ===================================================================== */

-- recep.altun hesabını kapattı: geçmiş katılımları, oyları ve (07 sonrası) sonuçları korunur, liderlikte is_active = 0 görünür.
EXEC dbo.usp_deactivate_user @user_id = 29;
GO

SET NOEXEC OFF;
PRINT N'Örnek veri yüklendi.';
GO

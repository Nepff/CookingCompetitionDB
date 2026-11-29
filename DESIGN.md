# Cooking Competition Platform: Veritabanı Tasarım Dokümanı

| | |
|---|---|
| Sürüm | 1.8 (29.11.2026; katılımdan sonra tarif güncelleme kuralları 50018/50019, puan vermiş jürinin çıkarılması 50033, kesinleşmiş yarışmada silme yasağı (50024, 50032, 50037), boş metin ve kendine yanıt CHECK'leri, `v_user_stats` ve `v_judging_progress` view'ları, 2 indeks, 2 demo sorgusu, `run_all.ps1 -User` eklendi) |
| Önceki sürüm | 1.7 (onaylandı, 28.11.2026; FK adlandırma, yuvarlama, view, trigger, 50005, rozet kuralları, closed yarışma ve çalıştırma sırası eklendi, canlı demo script'i eklendi, cascade test sonucu ve README/logs eklendi) |
| Tarih | 29.11.2026 |
| Ders | Database Management and Systems (CSE5041), dönem projesi |
| Konu | Ev yemekleri yarışma platformu: tarifler, oylar ve liderlik sıralamaları |

> Bu doküman tasarımın tek doğru kaynağıdır. Kodlama bu dokümana birebir uyar. Tasarımda bir değişiklik gerekirse önce bu doküman güncellenir, sonra kod.

---

## 1. Proje özeti

Kullanıcılar tariflerini paylaşır. Adminler sezonlar içinde temalı yarışmalar açar. Kullanıcılar yarışmalara tarifleriyle katılır. Başvuru dönemi bitince oylama dönemi başlar: diğer kullanıcılar katılımlara 1–5 arası oy verir, yarışmaya atanmış jüri üyeleri her katılımı kriter bazında 1–10 arası puanlar. Oylama bitince yarışma kesinleştirilir: halk oyu ve jüri puanı ağırlıklı olarak birleştirilip final sıralaması çıkar, dereceye girenler sezon puanı ve rozet kazanır. Sezon ve tüm zamanlar liderlik tabloları bu sonuçlardan hesaplanır.

---

## 2. Ortam

| | |
|---|---|
| DBMS | Microsoft SQL Server 2025 Standard Developer (17.0.1155.3) |
| Instance | `localhost\EBY2100005689` (aynı makinede bir de `SQLEXPRESS` var, o kullanılmayacak) |
| Yönetim aracı | SSMS 22 |
| Veritabanı | `CookingCompetitionDB` |
| Collation | `Turkish_100_CI_AS` (veritabanı oluşturulurken açıkça belirtilir) |
| Şema | `dbo` |

---

## 3. Genel kurallar

### 3.1 İsimlendirme ve tipler

- Tablo ve sütun adları İngilizce, küçük harf, `snake_case`. Tablo adları çoğul.
- Tüm metin sütunları `NVARCHAR`. Kodda metin sabitleri her zaman `N'...'` ile yazılır (Türkçe karakterler için).
- Tek sütunlu birincil anahtarlar `INT IDENTITY(1,1)`. Bağlantı tablolarında bileşik birincil anahtar kullanılır.
- Tarih-saat sütunları `DATETIME2(0)`, varsayılan değer `SYSDATETIME()` (sunucunun yerel saati). Yalnızca tarih gereken yerde `DATE`.
- Mantıksal değerler `BIT`.
- Kısıt adları: `pk_<tablo>`, `fk_<tablo>_<hedef>`, `uq_<tablo>_<sütunlar>`, `ck_<tablo>_<kural>`, `df_<tablo>_<sütun>`. İndeksler `ix_<tablo>_<sütunlar>`.
- Bir tabloda aynı hedefe birden fazla FK varsa ya da FK tablonun kendisine bağlanıyorsa, isim çakışmasını önlemek için ada sütun eki eklenir: `fk_follows_users_follower`, `fk_follows_users_followed`, `fk_competition_results_entries` (`entry_id`), `fk_competition_results_entries_competition` (bileşik `(competition_id, entry_id)`), `fk_comments_comments_parent`. Diğer tüm FK'lar temel kalıba uyar.
- View'lar `v_`, trigger'lar `trg_<tablo>_<amaç>`, stored procedure'ler `usp_` önekiyle başlar. `sp_` öneki kullanılmaz, çünkü SQL Server `sp_` ile başlayan prosedürleri önce `master` veritabanında arar.

### 3.2 Türkçe collation uyarısı (önemli)

Türkçe collation'da büyük `I` küçük `ı` ile, büyük `İ` küçük `i` ile eşleşir. Bu yüzden `recipe_id` ile `RECIPE_ID` aynı isim sayılmaz ve "Invalid object/column name" hatası alınır. Kurallar:

- Tablo, sütun, değişken ve parametre adları her yerde tanımlandığı gibi, küçük harfle yazılır. Hiçbir zaman büyük harfle yazılmaz.
- SQL anahtar kelimeleri (`SELECT`, `INSERT` vb.) büyük yazılabilir, bunlar etkilenmez.
- `INFORMATION_SCHEMA` görünümleri büyük harfle yazılır. Mümkünse onun yerine `sys.*` katalog görünümleri kullanılır.

### 3.3 Silme politikası

SQL Server, aynı tabloya birden fazla yoldan ulaşan `ON DELETE CASCADE` zincirlerine izin vermez (hata 1785). Bu yüzden:

- **Kullanıcılar fiziksel olarak silinmez.** `users.is_active = 0` yapılır (soft delete).
- **Yorumlar fiziksel olarak silinmez.** `comments.is_deleted = 1` yapılır, yanıt zinciri bozulmaz.
- **`ON DELETE CASCADE` yalnızca şu FK'larda kullanılır:** `recipes` tablosundan `recipe_steps`, `recipe_ingredients`, `recipe_tags`, `favorites` ve `comments` tablolarına; ayrıca `tags` tablosundan `recipe_tags` tablosuna.
- Diğer tüm FK'lar `NO ACTION`. Sonuç olarak bir yarışmaya katılmış tarif ya da katılımı olan bir yarışma silinemez, yarışma tarihçesi korunur.
- **Kesinleşmiş yarışmanın oyları, jüri puanları ve jüri atamaları silinemez** (50024, 50037, 50032; 29.11.2026 eklendi). FK bunları engellemediği için trigger'lar `DELETE`'i de izler. Aksi halde `v_live_ranking` resmi sonuçlardan (`competition_results`) ayrışırdı. `tests/cleanup_test_data.sql` test verisini silerken bu üç trigger'ı geçici olarak kapatır.

---

## 4. Modüller ve tablo listesi (25 tablo)

| # | Modül | Tablo | Amaç |
|---|---|---|---|
| 1 | Kullanıcılar | `roles` | Kullanıcı rolleri (user, moderator, admin) |
| 2 | Kullanıcılar | `users` | Platform kullanıcıları |
| 3 | Kullanıcılar | `follows` | Kullanıcının kullanıcıyı takip etmesi (kendine bağlanan M:N) |
| 4 | Kullanıcılar | `badges` | Rozet tanımları |
| 5 | Kullanıcılar | `user_badges` | Kullanıcıların kazandığı rozetler (M:N) |
| 6 | Tarifler | `categories` | Tarif kategorileri (çorba, ana yemek, tatlı…) |
| 7 | Tarifler | `cuisines` | Mutfaklar (Türk, İtalyan…) |
| 8 | Tarifler | `recipes` | Tarifler |
| 9 | Tarifler | `recipe_steps` | Tarifin sıralı hazırlanış adımları (zayıf varlık) |
| 10 | Tarifler | `units` | Ölçü birimleri |
| 11 | Tarifler | `ingredients` | Malzemeler |
| 12 | Tarifler | `recipe_ingredients` | Tarif–malzeme bağlantısı, miktar ve birimle (M:N) |
| 13 | Tarifler | `tags` | Etiketler (vegan, glutensiz…) |
| 14 | Tarifler | `recipe_tags` | Tarif–etiket bağlantısı (M:N) |
| 15 | Tarifler | `favorites` | Kullanıcıların kaydettiği tarifler (M:N) |
| 16 | Tarifler | `comments` | Tarif yorumları ve yanıtları (kendine bağlanan 1:N) |
| 17 | Yarışmalar | `seasons` | Yarışma sezonları |
| 18 | Yarışmalar | `competitions` | Yarışmalar |
| 19 | Yarışmalar | `entries` | Bir tarifin bir yarışmaya katılımı |
| 20 | Yarışmalar | `votes` | Halk oyları, 1–5 (kullanıcı–katılım M:N) |
| 21 | Yarışmalar | `competition_judges` | Yarışmaya atanan jüri üyeleri (M:N) |
| 22 | Yarışmalar | `judging_criteria` | Jüri kriterleri ve ağırlıkları |
| 23 | Yarışmalar | `judge_scores` | Jüri puanları: jüri × katılım × kriter (üçlü ilişki) |
| 24 | Sıralama | `competition_results` | Kesinleşmiş yarışma sonuçları (anlık görüntü) |
| 25 | Sıralama | `rank_points` | Dereceye göre sezon puanı tablosu (lookup) |

Bunlara ek olarak 8 view vardır (bkz. bölüm 9). View'lar tablo sayısına dahil değildir.

---

## 5. ER diyagramı

Diyagramda yalnızca anahtar sütunlar gösterilir. Tüm sütunlar bölüm 6'dadır. `rank_points` tablosunun FK bağlantısı yoktur: `competition_results.final_rank = rank_points.rank_position` eşleşmesiyle view'larda kullanılır, çünkü 10'dan büyük dereceler puan almaz ve FK olamaz.

```mermaid
erDiagram
  roles ||--o{ users : "has"
  users ||--o{ follows : "follows"
  users ||--o{ follows : "is followed"
  users ||--o{ user_badges : "earns"
  badges ||--o{ user_badges : "awarded as"
  competitions |o--o{ user_badges : "earned in"
  users ||--o{ recipes : "writes"
  categories ||--o{ recipes : "classifies"
  cuisines |o--o{ recipes : "origin of"
  recipes ||--|{ recipe_steps : "has"
  recipes ||--|{ recipe_ingredients : "contains"
  ingredients ||--o{ recipe_ingredients : "used in"
  units ||--o{ recipe_ingredients : "measures"
  recipes ||--o{ recipe_tags : "tagged with"
  tags ||--o{ recipe_tags : "labels"
  users ||--o{ favorites : "saves"
  recipes ||--o{ favorites : "saved in"
  users ||--o{ comments : "writes"
  recipes ||--o{ comments : "has"
  comments |o--o{ comments : "reply to"
  seasons ||--o{ competitions : "contains"
  users ||--o{ competitions : "creates"
  categories |o--o{ competitions : "restricts"
  competitions ||--o{ entries : "receives"
  recipes ||--o{ entries : "submitted as"
  users ||--o{ votes : "casts"
  entries ||--o{ votes : "receives"
  competitions ||--o{ competition_judges : "has"
  users ||--o{ competition_judges : "judges"
  users ||--o{ judge_scores : "gives"
  entries ||--o{ judge_scores : "receives"
  judging_criteria ||--o{ judge_scores : "scored on"
  entries ||--o| competition_results : "finalized as"
  roles {
    int role_id PK
  }
  users {
    int user_id PK
    int role_id FK
  }
  follows {
    int follower_id PK, FK
    int followed_id PK, FK
  }
  badges {
    int badge_id PK
  }
  user_badges {
    int user_id PK, FK
    int badge_id PK, FK
    int competition_id FK
  }
  categories {
    int category_id PK
  }
  cuisines {
    int cuisine_id PK
  }
  recipes {
    int recipe_id PK
    int user_id FK
    int category_id FK
    int cuisine_id FK
  }
  recipe_steps {
    int recipe_id PK, FK
    tinyint step_no PK
  }
  units {
    int unit_id PK
  }
  ingredients {
    int ingredient_id PK
  }
  recipe_ingredients {
    int recipe_id PK, FK
    int ingredient_id PK, FK
    int unit_id FK
  }
  tags {
    int tag_id PK
  }
  recipe_tags {
    int recipe_id PK, FK
    int tag_id PK, FK
  }
  favorites {
    int user_id PK, FK
    int recipe_id PK, FK
  }
  comments {
    int comment_id PK
    int recipe_id FK
    int user_id FK
    int parent_comment_id FK
  }
  seasons {
    int season_id PK
  }
  competitions {
    int competition_id PK
    int season_id FK
    int created_by FK
    int category_id FK
  }
  entries {
    int entry_id PK
    int competition_id FK
    int recipe_id FK
  }
  votes {
    int voter_id PK, FK
    int entry_id PK, FK
  }
  competition_judges {
    int competition_id PK, FK
    int judge_id PK, FK
  }
  judging_criteria {
    int criterion_id PK
  }
  judge_scores {
    int judge_id PK, FK
    int entry_id PK, FK
    int criterion_id PK, FK
  }
  competition_results {
    int entry_id PK, FK
    int competition_id FK
  }
  rank_points {
    tinyint rank_position PK
  }
```

---

## 6. Tablo tanımları

Kısaltmalar: **PK** birincil anahtar, **FK** yabancı anahtar, **UQ** tekil (UNIQUE), **DF** varsayılan değer. FK'ların silme kuralı belirtilmemişse `NO ACTION`'dır.

### 6.1 `roles`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `role_id` | INT IDENTITY | NOT NULL | PK | |
| `role_name` | NVARCHAR(30) | NOT NULL | UQ | `user`, `moderator`, `admin` |
| `description` | NVARCHAR(200) | NULL | | |

### 6.2 `users`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `user_id` | INT IDENTITY | NOT NULL | PK | |
| `role_id` | INT | NOT NULL | FK → roles.role_id | |
| `username` | NVARCHAR(30) | NOT NULL | UQ; CHECK `LEN(username) >= 3` | |
| `email` | NVARCHAR(254) | NOT NULL | UQ; CHECK `email LIKE N'%_@_%._%'` | |
| `password_hash` | NVARCHAR(255) | NOT NULL | | Uygulamanın ürettiği hash. Düz şifre asla saklanmaz. Örnek veride sahte hash kullanılır. |
| `full_name` | NVARCHAR(100) | NOT NULL | | |
| `bio` | NVARCHAR(500) | NULL | | |
| `profile_image_url` | NVARCHAR(500) | NULL | | |
| `is_active` | BIT | NOT NULL | DF 1 | 0 = hesap kapatılmış (soft delete) |
| `created_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

### 6.3 `follows`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `follower_id` | INT | NOT NULL | PK (1); FK → users.user_id | Takip eden |
| `followed_id` | INT | NOT NULL | PK (2); FK → users.user_id | Takip edilen |
| `followed_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

Tablo kısıtı: `CHECK (follower_id <> followed_id)`.

### 6.4 `badges`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `badge_id` | INT IDENTITY | NOT NULL | PK | |
| `badge_name` | NVARCHAR(50) | NOT NULL | UQ | |
| `description` | NVARCHAR(200) | NOT NULL | | Rozetin nasıl kazanıldığı |
| `icon_url` | NVARCHAR(500) | NULL | | |

Sabit rozetler (örnek veride bu isimlerle eklenir, `usp_finalize_competition` bu isimleri kullanır): `İlk zafer`, `Podyum`, `Halkın seçimi`, `Jürinin gözdesi`, `Usta şef`. Bunlara ek olarak elle verilen 1–2 rozet olabilir.

### 6.5 `user_badges`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `user_id` | INT | NOT NULL | PK (1); FK → users.user_id | |
| `badge_id` | INT | NOT NULL | PK (2); FK → badges.badge_id | |
| `competition_id` | INT | NULL | FK → competitions.competition_id | Rozet bir yarışmada kazanıldıysa ilk kazanıldığı yarışma |
| `awarded_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

Her rozet bir kullanıcıya en fazla bir kez verilir (PK bunu sağlar).

### 6.6 `categories`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `category_id` | INT IDENTITY | NOT NULL | PK | |
| `category_name` | NVARCHAR(50) | NOT NULL | UQ | |

### 6.7 `cuisines`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `cuisine_id` | INT IDENTITY | NOT NULL | PK | |
| `cuisine_name` | NVARCHAR(50) | NOT NULL | UQ | |

### 6.8 `recipes`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `recipe_id` | INT IDENTITY | NOT NULL | PK | |
| `user_id` | INT | NOT NULL | FK → users.user_id | Tarifin sahibi. Yarışmaya katılmış tarifte değiştirilemez (50018). |
| `category_id` | INT | NOT NULL | FK → categories.category_id | |
| `cuisine_id` | INT | NULL | FK → cuisines.cuisine_id | Opsiyonel |
| `title` | NVARCHAR(150) | NOT NULL | CHECK `LEN(title) > 0` | |
| `description` | NVARCHAR(1000) | NULL | | |
| `prep_time_min` | SMALLINT | NOT NULL | CHECK `>= 0` | Hazırlık süresi (dk) |
| `cook_time_min` | SMALLINT | NOT NULL | CHECK `>= 0` | Pişirme süresi (dk) |
| `total_time_min` | hesaplanan sütun | | `AS (prep_time_min + cook_time_min)` | Saklanmaz (PERSISTED değil) |
| `servings` | TINYINT | NOT NULL | CHECK `BETWEEN 1 AND 50` | Kaç kişilik |
| `difficulty` | NVARCHAR(10) | NOT NULL | CHECK `IN (N'easy', N'medium', N'hard')` | |
| `image_url` | NVARCHAR(500) | NULL | | |
| `is_published` | BIT | NOT NULL | DF 1 | 0 = taslak. Taslak tarif yarışmaya katılamaz; kesinleşmemiş bir yarışmada katılımı olan tarif taslağa çekilemez (50019). |
| `created_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |
| `updated_at` | DATETIME2(0) | NULL | | `trg_recipes_set_updated_at` doldurur |

Tablo kısıtı: `CHECK (prep_time_min + cook_time_min > 0)`.

### 6.9 `recipe_steps`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `recipe_id` | INT | NOT NULL | PK (1); FK → recipes.recipe_id, ON DELETE CASCADE | |
| `step_no` | TINYINT | NOT NULL | PK (2); CHECK `>= 1` | Kısmi anahtar |
| `instruction` | NVARCHAR(1000) | NOT NULL | CHECK `LEN(instruction) > 0` | |

### 6.10 `units`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `unit_id` | INT IDENTITY | NOT NULL | PK | |
| `unit_name` | NVARCHAR(30) | NOT NULL | UQ | gram, su bardağı… |
| `abbreviation` | NVARCHAR(10) | NOT NULL | UQ | g, sb… |

### 6.11 `ingredients`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `ingredient_id` | INT IDENTITY | NOT NULL | PK | |
| `ingredient_name` | NVARCHAR(100) | NOT NULL | UQ | |

### 6.12 `recipe_ingredients`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `recipe_id` | INT | NOT NULL | PK (1); FK → recipes.recipe_id, ON DELETE CASCADE | |
| `ingredient_id` | INT | NOT NULL | PK (2); FK → ingredients.ingredient_id | |
| `quantity` | DECIMAL(8,2) | NOT NULL | CHECK `> 0` | |
| `unit_id` | INT | NOT NULL | FK → units.unit_id | |
| `note` | NVARCHAR(100) | NULL | | "ince doğranmış" gibi |

### 6.13 `tags`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `tag_id` | INT IDENTITY | NOT NULL | PK | |
| `tag_name` | NVARCHAR(40) | NOT NULL | UQ | |

### 6.14 `recipe_tags`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `recipe_id` | INT | NOT NULL | PK (1); FK → recipes.recipe_id, ON DELETE CASCADE | |
| `tag_id` | INT | NOT NULL | PK (2); FK → tags.tag_id, ON DELETE CASCADE | |

### 6.15 `favorites`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `user_id` | INT | NOT NULL | PK (1); FK → users.user_id | |
| `recipe_id` | INT | NOT NULL | PK (2); FK → recipes.recipe_id, ON DELETE CASCADE | |
| `saved_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

### 6.16 `comments`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `comment_id` | INT IDENTITY | NOT NULL | PK | |
| `recipe_id` | INT | NOT NULL | FK → recipes.recipe_id, ON DELETE CASCADE | |
| `user_id` | INT | NOT NULL | FK → users.user_id | |
| `parent_comment_id` | INT | NULL | FK → comments.comment_id | NULL = ana yorum, dolu = yanıt |
| `content` | NVARCHAR(1000) | NOT NULL | CHECK `LEN(content) > 0` | |
| `is_deleted` | BIT | NOT NULL | DF 0 | Soft delete |
| `created_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

Tablo kısıtı: `CHECK (parent_comment_id <> comment_id)`, bir yorum kendisine yanıt olamaz (29.11.2026 eklendi). Başka tarifteki yoruma yanıtı `trg_comments_validate` (50040) engeller.

Not: Bir tarif silinince cascade, o tarifin tüm yorumlarını (ana yorumlar ve yanıtlar) aynı DELETE ifadesi içinde siler. Self-referencing FK `NO ACTION` olduğu için bu senaryo test edildi (28.11.2026, 1. aşama): bir tarife ana yorum, yanıt ve yanıta yanıt eklenip tarif silindi; üç yorum da aynı DELETE içinde hatasız silindi. Bu yüzden `recipes → comments` FK'sı `ON DELETE CASCADE` olarak kalır, yorumları önce silen bir prosedüre gerek yoktur. Senaryo `08_tests.sql` içindeki cascade pozitif testinde de (yanıtlı yorumla) sınanır.

### 6.17 `seasons`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `season_id` | INT IDENTITY | NOT NULL | PK | |
| `season_name` | NVARCHAR(50) | NOT NULL | UQ | "2026 Güz" gibi |
| `start_date` | DATE | NOT NULL | | |
| `end_date` | DATE | NOT NULL | | |

Tablo kısıtı: `CHECK (start_date < end_date)`.

### 6.18 `competitions`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `competition_id` | INT IDENTITY | NOT NULL | PK | |
| `season_id` | INT | NOT NULL | FK → seasons.season_id | |
| `created_by` | INT | NOT NULL | FK → users.user_id | Admin olmalı (trigger) |
| `category_id` | INT | NULL | FK → categories.category_id | Doluysa yalnızca bu kategorideki tarifler katılabilir |
| `title` | NVARCHAR(150) | NOT NULL | CHECK `LEN(title) > 0` | |
| `theme` | NVARCHAR(150) | NOT NULL | CHECK `LEN(theme) > 0` | |
| `description` | NVARCHAR(2000) | NULL | | |
| `submission_start` | DATETIME2(0) | NOT NULL | | Başvuru başlangıcı |
| `submission_end` | DATETIME2(0) | NOT NULL | | Başvuru bitişi = oylama başlangıcı |
| `voting_end` | DATETIME2(0) | NOT NULL | | Oylama bitişi |
| `jury_weight` | DECIMAL(3,2) | NOT NULL | DF 0.50; CHECK `BETWEEN 0 AND 1` | Final puanda jürinin ağırlığı |
| `max_entries` | SMALLINT | NULL | CHECK `> 0` | NULL = sınırsız |
| `is_finalized` | BIT | NOT NULL | DF 0 | Yalnızca `usp_finalize_competition` 1 yapar |
| `created_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

Tablo kısıtı: `CHECK (submission_start < submission_end AND submission_end < voting_end)`.

Yarışmanın durumu (yakında, başvuruda, oylamada, kapandı, kesinleşti) saklanmaz, `v_competition_status` view'ında tarihlerden hesaplanır.

### 6.19 `entries`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `entry_id` | INT IDENTITY | NOT NULL | PK | |
| `competition_id` | INT | NOT NULL | FK → competitions.competition_id | |
| `recipe_id` | INT | NOT NULL | FK → recipes.recipe_id | |
| `submitted_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

Tablo kısıtları:
- `UNIQUE (competition_id, recipe_id)`: aynı tarif aynı yarışmaya iki kez katılamaz.
- `UNIQUE (competition_id, entry_id)`: `competition_results` tablosundaki bileşik FK'nın hedefi.

Katılımcı kullanıcı burada saklanmaz, `recipes.user_id` üzerinden bulunur (bkz. bölüm 13).

### 6.20 `votes`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `voter_id` | INT | NOT NULL | PK (1); FK → users.user_id | |
| `entry_id` | INT | NOT NULL | PK (2); FK → entries.entry_id | |
| `score` | TINYINT | NOT NULL | CHECK `BETWEEN 1 AND 5` | |
| `voted_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

### 6.21 `competition_judges`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `competition_id` | INT | NOT NULL | PK (1); FK → competitions.competition_id | |
| `judge_id` | INT | NOT NULL | PK (2); FK → users.user_id | |
| `assigned_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

### 6.22 `judging_criteria`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `criterion_id` | INT IDENTITY | NOT NULL | PK | |
| `criterion_name` | NVARCHAR(50) | NOT NULL | UQ | |
| `weight` | DECIMAL(4,2) | NOT NULL | CHECK `> 0` | Göreli ağırlık |
| `description` | NVARCHAR(200) | NULL | | |

Örnek veri: Lezzet (0.40), Sunum (0.25), Yaratıcılık (0.20), Uygulanabilirlik (0.15).

### 6.23 `judge_scores`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `judge_id` | INT | NOT NULL | PK (1); FK → users.user_id | |
| `entry_id` | INT | NOT NULL | PK (2); FK → entries.entry_id | |
| `criterion_id` | INT | NOT NULL | PK (3); FK → judging_criteria.criterion_id | |
| `score` | TINYINT | NOT NULL | CHECK `BETWEEN 1 AND 10` | |
| `scored_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

### 6.24 `competition_results`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `entry_id` | INT | NOT NULL | PK; FK → entries.entry_id | |
| `competition_id` | INT | NOT NULL | Bileşik FK (aşağıda) | Sıralama sorgularını kolaylaştırır |
| `public_vote_count` | INT | NOT NULL | CHECK `>= 0` | |
| `public_avg_score` | DECIMAL(4,2) | NULL | | 1–5 ölçeği. Oy yoksa NULL. |
| `jury_avg_score` | DECIMAL(4,2) | NULL | | 1–10 ölçeği, kriter ağırlıklı. Jüri puanı yoksa NULL. |
| `final_score` | DECIMAL(5,2) | NOT NULL | CHECK `BETWEEN 0 AND 100` | |
| `final_rank` | INT | NOT NULL | CHECK `>= 1` | |
| `finalized_at` | DATETIME2(0) | NOT NULL | DF SYSDATETIME() | |

Tablo kısıtları:
- `FOREIGN KEY (competition_id, entry_id) REFERENCES entries (competition_id, entry_id)`: `competition_id` değerinin katılımın gerçek yarışmasıyla tutarlı olmasını garanti eder.
- `UNIQUE (competition_id, final_rank)`: bir yarışmada aynı derece iki kez verilemez.

Bu tabloya yalnızca `usp_finalize_competition` yazar.

### 6.25 `rank_points`

| Sütun | Tip | Null | Kısıt / Varsayılan | Açıklama |
|---|---|---|---|---|
| `rank_position` | TINYINT | NOT NULL | PK; CHECK `>= 1` | |
| `points` | SMALLINT | NOT NULL | CHECK `> 0` | |

Örnek veri: 1 → 25, 2 → 18, 3 → 15, 4 → 12, 5 → 10, 6 → 8, 7 → 6, 8 → 4, 9 → 2, 10 → 1. Tabloda olmayan dereceler 0 puan alır.

---

## 7. İş kuralları

CHECK ve UNIQUE ile sağlanabilen kurallar tablo tanımında. Başka tabloya bakmayı gerektiren kurallar trigger ya da prosedürle sağlanır. Trigger ve prosedürlerin fırlattığı hata kodları:

| Kod | Kural | Nerede |
|---|---|---|
| — | Halk oyu 1–5, jüri puanı 1–10 | CHECK |
| — | Bir kullanıcı bir katılıma tek oy verir | `votes` PK |
| — | Kullanıcı kendini takip edemez | CHECK |
| — | Yarışma tarihleri sıralı olmalı | CHECK |
| — | Tarif ve yarışma başlığı, yarışma teması ve tarif adımı boş olamaz; yorum kendisine yanıt olamaz | CHECK |
| 50001 | Yarışmayı yalnızca aktif bir admin oluşturabilir | `trg_competitions_validate` |
| 50002 | Yarışma tarihleri sezon tarihleri içinde olmalı: `submission_start >= start_date` (gün başı) ve `voting_end <= end_date + 1 gün` (gün başı), yani sezonun bitiş günü tamamen dahil | `trg_competitions_validate` |
| 50003 | Kesinleşmiş yarışma değiştirilemez | `trg_competitions_validate` |
| 50004 | Sezonlar tarih olarak çakışamaz (en az bir ortak gün çakışmadır, bitiş günü dahil) | `trg_seasons_validate` |
| 50005 | Sezon tarihleri, içindeki bir yarışmayı sezon dışında bırakacak şekilde değiştirilemez (50002 ile aynı sınırlar) | `trg_seasons_validate` |
| 50010 | Katılım yalnızca başvuru döneminde yapılabilir: `submission_start <= submitted_at < submission_end` ve `submitted_at <= SYSDATETIME()` | `trg_entries_validate` |
| 50011 | Yalnızca yayınlanmış (`is_published = 1`) tarif katılabilir | `trg_entries_validate` |
| 50012 | Tarif sahibi aktif bir kullanıcı olmalı | `trg_entries_validate` |
| 50013 | Bir kullanıcı bir yarışmaya en fazla bir tarifle katılabilir | `trg_entries_validate` |
| 50014 | Yarışmanın kategorisi tanımlıysa tarif o kategoride olmalı | `trg_entries_validate` |
| 50015 | Yarışmanın jüri üyesi o yarışmaya katılamaz | `trg_entries_validate` |
| 50016 | `max_entries` sınırı aşılamaz | `trg_entries_validate` |
| 50017 | Kesinleşmiş yarışmaya katılım eklenemez veya değiştirilemez | `trg_entries_validate` |
| 50018 | Yarışmaya katılmış (kesinleşmişler dahil) tarifin sahibi değiştirilemez | `trg_recipes_validate` |
| 50019 | Kesinleşmemiş bir yarışmada katılımı olan tarif taslağa çekilemez ve kategorisi, yarışmanın kategorisi tanımlıysa ondan farklı yapılamaz (50011 ve 50014 katılımdan sonra da geçerli) | `trg_recipes_validate` |
| 50020 | Kullanıcı kendi katılımına oy veremez | `trg_votes_validate` |
| 50021 | Oy yalnızca oylama döneminde verilebilir: `submission_end <= voted_at < voting_end` ve `voted_at <= SYSDATETIME()` | `trg_votes_validate` |
| 50022 | Oy veren aktif bir kullanıcı olmalı | `trg_votes_validate` |
| 50023 | Yarışmanın jüri üyesi o yarışmada halk oyu kullanamaz | `trg_votes_validate` |
| 50024 | Kesinleşmiş yarışmada oy eklenemez, değiştirilemez veya silinemez | `trg_votes_validate` |
| 50030 | O yarışmaya katılımı olan kullanıcı jüri olamaz | `trg_competition_judges_validate` |
| 50031 | Jüri aktif bir kullanıcı olmalı | `trg_competition_judges_validate` |
| 50032 | Kesinleşmiş yarışmanın jürisine ekleme, değişiklik veya çıkarma yapılamaz | `trg_competition_judges_validate` |
| 50033 | Puan vermiş jüri yarışmadan çıkarılamaz (50035'in aynası) | `trg_competition_judges_validate` |
| 50035 | Jüri yalnızca atandığı yarışmadaki katılımları puanlayabilir | `trg_judge_scores_validate` |
| 50036 | Jüri puanı yalnızca oylama döneminde verilebilir (oy dönemiyle aynı kural) | `trg_judge_scores_validate` |
| 50037 | Kesinleşmiş yarışmada jüri puanı eklenemez, değiştirilemez veya silinemez | `trg_judge_scores_validate` |
| 50040 | Yanıt, aynı tarifteki bir yoruma verilmeli | `trg_comments_validate` |
| 50050 | Oylama bitmeden (`SYSDATETIME() < voting_end`) yarışma kesinleştirilemez | `usp_finalize_competition` |
| 50051 | Yarışma zaten kesinleşmiş | `usp_finalize_competition` |
| 50052 | Yarışma bulunamadı | `usp_finalize_competition` |
| 50060 | Kullanıcı bulunamadı ya da zaten pasif | `usp_deactivate_user` |

**Zaman kuralları hakkında önemli not:** Trigger'lar "şu anki zaman başvuru döneminde mi" diye değil, satırdaki `submitted_at` / `voted_at` / `scored_at` değeri dönem içinde mi ve gelecekte değil mi diye kontrol eder. Böylece gerçek kullanımda varsayılan `SYSDATETIME()` doğru çalışır, örnek veride de geçmiş yarışmalar için geçmiş tarihli kayıtlar trigger'lar kapatılmadan eklenebilir.

**Saniye hassasiyeti (28.11.2026 onaylandı):** "Gelecekte değil" kontrolü `SYSDATETIME()` ile değil `CAST(SYSDATETIME() AS DATETIME2(0))` ile yapılır. Sütunlar `DATETIME2(0)` olduğu için varsayılan `SYSDATETIME()` saklanırken bir sonraki saniyeye yukarı yuvarlanabilir. Yuvarlanmamış zamanla karşılaştırmak, varsayılan zamanla eklenen geçerli kayıtları ara sıra (50010, 50021, 50036) reddederdi.

---

## 8. Puanlama ve sıralama

Her katılım için:

```
public_vote_count = katılımın oy sayısı
public_avg_score  = AVG(votes.score)                                   -- 1–5, oy yoksa NULL
jury_avg_score    = SUM(js.score * jc.weight) / SUM(jc.weight)         -- 1–10, puan yoksa NULL
                    (katılımın tüm judge_scores satırları üzerinden)

public_100 = public_avg_score / 5 * 100
jury_100   = jury_avg_score  / 10 * 100

final_score =
  ikisi de NULL ise             0
  yalnızca jüri NULL ise         public_100
  yalnızca halk NULL ise         jury_100
  aksi halde                     jury_weight * jury_100 + (1 - jury_weight) * public_100
(2 ondalığa yuvarlanır)
```

Sıralama (yarışma içinde, eşitlikte sırayla):
1. `final_score` büyükten küçüğe
2. `public_vote_count` büyükten küçüğe
3. `submitted_at` erkenden geçe
4. `entry_id` küçükten büyüğe

`ROW_NUMBER() OVER (PARTITION BY competition_id ORDER BY ...)` ile hesaplanır, böylece her derece tekildir.

Sezon puanı: `competition_results.final_rank` değeri `rank_points.rank_position` ile eşleştirilir. Eşleşme yoksa puan 0'dır.

Formül tek bir yerde yazılır: `v_entry_scores` view'ı. Canlı sıralama ve kesinleştirme prosedürü bu view'ı kullanır, formül kopyalanmaz.

Yuvarlama (28.11.2026 onaylandı): `final_score`, **yuvarlanmamış** `public_avg_score` ve `jury_avg_score` değerlerinden hesaplanır, sonuç 2 ondalığa yuvarlanır. Görüntülenen ve `competition_results` tablosuna yazılan ortalamalar ayrıca 2 ondalığa yuvarlanır (`DECIMAL(4,2)`). Bu yüzden yuvarlanmış ortalamalardan elle hesaplanan puan, `final_score` değerinden 0.01 kadar farklı olabilir. `TINYINT` ortalaması tamsayıya düşmesin diye oylar `DECIMAL`'e çevrilerek ortalanır.

---

## 9. View'lar

| View | İçerik |
|---|---|
| `v_competition_status` | Her yarışma ve hesaplanan durumu: `upcoming` (şimdi < submission_start), `open` (başvuru döneminde), `voting` (oylama döneminde), `closed` (oylama bitti ama kesinleşmedi), `finalized` (`is_finalized = 1`). Ayrıca katılım sayısı. |
| `v_entry_scores` | Her katılım: `entry_id`, `competition_id`, `recipe_id`, `user_id` (tarif sahibi), `submitted_at`, `public_vote_count`, `public_avg_score`, `jury_avg_score`, `final_score`. Bölüm 8'deki formül burada. |
| `v_live_ranking` | `v_entry_scores` + yarışma içindeki `live_rank` (bölüm 8'deki sıralama) + tarif başlığı ve kullanıcı adı. |
| `v_season_standings` | Sezon × kullanıcı: toplam puan (`rank_points`), katıldığı kesinleşmiş yarışma sayısı, birincilik sayısı, sezon içi sıra (`RANK()`). Yalnızca kesinleşmiş sonuçlar. |
| `v_global_leaderboard` | Kullanıcı bazında tüm zamanlar: toplam puan, yarışma sayısı, birincilik, podyum (ilk 3), genel sıra (`RANK()`), `is_active`. |
| `v_recipe_overview` | Tarif özeti: başlık, yazar, kategori, mutfak, `total_time_min`, zorluk, favori sayısı, silinmemiş yorum sayısı, etiketler (`STRING_AGG`). |
| `v_user_stats` | Kullanıcı başına profil istatistikleri: rol, `is_active`, yayınlanmış ve taslak tarif, takipçi ve takip edilen, aldığı favori, silinmemiş yorum, katılım, verdiği oy ve rozet sayısı. Pasif kullanıcılar dahil (29.11.2026 eklendi). |
| `v_judging_progress` | Yarışma × jüri: beklenen puan sayısı (katılım sayısı × kriter sayısı), verilen ve eksik puan sayısı, tamamlanma yüzdesi (`completion_pct`). Kesinleştirmeden önce eksik jüri puanlarını görmek için (29.11.2026 eklendi). |

View kararları (28.11.2026 onaylandı):

- **Liderlik tablolarının kapsamı:** `v_season_standings` ve `v_global_leaderboard` yalnızca en az bir kesinleşmiş sonucu olan kullanıcıları listeler. Hiç kesinleşmiş yarışmaya katılmamış kullanıcılar 0 puanla eklenmez.
- **`is_active`:** Bölüm 17'deki kararla tutarlı olarak `v_season_standings` view'ında da `is_active` sütunu bulunur.
- **Sütun adları:** sezon içi sıra `season_rank`, genel sıra `global_rank`, `v_live_ranking` içindeki tarif başlığı `recipe_title` ve kullanıcı adı `username`, `v_recipe_overview` içindeki yazar `author_username`.
- **Yardımcı sütunlar:** View'larda yukarıdaki listeye ek olarak sorgulamayı kolaylaştıran sütunlar bulunabilir. Örnekler: `v_competition_status` içinde `season_name`, `theme`, tarihler, `jury_weight`, `max_entries`; `v_global_leaderboard` içinde `full_name`; `v_recipe_overview` içinde `servings`, `is_published`, `created_at` ve ID sütunları.

---

## 10. Stored procedure'ler

Hepsi `SET NOCOUNT ON`, `BEGIN TRY / BEGIN TRANSACTION / COMMIT`, hata durumunda `ROLLBACK` + `THROW` kalıbını kullanır.

| Prosedür | Parametreler | Davranış |
|---|---|---|
| `usp_submit_entry` | `@competition_id INT, @recipe_id INT` | `entries` tablosuna ekler (`submitted_at` varsayılan). Kuralları trigger uygular. Yeni `entry_id` değerini döndürür. |
| `usp_cast_vote` | `@voter_id INT, @entry_id INT, @score TINYINT` | Oy varsa `score` ve `voted_at` güncellenir, yoksa eklenir. Kuralları trigger uygular. |
| `usp_score_entry` | `@judge_id INT, @entry_id INT, @criterion_id INT, @score TINYINT` | Jüri puanını ekler ya da günceller. Kuralları trigger uygular. |
| `usp_finalize_competition` | `@competition_id INT` | 1) Yarışma yoksa 50052, kesinleşmişse 50051, oylama bitmediyse 50050. 2) `v_live_ranking` içinden bu yarışmanın satırlarını `competition_results` tablosuna yazar. 3) `competitions.is_finalized = 1`. 4) Rozetleri verir (kullanıcıda yoksa): birinciye `İlk zafer`; ilk 3'e `Podyum`; en çok halk oyu alana `Halkın seçimi`; en yüksek jüri ortalamasına `Jürinin gözdesi`; toplam birincilik sayısı 3'e ulaşana `Usta şef`. Rozetlerde `competition_id` bu yarışma olur. 5) Sonuç listesini döndürür. Tamamı tek transaction. |
| `usp_deactivate_user` | `@user_id INT` | `is_active = 0`. Kullanıcı yoksa ya da zaten pasifse 50060. |

Rozet kuralları (28.11.2026 onaylandı):

- **`Halkın seçimi`:** Oy **sayısı** (`public_vote_count`) en yüksek olan katılım alır, ortalama değil.
- **`Jürinin gözdesi`:** `jury_avg_score` en yüksek olan katılım alır.
- **Eşitlik:** Bu iki rozette en yüksek değeri birden fazla katılım paylaşıyorsa, final sıralamada (`final_rank`) en iyi olan tek katılımcı alır. Her yarışmada her rozetten en fazla bir tane verilir.
- **Boş durum:** En yüksek değer 0 ya da NULL ise (yarışmada hiç oy ya da hiç jüri puanı yoksa) o rozet verilmez.
- **`Usta şef`:** Yalnızca kesinleştirilen yarışmanın birincisine verilir. Koşul: bu yarışma dahil tüm zamanlardaki birincilik sayısı `>= 3` ve rozet kullanıcıda yok. Rozet tablosuna sonradan eklenirse, zaten 3 birinciliği olan başka kullanıcılara geriye dönük verilmez.
- **`usp_submit_entry` dönüşü:** Yeni `entry_id`, OUTPUT parametresi değil, tek sütunlu sonuç kümesi olarak döner (`SELECT entry_id`). Parametre listesi tablodaki gibi kalır.

---

## 11. Trigger'lar

Tüm trigger'lar için ortak kurallar:
- `AFTER` trigger'dır, `SET NOCOUNT ON` ile başlar, `inserted` boşsa hemen çıkar. `DELETE`'i de izleyen trigger'lar `inserted` ve `deleted` ikisi de boşsa çıkar.
- **Set-based yazılır:** SQL Server trigger'ı satır başına değil ifade başına bir kez çalışır. Kontroller `inserted` tablosunun tamamı üzerinde `IF EXISTS (SELECT ... FROM inserted JOIN ...)` biçiminde yapılır. Cursor veya tek satır varsayımı (`SELECT @x = col FROM inserted`) kullanılmaz.
- Kural ihlalinde `THROW <kod>, N'<Türkçe mesaj>', 1;` (kodlar bölüm 7'de). Trigger içinde THROW işlemi geri alır.

| Trigger | Tablo / Olay | Kontrol edilen kurallar |
|---|---|---|
| `trg_recipes_set_updated_at` | `recipes` AFTER UPDATE | `updated_at = SYSDATETIME()` (yalnızca güncellenen satırlar) |
| `trg_recipes_validate` | `recipes` AFTER UPDATE | 50018, 50019 (29.11.2026 eklendi). 50019 kuralı değişen sütuna değil, güncellenen tarifin kesinleşmemiş katılımlarının 50011/50014'e hâlâ uyup uymadığına bakar. |
| `trg_seasons_validate` | `seasons` AFTER INSERT, UPDATE | 50004, 50005 (kesinleşmiş yarışmalar dahil, sezondaki tüm yarışmalar) |
| `trg_competitions_validate` | `competitions` AFTER INSERT, UPDATE | 50001, 50002, 50003 (`deleted.is_finalized = 1` olan satırda herhangi bir değişiklik). `is_finalized` değerinin 0'dan 1'e çekilmesine izin verilir. 50001 yalnızca eklemede ve `created_by` değiştiğinde, 50002 yalnızca eklemede ve `season_id`, `submission_start` ya da `voting_end` değiştiğinde kontrol edilir (28.11.2026 onaylandı). Böylece yaratıcısı sonradan pasifleşen bir yarışma yine kesinleştirilebilir. |
| `trg_entries_validate` | `entries` AFTER INSERT, UPDATE | 50010–50017 |
| `trg_votes_validate` | `votes` AFTER INSERT, UPDATE, DELETE | 50020–50024. DELETE'te yalnızca 50024. |
| `trg_competition_judges_validate` | `competition_judges` AFTER INSERT, UPDATE, DELETE | 50030–50033. DELETE'te yalnızca 50032 ve 50033. |
| `trg_judge_scores_validate` | `judge_scores` AFTER INSERT, UPDATE, DELETE | 50035–50037. DELETE'te yalnızca 50037. |
| `trg_comments_validate` | `comments` AFTER INSERT, UPDATE | 50040 |

---

## 12. İndeksler

PK ve UNIQUE kısıtları kendi indekslerini oluşturur. Bunlara ek olarak sık JOIN edilen FK sütunlarına nonclustered indeks:

| İndeks | Tablo (sütunlar) |
|---|---|
| `ix_users_role_id` | users (role_id) |
| `ix_follows_followed_id` | follows (followed_id) |
| `ix_user_badges_badge_id` | user_badges (badge_id) |
| `ix_user_badges_competition_id` | user_badges (competition_id) (29.11.2026 eklendi) |
| `ix_recipes_user_id` | recipes (user_id) |
| `ix_recipes_category_id` | recipes (category_id) |
| `ix_recipes_cuisine_id` | recipes (cuisine_id) |
| `ix_recipe_ingredients_ingredient_id` | recipe_ingredients (ingredient_id) |
| `ix_recipe_tags_tag_id` | recipe_tags (tag_id) |
| `ix_favorites_recipe_id` | favorites (recipe_id) |
| `ix_comments_recipe_id` | comments (recipe_id) |
| `ix_comments_parent_comment_id` | comments (parent_comment_id) |
| `ix_comments_user_id` | comments (user_id) INCLUDE (is_deleted) (29.11.2026 eklendi) |
| `ix_competitions_season_id` | competitions (season_id) |
| `ix_entries_recipe_id` | entries (recipe_id) |
| `ix_votes_entry_id` | votes (entry_id) INCLUDE (score) |
| `ix_competition_judges_judge_id` | competition_judges (judge_id) |
| `ix_judge_scores_entry_id` | judge_scores (entry_id) INCLUDE (criterion_id, score) |

---

## 13. Normalizasyon notları (rapor için)

- **1NF:** Tüm değerler atomik. Tarif talimatı tek metin yerine `recipe_steps` satırlarına, etiketler `recipe_tags` tablosuna ayrıldı. Tekrarlayan grup yok.
- **2NF:** Bileşik anahtarlı tablolarda anahtar olmayan her sütun anahtarın tamamına bağlı. Örneğin `recipe_ingredients.quantity` hem tarife hem malzemeye bağlı; `judge_scores.score` jüri, katılım ve kriterin üçüne birden bağlı.
- **3NF / BCNF:**
  - Birim, kategori, mutfak, rol ve etiket ayrı lookup tablolarında. İsim değişikliği tek yerde yapılır, güncelleme anomalisi oluşmaz.
  - `entries` tablosunda `user_id` yok. `entry_id → recipe_id → user_id` geçişli bağımlılık olurdu.
  - `judge_scores` tablosunda `competition_id` yok. `entry_id → competition_id` üzerinden bulunur. Jürinin o yarışmaya atanmış olması bu yüzden FK yerine trigger ile kontrol ediliyor.
  - Yarışma durumu saklanmıyor, tarihlerden hesaplanıyor. `total_time_min` saklanmayan hesaplanan sütun.
  - Dereceye göre puan, `rank_points` tablosunda. Sonuç tablosunda puan sütunu yok.
- **Bilinçli denormalizasyon:** `competition_results` tablosu oy ve jüri puanlarından türetilen değerleri saklar. Gerekçe: kesinleşmiş sonuçlar resmi kayıttır ve sonradan dondurulmuş kalmalıdır; liderlik sorguları da hızlanır. Tabloya yalnızca kesinleştirme prosedürü yazar. Tablodaki `competition_id`, PK olan `entry_id`'ye doğrudan bağlı olduğu için tablo içinde 3NF'i bozmaz. `entries` ile tutarlılığı da bileşik FK garanti eder.
- **Olay bayrağı:** `competitions.is_finalized` türetilmiş bir değer değil, kesinleştirme işleminin gerçekleştiğini kaydeden bir durumdur.

---

## 14. Örnek veri gereksinimleri

**Genel:**
- Örnek veri trigger'ları kapatmadan eklenmeli. Kurallara uymayan veri yazılmamalı.
- Gerçekçi Türkçe isimler ve tarifler kullanılmalı (mercimek çorbası, karnıyarık, içli köfte, sütlaç…).
- Tekrarlanabilir demo için ana tablolarda açık ID'ler kullanılır (`SET IDENTITY_INSERT ... ON`).

**Zaman senaryosu.** Script çalıştırıldığı an referans alınır:
- **Geçmiş sezon** `2026 Bahar` (2026-03-01 – 2026-06-30), sabit tarihler. İçinde 2 kesinleşmiş yarışma.
- **Güncel sezon.** Tarihleri script çalışma anına göre `DATEADD` ile hesaplanır (yaklaşık 75 gün öncesinden 60 gün sonrasına). İçindeki yarışmalar:
  - 2 kesinleşmiş yarışma
  - 1 oylama döneminde yarışma
  - 1 başvuru döneminde yarışma
  - 1 henüz başlamamış yarışma
  - 1 oylaması bitmiş ama kesinleştirilmemiş (`closed`) yarışma (28.11.2026 eklendi). Oyları ve jüri puanları vardır; sunumda `usp_finalize_competition` bu yarışmada canlı gösterilebilir.
- Böylece demo ne zaman yapılırsa yapılsın her durumdan (`upcoming`, `open`, `voting`, `closed`, `finalized`) örnek bulunur.
- Kesinleşmiş yarışmalar, veriler eklendikten sonra `usp_finalize_competition` çağrılarak kesinleştirilir.

**Yaklaşık hacim:**

| Tablo | Satır |
|---|---|
| roles | 3 |
| users | ~30 (2 admin, 1 moderatör, 1–2 pasif kullanıcı) |
| follows | ~50 |
| badges | 6–7 |
| categories | ~8 |
| cuisines | ~8 |
| units | ~10 |
| ingredients | ~60 |
| tags | ~12 |
| recipes | ~40 (birkaçı taslak) |
| recipe_steps | 4–6 / tarif |
| recipe_ingredients | 5–8 / tarif |
| recipe_tags | ~80 |
| favorites | ~80 |
| comments | ~60 (bir kısmı yanıt, 2–3 silinmiş) |
| seasons | 2 |
| competitions | 8 |
| entries | 5–8 / yarışma |
| votes | ~250 |
| competition_judges | 2–3 / yarışma |
| judging_criteria | 4 |
| judge_scores | Oylaması başlamış her yarışmada her jüri × her katılım × 4 kriter |
| rank_points | 10 |
| competition_results | Prosedür üretir |

---

## 15. Demo sorguları (rapor ve sunum için)

1. Bir yarışmanın canlı sıralaması (`v_live_ranking`)
2. Güncel sezon liderlik tablosu (`v_season_standings`)
3. Tüm zamanlar liderlik tablosu, ilk 10 (`v_global_leaderboard`)
4. En çok favorilenen 10 tarif
5. Hiç yarışmaya katılmamış aktif kullanıcılar (`NOT EXISTS`)
6. Belirli bir malzemeyi içeren ve belirli bir etiketi taşıyan tarifler (örn. "nohut" + "vegan")
7. Her kategoride en yüksek final puanlı katılım (window function)
8. Jüri ile halk oyunun en çok ayrıştığı katılımlar
9. Bir kullanıcının takip ettiklerinin son tarifleri (akış)
10. Kategoriye göre ortalama toplam süre ve tarif sayısı (`GROUP BY` / `HAVING`)
11. Bir kullanıcının rozetleri ve yarışma geçmişi
12. Yarışma durumlarına göre yarışma sayıları (`v_competition_status`)
13. En çok takip edilen 10 kullanıcı ve profil istatistikleri (`v_user_stats`)
14. Kesinleşmemiş yarışmalarda jüri puanlama ilerlemesi (`v_judging_progress`)

---

## 16. Kodlama için dosya yapısı ve çalıştırma

```
sql/
  00_create_database.sql   -- DB varsa düşürür, Turkish_100_CI_AS ile yeniden oluşturur (yalnızca geliştirme ortamı)
  01_tables.sql            -- 25 tablo ve tüm kısıtlar, bağımlılık sırasıyla
  02_indexes.sql
  03_views.sql
  04_triggers.sql
  05_procedures.sql
  06_seed_data.sql         -- bölüm 14
  07_finalize_seed.sql     -- geçmiş yarışmaları usp_finalize_competition ile kesinleştirir
  08_tests.sql             -- örnek verili veritabanında: her hata kodu için bir negatif test (beklenen ERROR_NUMBER() ile PASS/FAIL),
                           -- pozitif testler açık transaction içinde yapılıp ROLLBACK edilir; başta ve sonda tüm tabloların
                           -- satır sayıları karşılaştırılarak verinin değişmediği doğrulanır
  09_demo_queries.sql      -- bölüm 15
tests/
  test_triggers.sql        -- BOŞ veritabanında: trigger'ların tek ve çok satırlı negatif/pozitif testleri (kalıcı fixture yazar)
  test_procedures.sql      -- BOŞ veritabanında: prosedür ve rozet kuralı testleri (kalıcı fixture yazar)
  cleanup_test_data.sql    -- tests/ altındaki testlerin verisini siler, identity sayaçlarını sıfırlar
                           -- (silme süresince votes, judge_scores ve competition_judges trigger'larını kapatıp sonra açar)
demo/
  live_demo.sql            -- sunum script'i, run_all.ps1 ÇALIŞTIRMAZ (aşağıya bakın)
logs/                      -- run_all.ps1'in her adımın çıktısını yazdığı klasör (git dışında, .gitignore)
run_all.ps1                -- aşağıdaki sırayla çalıştırır, ilk hatada durur
README.md                  -- proje özeti, gereksinimler, kurulum, klasör yapısı, canlı demo
.gitignore                 -- logs/ klasörünü git dışında tutar
```

`demo/live_demo.sql` (28.11.2026 eklendi): sunumda adım adım çalıştırılır.

1. Yarışma 8'in `closed` durumunu ve canlı sıralamasını (`v_live_ranking`) gösterir.
2. `usp_finalize_competition` ile yarışma 8'i kesinleştirir.
3. Resmi sonuçları ve kazanılan sezon puanlarını, verilen rozetleri ve güncel sezon sıralamasını gösterir.
4. Kullanıcının kendi katılımına oy verme denemesinin 50020 hatası verdiğini gösterir.

Veriyi kalıcı olarak değiştirir. Yarışma 8 zaten kesinleşmişse hiçbir şey yapmadan durur; tekrar göstermek için veritabanı `run_all.ps1` ile yeniden kurulur.

`run_all.ps1` çalıştırma sırası (28.11.2026 onaylandı):

1. `sql/00` – `sql/05`: veritabanı, tablolar, indeksler, view'lar, trigger'lar, prosedürler.
2. Boş veritabanında: `tests/test_triggers.sql` → `tests/cleanup_test_data.sql` → `tests/test_procedures.sql` → `tests/cleanup_test_data.sql`. Her test dosyasından sonra temizlik çalışır, çünkü testler kalıcı fixture yazar.
3. `sql/06_seed_data.sql`, `sql/07_finalize_seed.sql`.
4. `sql/08_tests.sql` (örnek verili veritabanında, veriyi değiştirmez).
5. `sql/09_demo_queries.sql`.

Çalıştırma örneği (Windows kimlik doğrulamasıyla, dosyalarda şifre tutulmaz):

```
sqlcmd -S localhost\EBY2100005689 -E -C -b -i sql\01_tables.sql
```

- `-E` Windows kimlik doğrulaması, `-C` sunucu sertifikasına güven, `-b` hatada dur.
- `run_all.ps1 -User <kullanıcı>` verilirse `-E` yerine SQL Server kimlik doğrulaması (`-U`) kullanılır. Şifre çalışırken sorulur ve `SQLCMDPASSWORD` ortam değişkeniyle aktarılır; dosyalarda ve komut satırında şifre tutulmaz.
- Dosyalar UTF-8 kaydedilir. Klasik (ODBC) `sqlcmd` kullanılıyorsa Türkçe karakterler için `-f 65001` eklenir.
- `sqlcmd` yoksa `winget install sqlcmd` ile kurulur.
- Her dosya `USE CookingCompetitionDB;` (00 hariç) ve `SET NOCOUNT ON;` ile başlar. Nesneler `CREATE OR ALTER` ile oluşturulur (tablolar hariç).

---

## 17. Onaylanan kararlar

28.11.2026 tarihinde onaylandı:
- Varsayılan `jury_weight` 0.50
- `rank_points` puan dağılımı (bölüm 6.25)
- Rozet listesi (bölüm 6.4)
- Pasif kullanıcılar liderlik tablolarında görünmeye devam eder, `is_active` sütunuyla işaretlenir

İleride eklenebilecek tablolar: `prizes` (ödüller), `recipe_images` (çoklu fotoğraf), `notifications`, `reports` (şikâyet/moderasyon), `allergens` + `ingredient_allergens`.

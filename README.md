# CookingCompetitionDB

CSE5041 (Database Management and Systems) dönem projesi: ev yemekleri yarışma platformu için SQL Server veritabanı.

Kullanıcılar tariflerini paylaşır. Adminler sezonlar içinde temalı yarışmalar açar ve kullanıcılar bu yarışmalara tarifleriyle katılır. Oylama döneminde halk 1–5 arası oy verir, jüri her katılımı kriter bazında 1–10 arası puanlar. Yarışma kesinleşince halk oyu ve jüri puanı ağırlıklı olarak birleştirilir. Dereceye girenler sezon puanı ve rozet kazanır, sezon ve tüm zamanlar liderlik tabloları bu sonuçlardan hesaplanır.

Veritabanında 25 tablo, 8 view, 9 trigger ve 5 stored procedure var. İş kuralları trigger'larla korunuyor, her kuralın kendi hata kodu var. Tasarımın tamamı [DESIGN.md](DESIGN.md) dosyasında.

## Gereksinimler

- SQL Server 2022 veya üstü. Proje SQL Server 2025 Developer, `localhost\EBY2100005689` instance'ı üzerinde geliştirildi.
- Windows kimlik doğrulamasıyla o instance'a bağlanabilen bir hesap ya da SQL Server kullanıcısı (bkz. `-User`).
- `sqlcmd`, klasik ODBC sürümü ya da yeni go-sqlcmd. Yoksa: `winget install sqlcmd`
- Windows PowerShell 5.1 veya PowerShell 7.

## Kurulum

Proje klasöründe şunu çalıştırın:

```powershell
powershell -ExecutionPolicy Bypass -File .\run_all.ps1
```

- `-ExecutionPolicy Bypass` yalnızca bu çalıştırma için geçerlidir; sistemin ayarını değiştirmez. İmzasız script'lere izin vermeyen ortamlarda bu yüzden gerekli.
- Başka bir instance kullanmak için: `.\run_all.ps1 -Server "localhost\INSTANCE_ADI"`
- SQL Server kimlik doğrulaması için (ör. Docker'daki SQL Server): `.\run_all.ps1 -Server "localhost,1433" -User sa`. Şifre çalışırken sorulur; komut satırına ve log'lara yazılmaz.
- **Dikkat:** `00_create_database.sql`, `CookingCompetitionDB` veritabanını düşürüp yeniden oluşturur; içindeki tüm veri silinir.

Script dosyaları sırayla çalıştırır ve her `sqlcmd` çağrısından sonra çıkış kodunu kontrol eder; ilk hatada durur. Sıra şöyle:

1. `sql/00`–`05`: veritabanı, tablolar, indeksler, view'lar, trigger'lar ve prosedürler.
2. Boş veritabanında `tests/` altındaki iki test dosyası. Her birinden sonra temizlik çalışır.
3. `sql/06` ile örnek veri yüklenir, `sql/07` geçmiş yarışmaları kesinleştirir.
4. `sql/08_tests.sql`: örnek verili veritabanında testler. Veri değişmez.
5. `sql/09_demo_queries.sql`: demo sorguları.

Sonda bir özet yazdırılır: geçen ve kalan test sayıları, yarışma durumları ve toplam süre. Temiz bir kurulum yaklaşık 15 saniye sürer. Her dosyanın çıktısı `logs/` klasörüne yazılır.

Tek bir dosyayı elle çalıştırmak için:

```powershell
sqlcmd -S localhost\EBY2100005689 -E -C -b -f 65001 -i sql\09_demo_queries.sql
```

`-f 65001` Türkçe karakterler için klasik sqlcmd'de gerekir.

## Klasör yapısı

```
DESIGN.md                  Tasarım dokümanı: tablolar, kurallar, hata kodları, formüller
run_all.ps1                Temiz kurulum ve doğrulama
sql/
  00_create_database.sql   Veritabanı (Turkish_100_CI_AS)
  01_tables.sql            25 tablo ve tüm kısıtlar
  02_indexes.sql           18 nonclustered indeks
  03_views.sql             8 view (puanlama formülü v_entry_scores içinde)
  04_triggers.sql          9 set-based trigger (iş kuralları, hata kodları 50001–50040)
  05_procedures.sql        5 stored procedure (katılım, oy, jüri puanı, kesinleştirme, pasifleştirme)
  06_seed_data.sql         Örnek veri (2 sezon, 8 yarışma, 30 kullanıcı, 42 tarif)
  07_finalize_seed.sql     Geçmiş 4 yarışmanın kesinleştirilmesi
  08_tests.sql             Örnek veride testler: her hata kodu için negatif test, ROLLBACK'li pozitif testler
  09_demo_queries.sql      Rapor ve sunum için 14 demo sorgusu
tests/
  test_triggers.sql        Boş veritabanında trigger testleri (tek ve çok satırlı)
  test_procedures.sql      Boş veritabanında prosedür ve rozet kuralı testleri
  cleanup_test_data.sql    Test verisini silen temizlik script'i
demo/
  live_demo.sql            Sunum için canlı demo (run_all.ps1 çalıştırmaz)
logs/                      run_all.ps1 çıktıları (git'e eklenmez)
```

## Canlı demo

Örnek veride "Meze ve Salata Günleri" (yarışma 8) yarışmasının oylaması bitti ama yarışma henüz kesinleştirilmedi, yani durumu `closed`. `demo/live_demo.sql` bu yarışmayı sunumda canlı olarak kesinleştirir. SSMS'te adım adım (her `GO` bloğunu seçip F5) ya da tek seferde çalıştırılabilir:

```powershell
sqlcmd -S localhost\EBY2100005689 -E -C -b -f 65001 -i demo\live_demo.sql
```

Adımlar:

1. Yarışma 8'in `closed` durumu ve canlı sıralaması.
2. `EXEC dbo.usp_finalize_competition @competition_id = 8`
3. Resmi sonuçlar ve kazanılan sezon puanları.
4. Bu yarışmada verilen rozetler.
5. Güncel sezon liderlik tablosu.
6. Kullanıcının kendi katılımına oy verme denemesi: 50020 hatasıyla reddedilir.

Demo veriyi kalıcı olarak değiştirir. İkinci kez çalıştırılırsa hiçbir şey yapmadan durur. Tekrar göstermek için veritabanını `run_all.ps1` ile yeniden kurun.

## Notlar

- **Güncel sezonun tarihleri:** Güncel sezon ve yarışmaları, script'in çalıştığı güne göre hesaplanır. Böylece demo ne zaman yapılırsa yapılsın her yarışma durumundan bir örnek bulunur. Örnek veri 14.09.2026'dan önce yüklenirse sabit tarihli "2026 Bahar" sezonuyla çakışır.
- **Türkçe collation:** Tablo, sütun ve değişken adları her yerde küçük harfle yazılmalıdır. `Turkish_100_CI_AS` collation'ında `I`/`ı` ve `İ`/`i` farklı harflerdir; ayrıntı için DESIGN.md bölüm 3.2.

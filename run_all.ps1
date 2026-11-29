# run_all.ps1
# CookingCompetitionDB'yi temiz bir kurulumla baştan sona oluşturur ve doğrular (DESIGN.md bölüm 16).
# Sıra: 00–05 -> boş veritabanında tests/ testleri (her birinden sonra temizlik) -> 06 -> 07 -> 08 -> 09.
# DİKKAT: 00_create_database.sql veritabanını düşürüp yeniden oluşturur; mevcut tüm veri silinir.
# Her sqlcmd çağrısından sonra $LASTEXITCODE kontrol edilir, ilk hatada durulur. Çıktılar logs\ klasörüne yazılır.
#
# Çalıştırma (ExecutionPolicy engeline takılmadan):
#   powershell -ExecutionPolicy Bypass -File .\run_all.ps1
#   powershell -ExecutionPolicy Bypass -File .\run_all.ps1 -Server "localhost\BASKA_INSTANCE"
#   powershell -ExecutionPolicy Bypass -File .\run_all.ps1 -Server "localhost,1433" -User sa   (SQL Server kimlik doğrulaması, ör. Docker)

param(
    [string]$Server = 'localhost\EBY2100005689',
    # Boşsa Windows kimlik doğrulaması (-E). Doluysa SQL Server kimlik doğrulaması: şifre çalışırken sorulur.
    [string]$User = ''
)

$ErrorActionPreference = 'Stop'
$root   = $PSScriptRoot
$logDir = Join-Path $root 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null

# sqlcmd var mı? Klasik (ODBC) sqlcmd ise Türkçe karakterler için -f 65001 eklenir.
$sqlcmd = Get-Command sqlcmd -ErrorAction SilentlyContinue
if (-not $sqlcmd) {
    Write-Host 'sqlcmd bulunamadı. Kurulum: winget install sqlcmd' -ForegroundColor Red
    exit 1
}
$helpText = (& sqlcmd -? 2>&1 | Out-String)
$isClassic = $helpText -match 'Microsoft \(R\) SQL Server Command Line Tool'
$codepageArgs = @()
if ($isClassic) { $codepageArgs = @('-f', '65001') }

# Kimlik doğrulama. Şifre komut satırına ve log'lara yazılmaz: sqlcmd onu SQLCMDPASSWORD ortam değişkeninden okur,
# değişken script bitince (hata durumunda da) silinir.
$authArgs = @('-E')
if ($User) {
    $secure = Read-Host -AsSecureString "$User kullanıcısının şifresi"
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { $env:SQLCMDPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    $authArgs = @('-U', $User)
}

# Çalıştırılacak dosyalar, sırasıyla. Kind: test dosyalarının sonuç biçimi (özet için).
$steps = @(
    @{ File = 'sql\00_create_database.sql';     Kind = '' },
    @{ File = 'sql\01_tables.sql';              Kind = '' },
    @{ File = 'sql\02_indexes.sql';             Kind = '' },
    @{ File = 'sql\03_views.sql';               Kind = '' },
    @{ File = 'sql\04_triggers.sql';            Kind = '' },
    @{ File = 'sql\05_procedures.sql';          Kind = '' },
    @{ File = 'tests\test_triggers.sql';        Kind = 'fixture' },
    @{ File = 'tests\cleanup_test_data.sql';    Kind = '' },
    @{ File = 'tests\test_procedures.sql';      Kind = 'fixture' },
    @{ File = 'tests\cleanup_test_data.sql';    Kind = '' },
    @{ File = 'sql\06_seed_data.sql';           Kind = '' },
    @{ File = 'sql\07_finalize_seed.sql';       Kind = '' },
    @{ File = 'sql\08_tests.sql';               Kind = 'seed' },
    @{ File = 'sql\09_demo_queries.sql';        Kind = '' }
)

# Test çıktısından PASS/FAIL sayılarını okur.
#  fixture: tests\ dosyalarının özet satırları "PASS|79" / "FAIL|2"
#  seed   : 08_tests.sql grup özetleri "grup|pass|fail" (ör. "katılım|8|0")
function Get-TestCounts([string]$logFile, [string]$kind) {
    $pass = 0; $fail = 0
    foreach ($line in (Get-Content -Path $logFile -Encoding UTF8)) {
        if ($kind -eq 'fixture' -and $line -match '^(PASS|FAIL)\|(\d+)$') {
            if ($Matches[1] -eq 'PASS') { $pass += [int]$Matches[2] } else { $fail += [int]$Matches[2] }
        }
        elseif ($kind -eq 'seed' -and $line -match '^[^|]+\|(\d+)\|(\d+)$') {
            $pass += [int]$Matches[1]; $fail += [int]$Matches[2]
        }
    }
    return @{ Pass = $pass; Fail = $fail }
}

$total   = [System.Diagnostics.Stopwatch]::StartNew()
$summary = @()
$i = 0

Write-Host "CookingCompetitionDB kurulumu: $Server" -ForegroundColor Cyan
foreach ($step in $steps) {
    $i++
    $file    = Join-Path $root $step.File
    $logFile = Join-Path $logDir ('{0:D2}_{1}.log' -f $i, [IO.Path]::GetFileNameWithoutExtension($step.File))
    Write-Host ('[{0,2}/{1}] {2,-30} ' -f $i, $steps.Count, $step.File) -NoNewline

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    # -E/-U kimlik doğrulaması, -C sertifikaya güven, -b hatada dur, -W -s '|' test özetlerini ayrıştırmak için.
    & sqlcmd -S $Server @authArgs -C -b @codepageArgs -W -s '|' -i $file -o $logFile
    $exitCode = $LASTEXITCODE
    $sw.Stop()

    if ($exitCode -ne 0) {
        Write-Host ('HATA (çıkış kodu {0})' -f $exitCode) -ForegroundColor Red
        Write-Host "Log: $logFile" -ForegroundColor Red
        if (Test-Path $logFile) { Get-Content -Path $logFile -Encoding UTF8 -Tail 25 | ForEach-Object { Write-Host "  $_" } }
        Write-Host ('Kurulum durduruldu. Geçen süre: {0:N1} sn' -f $total.Elapsed.TotalSeconds) -ForegroundColor Red
        $env:SQLCMDPASSWORD = $null
        exit $exitCode
    }

    $note = ''
    if ($step.Kind) {
        $counts = Get-TestCounts $logFile $step.Kind
        $note = '{0} PASS, {1} FAIL' -f $counts.Pass, $counts.Fail
        $summary += [pscustomobject]@{ Test = $step.File; Pass = $counts.Pass; Fail = $counts.Fail }
    }
    Write-Host ('OK  {0,6:N1} sn  {1}' -f $sw.Elapsed.TotalSeconds, $note) -ForegroundColor Green
}
$total.Stop()

# Özet: test sayıları, yarışma durumları, toplam süre.
Write-Host ''
Write-Host '=== Özet ===' -ForegroundColor Cyan
$summary | Format-Table -AutoSize | Out-String | Write-Host
$totalPass = ($summary | Measure-Object -Property Pass -Sum).Sum
$totalFail = ($summary | Measure-Object -Property Fail -Sum).Sum
Write-Host ('Toplam test: {0} PASS, {1} FAIL' -f $totalPass, $totalFail)

$statusLog = Join-Path $logDir 'status.log'
& sqlcmd -S $Server @authArgs -C -b @codepageArgs -W -s '|' -h -1 -d CookingCompetitionDB `
    -Q "SET NOCOUNT ON; SELECT CONCAT(status, N': ', COUNT(*)) FROM dbo.v_competition_status GROUP BY status ORDER BY MIN(competition_id);" `
    -o $statusLog
if ($LASTEXITCODE -eq 0) {
    $statuses = (Get-Content -Path $statusLog -Encoding UTF8 | Where-Object { $_.Trim() }) -join ', '
    Write-Host "Yarışma durumları: $statuses"
}
Write-Host ('Toplam süre: {0:N1} sn' -f $total.Elapsed.TotalSeconds)
Write-Host "Ayrıntılı çıktılar: $logDir"
$env:SQLCMDPASSWORD = $null

if ($totalFail -gt 0) { exit 1 }
exit 0

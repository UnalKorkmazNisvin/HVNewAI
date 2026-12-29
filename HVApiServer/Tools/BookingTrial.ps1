<#
  Otel teyidi denemesinin anahtarları: 'BookingEntryOpen' ve 'BookingConfirmationMail'.

  .\BookingTrial.ps1            yalnızca denetler, hiçbir şeyi değiştirmez
  .\BookingTrial.ps1 -Open      bütün denetimler geçerse iki anahtarı birlikte açar
  .\BookingTrial.ps1 -Close     iki anahtarı birlikte kapatır (denetimsiz; her zaman çalışır)

  Denetimler: çalışan servis deneme modunda ve şablonları tam mı (açılış log'u), bu veritabanına başka bilgisayardan
  bağlı servis var mı, deneme otelinin rezervasyon maili dolu mu, bekleyen teyit isteği ya da süresi geçmiş opsiyon
  var mı. Mail ayarını servis yalnızca açılışta okur; bu yüzden ayar dosyasına değil log'a bakılır.
  Yönetici PowerShell gerekir (log klasörü yalnızca yöneticiye açık); -Close için gerekmez.

  Deneme veritabanının KOPYASINDA yapılır. Giriş bütün oteller, kullanıcılar ve API anahtarları için açılır; denemenin
  yazdığı teyit istekleri kalıcıdır ve [booking].[ImportConfirmations]'ı durdurur, kur görevi bekleyen tutarları
  doldurur, eski sistemden aktarımlar çalışmaz. -Close bunların hiçbirini geri almaz. HAPPYCORES'in kendisinde ancak
  sonradan yedekten dönülecekse ve -Live verilirse açılır.
#>
[CmdletBinding(DefaultParameterSetName = 'Check')]
param(
  [Parameter(ParameterSetName = 'Open', Mandatory)][switch]$Open,
  [Parameter(ParameterSetName = 'Close', Mandatory)][switch]$Close,
  [string]$Server = 'NISWIN52\MSSQLSERVER01',
  [string]$Database = 'HAPPYCORES_DENEME',
  [switch]$Live,
  [int]$HotelID = 30678,
  [string]$LogFolder = 'C:\ProgramData\HappyVerse\ApiServer\Logs'
)
$ErrorActionPreference = 'Stop'

function Invoke-TrialSql([string]$Sql) {
  sqlcmd -S $Server -d $Database -E -C -b -I -W -l 15 -t 60 -Q $Sql | Out-Host
  if ($LASTEXITCODE -ne 0) { throw 'DURDU: SQL hata verdi; ileti yukarıda. Hata bağlantı kopması değilse anahtarlar değişmedi.' }
}

$ShowKeys = @'
SELECT P.[Code], P.[IntValue] FROM [system].[SystemParameters] AS P
WHERE P.[Code] IN ('BookingEntryOpen', 'BookingConfirmationMail') ORDER BY P.[Code];
'@

function Get-KeyUpdate([int]$Value) {
  @"
UPDATE [system].[SystemParameters]
SET    [IntValue] = $Value, [UpdatedTerminal] = LEFT(HOST_NAME(), 60), [UpdatedAt] = SYSUTCDATETIME()
WHERE  [Code] IN ('BookingEntryOpen', 'BookingConfirmationMail');
IF @@ROWCOUNT <> 2 THROW 50422, N'Two switches were expected; nothing is changed.', 1;
"@
}

if ($Close) {
  Invoke-TrialSql "SET NOCOUNT ON; SET XACT_ABORT ON; BEGIN TRANSACTION; $(Get-KeyUpdate 0) COMMIT; $ShowKeys"
  Write-Host 'TAMAM: rezervasyon girişi ve teyit maili kapalı.' -ForegroundColor Green
  return
}

if ($Open -and $Database -eq 'HAPPYCORES' -and -not $Live) {
  throw 'DURDU: canlı veritabanı. Kopyada denenmeli; sonradan yedekten dönülecekse -Live eklenir.'
}

# 1. Çalışan servis, kendi açılış log'unda deneme modunu yazmış olmalı.
$Service = @(Get-Process HVApiService -ErrorAction SilentlyContinue)
if ($Service.Count -ne 1) { throw "DURDU: bir HVApiService bekleniyordu, $($Service.Count) tane çalışıyor." }
$Started = $(try { $Service[0].StartTime } catch { $null })   # yönetici değilse okunamaz
if (-not $Started) { throw 'DURDU: PowerShell yönetici olarak açılmalı.' }
$Lines = @(Get-ChildItem (Join-Path $LogFolder 'HVApiService-*.log') |
  Where-Object LastWriteTime -ge $Started.AddSeconds(-2) | Sort-Object Name | Get-Content -Encoding utf8 |
  Where-Object { $_ -match '^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d)' -and
    [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd HH:mm:ss', [cultureinfo]::InvariantCulture) -ge $Started.AddSeconds(-2) })
if (-not ($Lines -match 'Server started: ')) { throw 'DURDU: servisin açılış kaydı log''da bulunamadı. Log düzeyi INFO olmalı; servis yeniden başlatılmalı.' }
if (($Lines -match 'mailToHotels\)') -or -not ($Lines -match 'Hotel mails are in test mode')) {
  throw 'DURDU: servis deneme modunda değil. Test address doldurulup servis yeniden başlatılmalı.'
}
if ($Lines -match 'mail key is set but a template is empty') {
  throw 'DURDU: Hotel mail ayarında iki Template ID de dolu olmalı; sonra servis yeniden başlatılmalı.'
}
# Denetlenen servis, anahtarı açılacak veritabanını kullanmalı.
$Ready = $Lines -match 'Database ready: ' | Select-Object -Last 1
if (-not $Ready -or -not $Ready.EndsWith("Database ready: $Server / $Database", 'OrdinalIgnoreCase')) {
  throw "DURDU: servis '$Server / $Database' veritabanına bağlı görünmüyor. Log: $Ready"
}
# Mail anahtarı boşken servis uyarı yazmaz; ayar dosyasında yalnızca dolu mu diye bakılır, değeri yazılmaz.
$SettingsFile = $Lines -match 'Settings file: ' | Select-Object -Last 1
if (-not $SettingsFile) { throw 'DURDU: ayar dosyasının yolu log''da bulunamadı.' }
$Settings = Get-Content -LiteralPath ($SettingsFile -replace '^.*Settings file: ', '') -Raw -Encoding utf8 | ConvertFrom-Json
if (-not $Settings.mailApiKey) { throw 'DURDU: Hotel mail ayarında API key boş.' }
Write-Host "Servis deneme modunda (açılış: $Started)."

# 2. Veritabanı denetimleri; -Open ise anahtarlar aynı transaction'da açılır.
$Checks = @"
SET NOCOUNT ON; SET XACT_ABORT ON;
DECLARE @Message nvarchar(400), @Count int;
IF HAS_PERMS_BY_NAME(NULL, NULL, 'VIEW SERVER STATE') = 0
    THROW 50422, N'VIEW SERVER STATE is needed to see the other servers of this database.', 1;
IF EXISTS (SELECT 1 FROM sys.dm_exec_sessions AS S
           WHERE S.[database_id] = DB_ID() AND S.[program_name] = N'HappyVerse API Server' AND S.[host_name] <> HOST_NAME())
    THROW 50422, N'HVApiService of another computer uses this database; its mail settings are unknown.', 1;
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM [booking].[HotelMailAddresses]($HotelID) AS A WHERE A.[Recipients] <> N'')
    THROW 50422, N'The reservation e-mail of the trial hotel is empty or not valid.', 1;
SET @Count = (SELECT COUNT(*) FROM [booking].[RoomConfirmations] AS C 
              WHERE C.[IsCurrent] = 1 AND C.[Status] = 0 AND C.[HotelID] <> $HotelID);
IF @Count > 0
BEGIN
    SET @Message = CONCAT(@Count, N' request(s) of other hotels are already waiting; they would be mailed.');
    THROW 50422, @Message, 1;
END;
SET @Count = (SELECT COUNT(*) FROM [booking].[Bookings] AS B
              WHERE B.[Status] = 5 AND B.[Active] = 1 AND B.[OptionUntil] <= SYSUTCDATETIME());
IF @Count > 0
BEGIN
    SET @Message = CONCAT(@Count, N' expired option(s) would be cancelled when the entry opens.');
    THROW 50422, @Message, 1;
END;
"@

if ($Open) {
  Invoke-TrialSql "$Checks $(Get-KeyUpdate 1) COMMIT; $ShowKeys"
  Write-Host 'TAMAM: giriş ve teyit maili açık; mailler yalnızca deneme adresine gider.' -ForegroundColor Green
} else {
  Invoke-TrialSql "$Checks COMMIT; $ShowKeys"
  Write-Host 'TAMAM: denetimler geçti, hiçbir şey değişmedi. Açmak için -Open.' -ForegroundColor Green
}

<#
.SYNOPSIS
  HappyVerse SQL script'lerini sırayla ve bir kez uygular; [system].[SchemaVersions] günlüğüne yazar.

.DESCRIPTION
  1. 070_system_schema_versions.sql her çalıştırmada uygulanır (günlük tablosu ve yazma yordamı; tekrar
     çalıştırılabilir).
  2. Sql\NNN_*.sql dosyaları numara sırasıyla okunur. Günlükte olmayanlar önce listelenir ve sorulur; "yes"
     yazılırsa çalıştırılır ve günlüğe yazılır (sormadan çalıştırmak için -Yes). Günlükte olup içeriği değişmiş
     olan için uyarı verilir ve ATLANIR (yeniden çalıştırmak için -Reapply).
     -Reapply ya da -Accept verildiğinde yalnızca adı verilen script'ler işlenir; günlükte olmayan diğerleri
     çalıştırılmaz, listelenir.
  3. Sql\R*.sql dosyaları (tek tanımlı nesneler: EntityFormID, dashboard sayıları ...) her seferinde, en sonda
     çalıştırılır.
  Plan veritabanına dokunmadan önce yazılır. Bir script hata verirse durur; sonraki script'ler çalışmaz. Windows kimlik doğrulaması kullanılır (sqlcmd -E).

.PARAMETER Baseline
  Mevcut veritabanında ilk kullanım içindir: numaralı script'ler ÇALIŞTIRILMADAN uygulanmış (Kind = B) olarak
  günlüğe yazılır. R script'leri yine çalışır. -Accept ile birlikte verilebilir, -Reapply ile verilemez. Önce her
  script'in veritabanında gerçekten uygulanmış olduğu denetlenmelidir.

.PARAMETER Reapply
  Adı verilen script'leri çalıştırır ve günlüğe yazar (yordam değişikliği script'in kendisinde yapıldığında).
  Günlükte olmayan bir script de adıyla verilebilir. Birden çok ad virgülle ayrılır; powershell -File ile tek metin
  olarak gelen liste de bölünür. Dosyası olmayan bir ad verilirse hiçbir şey yapılmadan durulur.

.PARAMETER Accept
  Değişmiş ama yeniden ÇALIŞTIRILMAMASI gereken script'lerin yeni checksum'ını çalıştırmadan günlüğe yazar
  (Kind = B). Örnek: tanımı sonraki bir script'e taşınan yordamın eski script'ten çıkarılması. Günlükte olmayan
  script verilemez (onun için -Baseline).

.PARAMETER Yes
  Günlükte olmayan script'leri sormadan çalıştırır (gözetimsiz kurulum).

.PARAMETER WhatIf
  Yalnızca planı yazar; veritabanında hiçbir şey değişmez.

.EXAMPLE
  .\RunSql.ps1 -Server NISWIN52\MSSQLSERVER01 -Baseline     # ilk kez, mevcut HAPPYCORES üzerinde
  .\RunSql.ps1 -Server NISWIN52\MSSQLSERVER01 -WhatIf       # neyin çalışacağını gösterir
  .\RunSql.ps1 -Server NISWIN52\MSSQLSERVER01               # yeni script'leri sorarak uygular
  .\RunSql.ps1 -Server NISWIN52\MSSQLSERVER01 -Reapply 027_a.sql -Accept 073_b.sql
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Server,
    [string]$Database = 'HAPPYCORES',
    [switch]$Baseline,
    [string[]]$Reapply = @(),
    [string[]]$Accept = @(),
    [switch]$Yes,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
$SqlFolder   = Join-Path (Split-Path -Parent $PSScriptRoot) 'Sql'
$JournalFile = '070_system_schema_versions.sql'

function Split-NameList([string[]]$Names) {
    # powershell -File 'a.sql,b.sql' değerini tek metin olarak verir; dizi de tek metin de aynı listeye çevrilir.
    return @($Names | ForEach-Object { "$_".Split(',') } | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
}

function Get-FileSha256([string]$Path) {
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToUpperInvariant()
}

function Invoke-SqlFile([string]$Path) {
    # -b: hata olursa sıfırdan farklı çıkış kodu; -I: QUOTED_IDENTIFIER ON; -f 65001: UTF-8
    & sqlcmd -S $Server -d $Database -E -b -I -f 65001 -i $Path
    if ($LASTEXITCODE -ne 0) {
        throw "Script failed: $(Split-Path -Leaf $Path) (sqlcmd exit code $LASTEXITCODE)"
    }
}

function Invoke-SqlQuery([string]$Query) {
    $LOutput = & sqlcmd -S $Server -d $Database -E -b -I -f 65001 -h -1 -W -Q "SET NOCOUNT ON; $Query"
    if ($LASTEXITCODE -ne 0) {
        throw "Query failed (sqlcmd exit code $LASTEXITCODE): $Query"
    }
    return $LOutput
}

function Save-Version([string]$Name, [string]$Checksum, [string]$Kind, [int]$DurationMs) {
    # Dosya adları depodaki adlardır; yine de tek tırnak kaçırılır.
    $LName = $Name.Replace("'", "''")
    $LQuery = "EXECUTE [system].[SaveSchemaVersion] @ScriptName = N'{0}', @Checksum = '{1}', @Kind = '{2}', @DurationMs = {3};" -f $LName, $Checksum, $Kind, $DurationMs
    Invoke-SqlQuery $LQuery | Out-Null
}

$LNumbered  = @(Get-ChildItem -LiteralPath $SqlFolder -Filter '*.sql' |
    Where-Object { $_.Name -match '^\d{3}_' } | Sort-Object Name)
$LRepeating = @(Get-ChildItem -LiteralPath $SqlFolder -Filter 'R*.sql' |
    Where-Object { $_.Name -match '^R\d{3}_' } | Sort-Object Name)

# 1. Parametreler: veritabanına bağlanmadan denetlenir.
$Reapply = @(Split-NameList $Reapply)
$Accept  = @(Split-NameList $Accept)
$LNames  = @($LNumbered | ForEach-Object { $_.Name })
$LUnknown = @(($Reapply + $Accept) | Where-Object { $LNames -notcontains $_ })
if ($LUnknown.Count -gt 0) {
    throw ("No numbered script with this name in ${SqlFolder}: " + ($LUnknown -join ', '))
}
$LBoth = @($Accept | Where-Object { $Reapply -contains $_ })
if ($LBoth.Count -gt 0) {
    throw ("Given to both -Reapply and -Accept: " + ($LBoth -join ', '))
}
if ($Baseline -and ($Reapply.Count -gt 0)) {
    throw '-Baseline and -Reapply cannot be used together: run -Reapply first, then -Baseline.'
}
if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) {
    throw 'sqlcmd was not found. Install SQL Server Command Line Utilities.'
}

Write-Host "Server: $Server  Database: $Database  Folder: $SqlFolder"

# 2. Günlükteki kayıtlar. Tablo yoksa günlük boştur; bağlantı ya da yetki hatası -WhatIf'te de durdurur.
$LApplied = @{}
$LExists = "$(Invoke-SqlQuery "SELECT IIF(OBJECT_ID(N'[system].[SchemaVersions]', N'U') IS NULL, 0, 1);")".Trim()
if ($LExists -eq '1') {
    foreach ($LLine in (Invoke-SqlQuery 'SELECT [ScriptName] + ''|'' + [Checksum] FROM [system].[SchemaVersions];')) {
        $LParts = "$LLine".Trim().Split('|')
        if ($LParts.Count -eq 2) {
            $LApplied[$LParts[0]] = $LParts[1].Trim()
        }
    }
}

# 3. Plan: her script için ne yapılacağı. Burada hiçbir şey değişmez.
$LOnlyNamed = ($Reapply.Count -gt 0) -or ($Accept.Count -gt 0)
$LPlan      = @()
$LPending   = @()
$LChanged   = @()
$LSkipped   = 0
foreach ($LFile in $LNumbered) {
    $LHash   = Get-FileSha256 $LFile.FullName
    $LKnown  = $LApplied.ContainsKey($LFile.Name)
    $LAction = ''
    if ($Reapply -contains $LFile.Name) {
        $LAction = 'run'
    }
    elseif ($LKnown -and ($LApplied[$LFile.Name] -eq $LHash)) {
        $LSkipped++
    }
    elseif ($LKnown -and ($Accept -contains $LFile.Name)) {
        # Değişmiş, yeniden çalıştırılmayacak: yalnızca yeni checksum yazılır.
        $LAction = 'accept'
    }
    elseif ($LKnown) {
        # Uygulandıktan sonra değişmiş: sessizce yeniden çalıştırılmaz.
        $LChanged += $LFile.Name
    }
    elseif ($Baseline) {
        $LAction = 'baseline'
    }
    elseif ($Accept -contains $LFile.Name) {
        throw "$($LFile.Name) is not in the journal; -Accept is only for applied scripts. Use -Baseline or -Reapply."
    }
    else {
        $LPending += $LFile.Name
        if (-not $LOnlyNamed) {
            $LAction = 'run'
        }
    }
    if ($LAction -ne '') {
        $LPlan += [pscustomobject]@{ File = $LFile; Hash = $LHash; Action = $LAction }
    }
}

foreach ($LItem in $LPlan) {
    Write-Host "[would $($LItem.Action)] $($LItem.File.Name)"
}
foreach ($LFile in $LRepeating) {
    Write-Host "[would run] $($LFile.Name) (repeatable)"
}
if ($LChanged.Count -gt 0) {
    Write-Warning ("Changed after they were applied (not run; use -Reapply <name> or -Accept <name>): " +
        ($LChanged -join ', '))
}
if ($LOnlyNamed -and ($LPending.Count -gt 0)) {
    Write-Warning ("Not in the journal (not run; use -Reapply <name>, or -Baseline if already applied): " +
        ($LPending -join ', '))
}
if ($WhatIf) {
    Write-Host 'WhatIf: nothing was changed.'
    return
}

# 4. Günlükte olmayan script'ler ancak onayla çalışır. Girdi alınamazsa Read-Host hata verir ya da boş döner; ikisi
#    de durdurur.
if (($LPending.Count -gt 0) -and -not $LOnlyNamed -and -not $Yes) {
    $LAnswer = Read-Host "$($LPending.Count) script(s) are not in the journal and will be RUN on $Server / $Database. Type yes to continue"
    if ("$LAnswer".Trim() -ne 'yes') {
        throw 'Cancelled; nothing was changed.'
    }
}

# 5. Uygulama
Invoke-SqlFile (Join-Path $SqlFolder $JournalFile)
$LRun = 0
foreach ($LItem in $LPlan) {
    $LName = $LItem.File.Name
    if ($LItem.Action -eq 'run') {
        Write-Host "[run]       $LName"
        $LWatch = [System.Diagnostics.Stopwatch]::StartNew()
        Invoke-SqlFile $LItem.File.FullName
        Save-Version $LName $LItem.Hash 'V' ([int]$LWatch.ElapsedMilliseconds)
        $LRun++
    }
    else {
        Save-Version $LName $LItem.Hash 'B' 0
        Write-Host ("[{0}] {1}" -f $LItem.Action, $LName)
    }
}
foreach ($LFile in $LRepeating) {
    Write-Host "[run]       $($LFile.Name) (repeatable)"
    $LWatch = [System.Diagnostics.Stopwatch]::StartNew()
    Invoke-SqlFile $LFile.FullName
    Save-Version $LFile.Name (Get-FileSha256 $LFile.FullName) 'R' ([int]$LWatch.ElapsedMilliseconds)
}

Write-Host ("Done. Run: {0}, already applied: {1}, repeatable: {2}" -f $LRun, $LSkipped, $LRepeating.Count)

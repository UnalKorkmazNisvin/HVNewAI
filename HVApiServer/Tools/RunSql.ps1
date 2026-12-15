<#
.SYNOPSIS
  HappyVerse SQL script'lerini sırayla ve bir kez uygular; [system].[SchemaVersions] günlüğüne yazar.

.DESCRIPTION
  1. 070_system_schema_versions.sql her çalıştırmada uygulanır (günlük tablosu ve yazma yordamı; tekrar
     çalıştırılabilir).
  2. Sql\NNN_*.sql dosyaları numara sırasıyla okunur. Günlükte olmayan çalıştırılır ve yazılır; günlükte olup
     içeriği değişmiş olan için uyarı verilir ve ATLANIR (yeniden çalıştırmak için -Reapply).
  3. Sql\R*.sql dosyaları (tek tanımlı nesneler: EntityFormID, dashboard sayıları ...) her seferinde, en sonda
     çalıştırılır.
  Bir script hata verirse durur; sonraki script'ler çalışmaz. Windows kimlik doğrulaması kullanılır (sqlcmd -E).

.PARAMETER Baseline
  Mevcut veritabanında ilk kullanım içindir: numaralı script'ler ÇALIŞTIRILMADAN uygulanmış (Kind = B) olarak
  günlüğe yazılır. R script'leri yine çalışır.

.PARAMETER Reapply
  Günlükte olan script'leri yeniden çalıştırır (yordam değişikliği script'in kendisinde yapıldığında).

.PARAMETER Accept
  Değişmiş ama yeniden ÇALIŞTIRILMAMASI gereken script'lerin yeni checksum'ını çalıştırmadan günlüğe yazar
  (Kind = B). Örnek: tanımı sonraki bir script'e taşınan yordamın eski script'ten çıkarılması.

.EXAMPLE
  .\RunSql.ps1 -Server NISWIN52\MSSQLSERVER01 -Baseline     # ilk kez, mevcut HAPPYCORES üzerinde
  .\RunSql.ps1 -Server NISWIN52\MSSQLSERVER01 -WhatIf       # neyin çalışacağını gösterir
  .\RunSql.ps1 -Server NISWIN52\MSSQLSERVER01               # yeni script'leri uygular
  .\RunSql.ps1 -Server NISWIN52\MSSQLSERVER01 -Reapply 027_a.sql -Accept 073_b.sql
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Server,
    [string]$Database = 'HAPPYCORES',
    [switch]$Baseline,
    [string[]]$Reapply = @(),
    [string[]]$Accept = @(),
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
foreach ($LName in $Accept) {
    if ($Reapply -contains $LName) {
        throw "$LName is given to both -Reapply and -Accept."
    }
}
$SqlFolder   = Join-Path (Split-Path -Parent $PSScriptRoot) 'Sql'
$JournalFile = '070_system_schema_versions.sql'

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

if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) {
    throw 'sqlcmd was not found. Install SQL Server Command Line Utilities.'
}

Write-Host "Server: $Server  Database: $Database  Folder: $SqlFolder"

# 1. Günlük tablosu
if (-not $WhatIf) {
    Invoke-SqlFile (Join-Path $SqlFolder $JournalFile)
}

# 2. Günlükteki kayıtlar (-WhatIf'te tablo henüz yoksa günlük boş sayılır)
$LApplied = @{}
$LLines = @()
try {
    $LLines = Invoke-SqlQuery 'SELECT [ScriptName] + ''|'' + [Checksum] FROM [system].[SchemaVersions];'
}
catch {
    if (-not $WhatIf) {
        throw
    }
}
foreach ($LLine in $LLines) {
    $LParts = "$LLine".Trim().Split('|')
    if ($LParts.Count -eq 2) {
        $LApplied[$LParts[0]] = $LParts[1].Trim()
    }
}

$LNumbered  = Get-ChildItem -LiteralPath $SqlFolder -Filter '*.sql' |
    Where-Object { $_.Name -match '^\d{3}_' } | Sort-Object Name
$LRepeating = Get-ChildItem -LiteralPath $SqlFolder -Filter 'R*.sql' |
    Where-Object { $_.Name -match '^R\d{3}_' } | Sort-Object Name

$LRun = 0
$LSkipped = 0
$LChanged = @()

foreach ($LFile in $LNumbered) {
    $LHash = Get-FileSha256 $LFile.FullName
    $LKnown = $LApplied.ContainsKey($LFile.Name)
    if ($LKnown -and ($LApplied[$LFile.Name] -eq $LHash) -and ($Reapply -notcontains $LFile.Name)) {
        $LSkipped++
        continue
    }
    if ($LKnown -and ($Accept -contains $LFile.Name)) {
        # Değişmiş, yeniden çalıştırılmayacak: yalnızca yeni checksum yazılır.
        if ($WhatIf) {
            Write-Host "[would accept] $($LFile.Name)"
            continue
        }
        Save-Version $LFile.Name $LHash 'B' 0
        Write-Host "[accepted]  $($LFile.Name)"
        continue
    }
    if ($LKnown -and ($Reapply -notcontains $LFile.Name)) {
        # Uygulandıktan sonra değişmiş: sessizce yeniden çalıştırılmaz.
        $LChanged += $LFile.Name
        continue
    }
    if ($WhatIf) {
        Write-Host "[would run] $($LFile.Name)"
        continue
    }
    if ($Baseline -and -not $LKnown) {
        Save-Version $LFile.Name $LHash 'B' 0
        Write-Host "[baseline]  $($LFile.Name)"
        continue
    }
    Write-Host "[run]       $($LFile.Name)"
    $LWatch = [System.Diagnostics.Stopwatch]::StartNew()
    Invoke-SqlFile $LFile.FullName
    Save-Version $LFile.Name $LHash 'V' ([int]$LWatch.ElapsedMilliseconds)
    $LRun++
}

foreach ($LFile in $LRepeating) {
    if ($WhatIf) {
        Write-Host "[would run] $($LFile.Name) (repeatable)"
        continue
    }
    Write-Host "[run]       $($LFile.Name) (repeatable)"
    $LWatch = [System.Diagnostics.Stopwatch]::StartNew()
    Invoke-SqlFile $LFile.FullName
    Save-Version $LFile.Name (Get-FileSha256 $LFile.FullName) 'R' ([int]$LWatch.ElapsedMilliseconds)
}

Write-Host ("Done. Run: {0}, already applied: {1}, repeatable: {2}" -f $LRun, $LSkipped, $LRepeating.Count)
if ($LChanged.Count -gt 0) {
    Write-Warning ("Changed after they were applied (not run; use -Reapply <name> or -Accept <name>): " +
        ($LChanged -join ', '))
}

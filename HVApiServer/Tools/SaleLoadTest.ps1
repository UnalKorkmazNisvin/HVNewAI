<#
.SYNOPSIS
  Satış sorgusunun (POST sales/search) yük testi: saniyedeki sorgu sayısını ve yanıt sürelerini ölçer.

.DESCRIPTION
  1. HappyVerse kullanıcısıyla giriş yapar (parola ekranda sorulur; dosyaya ve ekrana yazılmaz).
  2. sales/status ile belleğin yüklenmesini bekler (en çok 10 dakika).
  3. Operatörler ve birkaç tarih için bütün otelleri bir kez arar; satılabilen otelleri test verisi yapar.
  4. SqlServer verilirse CompareCount aramayı [contract].[GetStayOffers] ile karşılaştırır (Windows kimliğiyle).
  5. Her iş parçacığı sayısı için Seconds saniye boyunca rastgele arama gönderir ve sonucu yazar.
  Yalnızca okur; veritabanına kayıt yazmaz (giriş kaydı dışında).

  Kullanıcı başına istek sınırı (rateLimitPerMinute) test boyunca 0 yapılmalıdır; yoksa istekler 429 alır.
  İstemci servisle aynı makinede çalışırsa işlemciyi paylaşır; gerçek kapasite ölçülenden yüksektir.

.EXAMPLE
  .\SaleLoadTest.ps1 -BaseUrl https://localhost:2001/hv/
#>
param
(
    [Parameter(Mandatory = $true)] [string] $BaseUrl,
    [int[]] $OperatorIDs = @(1112, 1098, 1138, 1141, 1065, 1164, 1105, 1160),
    # Bir aramadaki otel sayısı; 0: bütün oteller
    [int[]] $HotelsPerSearch = @(1, 50, 0),
    [int[]] $Threads = @(1, 8, 32),
    [int] $Seconds = 6,
    [string] $SqlServer,
    [string] $Database = 'HAPPYCORES',
    [int] $CompareCount = 150,
    [string] $OutFile
)

$ErrorActionPreference = 'Stop'
if (-not $BaseUrl.EndsWith('/')) { $BaseUrl += '/' }

$source = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Threading;

public class SaleLoadResult
{
    public long Requests;
    public long Errors;
    public string FirstError;
    public double PerSecond;
    public double Average;
    public double P50;
    public double P95;
    public double P99;
    public double Max;
    public double KiloBytes;
}

public static class SaleLoad
{
    // Gövdeler sırayla gönderilir; ilk saniye (bağlantıların açılması) ölçüme girmez.
    public static SaleLoadResult Run(string url, string token, string[] bodies, int threads, int seconds)
    {
        ServicePointManager.DefaultConnectionLimit = 1000;
        ServicePointManager.Expect100Continue = false;
        ServicePointManager.UseNagleAlgorithm = false;
        var times = new List<double>[threads];
        var errors = new long[threads];
        var bytes = new long[threads];
        string firstError = null;
        var workers = new Thread[threads];
        var clock = Stopwatch.StartNew();
        double from = 1.0;
        double to = 1.0 + seconds;
        using (var client = new HttpClient())
        {
            client.Timeout = TimeSpan.FromSeconds(60);
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
            client.DefaultRequestHeaders.ExpectContinue = false;
            for (int i = 0; i < threads; i++)
            {
                int me = i;
                times[me] = new List<double>(100000);
                workers[me] = new Thread(delegate()
                {
                    int next = me * 7919;
                    while (clock.Elapsed.TotalSeconds < to)
                    {
                        double start = clock.Elapsed.TotalMilliseconds;
                        string error = null;
                        long size = 0;
                        try
                        {
                            var content = new StringContent(bodies[(next++ & int.MaxValue) % bodies.Length],
                                Encoding.UTF8, "application/json");
                            using (var response = client.PostAsync(url, content).GetAwaiter().GetResult())
                            {
                                byte[] data = response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult();
                                size = data.Length;
                                if (!response.IsSuccessStatusCode)
                                    error = (int)response.StatusCode + " " + Encoding.UTF8.GetString(data);
                            }
                        }
                        catch (Exception e)
                        {
                            error = e.GetBaseException().Message;
                        }
                        double end = clock.Elapsed.TotalMilliseconds;
                        if (start >= from * 1000 && end <= to * 1000)
                        {
                            if (error == null)
                            {
                                times[me].Add(end - start);
                                bytes[me] += size;
                            }
                            else
                            {
                                errors[me]++;
                                Interlocked.CompareExchange(ref firstError, error, null);
                            }
                        }
                    }
                });
                workers[me].Start();
            }
            foreach (var worker in workers)
                worker.Join();
        }

        var all = new List<double>();
        var result = new SaleLoadResult();
        long total = 0;
        double sum = 0;
        for (int i = 0; i < threads; i++)
        {
            all.AddRange(times[i]);
            result.Errors += errors[i];
            total += bytes[i];
        }
        all.Sort();
        foreach (double time in all)
            sum += time;
        result.Requests = all.Count;
        result.FirstError = firstError;
        result.PerSecond = all.Count / (double)seconds;
        if (all.Count > 0)
        {
            result.Average = sum / all.Count;
            result.P50 = all[(int)((all.Count - 1) * 0.50)];
            result.P95 = all[(int)((all.Count - 1) * 0.95)];
            result.P99 = all[(int)((all.Count - 1) * 0.99)];
            result.Max = all[all.Count - 1];
            result.KiloBytes = total / 1024.0 / all.Count;
        }
        return result;
    }
}
'@

if ($PSVersionTable.PSVersion.Major -ge 6) { Add-Type -TypeDefinition $source }
else
{
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor `
        [Net.SecurityProtocolType]::Tls12
    Add-Type -AssemblyName System.Net.Http
    Add-Type -TypeDefinition $source -ReferencedAssemblies 'System.Net.Http'
}

$credential = Get-Credential -Message 'HappyVerse user (Contracts form, read grant)'
$login = @{ UserName = $credential.UserName; Password = $credential.GetNetworkCredential().Password
    ClientType = 1; DeviceName = 'SaleLoadTest' } | ConvertTo-Json
$session = Invoke-RestMethod -Method Post -Uri ($BaseUrl + 'auth/login') -ContentType 'application/json' `
    -Body ([Text.Encoding]::UTF8.GetBytes($login))
$token = $session.AccessToken
$headers = @{ Authorization = 'Bearer ' + $token }

$status = Invoke-RestMethod -Uri ($BaseUrl + 'sales/status') -Headers $headers
if (-not $status.IsEnabled)
{
    throw 'The sale memory is disabled; set saleMemoryEnabled to true and restart the service.'
}
$waitUntil = (Get-Date).AddMinutes(10)
while (-not $status.IsReady)
{
    if ((Get-Date) -gt $waitUntil) { throw 'The sale memory was not loaded in 10 minutes; see the log of the service.' }
    Write-Host 'Waiting for the sale memory...'
    Start-Sleep -Seconds 5
    $status = Invoke-RestMethod -Uri ($BaseUrl + 'sales/status') -Headers $headers
}

$url = $BaseUrl + 'sales/search'
$lines = New-Object 'Collections.Generic.List[string]'
$lines.Add("Hotels in memory: $($status.Hotels), contracts: $($status.Contracts)")
$guests = @(
    @{ Adult = 2; ChildAges = @() }, @{ Adult = 2; ChildAges = @(7) }, @{ Adult = 1; ChildAges = @() },
    @{ Adult = 2; ChildAges = @(4, 9) }, @{ Adult = 3; ChildAges = @() })

# Test verisi: operatör ve tarih başına satılabilen oteller
# İki kontrata yayılan konaklamalar çoğunlukla 31 Mart ve 31 Ekim'dedir.
$today = (Get-Date).Date
$dates = @(30, 120, 180, 210 | ForEach-Object { $today.AddDays($_) })
$dates += @(3, 10 | ForEach-Object { $date = Get-Date -Year $today.Year -Month $_ -Day 28
        if ($date.Date -le $today) { $date.Date.AddYears(1) } else { $date.Date } })
$samples = New-Object 'Collections.Generic.List[object]'
foreach ($operatorID in $OperatorIDs)
{
    foreach ($date in $dates)
    {
        $arrival = $date.ToString('yyyy-MM-dd')
        $body = @{ OperatorID = $operatorID; ArrivalDate = $arrival; Nights = 7; Adult = 2 } | ConvertTo-Json -Compress
        $found = Invoke-RestMethod -Method Post -Uri $url -Headers $headers -ContentType 'application/json' -Body $body
        $hotels = @($found.items | ForEach-Object { $_.HotelID } | Sort-Object -Unique)
        if ($hotels.Count -gt 0)
        {
            $samples.Add(@{ OperatorID = $operatorID; ArrivalDate = $arrival; Hotels = $hotels })
        }
    }
}
if ($samples.Count -eq 0) { throw 'No sellable hotel was found for these operators.' }
$lines.Add("Samples: $($samples.Count) operator/date pairs, " +
    "$(($samples | ForEach-Object { $_.Hotels.Count } | Measure-Object -Sum).Sum) sellable hotels in total")

$random = New-Object Random 42

# Teklifin karşılaştırılan metni; boş numara 0'dır.
function Get-OfferText($offer)
{
    $ids = foreach ($name in 'ContractID', 'RevisionID', 'BuyingContractID', 'BuyingRevisionID', 'RoomID', 'BoardID',
        'CurrencyID', 'ContractPaxID', 'BuyingPaxID', 'Adult', 'Child', 'Infant', 'FreeRooms', 'State',
        'NextContractID', 'NextRevisionID', 'NextBoardID', 'NextPaxID', 'NextBuyingContractID', 'NextBuyingRevisionID',
        'NextBuyingPaxID')
    {
        $value = $offer.$name
        if (($null -eq $value) -or ($value -is [DBNull])) { 0 } else { [int]$value }
    }
    $amounts = foreach ($name in 'SellingTotal', 'BuyingTotal')
    {
        $value = $offer.$name
        if (($null -eq $value) -or ($value -is [DBNull])) { 'null' }
        else { ([decimal]$value).ToString('0.000', [Globalization.CultureInfo]::InvariantCulture) }
    }
    (@($ids) + @($amounts)) -join ','
}

function Compare-WithSql
{
    $offerCount = 0
    $pairCount = 0
    $different = 0
    $connection = New-Object Data.SqlClient.SqlConnection $connectionString
    $connection.Open()
    try
    {
        foreach ($index in 1..$CompareCount)
        {
            $sample = $samples[$random.Next($samples.Count)]
            $guest = $guests[$random.Next($guests.Count)]
            $search = @{ OperatorID = $sample.OperatorID; ArrivalDate = $sample.ArrivalDate
                Nights = 3 + $random.Next(12); Adult = $guest.Adult; ChildAges = $guest.ChildAges
                HotelIDs = @($sample.Hotels[$random.Next($sample.Hotels.Count)]) }
            $body = $search | ConvertTo-Json -Compress
            $answer = Invoke-RestMethod -Method Post -Uri $url -Headers $headers -ContentType 'application/json' `
                -Body $body
            $new = @($answer.items | Where-Object { $_ } | ForEach-Object { Get-OfferText $_ } | Sort-Object)

            $command = $connection.CreateCommand()
            $command.CommandType = [Data.CommandType]::StoredProcedure
            $command.CommandText = '[contract].[GetStayOffers]'
            $command.CommandTimeout = 120
            [void]$command.Parameters.AddWithValue('@OperatorID', $search.OperatorID)
            [void]$command.Parameters.AddWithValue('@HotelID', [int]$search.HotelIDs[0])
            [void]$command.Parameters.AddWithValue('@ArrivalDate', $search.ArrivalDate)
            [void]$command.Parameters.AddWithValue('@Nights', $search.Nights)
            [void]$command.Parameters.AddWithValue('@Adult', $search.Adult)
            [void]$command.Parameters.AddWithValue('@ChildAges', ($search.ChildAges -join ','))
            $table = New-Object Data.DataTable
            $reader = $command.ExecuteReader()
            try { $table.Load($reader) } finally { $reader.Dispose() }
            $old = @($table.Rows | ForEach-Object { Get-OfferText $_ } | Sort-Object)

            $offerCount += $old.Count
            $pairCount += @($table.Rows | Where-Object { $_.NextContractID -isnot [DBNull] }).Count
            if (($new -join ';') -cne ($old -join ';'))
            {
                $different++
                if ($different -le 5)
                {
                    $lines.Add('Different: ' + $body)
                    $lines.Add('  memory: ' + ($new -join ' ; '))
                    $lines.Add('  sql   : ' + ($old -join ' ; '))
                }
            }
        }
    }
    finally { $connection.Dispose() }
    $lines.Add("Compared with SQL: $CompareCount searches, $offerCount offers " +
        "($pairCount over two contracts), $different different searches")
    Write-Host $lines[$lines.Count - 1]
}

if ($SqlServer)
{
    $connectionString = "Server=$SqlServer;Database=$Database;Integrated Security=SSPI;" +
        'TrustServerCertificate=True;Application Name=SaleLoadTest'
    Compare-WithSql
}

$lines.Add('Hotels|Threads|Requests|Errors|PerSecond|AvgMs|P50Ms|P95Ms|P99Ms|MaxMs|AvgKB')
foreach ($hotelCount in $HotelsPerSearch)
{
    $bodies = foreach ($index in 1..500)
    {
        $sample = $samples[$random.Next($samples.Count)]
        $guest = $guests[$random.Next($guests.Count)]
        $search = @{ OperatorID = $sample.OperatorID; ArrivalDate = $sample.ArrivalDate; Nights = 3 + $random.Next(12)
            Adult = $guest.Adult; ChildAges = $guest.ChildAges }
        if ($hotelCount -gt 0)
        {
            $search.HotelIDs = @($sample.Hotels | Get-Random -Count ([Math]::Min($hotelCount, $sample.Hotels.Count)))
        }
        $search | ConvertTo-Json -Compress
    }
    foreach ($threadCount in $Threads)
    {
        $result = [SaleLoad]::Run($url, $token, [string[]]$bodies, $threadCount, $Seconds)
        $values = @($hotelCount, $threadCount, $result.Requests, $result.Errors) + @($result.PerSecond, $result.Average,
            $result.P50, $result.P95, $result.P99, $result.Max, $result.KiloBytes | ForEach-Object {
                $_.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture) })
        $lines.Add($values -join '|')
        Write-Host $lines[$lines.Count - 1]
        if ($result.FirstError) { $lines.Add('First error: ' + $result.FirstError); Write-Host $result.FirstError }
    }
}

$status = Invoke-RestMethod -Uri ($BaseUrl + 'sales/status') -Headers $headers
$lines.Add("Loaded: $($status.LoadedAt), last refresh: $($status.RefreshedAt)")
if ($OutFile) { [IO.File]::WriteAllLines($OutFile, $lines) }
Write-Host 'Bitti' -ForegroundColor Green

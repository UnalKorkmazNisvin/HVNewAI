/* ============================================================================
   HappyVerse - Karşılaştırma K104: aksiyonlu fiyat, eski hesapla aynı mı?
   Önce 103 ile aksiyonlar aktarılmış ve 104 çalışmış olmalıdır. Kalıcı tabloya yazmaz; tekrar çalıştırılabilir.
     sqlcmd -S NISWIN52\MSSQLSERVER01 -d HAPPYCORES -E -b -I -f 65001 -W -s "|" -i K104_compare_old_action_prices.sql

   Ne yapar: aktarılan aksiyonlardan rastgele @Count tanesini seçer; her biri için o aksiyonun tarihlerine düşen
             rastgele bir konaklama kurar (oda, operatör, kombinasyon, yaşlar, pansiyon, alış ya da satış), fiyatı hem
             [contract].[CalcStayPrices] hem HAPPYBOOKS.calculation.Promos ile hesaplar ve karşılaştırır.
   Eski yordam @Category = 2 ile çağrılır: sonucu yalnızca döndürür, rezervasyon tablolarına yazmaz.
   ANSI_WARNINGS açık kalmalıdır: kapalıyken eski yordam derlenmez (Msg 1934, filtreli index). Bu yüzden çıktıda
   "Null value is eliminated by an aggregate" satırları görünür; zararsızdır.
   Süre    : eski yordamın süresi kontratın aksiyon sayısıyla hızla artar. Bu yüzden @MaxActions üstündeki kontratlar
             seçilmez ve @MaxMinutes dolunca kalan konaklamalar hesaplanmaz; [Compared] karşılaştırılan sayıdır.
   Sonuç   : 1) sayılar   2) farklı çıkan konaklamalar (en çok 50)
             [Known] 1: kontratta tarihi ters girilmiş eski bir aksiyon vardır. Eski sistem bunu da uygulayabilir; yeni
             sisteme alınmaz (103, ActionDatesReversed). Beklenen: [Different] 0.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Count      int = 2000;
DECLARE @MaxActions int = 100;
DECLARE @MaxMinutes int = 10;
DECLARE @Start datetime2 = SYSDATETIME();
DECLARE @Stays [contract].[StayList];

DROP TABLE IF EXISTS #Seeds, #Stays, #Ages, #New, #Nights, #Prices, #Old, #Compared;

/* Rastgele sayılar önce tabloya yazılır: ifade her kullanıldığında yeniden üretilmesin. */
SELECT IDENTITY(int, 1, 1) AS [StayID], X.[ActionID], X.[ContractID], X.[R1], X.[R2], X.[R3], X.[R4], X.[R5]
INTO   #Seeds
FROM  (SELECT TOP (@Count) A.[ActionID], A.[ContractID],
              ABS(CHECKSUM(NEWID()) % 100000) AS [R1], ABS(CHECKSUM(NEWID()) % 100000) AS [R2],
              ABS(CHECKSUM(NEWID()) % 100000) AS [R3], ABS(CHECKSUM(NEWID()) % 100000) AS [R4],
              ABS(CHECKSUM(NEWID()) % 100000) AS [R5]
       FROM   [contract].[ContractActions] AS A
              INNER JOIN [contract].[Contracts] AS C
                      ON  C.[ContractID] = A.[ContractID]
                      AND C.[Active] = 1
                      AND C.[IsExporting] = 1
       WHERE  A.[Active] = 1
       AND    A.[Status] = 1
       AND    A.[IsExporting] = 1
       AND    @MaxActions >= (SELECT COUNT(*)
                              FROM   [contract].[ContractActions] AS B
                              WHERE  B.[ContractID] = A.[ContractID]
                              AND    B.[Active] = 1)
       ORDER BY NEWID()) AS X;

SELECT S.[StayID], S.[ContractID], R.[RevisionID],
       IIF(O.[IsBuying] = 1 AND (O.[IsSelling] = 0 OR S.[R1] % 2 = 1), 1, 0) AS [IsBuying],
       O.[OperatorID], X.[RoomID],
       IIF(S.[R2] % 3 = 0 AND A.[BoardID] IS NOT NULL, A.[BoardID], C.[BoardID]) AS [BoardID],
       X.[ContractPaxID], DATEADD(DAY, S.[R3] % (DATEDIFF(DAY, A.[SalesFrom], A.[SalesTo]) + 1), A.[SalesFrom])
           AS [SoldDate],
       D.[ArrivalDate], CONVERT(smallint, IIF(DATEDIFF(DAY, D.[ArrivalDate], R.[DateTo]) < 1 + S.[R5] % 16,
                                              DATEDIFF(DAY, D.[ArrivalDate], R.[DateTo]), 1 + S.[R5] % 16)) AS [Nights],
       X.[Adult], X.[Child], S.[R1] % 7 AS [Flags]
INTO   #Stays
FROM   #Seeds AS S
       INNER JOIN [contract].[ContractActions] AS A
               ON A.[ActionID] = S.[ActionID]
       INNER JOIN [contract].[Contracts] AS C
               ON C.[ContractID] = S.[ContractID]
       INNER JOIN [contract].[ContractRevisions] AS R
               ON  R.[ContractID] = S.[ContractID]
               AND R.[RevisionNo] = 0
               AND R.[Active] = 1
               AND R.[Status] = 1
       CROSS APPLY (SELECT TOP (1) Y.[OperatorID], Y.[IsBuying], Y.[IsSelling]
                    FROM   [contract].[ContractActionOperators] AS Y
                    WHERE  Y.[ActionID] = S.[ActionID]
                    AND    Y.[Active] = 1
                    ORDER BY HASHBYTES('MD5', CONCAT(S.[R2], '-', Y.[OperatorID]))) AS O
       CROSS APPLY (SELECT TOP (1) K.[RoomID], P.[ContractPaxID], P.[Adult], P.[Child]
                    FROM   [contract].[ContractActionRooms] AS Y
                           INNER JOIN [contract].[ContractRooms] AS K
                                   ON  K.[RevisionID] = R.[RevisionID]
                                   AND K.[RoomID] = Y.[RoomID]
                                   AND K.[Active] = 1
                           INNER JOIN [contract].[ContractRoomPaxes] AS P
                                   ON  P.[ContractRoomID] = K.[ContractRoomID]
                                   AND P.[Active] = 1
                                   AND P.[IsOpen] = 1
                    WHERE  Y.[ActionID] = S.[ActionID]
                    AND    Y.[Active] = 1
                    ORDER BY HASHBYTES('MD5', CONCAT(S.[R4], '-', P.[ContractPaxID]))) AS X
       CROSS APPLY (SELECT IIF(A.[DateFrom] > R.[DateFrom], A.[DateFrom], R.[DateFrom]) AS [DateFrom],
                           IIF(A.[DateTo] < R.[DateTo], A.[DateTo], R.[DateTo]) AS [DateTo]) AS L
       -- Üçte biri aksiyonun başlangıcından önce başlar.
       CROSS APPLY (SELECT DATEADD(DAY, IIF(S.[R3] % 3 = 0, -(S.[R4] % 8),
                                            S.[R4] % (DATEDIFF(DAY, L.[DateFrom], L.[DateTo]) + 1)), L.[DateFrom])
                               AS [Day]) AS G
       CROSS APPLY (SELECT IIF(G.[Day] < R.[DateFrom], R.[DateFrom], G.[Day]) AS [ArrivalDate]) AS D
WHERE  L.[DateFrom] <= L.[DateTo]
AND    D.[ArrivalDate] < R.[DateTo];

SELECT S.[StayID], V.[No], IIF(V.[No] <= S.[Child], 1, 0) AS [IsChild],
       IIF(V.[No] <= S.[Child], ABS(CHECKSUM(NEWID()) % 14), 25 + ABS(CHECKSUM(NEWID()) % 55)) AS [Age]
INTO   #Ages
FROM   #Stays AS S
       INNER JOIN (VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9), (10), (11), (12), (13), (14), (15), (16))
                      AS V ([No])
               ON V.[No] <= S.[Adult] + S.[Child];

INSERT INTO @Stays ([StayID], [RevisionID], [IsBuying], [OperatorID], [RoomID], [BoardID], [ContractPaxID], [SoldDate],
                    [ArrivalDate], [Nights], [Adult], [Child], [AdultAges], [ChildAges], [IsHoneymoon], [IsCompanyCard],
                    [IsExpedient])
SELECT S.[StayID], S.[RevisionID], S.[IsBuying], S.[OperatorID], S.[RoomID], S.[BoardID], S.[ContractPaxID],
       S.[SoldDate], S.[ArrivalDate], S.[Nights], S.[Adult], S.[Child],
       ISNULL((SELECT STRING_AGG(CONVERT(varchar(3), A.[Age]), ',') FROM #Ages AS A
               WHERE A.[StayID] = S.[StayID] AND A.[IsChild] = 0), ''),
       ISNULL((SELECT STRING_AGG(CONVERT(varchar(3), A.[Age]), ',') FROM #Ages AS A
               WHERE A.[StayID] = S.[StayID] AND A.[IsChild] = 1), ''),
       IIF(S.[Flags] & 1 > 0, 1, 0), IIF(S.[Flags] & 2 > 0, 1, 0), IIF(S.[Flags] & 4 > 0, 1, 0)
FROM   #Stays AS S
WHERE  S.[Nights] > 0;

/* ---------- Yeni hesap ---------- */
CREATE TABLE #New ([StayID] int NOT NULL PRIMARY KEY, [IsPriced] int, [BaseTotal] numeric(38, 3),
                   [Total] numeric(38, 3));
CREATE TABLE #Nights ([StayID] int NOT NULL, [StayDate] date NOT NULL, [BaseRate] numeric(15, 3),
                      [AdultRate] numeric(15, 3), [ChildRate] numeric(15, 3), [FinalRate] numeric(15, 3),
                      PRIMARY KEY ([StayID], [StayDate]));

INSERT INTO #New ([StayID], [IsPriced], [BaseTotal], [Total])
EXECUTE [contract].[CalcStayPrices] @Stays, @View = 1;

DECLARE @NewMs int = DATEDIFF(MILLISECOND, @Start, SYSDATETIME());

INSERT INTO #Nights ([StayID], [StayDate], [BaseRate], [AdultRate], [ChildRate], [FinalRate])
EXECUTE [contract].[CalcStayPrices] @Stays, @View = 2;

/* Eski yordamın girdisi: aksiyonsuz gecelik fiyatlar, eski sistemdeki gibi kuruşa yuvarlanmış */
SELECT N.[StayID], N.[StayDate], CONVERT(numeric(15, 2), P.[AdultRate]) AS [AdultRate],
       CONVERT(numeric(15, 2), P.[ChildRate]) AS [ChildRate], CONVERT(numeric(15, 2), P.[TotalRate]) AS [TotalRate]
INTO   #Prices
FROM   #Nights AS N
       INNER JOIN #Stays AS S
               ON S.[StayID] = N.[StayID]
       CROSS APPLY (SELECT TOP (1) Y.[AdultRate], Y.[ChildRate], Y.[TotalRate]
                    FROM   [contract].[RoomPrices](S.[RevisionID]) AS Y
                    WHERE  Y.[RoomID] = S.[RoomID]
                    AND    Y.[ContractPaxID] = S.[ContractPaxID]
                    AND    Y.[DateFrom] <= N.[StayDate]
                    AND    Y.[DateTo] >= N.[StayDate]
                    ORDER BY Y.[DateFrom]) AS P;

CREATE UNIQUE CLUSTERED INDEX [IX_Prices] ON #Prices ([StayID], [StayDate]);

/* ---------- Eski hesap: yordam tek konaklama aldığı için döngü zorunludur ---------- */
CREATE TABLE #Old ([StayID] int NOT NULL PRIMARY KEY, [Total] numeric(15, 3) NULL);

DECLARE @StayID int = 0;
DECLARE @Type   int;
DECLARE @Input  nvarchar(max);
DECLARE @Output nvarchar(max);

SET @Start = SYSDATETIME();

WHILE @StayID IS NOT NULL AND DATEDIFF(MINUTE, @Start, SYSDATETIME()) < @MaxMinutes
BEGIN
    SET @StayID = (SELECT MIN(N.[StayID]) FROM #New AS N WHERE N.[StayID] > @StayID AND N.[IsPriced] = 1);

    IF @StayID IS NOT NULL
    BEGIN
        SELECT @Type = IIF(S.[IsBuying] = 1, 101, 201) FROM @Stays AS S WHERE S.[StayID] = @StayID;

        SELECT @Input =
              (SELECT (SELECT S.[OperatorID] AS [OperatorId], 0 AS [MarketId], C.[HotelID] AS [HotelId],
                              S.[RoomID] AS [RoomId], S.[BoardID] AS [BoardId], C.[ContractID],
                              0 AS [ViewID], 0 AS [PriceID], S.[IsHoneymoon] AS [HoneyMooner],
                              S.[IsCompanyCard] AS [CompanyCard],
                              S.[IsExpedient] AS [Expedient], S.[ArrivalDate],
                              DATEADD(DAY, S.[Nights], S.[ArrivalDate]) AS [DepartureDate], S.[SoldDate],
                              '' AS [RoomCode], S.[Nights] AS [Night], 1 AS [Rooms], S.[Adult], S.[Child], 0 AS [Infant]
                       FOR JSON PATH) AS [Main],
                      (SELECT 0 AS [ClientID], ROW_NUMBER() OVER (ORDER BY A.[IsChild], A.[No]) AS [ClientOrder],
                              IIF(A.[IsChild] = 1, 13080, 13078) AS [ClientType], 13075 AS [ClientGender], A.[Age]
                       FROM   #Ages AS A
                       WHERE  A.[StayID] = S.[StayID]
                       FOR JSON PATH) AS [Paxes],
                      (SELECT P.[StayDate] AS [Date], 1 AS [Days], @Type AS [Type], C.[ContractID], C.[CurrencyID],
                              0 AS [PeriodID], S.[RoomID], S.[BoardID], 1 AS [PaxOrder], S.[Adult], S.[Child],
                              0.0 AS [UnitRate], P.[AdultRate], P.[ChildRate], P.[TotalRate] AS [RoomRate],
                              P.[TotalRate], 10.0 AS [VATax], 2.0 AS [ACTax]
                       FROM   #Prices AS P
                       WHERE  P.[StayID] = S.[StayID]
                       ORDER BY P.[StayDate]
                       FOR JSON PATH) AS [Dates],
                      (SELECT C.[ContractID], C.[OperatorID], C.[HotelID], R.[DateFrom], R.[DateTo], R.[SalesFrom],
                              R.[SalesTo], C.[ContractID] AS [MainID], C.[ContractID] AS [BuyingID],
                              C.[ContractID] AS [SellingID], C.[BoardID], C.[MarketID], C.[CurrencyID],
                              IIF(@Type = 101, 13806, C.[UsageID]) AS [UsageID]
                       FOR JSON PATH) AS [Contracts]
               FROM   @Stays AS S
                      INNER JOIN [contract].[ContractRevisions] AS R
                              ON R.[RevisionID] = S.[RevisionID]
                      INNER JOIN [contract].[Contracts] AS C
                              ON C.[ContractID] = R.[ContractID]
               WHERE  S.[StayID] = @StayID
               FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

        SET @Output = N'';
        EXECUTE [HAPPYBOOKS].[calculation].[Promos] 0, 0, 0, 2, @Input, @Output OUT, 0, 'K104',
                'ApplyStandardPromos', 0;

        INSERT INTO #Old ([StayID], [Total])
        SELECT @StayID,
              (SELECT TOP (1) IIF(@Type = 101, D.[BuyingAmount], D.[SellingAmount])
               FROM   OPENJSON(IIF(ISJSON(@Output) = 1, @Output, N'{}'), '$.Data')
                      WITH ([BuyingAmount] numeric(15, 3), [SellingAmount] numeric(15, 3)) AS D);
    END;
END;

DECLARE @OldMs int = DATEDIFF(MILLISECOND, @Start, SYSDATETIME());

/* ---------- Sonuç ---------- */
SELECT N.[StayID], S.[ContractID], S.[IsBuying], S.[OperatorID], S.[RoomID], S.[BoardID], S.[ContractPaxID],
       S.[SoldDate], S.[ArrivalDate], S.[Nights], N.[BaseTotal], N.[Total] AS [NewTotal], O.[Total] AS [OldTotal],
       IIF(EXISTS (SELECT 1
                   FROM   [HAPPYCONTRACTS].[tscontract].[Promos] AS P
                   WHERE  P.[ContractID] = S.[ContractID]
                   AND    P.[IsActive] = 1
                   AND    P.[Status] = 1
                   AND    (P.[DateFrom] > P.[DateTo] OR P.[SalesFrom] > P.[SalesTo])), 1, 0) AS [Known]
INTO   #Compared
FROM   #New AS N
       INNER JOIN #Old AS O
               ON O.[StayID] = N.[StayID]
       INNER JOIN #Stays AS S
               ON S.[StayID] = N.[StayID];

SELECT COUNT(*) AS [Compared], SUM(IIF(C.[NewTotal] = C.[OldTotal], 1, 0)) AS [Equal],
       SUM(IIF(C.[NewTotal] = C.[OldTotal] OR C.[Known] = 1, 0, 1)) AS [Different],
       SUM(IIF(C.[Known] = 1 AND (C.[OldTotal] IS NULL OR C.[NewTotal] <> C.[OldTotal]), 1, 0)) AS [DifferentKnown],
       SUM(IIF(C.[OldTotal] IS NULL, 1, 0)) AS [OldNoResult],
       SUM(IIF(C.[NewTotal] <> C.[BaseTotal], 1, 0)) AS [ChangedByActions],
      (SELECT COUNT(*) FROM #New AS N WHERE N.[IsPriced] = 0) AS [NotPriced], @NewMs AS [NewMs], @OldMs AS [OldMs]
FROM   #Compared AS C;

SELECT TOP (50) C.*
FROM   #Compared AS C
WHERE  C.[OldTotal] IS NULL
OR     C.[NewTotal] <> C.[OldTotal]
ORDER BY C.[Known], C.[StayID];
GO

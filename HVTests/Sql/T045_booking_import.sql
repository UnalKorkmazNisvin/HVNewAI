/* ============================================================================
   HappyVerse - SQL kabul testi T045: Rezervasyon aktarımı (Sql\127, 128)
   Aktarımın kendisini çalıştırmaz: [booking].[ImportOldBookings] @Apply = 1'den HEMEN sonra çalıştırılır. Aktarımdan
   sonra eski sistemde değişen kayıt fark olarak görünür; o zaman aktarım yinelenir ve test yeniden çalıştırılır.
   Veri değiştirmez, eski sistemi yalnızca okur. Sonuçta misafir bilgisi yazmaz. Bir iki dakika sürebilir.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T045_booking_import.sql
   Kapsam:
     - Adet     : eskinin kapsamdaki her kaydı ya gelmiştir ya da gelmeme nedeni bellidir
     - Tutar    : gelen odaların tutarları tür ve dövize göre eskiyle kuruşuna aynıdır; dövizi belli olmayan tutarın
                 varsayılan dövizi kontratınkiyle aynıdır; gecelerin fiyatı ve dövizi tutar
                 eskinin etkin her Keeps ve KeepsExtra satırı ya gelmiştir ya da gelmeme nedeni bellidir
     - Bilgi    : varsayılan dövizler, atlanan tutarlar, gelmeyen rezervasyonlar, kartı olmayan otel ve odalar
     - Ayrıntı  : gece, misafir ve uçuş sayıları tutar; satış tarihi kesinleşmiş her tutarın kuru vardır
     - Koruma   : yeni sistemde rezervasyon girişi açıkken aktarım çalışmaz
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 5000;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);
DECLARE @FirstNewID  int  = 2000000001;
DECLARE @ExtraOffset int  = 1000000000;
DECLARE @PasTransfer int  = 100546;    -- ServiceID: eskinin OperatorID'sinde transfer firması durur
DECLARE @FirstDate   date = '20250101';
DECLARE @RatesTo     date = [system].[ExchangeRatesReadyTo]();
DECLARE @Info        nvarchar(20) = N'information';
DECLARE @Message     nvarchar(4000);

/* ---------- Kopya kapaklar (128, BookingReplaced) burada bağımsız bulunur ---------- */
SELECT B.[BookingID]
INTO   #Replaced
FROM   [HAPPYBOOKS].[books].[Bookings] AS B
WHERE  B.[IsActive] = 1
AND    B.[ArrivalDate] >= @FirstDate
AND    B.[Voucher] <> ''
AND    B.[BookingID] IN (SELECT K.[BookingID] FROM [HAPPYBOOKS].[books].[Keeps] AS K
                         WHERE K.[IsActive] = 1 AND K.[Type] IN (101, 201))
AND    B.[BookingID] NOT IN (SELECT H.[BookingID] FROM [HAPPYBOOKS].[books].[Hotels] AS H WHERE H.[IsActive] = 1)
AND    B.[BookingID] NOT IN (SELECT K.[BookingID] FROM [HAPPYBOOKS].[books].[KeepsExtra] AS K WHERE K.[IsActive] = 1)
AND    EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Bookings] AS T
               WHERE  T.[OperatorID] = B.[OperatorID] AND T.[Voucher] = B.[Voucher] AND T.[IsActive] = 1
               AND    T.[BookingID] <> B.[BookingID]
               AND    T.[BookingID] IN (SELECT H.[BookingID] FROM [HAPPYBOOKS].[books].[Hotels] AS H
                                        WHERE H.[IsActive] = 1)
               -- Kapağın uçuşlarından ikizde olmayan kalmamalı, yoksa kapak da gelmelidir. Yer tutucu sayılmaz.
               AND    NOT EXISTS (SELECT F.[Direction], F.[Date], REPLACE(ISNULL(F.[FlightCode], ''), ' ', '')
                                  FROM   [HAPPYBOOKS].[books].[Flights] AS F
                                  WHERE  F.[BookingID] = B.[BookingID] AND F.[IsActive] = 1
                                  AND    REPLACE(ISNULL(F.[FlightCode], ''), ' ', '') <> 'FLXX0000'
                                  EXCEPT
                                  SELECT G.[Direction], G.[Date], REPLACE(ISNULL(G.[FlightCode], ''), ' ', '')
                                  FROM   [HAPPYBOOKS].[books].[Flights] AS G
                                  WHERE  G.[BookingID] = T.[BookingID] AND G.[IsActive] = 1));

/* ---------- Adet ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Bookings were imported', N'> 0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) > 0, 1, 0)
FROM   [booking].[Bookings] AS T
WHERE  T.[BookingID] < @FirstNewID
AND    T.[Active] = 1;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every valid booking in scope with its cards is here', N'0 without a reason',
       CONCAT(COUNT(*), N' without a reason', N', e.g. ' + CONVERT(nvarchar(20), MAX(B.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [HAPPYBOOKS].[books].[Bookings] AS B
WHERE  B.[IsActive] = 1
AND    B.[ArrivalDate] >= @FirstDate
AND  ((B.[ServiceID] <> @PasTransfer
       AND EXISTS (SELECT 1 FROM [common].[Operators] AS O WHERE O.[OperatorID] = B.[OperatorID]))
      OR (B.[ServiceID] = @PasTransfer
          AND EXISTS (SELECT 1 FROM [common].[Company] AS P
                      WHERE P.[CompanyID] IN (B.[OperatorID], B.[AgentID]))))
AND    EXISTS (SELECT 1 FROM [system].[Commons] AS C WHERE C.[CommonID] = B.[ServiceID])
AND    B.[SoldDate] IS NOT NULL
AND    B.[ArrivalDate] <= B.[DepartureDate]
AND    B.[Status] BETWEEN 1 AND 4
AND    NOT EXISTS (SELECT 1 FROM #Replaced AS X WHERE X.[BookingID] = B.[BookingID])
AND    NOT EXISTS (SELECT 1 FROM [booking].[Bookings] AS T WHERE T.[BookingID] = B.[BookingID] AND T.[Active] = 1);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Imported bookings are as in the old system', N'0 different',
       CONCAT(COUNT(*), N' different', N', e.g. ' + CONVERT(nvarchar(20), MAX(T.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[Bookings] AS T
       LEFT JOIN [HAPPYBOOKS].[books].[Bookings] AS B
              ON  B.[BookingID] = T.[BookingID]
              AND B.[IsActive] = 1
WHERE  T.[BookingID] < @FirstNewID
AND    T.[Active] = 1
AND    NOT EXISTS (SELECT T.[OperatorID], T.[CompanyID], T.[SoldDate], T.[ArrivalDate], T.[DepartureDate],
                          T.[Status]
                   INTERSECT
                   SELECT IIF(B.[ServiceID] = @PasTransfer, NULL, B.[OperatorID]),
                          -- Firmanın kartı yoksa acentedeki firma alınır (128, Müşteri).
                          CASE WHEN B.[ServiceID] = @PasTransfer
                               THEN IIF(EXISTS (SELECT 1 FROM [common].[Company] AS P
                                                WHERE P.[CompanyID] = B.[OperatorID]), B.[OperatorID], B.[AgentID])
                          END, B.[SoldDate], B.[ArrivalDate],
                          B.[DepartureDate], B.[Status]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every active room is here or its hotel has no card', N'0 without a reason',
       CONCAT(COUNT(*), N' without a reason', N', e.g. booking ' + CONVERT(nvarchar(20), MAX(H.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[Bookings] AS T
       INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
               ON  H.[BookingID] = T.[BookingID]
               AND H.[IsActive] = 1
WHERE  T.[BookingID] < @FirstNewID
AND    T.[Active] = 1
AND    H.[Status] <> 3
AND    EXISTS (SELECT 1 FROM [common].[Hotels] AS X WHERE X.[HotelID] = H.[HotelID])
AND    NOT EXISTS (SELECT 1 FROM [booking].[BookingRooms] AS R
                   WHERE R.[BookingRoomID] = H.[HotelsID] AND R.[Active] = 1);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'A cancelled room is missing only as a copy of a change', N'0 without a reason',
       CONCAT(COUNT(*), N' without a reason', N', e.g. booking ' + CONVERT(nvarchar(20), MAX(H.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[Bookings] AS T
       INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
               ON  H.[BookingID] = T.[BookingID]
               AND H.[IsActive] = 1
WHERE  T.[BookingID] < @FirstNewID
AND    T.[Active] = 1
AND    H.[Status] = 3
AND    EXISTS (SELECT 1 FROM [common].[Hotels] AS X WHERE X.[HotelID] = H.[HotelID])
AND    NOT EXISTS (SELECT 1 FROM [booking].[BookingRooms] AS R
                   WHERE R.[BookingRoomID] = H.[HotelsID] AND R.[Active] = 1)
AND    NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Hotels] AS Q
                   WHERE Q.[HotelsID] = H.[ReferenceID] AND Q.[BookingID] = H.[BookingID] AND Q.[IsActive] = 1);

-- Kartı olmayan Truva odası, 128'den bağımsız: uyan etkin kartların en iyi derecesinde tek kart kalmalı.
SELECT X.[HotelsID], MAX(X.[RoomID]) AS [RoomID]
INTO   #RoomCards
FROM  (SELECT H.[HotelsID], C.[RoomID],
              RANK() OVER (PARTITION BY H.[HotelsID] ORDER BY IIF(C.[TruvaID] = H.[RoomID], 1, 2)) AS [Grade]
       FROM   [HAPPYBOOKS].[books].[Hotels] AS H
              INNER JOIN [common].[Rooms] AS C
                      ON  C.[HotelID] = H.[HotelID]
                      AND C.[Active] = 1
                      AND (C.[TruvaID] = H.[RoomID]
                           OR (C.[RoomCode] = NULLIF(H.[RoomCode], '') COLLATE DATABASE_DEFAULT
                               AND C.[HotelCode] = NULLIF(H.[RoomExCode], '') COLLATE DATABASE_DEFAULT))
       WHERE  H.[IsActive] = 1
       AND    H.[RoomID] > 2000000000
       AND    H.[RoomID] NOT IN (SELECT R.[RoomID] FROM [common].[Rooms] AS R)) AS X
WHERE  X.[Grade] = 1
GROUP BY X.[HotelsID]
HAVING COUNT(*) = 1;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Imported rooms are as in the old system', N'0 different',
       CONCAT(COUNT(*), N' different', N', e.g. booking ' + CONVERT(nvarchar(20), MAX(R.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[BookingRooms] AS R
       LEFT JOIN [HAPPYBOOKS].[books].[Hotels] AS H
              ON  H.[HotelsID] = R.[BookingRoomID]
              AND H.[IsActive] = 1
       LEFT JOIN #RoomCards AS M
              ON M.[HotelsID] = R.[BookingRoomID]
WHERE  R.[BookingRoomID] < @FirstNewID
AND    R.[Active] = 1
AND    NOT EXISTS (SELECT R.[BookingID], R.[HotelID], ISNULL(R.[RoomID], 0), R.[ArrivalDate], R.[DepartureDate],
                          R.[Adult], R.[Child], R.[Infant], R.[Status]
                   INTERSECT
                   -- Kartı bulunamayan oda boş, sıfırdan küçük kişi sayısı 0 olarak gelir (128, Çeviri).
                   SELECT H.[BookingID], H.[HotelID],
                          IIF(EXISTS (SELECT 1 FROM [common].[Rooms] AS C WHERE C.[RoomID] = H.[RoomID]),
                              H.[RoomID], ISNULL(M.[RoomID], 0)), H.[ArrivalDate], H.[DepartureDate],
                          IIF(H.[Adult] < 0, 0, H.[Adult]), IIF(H.[Child] < 0, 0, H.[Child]),
                          IIF(H.[Infant] < 0, 0, H.[Infant]), H.[Status]);

/* ---------- Tutar: beklenen döviz burada 128'den bağımsız bulunur ---------- */
-- Eskinin döviz numarası -> döviz kartı: kendi numarası ya da Truva numarası.
SELECT X.[OldID], MIN(X.[CurrencyID]) AS [CurrencyID]
INTO   #Cards
FROM  (SELECT F.[FinancialID] AS [OldID], F.[FinancialID] AS [CurrencyID]
       FROM   [system].[Financials] AS F WHERE F.[FinancialType] = 1132
       UNION ALL
       SELECT F.[TruvaID], F.[FinancialID]
       FROM   [system].[Financials] AS F WHERE F.[FinancialType] = 1132 AND F.[TruvaID] > 0) AS X
GROUP BY X.[OldID];

SELECT X.[AmountID], X.[TypeID], X.[Amount], X.[OldCurrencyID], C.[CurrencyID] AS [CardID],
       D.[CurrencyID] AS [ContractCurrencyID]
INTO   #Old
FROM  (SELECT K.[KeepsID] AS [AmountID], K.[Type] AS [TypeID], ISNULL(K.[CurrencyID], 0) AS [OldCurrencyID],
              CONVERT(decimal(19, 4), ISNULL(K.[AmountTotal], 0)) AS [Amount], R.[OldRevisionID] AS [ContractID]
       FROM   [booking].[BookingRooms] AS R
              INNER JOIN [HAPPYBOOKS].[books].[Keeps] AS K
                      ON  K.[HotelsID] = R.[BookingRoomID]
                      AND K.[BookingID] = R.[BookingID]
                      AND K.[IsActive] = 1
       WHERE  R.[Active] = 1
       AND    R.[BookingRoomID] < @FirstNewID
       UNION ALL
       SELECT @ExtraOffset + K.[KeepsExtraID], K.[Type], ISNULL(K.[CurrencyID], 0),
              CONVERT(decimal(19, 4), ISNULL(K.[AmountTotal], 0)), 0
       FROM   [booking].[Bookings] AS T
              INNER JOIN [HAPPYBOOKS].[books].[KeepsExtra] AS K
                      ON  K.[BookingID] = T.[BookingID]
                      AND K.[IsActive] = 1
       WHERE  T.[Active] = 1
       AND    T.[BookingID] < @FirstNewID
       UNION ALL
       -- Truva'nın transfer ve handling tutarı; yalnızca KeepsExtra'da o tür yoksa gelir.
       SELECT K.[KeepsID], K.[Type], ISNULL(K.[CurrencyID], 0),
              CONVERT(decimal(19, 4), ISNULL(K.[AmountTotal], 0)), 0
       FROM   [booking].[Bookings] AS T
              INNER JOIN [HAPPYBOOKS].[books].[Keeps] AS K
                      ON  K.[BookingID] = T.[BookingID]
                      AND K.[IsActive] = 1
                      AND K.[Type] IN (530, 590)
       WHERE  T.[Active] = 1
       AND    T.[BookingID] < @FirstNewID
       AND    NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Hotels] AS H
                          WHERE H.[HotelsID] = K.[HotelsID] AND H.[BookingID] = K.[BookingID] AND H.[IsActive] = 1)
       AND    NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[KeepsExtra] AS E
                          WHERE E.[BookingID] = K.[BookingID] AND E.[Type] = K.[Type] AND E.[IsActive] = 1)) AS X
       LEFT JOIN #Cards AS C
              ON C.[OldID] = X.[OldCurrencyID]
       LEFT JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS N
              ON  N.[ContractID] = X.[ContractID]
              AND X.[ContractID] > 0
       LEFT JOIN #Cards AS D
              ON D.[OldID] = N.[CurrencyID];
CREATE UNIQUE CLUSTERED INDEX [IX_Old] ON #Old ([AmountID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Total of type ', O.[TypeID], N' in ', F.[FinancialCode]), CONVERT(nvarchar(40), SUM(O.[Amount])),
       CONVERT(nvarchar(40), SUM(ISNULL(A.[Amount], 0))), IIF(SUM(O.[Amount]) = SUM(ISNULL(A.[Amount], 0)), 1, 0)
FROM   #Old AS O
       INNER JOIN [system].[Financials] AS F
               ON F.[FinancialID] = O.[CardID]
       LEFT JOIN [booking].[BookingAmounts] AS A
              ON  A.[BookingAmountID] = O.[AmountID]
              AND A.[CurrencyID] = O.[CardID]
              AND A.[Active] = 1
GROUP BY O.[TypeID], F.[FinancialCode];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every imported amount is as in the old system', N'0 different',
       CONCAT(COUNT(*), N' different', N', e.g. booking ' + CONVERT(nvarchar(20), MAX(A.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[BookingAmounts] AS A
       LEFT JOIN #Old AS O
              ON O.[AmountID] = A.[BookingAmountID]
WHERE  A.[Active] = 1
AND    A.[BookingAmountID] < @FirstNewID
AND   (O.[AmountID] IS NULL OR O.[Amount] <> A.[Amount] OR O.[CardID] <> A.[CurrencyID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'An assumed currency is the currency of the contract', N'0 different',
       CONCAT(COUNT(*), N' different', N', e.g. booking ' + CONVERT(nvarchar(20), MAX(A.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[BookingAmounts] AS A
       INNER JOIN #Old AS O
               ON O.[AmountID] = A.[BookingAmountID]
WHERE  A.[Active] = 1
AND    O.[CardID] IS NULL
AND    O.[ContractCurrencyID] <> A.[CurrencyID];

-- Eskinin kapsamdaki bütün etkin tutarları: gelmeyen her tutarın nedeni eski kayıtlardan bulunur.
SELECT X.[BookingID], X.[TypeID], X.[Amount], C.[CurrencyID], IIF(A.[BookingAmountID] IS NULL, 0, 1) AS [IsHere],
       CASE WHEN A.[BookingAmountID] IS NOT NULL THEN NULL
            WHEN P.[BookingID] IS NOT NULL THEN N'copy of a booking of Truva'
            WHEN T.[BookingID] IS NULL THEN N'booking not imported'
            WHEN R.[BookingRoomID] IS NULL AND H.[HotelsID] IS NOT NULL THEN N'room not imported'
            WHEN X.[TypeID] BETWEEN 310 AND 340 THEN N'excursion'
            WHEN X.[TypeID] IN (530, 590) AND X.[IsExtra] = 0 AND E.[BookingID] IS NOT NULL
                 THEN N'calculated again in this system'
            WHEN X.[IsExtra] = 0 AND X.[TypeID] NOT IN (530, 590) AND H.[HotelsID] IS NULL
                 THEN IIF(Q.[BookingID] IS NULL, N'room deleted, no other room', N'room replaced by another one')
            WHEN C.[CurrencyID] IS NULL THEN N'no currency' END AS [Reason]
INTO   #All
FROM  (SELECT K.[KeepsID] AS [AmountID], 0 AS [IsExtra], K.[BookingID], K.[HotelsID], K.[Type] AS [TypeID],
              K.[CurrencyID], CONVERT(decimal(19, 4), K.[AmountTotal]) AS [Amount]
       FROM   [HAPPYBOOKS].[books].[Keeps] AS K
       WHERE  K.[IsActive] = 1 AND K.[AmountTotal] <> 0
       UNION ALL
       SELECT @ExtraOffset + K.[KeepsExtraID], 1, K.[BookingID], 0, K.[Type], K.[CurrencyID],
              CONVERT(decimal(19, 4), K.[AmountTotal])
       FROM   [HAPPYBOOKS].[books].[KeepsExtra] AS K
       WHERE  K.[IsActive] = 1 AND K.[AmountTotal] <> 0) AS X
       INNER JOIN [HAPPYBOOKS].[books].[Bookings] AS B
               ON  B.[BookingID] = X.[BookingID]
               AND B.[IsActive] = 1
               AND B.[ArrivalDate] >= @FirstDate
       LEFT JOIN [booking].[Bookings] AS T
              ON  T.[BookingID] = X.[BookingID]
              AND T.[Active] = 1
       LEFT JOIN #Replaced AS P
              ON P.[BookingID] = X.[BookingID]
       LEFT JOIN [HAPPYBOOKS].[books].[Hotels] AS H
              ON  H.[HotelsID] = X.[HotelsID]
              AND H.[BookingID] = X.[BookingID]
              AND H.[IsActive] = 1
       LEFT JOIN [booking].[BookingRooms] AS R
              ON  R.[BookingRoomID] = H.[HotelsID]
              AND R.[Active] = 1
       LEFT JOIN (SELECT DISTINCT Y.[BookingID] FROM [HAPPYBOOKS].[books].[Hotels] AS Y WHERE Y.[IsActive] = 1) AS Q
              ON Q.[BookingID] = X.[BookingID]
       LEFT JOIN (SELECT DISTINCT Y.[BookingID], Y.[Type] FROM [HAPPYBOOKS].[books].[KeepsExtra] AS Y
                  WHERE Y.[IsActive] = 1) AS E
              ON  E.[BookingID] = X.[BookingID]
              AND E.[Type] = X.[TypeID]
       LEFT JOIN #Cards AS C
              ON C.[OldID] = X.[CurrencyID]
       LEFT JOIN [booking].[BookingAmounts] AS A
              ON  A.[BookingAmountID] = X.[AmountID]
              AND A.[Active] = 1;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'A copy of a booking of Truva is not here', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   #Replaced AS X
       INNER JOIN [booking].[Bookings] AS T
               ON  T.[BookingID] = X.[BookingID]
               AND T.[Active] = 1;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every amount of the old system is here or has a reason', N'0 without a reason',
       CONCAT(ISNULL(SUM(IIF(L.[IsHere] = 0 AND L.[Reason] IS NULL, 1, 0)), 0), N' without a reason',
              N', e.g. booking ' + CONVERT(nvarchar(20), MAX(IIF(L.[IsHere] = 0 AND L.[Reason] IS NULL,
                                                                L.[BookingID], NULL)))),
       IIF(ISNULL(SUM(IIF(L.[IsHere] = 0 AND L.[Reason] IS NULL, 1, 0)), 0) = 0, 1, 0)
FROM   #All AS L;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Type ', L.[TypeID], N' not imported: ', L.[Reason]), @Info,
       CONCAT(COUNT(*), N' amounts of ', COUNT(DISTINCT L.[BookingID]), N' bookings, total ', SUM(L.[Amount]), N' ',
              ISNULL(F.[FinancialCode], N'?')), 1
FROM   #All AS L
       LEFT JOIN [system].[Financials] AS F
              ON F.[FinancialID] = L.[CurrencyID]
WHERE  L.[Reason] IS NOT NULL
GROUP BY L.[TypeID], L.[Reason], F.[FinancialCode];

-- Eskide düzeltilmesi gereken kesin rezervasyonlar: 128'in RoomPriceMissing ve RoomMissing uyarıları.
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Room without a price, the old room had one', @Info, CONCAT(N'booking ', R.[BookingID]), 1
FROM   [booking].[BookingRooms] AS R
WHERE  R.[Active] = 1
AND    R.[BookingID] < @FirstNewID
AND    R.[Status] <> 3
AND    R.[IsDirectPayment] = 0
AND    NOT EXISTS (SELECT 1 FROM [booking].[BookingAmounts] AS A
                   WHERE  A.[BookingRoomID] = R.[BookingRoomID]
                   AND    A.[Active] = 1
                   AND    A.[TypeID] IN (101, 201)
                   AND    A.[Amount] <> 0)
AND    EXISTS (SELECT 1 FROM #All AS L
               WHERE  L.[BookingID] = R.[BookingID]
               AND    L.[TypeID] IN (101, 201)
               AND    L.[Reason] = N'room replaced by another one');

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Bookings without a room, the old room had a price', @Info,
       CONCAT(COUNT(DISTINCT B.[BookingID]), N' bookings, selling ', SUM(IIF(L.[TypeID] = 201, L.[Amount], 0))), 1
FROM   [booking].[Bookings] AS B
       INNER JOIN #All AS L
               ON  L.[BookingID] = B.[BookingID]
               AND L.[TypeID] IN (101, 201)
               AND L.[Reason] = N'room deleted, no other room'
WHERE  B.[Active] = 1
AND    B.[Status] <> 3
HAVING COUNT(*) > 0;

-- Gecenin fiyatı: eskinin dövizi belli son satırı. Odanın tarihleri dışındaki günler gelmez.
WITH [OldNights] AS
(
    SELECT D.[Type] AS [TypeID], C.[CurrencyID], CONVERT(decimal(19, 4), D.[TotalRate]) AS [Amount],
           ROW_NUMBER() OVER (PARTITION BY D.[HotelsID], D.[Date], D.[Type] ORDER BY D.[DatesID] DESC) AS [RowNo]
    FROM   [booking].[BookingRooms] AS R
           INNER JOIN [HAPPYBOOKS].[books].[Dates] AS D
                   ON  D.[HotelsID] = R.[BookingRoomID]
                   AND D.[BookingID] = R.[BookingID]
                   AND D.[IsActive] = 1
                   AND D.[Date] >= R.[ArrivalDate]
                   AND D.[Date] < R.[DepartureDate]
           INNER JOIN #Cards AS C
                   ON C.[OldID] = D.[CurrencyID]
    WHERE  R.[Active] = 1
    AND    R.[RoomID] IS NOT NULL
    AND    R.[BookingRoomID] < @FirstNewID
    AND    D.[Type] IN (101, 201)
)
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Nightly ', IIF(X.[TypeID] = 101, N'buying', N'selling'), N' in ', F.[FinancialCode]),
       CONCAT(SUM(X.[OldRows]), N' nights, ', SUM(X.[Old])), CONCAT(SUM(X.[NewRows]), N' nights, ', SUM(X.[New])),
       IIF(SUM(X.[OldRows]) = SUM(X.[NewRows]) AND SUM(X.[Old]) = SUM(X.[New]), 1, 0)
FROM  (SELECT O.[TypeID], O.[CurrencyID], 1 AS [OldRows], O.[Amount] AS [Old], 0 AS [NewRows],
              CONVERT(decimal(19, 4), 0) AS [New]
       FROM   [OldNights] AS O
       WHERE  O.[RowNo] = 1
       AND    O.[Amount] IS NOT NULL
       UNION ALL
       SELECT V.[TypeID], V.[CurrencyID], 0, 0, 1, V.[Amount]
       FROM   [booking].[BookingRoomNights] AS N
              CROSS APPLY (VALUES (101, N.[BuyingCurrencyID], N.[BuyingAmount]),
                                  (201, N.[SellingCurrencyID], N.[SellingAmount]))
                          AS V ([TypeID], [CurrencyID], [Amount])
       WHERE  N.[BookingRoomID] < @FirstNewID
       AND    V.[Amount] IS NOT NULL) AS X
       INNER JOIN [system].[Financials] AS F
               ON F.[FinancialID] = X.[CurrencyID]
GROUP BY X.[TypeID], F.[FinancialCode];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every amount with a final rate has its euro value', N'0 without',
       CONCAT(COUNT(*), N' without', N', e.g. booking ' + CONVERT(nvarchar(20), MAX(A.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[BookingAmounts] AS A
       INNER JOIN [booking].[Bookings] AS B
               ON B.[BookingID] = A.[BookingID]
       LEFT JOIN [booking].[BookingRooms] AS R
              ON R.[BookingRoomID] = A.[BookingRoomID]
WHERE  A.[Active] = 1
AND    A.[BookingAmountID] < @FirstNewID
AND    A.[AmountEUR] IS NULL
AND    ISNULL(R.[SoldDate], B.[SoldDate]) <= @RatesTo;

/* ---------- Ayrıntı ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every night of every room is here', CONVERT(nvarchar(20), X.[Expected]), CONVERT(nvarchar(20), Y.[Actual]),
       IIF(X.[Expected] = Y.[Actual], 1, 0)
FROM  (SELECT ISNULL(SUM(R.[Nights]), 0) AS [Expected]
       FROM   [booking].[BookingRooms] AS R
       WHERE  R.[Active] = 1 AND R.[RoomID] IS NOT NULL AND R.[BookingRoomID] < @FirstNewID) AS X
       CROSS JOIN (SELECT COUNT(*) AS [Actual]
                   FROM   [booking].[BookingRoomNights] AS N
                   WHERE  N.[BookingRoomID] < @FirstNewID) AS Y;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(X.[Item], N' of the imported bookings'), CONVERT(nvarchar(20), SUM(X.[Old])),
       CONVERT(nvarchar(20), SUM(X.[New])), IIF(SUM(X.[Old]) = SUM(X.[New]), 1, 0)
FROM  (SELECT N'Guests' AS [Item], 1 AS [Old], 0 AS [New]
       FROM   [booking].[Bookings] AS T
              INNER JOIN [HAPPYBOOKS].[books].[Clients] AS C
                      ON  C.[BookingID] = T.[BookingID]
                      AND C.[IsActive] = 1
       WHERE  T.[Active] = 1 AND T.[BookingID] < @FirstNewID
       UNION ALL
       SELECT N'Guests', 0, 1 FROM [booking].[BookingGuests] AS G
       WHERE  G.[Active] = 1 AND G.[BookingGuestID] < @FirstNewID
       UNION ALL
       SELECT N'Flights', 1, 0
       FROM   [booking].[Bookings] AS T
              INNER JOIN [HAPPYBOOKS].[books].[Flights] AS F
                      ON  F.[BookingID] = T.[BookingID]
                      AND F.[IsActive] = 1
       WHERE  T.[Active] = 1 AND T.[BookingID] < @FirstNewID
       UNION ALL
       SELECT N'Flights', 0, 1 FROM [booking].[BookingFlights] AS F
       WHERE  F.[Active] = 1 AND F.[BookingFlightID] < @FirstNewID) AS X
GROUP BY X.[Item];

/* ---------- Bilgi: varsayılan dövizler ve gelmeyen kayıtlar; test değildir ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Old currency ', O.[OldCurrencyID], ISNULL(N' imported as ' + F.[FinancialCode], N' skipped')), @Info,
       CONCAT(COUNT(*), N' amounts, buying ', SUM(IIF(O.[TypeID] = 101, O.[Amount], 0)), N', selling ',
              SUM(IIF(O.[TypeID] = 201, O.[Amount], 0))), 1
FROM   #Old AS O
       LEFT JOIN [booking].[BookingAmounts] AS A
              ON  A.[BookingAmountID] = O.[AmountID]
              AND A.[Active] = 1
       LEFT JOIN [system].[Financials] AS F
              ON F.[FinancialID] = A.[CurrencyID]
WHERE  O.[CardID] IS NULL
AND    O.[Amount] <> 0
GROUP BY O.[OldCurrencyID], F.[FinancialCode];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Company ', B.[OperatorID], N' without a card, company ', T.[CompanyID], N' taken'), @Info,
       CONCAT(COUNT(*), N' bookings'), 1
FROM   [booking].[Bookings] AS T
       INNER JOIN [HAPPYBOOKS].[books].[Bookings] AS B
               ON B.[BookingID] = T.[BookingID]
WHERE  T.[Active] = 1
AND    T.[CompanyID] <> B.[OperatorID]
GROUP BY B.[OperatorID], T.[CompanyID];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Bookings skipped: ', X.[Reason]), @Info, CONCAT(COUNT(*), N' bookings'), 1
FROM  (SELECT CASE WHEN B.[ServiceID] = @PasTransfer AND P.[CompanyID] IS NULL
                        THEN CONCAT(N'company ', B.[OperatorID], N' has no card')
                   WHEN B.[ServiceID] <> @PasTransfer AND O.[OperatorID] IS NULL
                        THEN CONCAT(N'operator ', B.[OperatorID], N' has no card')
                   WHEN C.[CommonID] IS NULL THEN CONCAT(N'service ', B.[ServiceID], N' is not defined')
                   WHEN X.[BookingID] IS NOT NULL THEN N'copy of a booking of Truva'
                   ELSE N'dates or status are not valid' END AS [Reason]
       FROM   [HAPPYBOOKS].[books].[Bookings] AS B
              LEFT JOIN [common].[Operators] AS O
                     ON O.[OperatorID] = B.[OperatorID]
              LEFT JOIN [common].[Company] AS P
                     ON P.[CompanyID] = B.[OperatorID]
              LEFT JOIN [system].[Commons] AS C
                     ON C.[CommonID] = B.[ServiceID]
              LEFT JOIN #Replaced AS X
                     ON X.[BookingID] = B.[BookingID]
       WHERE  B.[IsActive] = 1
       AND    B.[ArrivalDate] >= @FirstDate
       AND    NOT EXISTS (SELECT 1 FROM [booking].[Bookings] AS T
                          WHERE T.[BookingID] = B.[BookingID] AND T.[Active] = 1)) AS X
GROUP BY X.[Reason];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(X.[Item], N' without a card here'), @Info,
       CONCAT(COUNT(DISTINCT X.[ItemID]), N' cards, ', COUNT(*), N' rooms of bookings'), 1
FROM   [booking].[Bookings] AS T
       INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
               ON  H.[BookingID] = T.[BookingID]
               AND H.[IsActive] = 1
       LEFT JOIN [common].[Hotels] AS Y
              ON Y.[HotelID] = H.[HotelID]
       LEFT JOIN [common].[Rooms] AS R
              ON R.[RoomID] = H.[RoomID]
       LEFT JOIN #RoomCards AS M
              ON M.[HotelsID] = H.[HotelsID]
       CROSS APPLY (SELECT N'Hotels' AS [Item], H.[HotelID] AS [ItemID] WHERE Y.[HotelID] IS NULL
                    UNION ALL
                    SELECT N'Room types', H.[RoomID]
                    WHERE  H.[RoomID] > 0 AND R.[RoomID] IS NULL AND M.[RoomID] IS NULL) AS X
WHERE  T.[Active] = 1
AND    T.[BookingID] < @FirstNewID
GROUP BY X.[Item];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Old room types matched to a card of the same hotel', @Info,
       CONCAT(COUNT(DISTINCT R.[RoomID]), N' cards, ', COUNT(*), N' rooms of bookings'), 1
FROM   [booking].[BookingRooms] AS R
       INNER JOIN #RoomCards AS M
               ON  M.[HotelsID] = R.[BookingRoomID]
               AND M.[RoomID] = R.[RoomID]
WHERE  R.[Active] = 1
HAVING COUNT(*) > 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Rooms with a negative guest count, imported as 0', @Info,
       CONCAT(COUNT(*), N' rooms, e.g. booking ', MAX(H.[BookingID])), 1
FROM   [booking].[BookingRooms] AS R
       INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
               ON H.[HotelsID] = R.[BookingRoomID]
WHERE  R.[Active] = 1
AND   (H.[Adult] < 0 OR H.[Child] < 0 OR H.[Infant] < 0)
HAVING COUNT(*) > 0;

/* ---------- Koruma: giriş yalnızca bu transaction'ın içinde açılır, dışarıdan görünmez ---------- */
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingEntryOpen';
    EXECUTE [booking].[ImportOldBookings] @WithoutRates = 1;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

-- Numara yetmez: giriş anahtarının tetikleyicisi (134) de 50422 verir; ileti yordamın kendisinin olmalı.
INSERT @Results VALUES (N'The import is refused while bookings are entered here', N'50422 ... the import is closed',
                        ISNULL(LEFT(@Message, 400), N'imported'),
                        IIF(@Message LIKE N'50422%the import is closed%', 1, 0));

SELECT R.[TestNo], IIF(R.[Expected] = @Info, 'INFO', IIF(R.[Passed] = 1, 'OK', 'FAILED')) AS [Result],
       R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], IIF(R.[Expected] = @Info, 0, 1), R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results WHERE [Expected] <> @Info);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T045: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T045: all ', @Total, N' tests passed.');
GO

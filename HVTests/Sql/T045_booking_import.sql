/* ============================================================================
   HappyVerse - SQL kabul testi T045: Rezervasyon aktarımı (Sql\127, 128)
   Aktarımın kendisini çalıştırmaz: [booking].[ImportOldBookings] @Apply = 1'den HEMEN sonra çalıştırılır. Aktarımdan
   sonra eski sistemde değişen kayıt fark olarak görünür; o zaman aktarım yinelenir ve test yeniden çalıştırılır.
   Veri değiştirmez, eski sistemi yalnızca okur. Sonuçta misafir bilgisi yazmaz. Bir iki dakika sürebilir.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T045_booking_import.sql
   Kapsam:
     - Adet     : eskinin kapsamdaki her kaydı ya gelmiştir ya da gelmeme nedeni bellidir
     - Tutar    : gelen odaların tutarları tür ve dövize göre eskiyle kuruşuna aynıdır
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
DECLARE @Message     nvarchar(4000);

/* ---------- Adet ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Bookings were imported', N'> 0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) > 0, 1, 0)
FROM   [booking].[Bookings] AS T
WHERE  T.[BookingID] < @FirstNewID
AND    T.[Active] = 1;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every booking in scope is here or its operator or company has no card', N'0 without a reason',
       CONCAT(COUNT(*), N' without a reason', N', e.g. ' + CONVERT(nvarchar(20), MAX(B.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [HAPPYBOOKS].[books].[Bookings] AS B
WHERE  B.[IsActive] = 1
AND    B.[ArrivalDate] >= @FirstDate
AND  ((B.[ServiceID] <> @PasTransfer
       AND EXISTS (SELECT 1 FROM [common].[Operators] AS O WHERE O.[OperatorID] = B.[OperatorID]))
      OR (B.[ServiceID] = @PasTransfer
          AND EXISTS (SELECT 1 FROM [common].[Company] AS P WHERE P.[CompanyID] = B.[OperatorID])))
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
                          IIF(B.[ServiceID] = @PasTransfer, B.[OperatorID], NULL), B.[SoldDate], B.[ArrivalDate],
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

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Imported rooms are as in the old system', N'0 different',
       CONCAT(COUNT(*), N' different', N', e.g. booking ' + CONVERT(nvarchar(20), MAX(R.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[BookingRooms] AS R
       LEFT JOIN [HAPPYBOOKS].[books].[Hotels] AS H
              ON  H.[HotelsID] = R.[BookingRoomID]
              AND H.[IsActive] = 1
WHERE  R.[BookingRoomID] < @FirstNewID
AND    R.[Active] = 1
AND    NOT EXISTS (SELECT R.[BookingID], R.[HotelID], ISNULL(R.[RoomID], 0), R.[ArrivalDate], R.[DepartureDate],
                          R.[Adult], R.[Child], R.[Infant], R.[Status]
                   INTERSECT
                   SELECT H.[BookingID], H.[HotelID], H.[RoomID], H.[ArrivalDate], H.[DepartureDate], H.[Adult],
                          H.[Child], H.[Infant], H.[Status]);

/* ---------- Tutar: döviz ve tür başına bir satır, tutmayanlar üstte ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Total of type ', X.[TypeID], N' in ', F.[FinancialCode]), CONVERT(nvarchar(40), SUM(X.[Old])),
       CONVERT(nvarchar(40), SUM(X.[New])), IIF(SUM(X.[Old]) = SUM(X.[New]), 1, 0)
FROM  (SELECT K.[Type] AS [TypeID], ISNULL(A.[CurrencyID], K.[CurrencyID]) AS [CurrencyID],
              CONVERT(decimal(19, 4), ISNULL(K.[AmountTotal], 0)) AS [Old], CONVERT(decimal(19, 4), 0) AS [New]
       FROM   [booking].[BookingRooms] AS R
              INNER JOIN [HAPPYBOOKS].[books].[Keeps] AS K
                      ON  K.[HotelsID] = R.[BookingRoomID]
                      AND K.[BookingID] = R.[BookingID]
                      AND K.[IsActive] = 1
              LEFT JOIN [booking].[BookingAmounts] AS A
                     ON  A.[BookingAmountID] = K.[KeepsID]
                     AND A.[Active] = 1
       WHERE  R.[Active] = 1
       AND    R.[BookingRoomID] < @FirstNewID
       UNION ALL
       SELECT K.[Type], ISNULL(A.[CurrencyID], K.[CurrencyID]), CONVERT(decimal(19, 4), ISNULL(K.[AmountTotal], 0)), 0
       FROM   [booking].[Bookings] AS T
              INNER JOIN [HAPPYBOOKS].[books].[KeepsExtra] AS K
                      ON  K.[BookingID] = T.[BookingID]
                      AND K.[IsActive] = 1
              LEFT JOIN [booking].[BookingAmounts] AS A
                     ON  A.[BookingAmountID] = @ExtraOffset + K.[KeepsExtraID]
                     AND A.[Active] = 1
       WHERE  T.[Active] = 1
       AND    T.[BookingID] < @FirstNewID
       UNION ALL
       SELECT A.[TypeID], A.[CurrencyID], 0, A.[Amount]
       FROM   [booking].[BookingAmounts] AS A
       WHERE  A.[Active] = 1
       AND    A.[BookingAmountID] < @FirstNewID) AS X
       INNER JOIN [system].[Financials] AS F
               ON F.[FinancialID] = X.[CurrencyID]
GROUP BY X.[TypeID], F.[FinancialCode];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every imported amount is as in the old system', N'0 different',
       CONCAT(COUNT(*), N' different', N', e.g. booking ' + CONVERT(nvarchar(20), MAX(A.[BookingID]))),
       IIF(COUNT(*) = 0, 1, 0)
FROM   [booking].[BookingAmounts] AS A
       LEFT JOIN [HAPPYBOOKS].[books].[Keeps] AS K
              ON  K.[KeepsID] = A.[BookingAmountID]
              AND K.[IsActive] = 1
       LEFT JOIN [HAPPYBOOKS].[books].[KeepsExtra] AS E
              ON  E.[KeepsExtraID] = A.[BookingAmountID] - @ExtraOffset
              AND E.[IsActive] = 1
WHERE  A.[Active] = 1
AND    A.[BookingAmountID] < @FirstNewID
AND   (ISNULL(IIF(A.[BookingAmountID] > @ExtraOffset, E.[AmountTotal], K.[AmountTotal]), 0) <> A.[Amount]
       -- Döviz yalnızca eskinin numarası bu sistemde yoksa farklı olabilir (128, Döviz).
       OR EXISTS (SELECT 1 FROM [system].[Financials] AS F
                  WHERE  F.[FinancialID] = IIF(A.[BookingAmountID] > @ExtraOffset, E.[CurrencyID], K.[CurrencyID])
                  AND    F.[FinancialID] <> A.[CurrencyID]));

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

/* ---------- Koruma: giriş yalnızca bu transaction'ın içinde açılır, dışarıdan görünmez ---------- */
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingEntryOpen';
    EXECUTE [booking].[ImportOldBookings];
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT @Results VALUES (N'The import is refused while bookings are entered here', N'50422',
                        ISNULL(LEFT(@Message, 400), N'imported'), IIF(@Message LIKE N'50422%', 1, 0));

SELECT R.[TestNo], IIF(R.[Passed] = 1, 'OK', 'FAILED') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T045: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T045: all ', @Total, N' tests passed.');
GO

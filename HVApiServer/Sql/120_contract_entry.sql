/* ============================================================================
   HappyVerse - Kontrat girişi: yeni kontratın önerileri (form 10240 Contract Entry; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 093 çalışmış olmalıdır. Tablo açmaz, kayıt değiştirmez.

   Eski Contract Entry ekranı operatör, otel, pazar ya da sezon seçilince alanları onların kartından dolduruyordu
   (edt1101RightButtonClick). Aynı kurallar buradadır; kayıt [contract].[CrudContracts] ile yapılır (Sql\093).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Ekran metinleri (label, 1003). Masaüstünün aynı metinleri tr.json'dadır. Yalnızca İngilizcesi label'larda olmayan
   metin eklenir. */
IF EXISTS (SELECT 1
           FROM   [system].[Captions] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CaptionID]')
           WHERE  C.[CaptionID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CaptionID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Captions were NOT added: the next [system].[CaptionID] values are already in use.';
ELSE
BEGIN
    INSERT INTO [system].[Captions]
        ([CaptionID], [CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level],
         [IconID])
    SELECT NEXT VALUE FOR [system].[CaptionID] OVER (ORDER BY V.[Order]),
           1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                (1881, N'Shared Allotment', N'Ortak Kontenjan'),
                (1882, N'Prices Taken From', N'Fiyatı Alınan Dönem'),
                (1883, N'Own Prices', N'Kendi Fiyatları'),
                (1884, N'Second Signer or E-mail', N'İkinci İmza ya da E-posta')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                              CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                       WHERE  C.[CaptionType] = 1003
                       AND    C.[Active] = 1
                       AND    T.TextEN = V.[NameEN]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] BETWEEN 1881 AND 1884
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Yeni kontratın alanları için tek satır öneri. Verilmeyen (0) kaydın alanları 0 ya da boş gelir; karttaki değer
   geçerli bir seçenek değilse de 0'dır, istemci kendi varsayılanını kullanır.
     @SeasonID   : DateFrom, DateTo (sezonun dönemi)
     @OperatorID : MarketID, ApplicationID, PaymentID, PaymentDayID, PaymentDay, UsageID, SignedBy,
                   ShareOperatorIDs (kartındaki ortak operatörler, virgüllü)
     @HotelID    : HotelSignedBy, HotelSignedByEx (yetkilinin e-postası), InfantAge, RoomCount (0: kontrat açılamaz),
                   TotalRooms
     @MarketID   : CurrencyID, CountryIDs. 0 ise operatörün pazarı kullanılır.
   EntryOpen: kontrat girişi açık mı.
   İmzalayan, kartın 100006 ünvanlı yetkilisidir; yoksa altıncı yetkilisi (eski kural). */
CREATE OR ALTER PROCEDURE [contract].[GetContractDefaultsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @SeasonID   int        = 0,
    @OperatorID int        = 0,
    @HotelID    int        = 0,
    @MarketID   int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10443;

    SELECT ISNULL(CONVERT(varchar(10), S.[DateFrom], 23), '') AS [DateFrom],
           ISNULL(CONVERT(varchar(10), S.[DateTo], 23), '') AS [DateTo],
           ISNULL(M.[GeographicID], 0) AS [MarketID], ISNULL(F.[FinancialID], 0) AS [CurrencyID],
           ISNULL(L.[CountryIDs], '') AS [CountryIDs], ISNULL(P.[ApplicationID], 0) AS [ApplicationID],
           ISNULL(P.[PaymentID], 0) AS [PaymentID], ISNULL(P.[PaymentDayID], 0) AS [PaymentDayID],
           ISNULL(J.[PaymentDay], 0) AS [PaymentDay], ISNULL(P.[UsageID], 0) AS [UsageID],
           ISNULL(LEFT(OS.[Name], 80), N'') AS [SignedBy], ISNULL(LEFT(HS.[Name], 80), N'') AS [HotelSignedBy],
           ISNULL(LEFT(HS.[Email], 80), N'') AS [HotelSignedByEx], ISNULL(H.[InfantAge], 0) AS [InfantAge],
           ISNULL(H.[RoomCount], 0) AS [RoomCount], ISNULL(H.[TotalRooms], 0) AS [TotalRooms],
           ISNULL(W.[ShareOperatorIDs], '') AS [ShareOperatorIDs],
           ISNULL((SELECT X.[IntValue] FROM [system].[SystemParameters] AS X
                   WHERE X.[Code] = 'ContractEntryOpen'), 0) AS [EntryOpen]
    FROM  (VALUES (@SeasonID, @OperatorID, @HotelID)) AS V ([SeasonID], [OperatorID], [HotelID])
           LEFT JOIN [system].[Commons] AS S
                  ON  S.[CommonID] = V.[SeasonID]
                  AND S.[CommonType] = 1197
           LEFT JOIN [common].[Operators] AS O
                  ON  O.[OperatorID] = V.[OperatorID]
                  AND O.[Active] = 1
           OUTER APPLY OPENJSON(IIF(ISJSON(O.[Details]) = 1, O.[Details], NULL), N'$.operationals')
                       WITH ([MarketID]      int      N'$.market',
                             [ApplicationID] int      N'$.applicationType',
                             [PaymentID]     int      N'$.paymentMethod',
                             [PaymentDayID]  int      N'$.paymentDayType',
                             [PaymentDay]    smallint N'$.paymentDay',
                             [UsageID]       int      N'$.contractUsage') AS J
           OUTER APPLY (SELECT MAX(IIF(X.[Kind] = 'Application', X.[ID], NULL)) AS [ApplicationID],
                               MAX(IIF(X.[Kind] = 'Payment', X.[ID], NULL)) AS [PaymentID],
                               MAX(IIF(X.[Kind] = 'PaymentDay', X.[ID], NULL)) AS [PaymentDayID],
                               MAX(IIF(X.[Kind] = 'Usage', X.[ID], NULL)) AS [UsageID]
                        FROM   [contract].[ContractOptions]() AS X
                        WHERE  (X.[Kind] = 'Application' AND X.[ID] = J.[ApplicationID])
                        OR     (X.[Kind] = 'Payment' AND X.[ID] = J.[PaymentID])
                        OR     (X.[Kind] = 'PaymentDay' AND X.[ID] = J.[PaymentDayID])
                        OR     (X.[Kind] = 'Usage' AND X.[ID] = J.[UsageID])) AS P
           OUTER APPLY (SELECT TOP (1) C.[Name]
                        FROM  (SELECT A.[key] AS [No], JSON_VALUE(A.[value], '$.name') AS [Name],
                                      TRY_CONVERT(int, JSON_VALUE(A.[value], '$.title')) AS [TitleID]
                               FROM   OPENJSON(IIF(ISJSON(O.[Commons]) = 1, O.[Commons], NULL),
                                               N'$.contactnames') AS A
                               WHERE  A.[type] = 5) AS C
                        WHERE  C.[TitleID] = 100006
                        OR     C.[No] = N'5'
                        ORDER BY IIF(C.[TitleID] = 100006 AND C.[Name] <> N'', 0, 1), C.[No]) AS OS
           -- Kartında kontratı birlikte kullandığı operatörler.
           OUTER APPLY (SELECT STRING_AGG(CONVERT(varchar(max), X.[OperatorID]), ',')
                                   WITHIN GROUP (ORDER BY X.[OperatorCode]) AS [ShareOperatorIDs]
                        FROM   [common].[Operators] AS X
                        WHERE  X.[Active] = 1
                        AND    X.[Status] = 1
                        AND    X.[OperatorID] <> O.[OperatorID]
                        AND    EXISTS (SELECT 1
                                       FROM   OPENJSON(IIF(ISJSON(O.[Details]) = 1, O.[Details], NULL),
                                                       N'$.operationals.operators') AS E
                                       WHERE  E.[value] = X.[OperatorCode] COLLATE DATABASE_DEFAULT)) AS W
           OUTER APPLY (SELECT T.[Commons], T.[TotalRooms],
                               IIF(ISNULL(D.[InfantAge], D.[InfantAgeOld]) BETWEEN 0 AND 18,
                                   ISNULL(D.[InfantAge], D.[InfantAgeOld]), 0) AS [InfantAge],
                               (SELECT COUNT(*) FROM [common].[Rooms] AS R
                                WHERE R.[HotelID] = T.[HotelID] AND R.[Active] = 1 AND R.[Status] = 1
                                AND   R.[Order] <> 99) AS [RoomCount]
                        FROM   [common].[Hotels] AS T
                               OUTER APPLY OPENJSON(IIF(ISJSON(T.[Details]) = 1, T.[Details], NULL))
                                           WITH ([InfantAge]    numeric(5, 2) N'$.operationals.infantAge',
                                                 [InfantAgeOld] numeric(5, 2) N'$.Operationals.InfantAge') AS D
                        WHERE  T.[HotelID] = V.[HotelID]
                        AND    T.[Active] = 1) AS H
           OUTER APPLY (SELECT TOP (1) C.[Name], C.[Email]
                        FROM  (SELECT A.[key] AS [No], JSON_VALUE(A.[value], '$.name') AS [Name],
                                      JSON_VALUE(A.[value], '$.email') AS [Email],
                                      TRY_CONVERT(int, JSON_VALUE(A.[value], '$.title')) AS [TitleID]
                               FROM   OPENJSON(IIF(ISJSON(H.[Commons]) = 1, H.[Commons], NULL),
                                               N'$.contactnames') AS A
                               WHERE  A.[type] = 5) AS C
                        WHERE  C.[TitleID] = 100006
                        OR     C.[No] = N'5'
                        ORDER BY IIF(C.[TitleID] = 100006 AND C.[Name] <> N'', 0, 1), C.[No]) AS HS
           LEFT JOIN [system].[Geographics] AS M
                  ON  M.[GeographicID] = ISNULL(NULLIF(@MarketID, 0), J.[MarketID])
                  AND M.[GeographicType] IN (1112, 1123)
                  AND M.[Active] = 1
           LEFT JOIN [system].[Financials] AS F
                  ON  F.[FinancialID] = M.[AlterID]
                  AND F.[FinancialType] = 1132
                  AND F.[Active] = 1
           -- Pazar grubunun ülkeleri kartındaki kodlardır (["AT","DE"]); ülke pazarının ülkesi kendisidir.
           OUTER APPLY (SELECT STRING_AGG(CONVERT(varchar(max), G.[GeographicID]), ',')
                                   WITHIN GROUP (ORDER BY G.[GeographicCode]) AS [CountryIDs]
                        FROM   [system].[Geographics] AS G
                        WHERE  G.[GeographicType] = 1112
                        AND    G.[Active] = 1
                        AND   (G.[GeographicID] = M.[GeographicID]
                               OR (M.[GeographicType] = 1123
                                   AND EXISTS (SELECT 1
                                               FROM   OPENJSON(IIF(ISJSON(M.[Details]) = 1, M.[Details], N'[]')) AS E
                                               WHERE  E.[type] = 1
                                               AND    E.[value] = G.[GeographicCode]
                                                          COLLATE DATABASE_DEFAULT)))) AS L;
END
GO

PRINT N'120_contract_entry: done.';

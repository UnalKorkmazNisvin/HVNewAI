/* ============================================================================
   HappyVerse - Rezervasyon, 4. aşama: masaüstü ekranları (28.12.2026)
   Tekrar çalıştırılabilir. Önce 129, 130 ve 131 çalışmış olmalıdır. Tablo değişmez; giriş ('BookingEntryOpen')
   kapalı kalır.

   Menü    : Reservations (10292), Reservations Monitor (10293) ve Reservation Entry (10294) 'bookings' ekranını açar;
             tipleri 0, 1 ve 2'dir. [system].[EntityFormID]('Bookings', tip) aynı formu verir (Sql\R001).
   İstemci : Ekranı tanıyan masaüstü sürümü gerekir. Menü, istemcilerde yeniden girişte değişir.
   Yordam  : [booking].[GetBookingChoicesList] - ekranların seçim listeleri ve girişin açık olup olmadığı
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Kind, ID, Code, Name satırları.
     @HotelID = 0 : Operator, Company (transfer firmaları), Hotel, Board, Currency, Market, Country, Service, Channel,
                    Reason, Title, Special, Invoicing ve EntryOpen (ID = 1: rezervasyon bu sistemde girilir)
     @HotelID > 0 : yalnızca o otelin odaları (Room)
   Yalnızca etkin tanımlar döner; eski kayıttaki pasif tanımın adı liste ve kartta gelir. */
CREATE OR ALTER PROCEDURE [booking].[GetBookingChoicesList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @HotelID  int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Liste ya da giriş formunu okuyabilen seçim listelerini de okur.
    IF NOT EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                   WHERE G.[Form] = 10292 AND G.[Grants] BETWEEN 10439 AND 10444)
        EXECUTE [system].[RequireGrant] @UserId, 10294, 10444;

    IF ISNULL(@HotelID, 0) > 0
    BEGIN
        SELECT 'Room' AS [Kind], R.[RoomID] AS [ID], ISNULL(R.[RoomCode], '') AS [Code],
               COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), R.[RoomCode], N'') AS [Name]
        FROM   [common].[Rooms] AS R
               OUTER APPLY [system].[CaptionTexts](R.[RoomName], @Language) AS N
        WHERE  R.[HotelID] = @HotelID
        AND    R.[Active] = 1
        AND    R.[Status] = 1
        ORDER BY R.[Order], [Name], R.[RoomID];

        RETURN;
    END;

    SELECT L.[Kind], L.[ID], L.[Code], L.[Name]
    FROM  (SELECT IIF(C.[CommonType] = 1156, 'Service', 'Board') AS [Kind], C.[CommonID] AS [ID],
                  ISNULL(C.[CommonCode], N'') AS [Code],
                  COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), C.[CommonCode], N'') AS [Name], C.[Order]
           FROM   [system].[Commons] AS C
                  OUTER APPLY [system].[CaptionTexts](C.[CommonName], @Language) AS N
           WHERE  C.[CommonType] IN (1151, 1156)
           AND    C.[Active] = 1
           AND    C.[Status] = 1
           UNION ALL
           SELECT 'Currency', F.[FinancialID], ISNULL(F.[FinancialCode], N''),
                  COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), F.[FinancialCode], N''), F.[Order]
           FROM   [system].[Financials] AS F
                  OUTER APPLY [system].[CaptionTexts](F.[FinancialName], @Language) AS N
           WHERE  F.[FinancialType] = 1132
           AND    F.[Active] = 1
           AND    F.[Status] = 1
           UNION ALL
           -- Pazar ülke (1112) ya da pazar grubu (1123) olabilir; gruplar başta.
           SELECT K.[Kind], G.[GeographicID], ISNULL(G.[GeographicCode], N''),
                  COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), G.[GeographicCode], N''),
                  IIF(K.[Type] = 1123, 0, 1)
           FROM   [system].[Geographics] AS G
                  OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS N
                  INNER JOIN (VALUES ('Market', 1112), ('Market', 1123), ('Country', 1112)) AS K ([Kind], [Type])
                          ON K.[Type] = G.[GeographicType]
           WHERE  G.[Active] = 1
           AND    G.[Status] = 1
           UNION ALL
           SELECT 'Operator', O.[OperatorID], ISNULL(O.[OperatorCode], N''),
                  COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), O.[OperatorCode], N''), 0
           FROM   [common].[Operators] AS O
                  OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
           WHERE  O.[Active] = 1
           AND    O.[Status] = 1
           UNION ALL
           SELECT 'Company', Y.[CompanyID], Y.[CompanyCode], Y.[CompanyName], 0
           FROM   [common].[Company] AS Y
           WHERE  Y.[CategoryID] = 10392
           AND    Y.[Active] = 1
           UNION ALL
           SELECT 'Hotel', H.[HotelID], ISNULL(H.[HotelCode], ''),
                  COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), H.[HotelCode], N''), 0
           FROM   [common].[Hotels] AS H
                  OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
           WHERE  H.[Active] = 1
           AND    H.[Status] = 1
           UNION ALL
           SELECT K.[Kind], K.[ID], N'', COALESCE(NULLIF(N.TextUser, N''), N.TextEN, N''), K.[ID]
           FROM  (VALUES ('Channel', 10018), ('Channel', 10019), ('Channel', 10020), ('Channel', 23283),
                         ('Channel', 23284),
                         ('Reason', 14952), ('Reason', 14953), ('Reason', 14954), ('Reason', 14955),
                         ('Reason', 14956), ('Reason', 14957), ('Reason', 14958), ('Reason', 14959),
                         ('Reason', 14960),
                         ('Title', 13078), ('Title', 13079), ('Title', 13080), ('Title', 13081),
                         ('Special', 15140), ('Special', 15141),
                         ('Invoicing', 15404), ('Invoicing', 15405), ('Invoicing', 15406)) AS K ([Kind], [ID])
                  INNER JOIN [system].[Captions] AS T
                          ON T.[CaptionID] = K.[ID]
                  OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
           UNION ALL
           SELECT 'EntryOpen', ISNULL(MAX(P.[IntValue]), 0), N'', N'', 0
           FROM   [system].[SystemParameters] AS P
           WHERE  P.[Code] = 'BookingEntryOpen') AS L
    ORDER BY L.[Kind], L.[Order], L.[Name], L.[ID];
END
GO

/* Menü: üç form da rezervasyon ekranını açar. */
UPDATE S
SET    [Details]         = CONCAT(N'{"screen":{"source":"cores","entity":"bookings","type":', V.[EntityType], N'}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 132',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10292, 0), (10293, 1), (10294, 2)) AS V ([FormID], [EntityType])
               ON V.[FormID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'bookings'
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[EntityType]);
GO

/* Kontrol: üç menü kaydı ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10292, 10293, 10294)
ORDER BY S.[SystemID];
GO

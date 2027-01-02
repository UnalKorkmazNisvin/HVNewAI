/* ============================================================================
   HappyVerse - modül dashboard'u kayıt sayıları: [excursion], [operation] ve [system].[GetEntityTypeCounts]
   (tek tanım). Tekrar çalıştırılabilir (CREATE OR ALTER). Numaralı script'lerin TAMAMINDAN SONRA çalışır.

   Neden ayrı dosya (11.12.2026): Bu üç yordam 019-069 arasındaki 20 script'te baştan yazılıyordu; eski bir
   script yeniden çalışınca sonraki tabloların dalı kayboluyordu. Yeni tablo için dal YALNIZCA buraya eklenir.
   [workspace].[GetEntityTypeCounts] tek tanımlıdır, 036_workspace_dashboard_counts.sql içinde kalır.
   Gövdeler son tanımlardan alınmıştır: excursion 069, operation 062, system 065.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [excursion].[GetEntityTypeCounts]
(
    @Entity varchar(40),
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Entity = 'ExcursionDetails'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[ExcursionDetails] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'PickUpTimes'
        SELECT ISNULL(CAST(T.[Types] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[PickUpTimes] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Types]), ());
    ELSE IF @Entity = 'GuideHotels'
        SELECT ISNULL(CAST(T.[Category] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[GuideHotels] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Category]), ());
    ELSE IF @Entity = 'Stops'
        SELECT ISNULL(CAST(T.[Status] AS int) + 1, 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[Stops] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Status]), ());
    ELSE IF @Entity = 'Cocktails'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[Cocktails] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'TourContracts'
        -- 1 alış, 2 satış kontratları; promosyonlar sayılmaz (150)
        SELECT IIF(T.[CategoryID] = 14604, 2, 1) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[TourContracts] AS T
        WHERE  T.[Active] = 1
        AND    T.[CategoryID] IN (14601, 14604)
        GROUP BY T.[CategoryID];
    ELSE IF @Entity = 'TicketSales'
        -- 0 Satış, 1 Turlar Gezgini: ikisi de geçerli satışların sayısını gösterir (152)
        SELECT V.[Type], (SELECT COUNT_BIG(*) FROM [excursion].[TicketSales] AS T
                          WHERE T.[Active] = 1 AND T.[Status] = 1) AS RecordCount
        FROM  (VALUES (0), (1)) AS V ([Type]);
    ELSE IF @Entity = 'TicketBooklets'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[TicketBooklets] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'TransferTasks'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[TransferTasks] AS T
        WHERE  T.[Active] = 1;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

CREATE OR ALTER PROCEDURE [operation].[GetEntityTypeCounts]
(
    @Entity varchar(40),
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Entity = 'Persons'
        SELECT V.[View] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[PersonViews]() AS V
               INNER JOIN [operation].[Persons] AS P
                       ON  P.[TypeID] = V.[TypeID]
                       AND P.[Active] = 1
        GROUP BY V.[View];
    ELSE IF @Entity = 'Operations'
        SELECT CAST(T.[Types] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Operations] AS T
        WHERE  T.[Active] = 1
        GROUP BY T.[Types];
    ELSE IF @Entity = 'Vehicles'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Vehicles] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'Regions'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Regions] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'Flights'
        SELECT CAST(T.[Types] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Flights] AS T
        WHERE  T.[Active] = 1
        GROUP BY T.[Types];
    ELSE IF @Entity = 'Parameters'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Parameters] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'AirportRegions'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[AirportRegions] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'SubRegions'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[SubRegions] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'RouteRegions'
        -- Tür başına (101 güzergah, 103 havalimanı; Sql\059) ve toplam (Type 0: türsüz ekranlar).
        SELECT ISNULL(CAST(T.[Type] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteRegions] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Type]), ());
    ELSE IF @Entity = 'RouteSubRegions'
        -- Tür başına (101 güzergah, 103 havalimanı; Sql\059) ve toplam (Type 0: türsüz ekranlar).
        SELECT ISNULL(CAST(T.[Type] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteSubRegions] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Type]), ());
    ELSE IF @Entity = 'RouteHotels'
        -- Tür başına (101 güzergah, 103 havalimanı; Sql\059) ve toplam (Type 0: türsüz ekranlar).
        SELECT ISNULL(CAST(T.[Type] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteHotels] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Type]), ());
    ELSE IF @Entity = 'Defaults'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Defaults] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'OperationTasks'
    BEGIN
        -- Bugünün sayıları (157): 1 bütün görevler, 2 transfer görevleri, 3 ve 4 uçaklar. Transfer Detayı sayı göstermez.
        DECLARE @Today     date = CONVERT(date, SYSDATETIMEOFFSET() AT TIME ZONE 'Turkey Standard Time');
        DECLARE @Transfers bigint = (SELECT COUNT_BIG(*) FROM [operation].[TransferTasks] AS T
                                     WHERE T.[TaskDate] = @Today AND T.[Active] = 1);
        DECLARE @Tours     bigint = (SELECT COUNT_BIG(*) FROM [excursion].[TransferTasks] AS T
                                     WHERE T.[TourDate] = @Today AND T.[Active] = 1);
        DECLARE @Flights   bigint = (SELECT COUNT_BIG(DISTINCT CONCAT(R.[Direction], '|', R.[FlightKey]))
                                     FROM   [operation].[TransferRows]() AS R
                                     WHERE  R.[FlightDate] = @Today);
        SELECT V.[Type], V.[RecordCount]
        FROM  (VALUES (1, @Transfers + @Tours), (2, @Transfers), (3, @Flights), (4, @Flights))
                  AS V ([Type], [RecordCount]);
    END
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

CREATE OR ALTER PROCEDURE [system].[GetEntityTypeCounts]
(
    @Entity varchar(40),
    @UserId int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Tam yetkili profil ve kullanıcıları, tam yetkili olmayanların sayılarına girmez.
    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    IF @Entity = 'System'
        SELECT T.[Type] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[System] AS T
        WHERE  T.[Active] = 1
        AND    (@IsSuper = 1 OR NOT (T.[Type] = 1021 AND T.[SystemID] = @SuperProfile))
        GROUP BY T.[Type];
    ELSE IF @Entity = 'Captions'
        SELECT CAST(T.[CaptionType] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Captions] AS T WHERE T.[Active] = 1 GROUP BY T.[CaptionType];
    ELSE IF @Entity = 'Commons'
        SELECT T.[CommonType] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Commons] AS T WHERE T.[Active] = 1 GROUP BY T.[CommonType];
    ELSE IF @Entity = 'Geographics'
        SELECT CAST(T.[GeographicType] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Geographics] AS T WHERE T.[Active] = 1 GROUP BY T.[GeographicType];
    ELSE IF @Entity = 'Financials'
        SELECT T.[FinancialType] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Financials] AS T WHERE T.[Active] = 1 GROUP BY T.[FinancialType];
    ELSE IF @Entity = 'Users'
        -- [Type] = kullanıcı grubu ([system].[UserGroupOf]): her kullanıcı ekranının kendi sayısı.
        SELECT [system].[UserGroupOf](T.[ProfileID]) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Users] AS T
        WHERE  T.[Active] = 1
        AND    (@IsSuper = 1 OR T.[ProfileID] <> @SuperProfile)
        GROUP BY [system].[UserGroupOf](T.[ProfileID]);
    ELSE IF @Entity = 'UsersGrants'
        SELECT CAST(T.[Type] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[UsersGrants] AS T WHERE T.[Active] = 1 GROUP BY T.[Type];
    ELSE IF @Entity = 'EntityForms'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[EntityForms] AS T;
    ELSE IF @Entity = 'Company'
        -- [common] şeması: şirketler türe (Category) göre alt tanımlara ayrılır.
        SELECT CAST(T.[Category] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Company] AS T WHERE T.[Active] = 1 GROUP BY T.[Category];
    ELSE IF @Entity = 'Compania'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Compania] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Operators'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Operators] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Hotels'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Hotels] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Contracts'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [contract].[Contracts] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Bookings'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [booking].[Bookings] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'HotelFactsheets'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[HotelFactsheets] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Rooms'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Rooms] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Excursions'
        -- Ürün kartları ürün tipine (CategoryID: ProductTypes seti) göre alt tanımlara ayrılır.
        SELECT T.[CategoryID] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Excursions] AS T WHERE T.[Active] = 1 GROUP BY T.[CategoryID];
    ELSE IF @Entity IN ('Tasks', 'Events', 'Notes', 'Lists', 'Contacts', 'Notifications')
        -- Workspace: sayılar kullanıcıya göredir (kişisel kayıtlar, atananlar); 036_workspace_dashboard_counts.sql
        EXECUTE [workspace].[GetEntityTypeCounts] @Entity, @UserId;
    ELSE IF @Entity IN ('Persons', 'Operations', 'Vehicles', 'Flights', 'Parameters', 'Defaults', 'Regions',
                        'SubRegions', 'AirportRegions', 'RouteRegions', 'RouteSubRegions', 'RouteHotels')
        -- [operation] şeması: sayılar [operation].[GetEntityTypeCounts] içindedir (019, 051 ve sonrası); orada
        -- dalı olmayan tablo boş sonuç döner. Yeni operation tablosu için yalnızca o yordama dal eklenir.
        EXECUTE [operation].[GetEntityTypeCounts] @Entity, @UserId;
    ELSE IF @Entity IN ('ExcursionDetails', 'PickUpTimes', 'GuideHotels', 'Cocktails', 'Stops', 'TourContracts',
                       'TicketSales', 'TicketBooklets', 'TransferTasks')
        -- [excursion] şeması: sayılar [excursion].[GetEntityTypeCounts] içindedir (065 ve sonrası); orada dalı
        -- olmayan tablo boş sonuç döner. Yeni excursion tablosu için o yordama dal ve bu listeye ad eklenir.
        EXECUTE [excursion].[GetEntityTypeCounts] @Entity, @UserId;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO



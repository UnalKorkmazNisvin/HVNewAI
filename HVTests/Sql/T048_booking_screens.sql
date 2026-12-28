/* ============================================================================
   HappyVerse - SQL kabul testi T048: rezervasyon ekranları (Sql\132)
   Kalıcı değişiklik bırakmaz: yetki denemesi transaction içinde yapılır ve ROLLBACK ile geri alınır.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T048_booking_screens.sql
   Kapsam:
     - Menü    : 10292, 10293 ve 10294 'bookings' ekranını açar; tipleri EntityFormID ile aynı formu verir
     - Seçimler: bütün listeler doludur, metinsiz satır yoktur; otel verilince yalnızca odaları döner; yetkisiz 403
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DROP TABLE IF EXISTS #Choices;
CREATE TABLE #Choices ([Kind] varchar(20), [ID] int, [Code] nvarchar(60), [Name] nvarchar(400));

DECLARE @Results TABLE ([TestNo] int IDENTITY(1, 1) NOT NULL, [Test] nvarchar(200) NOT NULL,
                        [Expected] nvarchar(400) NULL, [Actual] nvarchar(400) NULL);
DECLARE @User int, @HotelID int, @Actual nvarchar(400), @Message nvarchar(4000);

INSERT @Results ([Test], [Expected], [Actual])
SELECT CONCAT(N'Menu ', V.[FormID]), CONCAT(N'cores bookings ', V.[EntityType], N' ', V.[FormID]),
       CONCAT(M.[Source], N' ', M.[Entity], N' ', M.[EntityType], N' ',
              [system].[EntityFormID]('Bookings', V.[EntityType]))
FROM  (VALUES (10292, 0), (10293, 1), (10294, 2)) AS V ([FormID], [EntityType])
       OUTER APPLY (SELECT JSON_VALUE(J.[Json], '$.screen.source') AS [Source],
                           JSON_VALUE(J.[Json], '$.screen.entity') AS [Entity],
                           JSON_VALUE(J.[Json], '$.screen.type')   AS [EntityType]
                    FROM   [system].[System] AS S
                           CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
                    WHERE  S.[SystemID] = V.[FormID]) AS M;

BEGIN TRANSACTION;

-- Uydurma kullanıcı: gerçek kullanıcının yetki satırlarına dokunulmaz. -1 numaralı profil yoktur.
SELECT @User = MAX(U.[UsersID]) + 1 FROM [system].[Users] AS U;
INSERT INTO [system].[Users] ([UsersID], [FirstName], [LastName], [FullName], [LoginName], [ProfileID])
VALUES (@User, N'T048', N'USER', N'T048 USER', N't048-user@test.invalid', -1);

BEGIN TRY
    SET @Actual = N'OK';
    EXECUTE [booking].[GetBookingChoicesList] @UserId = @User;
END TRY
BEGIN CATCH
    SET @Actual = CONVERT(nvarchar(20), ERROR_NUMBER());
END CATCH;
INSERT @Results ([Test], [Expected], [Actual]) VALUES (N'Choices without a grant', N'50403', @Actual);

INSERT INTO [system].[UsersGrants] ([Type], [User], [Form], [SysType], [Grants], [Status], [Active])
VALUES (1031, @User, 10292, 1013, 10444, 1, 1);
INSERT INTO #Choices ([Kind], [ID], [Code], [Name])
EXECUTE [booking].[GetBookingChoicesList] @UserId = @User;

INSERT @Results ([Test], [Expected], [Actual])
SELECT CONCAT(N'Choices: ', V.[Kind]), N'filled', IIF(EXISTS (SELECT 1 FROM #Choices AS C WHERE C.[Kind] = V.[Kind]),
                                                     N'filled', N'empty')
FROM  (VALUES ('Operator'), ('Company'), ('Hotel'), ('Board'), ('Currency'), ('Market'), ('Country'), ('Service'),
              ('Channel'), ('Reason'), ('Title'), ('Special'), ('Invoicing'), ('EntryOpen')) AS V ([Kind]);
INSERT @Results ([Test], [Expected], [Actual])
SELECT N'Choices: rows without a name', N'0', CONVERT(nvarchar(20), COUNT(*))
FROM   #Choices AS C
WHERE  C.[Kind] <> 'EntryOpen' AND ISNULL(C.[Name], N'') = N'';
INSERT @Results ([Test], [Expected], [Actual])
SELECT N'Choices: the same row twice', N'0', CONVERT(nvarchar(20), COUNT(*))
FROM  (SELECT 1 AS [One] FROM #Choices AS C GROUP BY C.[Kind], C.[ID] HAVING COUNT(*) > 1) AS X;

SELECT TOP (1) @HotelID = R.[HotelID]
FROM   [common].[Rooms] AS R
WHERE  R.[Active] = 1 AND R.[Status] = 1
ORDER BY R.[RoomID];
DELETE FROM #Choices;
INSERT INTO #Choices ([Kind], [ID], [Code], [Name])
EXECUTE [booking].[GetBookingChoicesList] @UserId = @User, @HotelID = @HotelID;
INSERT @Results ([Test], [Expected], [Actual])
SELECT N'Choices: rooms of the hotel',
       CONCAT((SELECT COUNT(*) FROM [common].[Rooms] AS R
               WHERE  R.[HotelID] = @HotelID AND R.[Active] = 1 AND R.[Status] = 1), N' Room'),
       CONCAT(COUNT(*), N' ', MAX(C.[Kind]))
FROM   #Choices AS C;

ROLLBACK TRANSACTION;

SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], IIF(R.[Expected] = R.[Actual], N'OK', N'FAILED') AS [Result]
FROM   @Results AS R
ORDER BY R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results AS R WHERE ISNULL(R.[Actual], N'') <> R.[Expected]);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T048: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T048: all ', @Total, N' tests passed.');

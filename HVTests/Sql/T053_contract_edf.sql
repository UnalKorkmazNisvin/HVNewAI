/* ============================================================================
   HappyVerse - SQL kabul testi T053: EDF & Giata Control (Sql\146)
   Yalnızca okur; EDF listesine ekleme denemesi geri alınır. Çok aksiyonlu kontratın belgesi büyüktür;
   test bir dakikayı bulabilir ve hangi adımda olduğunu yazar.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T053_contract_edf.sql
   Kapsam (yayındaki aktarılan kontratlardan en çok odası, en çok aksiyonu ve en yeni revizyonu olan
   birer fiyat x 3 belge; en çok 9 belge):
     - Yetki     : bilinmeyen kullanıcı 403, olmayan fiyat 404, geçersiz belge 400 alır
     - Yapı      : her belge geçerli XML'dir; içindeki oda sayısı bildirilen oda sayısıdır
     - Fiyatlar  : odanın her döneminin bir baz fiyatı vardır, hiçbir oda atlanmaz
     - Çocuk yaşı: 1125, 1126 ve 1127'de çocuk 2 yaşından başlar
     - Desenler  : her odanın deseni kontratın gün sayısı x hane sayısı uzunluğundadır
     - EDF listesi: aktarılan otel eklenir, ikinci kez eklenmez
   ============================================================================ */
/* Aynı pencerede önceki çalışmadan kalan geçici tablolar */
DROP TABLE IF EXISTS #Picks, #Documents, #Parsed;
GO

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
DECLARE @Message nvarchar(4000);
DECLARE @Error   int;
DECLARE @Actual  int;

/* Okuma ve listeye ekleme yetkisi olan bir kullanıcı */
DECLARE @User int = (SELECT MIN(U.[UsersID])
                     FROM   [system].[Users] AS U
                     WHERE  EXISTS (SELECT 1 FROM [system].[UserGrantRows](U.[UsersID]) AS G
                                    WHERE G.[Form] = 10249 AND G.[Grants] BETWEEN 10439 AND 10441));

INSERT @Results VALUES (N'A user can add hotels to the EDF list', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));
INSERT @Results VALUES (N'The form number is defined', N'10249', [system].[EntityFormID]('EdfContracts', 0),
                        IIF([system].[EntityFormID]('EdfContracts', 0) = 10249
                            AND [system].[EntityFormID]('EdfHotels', 0) = 10249, 1, 0));

/* ---------- Yetki ve ret ---------- */
SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetEdfDocumentsList] @UserId = -1, @RevisionID = 1, @OperatorID = 1127;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read a document', N'50403', @Error, IIF(@Error = 50403, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetEdfDocumentsList] @UserId = @User, @RevisionID = -1, @OperatorID = 1127;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown price is refused', N'50404', @Error, IIF(@Error = 50404, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetEdfDocumentsList] @UserId = @User, @RevisionID = 1, @OperatorID = 1127, @Document = 9;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown document is refused', N'50400', @Error, IIF(@Error = 50400, 1, 0));

/* ---------- Belgeler ---------- */
CREATE TABLE #Picks ([RevisionID] int NOT NULL, [ContractID] int NOT NULL, [OperatorID] int NOT NULL,
                     PRIMARY KEY ([RevisionID], [OperatorID]));
CREATE TABLE #Documents
(
    [RevisionID] int, [ContractID] int, [OperatorID] int, [Document] tinyint,
    [HotelName]  nvarchar(400) COLLATE DATABASE_DEFAULT, [TruvaID] int, [RoomCount] int,
    [XmlText]    nvarchar(max) COLLATE DATABASE_DEFAULT
);
DECLARE @Batch nvarchar(max);
DECLARE @Start datetime2(3);
DECLARE @Picks int;

BEGIN TRY
    INSERT #Picks ([RevisionID], [ContractID], [OperatorID])
    SELECT X.[RevisionID], X.[ContractID], X.[OperatorID]
    FROM  (SELECT R.[RevisionID], R.[ContractID], S.[OperatorID],
                  ROW_NUMBER() OVER (ORDER BY N.[Rooms] DESC, R.[RevisionID], S.[OperatorID])      AS [ByRooms],
                  ROW_NUMBER() OVER (ORDER BY N.[Actions] DESC, R.[RevisionID], S.[OperatorID])    AS [ByActions],
                  ROW_NUMBER() OVER (ORDER BY R.[RevisionNo] DESC, R.[RevisionID], S.[OperatorID]) AS [ByRevision]
           FROM   [contract].[ContractRevisions] AS R
                  INNER JOIN [contract].[Contracts] AS C
                          ON  C.[ContractID] = R.[ContractID]
                          AND C.[Active] = 1
                  INNER JOIN [common].[Hotels] AS H
                          ON  H.[HotelID] = C.[HotelID]
                          AND JSON_QUERY(IIF(ISJSON(H.[Commons]) = 1, H.[Commons], N'{}'), N'$.commonaddress')
                              IS NOT NULL
                  INNER JOIN [contract].[ContractShares] AS S
                          ON  S.[ContractID] = C.[ContractID]
                          AND S.[Active] = 1
                  INNER JOIN [contract].[EdfOperators]() AS O
                          ON O.[OperatorID] = S.[OperatorID]
                  CROSS APPLY (SELECT (SELECT COUNT(*) FROM [contract].[ContractRoomShares] AS K
                                       WHERE  K.[ContractID] = C.[ContractID] AND K.[OperatorID] = S.[OperatorID]
                                       AND    K.[IsOpen] = 1 AND K.[IsExporting] = 1 AND K.[Active] = 1) AS [Rooms],
                                      (SELECT COUNT(*) FROM [contract].[ContractActions] AS A
                                       WHERE  A.[ContractID] = C.[ContractID] AND A.[Active] = 1
                                       AND    A.[SalesTo] > GETDATE()) AS [Actions]) AS N
           WHERE  R.[Active] = 1
           AND    R.[Status] = 1
           AND    N.[Rooms] > 0) AS X
    WHERE  X.[ByRooms] = 1
    OR     X.[ByActions] = 1
    OR     X.[ByRevision] = 1;
    SET @Picks = @@ROWCOUNT;

    SELECT @Batch = STRING_AGG(CONVERT(nvarchar(max), CONCAT(
                        N'RAISERROR (N''T053: price ', P.[RevisionID], N', operator ', P.[OperatorID],
                        N', document ', D.[Document], N''', 0, 1) WITH NOWAIT; ',
                        N'INSERT #Documents EXECUTE [contract].[GetEdfDocumentsList] @User, ''EN'', ', P.[RevisionID],
                        N', ', P.[OperatorID], N', ', D.[Document], N';')), N' ')
    FROM   #Picks AS P
           CROSS JOIN (VALUES (1), (2), (3)) AS D ([Document]);
    SET @Start = SYSDATETIME();
    EXECUTE sys.sp_executesql @Batch, N'@User int', @User = @User;
    SET @Actual = DATEDIFF(MILLISECOND, @Start, SYSDATETIME()) / NULLIF(@Picks * 3, 0);
    INSERT @Results VALUES (N'A document is prepared in time (average ms)', N'< 2000', @Actual,
                            IIF(@Actual < 2000, 1, 0));

    RAISERROR (N'T053: checking the documents', 0, 1) WITH NOWAIT;

    /* encoding="UTF-8" bildirimi nvarchar metinde xml'e çevrilemez; bildirim atlanır. */
    SELECT D.[RevisionID], D.[ContractID], D.[OperatorID], D.[Document], D.[RoomCount],
           TRY_CONVERT(xml, STUFF(D.[XmlText], 1, CHARINDEX(N'?>', D.[XmlText]) + 1, N'')) AS [Xml]
    INTO   #Parsed
    FROM   #Documents AS D;

    SELECT @Actual = COUNT(P.[Xml]) FROM #Parsed AS P;
    INSERT @Results VALUES (N'Every document is well formed', @Picks * 3, @Actual,
                            IIF(@Actual = @Picks * 3 AND @Picks > 0, 1, 0));

    SELECT @Actual = COUNT(*)
    FROM   #Parsed AS P
           CROSS APPLY (SELECT P.[Xml].value('count(//*:Room) + count(//*:MinStays) + count(//*:Allotments)', 'int')
                                   AS [Rooms]) AS X
    WHERE  X.[Rooms] <> P.[RoomCount];
    INSERT @Results VALUES (N'Every room is in the document', 0, @Actual, IIF(@Actual = 0, 1, 0));

    /* Bu operatörlerde bebek yaşı 1,99'dur: çocuk 2 yaşından başlar. */
    SELECT @Actual = COUNT(*)
    FROM   #Parsed AS P
           CROSS APPLY P.[Xml].nodes('//*:Children[@MinAge < 2]') AS N ([Item])
    WHERE  P.[Document] = 1
    AND    P.[OperatorID] IN (1125, 1126, 1127);
    INSERT @Results VALUES (N'Children start at the age of 2 (1125, 1126, 1127)', 0, @Actual, IIF(@Actual = 0, 1, 0));

    WITH Sections AS
    (
        SELECT P.[RevisionID], R.[Room].value('count(.//*:Section)', 'int') AS [Sections]
        FROM   #Parsed AS P
               CROSS APPLY P.[Xml].nodes('//*:Room') AS R ([Room])
        WHERE  P.[Document] = 1
    )
    SELECT @Actual = COUNT(*)
    FROM   Sections AS S
    WHERE  S.[Sections] NOT IN (0, (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS D
                                    WHERE D.[RevisionID] = S.[RevisionID] AND D.[Active] = 1));
    INSERT @Results VALUES (N'A priced room has one base price per period', 0, @Actual, IIF(@Actual = 0, 1, 0));

    SELECT @Actual = COUNT(*)
    FROM   #Parsed AS P
           INNER JOIN [contract].[ContractRevisions] AS F
                   ON  F.[ContractID] = P.[ContractID]
                   AND F.[RevisionNo] = 0
                   AND F.[Active] = 1
           CROSS APPLY P.[Xml].nodes('//*[@Pattern]') AS N ([Item])
    WHERE  LEN(N.[Item].value('@Pattern', 'nvarchar(max)'))
           <> (DATEDIFF(DAY, F.[DateFrom], F.[DateTo]) + 1) * N.[Item].value('@PatternLength', 'int');
    INSERT @Results VALUES (N'The patterns cover every day of the contract', 0, @Actual, IIF(@Actual = 0, 1, 0));
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH

INSERT @Results VALUES (N'The documents are prepared without an error', N'', ISNULL(@Message, N''),
                        IIF(@Message IS NULL, 1, 0));

/* ---------- EDF listesi (geri alınır) ---------- */
DECLARE @Hotel int = (SELECT MIN(H.[HotelID])
                      FROM   [common].[Hotels] AS H
                      WHERE  H.[Active] = 1
                      AND    H.[Status] = 1
                      AND    H.[TruvaID] > 0
                      AND    NOT EXISTS (SELECT 1 FROM [common].[EDFHotels] AS E WHERE E.[TruvaID] = H.[TruvaID]));
DECLARE @Hotels nvarchar(100) = CONCAT(N'[', @Hotel, N',', @Hotel, N']');
DECLARE @Saved  TABLE ([ItemID] int, [RequestResult] int);

IF @Hotel IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT @Saved EXECUTE [common].[CrudEdfHotels] 0, @Hotels, @User, 'T053', 'CREATE';
        INSERT @Saved EXECUTE [common].[CrudEdfHotels] 0, @Hotels, @User, 'T053', 'CREATE';
        SET @Message = (SELECT STRING_AGG(CONVERT(nvarchar(20), S.[ItemID]), N',') WITHIN GROUP (ORDER BY S.[ItemID])
                        FROM   @Saved AS S);
    END TRY
    BEGIN CATCH
        SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT @Results VALUES (N'A hotel is added to the EDF list only once', N'0,1', @Message,
                            IIF(@Message = N'0,1', 1, 0));
END;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T053: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T053: all ', @Total, N' tests passed.');
GO

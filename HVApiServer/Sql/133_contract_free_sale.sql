/* ============================================================================
   HappyVerse - Kontrat: serbest satış işareti (Contracts.IsFreeSale) için geçiş yordamı (28.12.2026)
   Tekrar çalıştırılabilir. Önce 093 (IsFreeSale kolonu) ve 106 çalışmış olmalıdır. Script hiçbir kontratı işaretlemez.

   Neden : Kontrat girişi kapalıyken ('ContractEntryOpen' = 0) işaret ekrandan konamaz, eski sistemde de karşılığı
           yoktur. İşaretsiz kontratta 0 kontenjan "yer yok" demektir, satış istek olur. 094 yeniden çalışınca var
           olan kontratın işaretine dokunmaz.
   Kullanım:
     EXECUTE [contract].[MarkFreeSaleContracts];                                       -- aday listesi
     EXECUTE [contract].[MarkFreeSaleContracts] @ContractIDs = '101,102';              -- ne olacağını gösterir
     EXECUTE [contract].[MarkFreeSaleContracts] @ContractIDs = '101,102', @Apply = 1;  -- işaretler
     Geri almak için aynı çağrıya @IsFreeSale = 0 eklenir.
   Sıra  : son kontrat ve kontenjan aktarımından sonra, 'BookingEntryOpen' açılmadan önce. Satış belleği değişen
           kontratı kendisi yeniden okur.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Aday: bugün ve sonrasında yayında revizyonu olan, bugünden sonraki kontenjan günlerinin hepsinde sayısı 0 ya da 99
   (eskide serbest satış) olan kontrat; operatöre özel satırlar da sayılır. Kontenjan satırı olmayan kontrat aday
   değildir: işaret, günü olmayan kontratta satışı açmaz.
     Days       : kontenjan satırı (oda x gün); Days99: 99 olanlar; StoppedDays: satışı kapalı olanlar
     SoldNights : o günlerde satılmış oda gecesi; 0 kontenjanda satış varsa kontrat serbest satılıyordur
     IsSelected : @ContractIDs içinde
   Aday olmayan numara işaretlenmez (422); hiçbir satır yazılmaz. */
CREATE OR ALTER PROCEDURE [contract].[MarkFreeSaleContracts]
(
    @ContractIDs varchar(max) = NULL,
    @IsFreeSale  tinyint      = 1,
    @Apply       bit          = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Message nvarchar(2000), @Rows int;

    CREATE TABLE #Selected ([ContractID] int NOT NULL PRIMARY KEY);
    CREATE TABLE #Candidates ([ContractID] int NOT NULL PRIMARY KEY, [Days] int NOT NULL, [Days99] int NOT NULL,
                              [StoppedDays] int NOT NULL, [SoldNights] int NOT NULL);

    IF ISNULL(@IsFreeSale, 9) > 1
        EXECUTE [system].[RaiseError] 400, 0, N'@IsFreeSale must be 0 or 1.';
    IF EXISTS (SELECT 1 FROM STRING_SPLIT(@ContractIDs, ',') AS V
               WHERE TRIM(V.[value]) <> '' AND TRY_CONVERT(int, V.[value]) IS NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'@ContractIDs must be contract numbers separated by commas.';

    INSERT INTO #Selected ([ContractID])
    SELECT DISTINCT TRY_CONVERT(int, V.[value])
    FROM   STRING_SPLIT(@ContractIDs, ',') AS V
    WHERE  TRIM(V.[value]) <> '';

    IF @Apply = 1 AND NOT EXISTS (SELECT 1 FROM #Selected)
        EXECUTE [system].[RaiseError] 400, 0, N'Give the contracts in @ContractIDs.';

    -- Kontenjan tablosu otel, operatör ve gün sırasındadır; genel satır (0) ve kontratın operatörleri ayrı aranır.
    INSERT INTO #Candidates ([ContractID], [Days], [Days99], [StoppedDays], [SoldNights])
    SELECT C.[ContractID], COUNT(*), SUM(IIF(A.[Allotment] = 99, 1, 0)), SUM(IIF(A.[IsStopped] = 1, 1, 0)),
           SUM(CONVERT(int, A.[Sold]))
    FROM   [contract].[Contracts] AS C
           CROSS APPLY (SELECT 0 AS [OperatorID]
                        UNION
                        SELECT C.[OperatorID]
                        UNION
                        SELECT S.[OperatorID]
                        FROM   [contract].[ContractShares] AS S
                        WHERE  S.[ContractID] = C.[ContractID]
                        AND    S.[Active] = 1) AS O
           INNER JOIN [contract].[Allotments] AS A
                   ON  A.[HotelID] = C.[HotelID]
                   AND A.[OperatorID] = O.[OperatorID]
                   AND A.[StayDate] >= @Today
                   AND A.[ContractID] = C.[ContractID]
    WHERE  C.[Active] = 1
    AND    EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                   WHERE  R.[ContractID] = C.[ContractID] AND R.[Active] = 1 AND R.[Status] = 1
                   AND    R.[DateTo] >= @Today)
    GROUP BY C.[ContractID]
    HAVING SUM(IIF(A.[Allotment] IN (0, 99), 0, 1)) = 0
    OPTION (RECOMPILE);

    -- İşareti geri almak için kontratın hâlâ aday olması gerekmez.
    SELECT @Message = STRING_AGG(CONVERT(nvarchar(20), S.[ContractID]), N', ')
    FROM  (SELECT TOP (20) X.[ContractID]
           FROM   #Selected AS X
           WHERE  NOT EXISTS (SELECT 1 FROM [contract].[Contracts] AS C
                              WHERE  C.[ContractID] = X.[ContractID]
                              AND    C.[Active] = 1
                              AND   (@IsFreeSale = 0
                                     OR EXISTS (SELECT 1 FROM #Candidates AS K
                                                WHERE K.[ContractID] = X.[ContractID])))
           ORDER BY X.[ContractID]) AS S;
    IF @Message IS NOT NULL
    BEGIN
        SET @Message = CONCAT(N'These contracts are not in the candidate list: ', @Message);
        EXECUTE [system].[RaiseError] 422, 0, @Message;
    END;

    IF @Apply = 1
    BEGIN
        UPDATE C
        SET    [IsFreeSale] = @IsFreeSale, [UpdatedBy] = 0, [UpdatedTerminal] = 'SCRIPT 133',
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[Contracts] AS C
               INNER JOIN #Selected AS S
                       ON S.[ContractID] = C.[ContractID]
        WHERE  C.[IsFreeSale] <> @IsFreeSale;
        SET @Rows = @@ROWCOUNT;
        PRINT CONCAT(@Rows, N' contracts were changed.');
    END
    ELSE
        PRINT N'Nothing was changed (@Apply = 0).';

    SELECT C.[ContractID], H.[HotelCode], HN.[TextEN] AS [HotelName], O.[OperatorCode], S.[CommonCode] AS [Season],
           IIF(U.[TextEN] = N'', CONVERT(nvarchar(20), C.[UsageID]), U.[TextEN]) AS [Usage], R.[DateFrom], R.[DateTo],
           K.[Days], K.[Days99], K.[StoppedDays], K.[SoldNights], C.[IsFreeSale],
           IIF(X.[ContractID] IS NULL, 0, 1) AS [IsSelected]
    FROM   [contract].[Contracts] AS C
           LEFT JOIN #Candidates AS K
                  ON K.[ContractID] = C.[ContractID]
           LEFT JOIN #Selected AS X
                  ON X.[ContractID] = C.[ContractID]
           LEFT JOIN [contract].[ContractRevisions] AS R
                  ON  R.[ContractID] = C.[ContractID]
                  AND R.[RevisionNo] = 0
                  AND R.[Active] = 1
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], 'EN') AS HN
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = C.[OperatorID]
           LEFT JOIN [system].[Commons] AS S
                  ON S.[CommonID] = C.[SeasonID]
           LEFT JOIN [system].[Captions] AS T
                  ON T.[CaptionID] = C.[UsageID]
           OUTER APPLY (SELECT ISNULL(MAX(Z.[TextEN]), N'') AS [TextEN]
                        FROM   [system].[CaptionTexts](T.[CaptionName], 'EN') AS Z) AS U
    WHERE  K.[ContractID] IS NOT NULL
    OR     X.[ContractID] IS NOT NULL
    ORDER BY K.[SoldNights] DESC, HN.[TextEN], C.[ContractID];
END
GO

EXECUTE [contract].[MarkFreeSaleContracts];
GO

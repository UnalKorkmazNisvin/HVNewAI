/* ============================================================================
   HappyVerse - Silinen kontratı ve revizyonu geri alma (form 10240 Contract Entry; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 093 (bu değişiklikle birlikte), 096, 107 ve 115 çalışmış olmalıdır.

   Silme kaydı yok etmez, Active = 9 yapar (093). Geri alma aynı kaydı yeniden açar: numarası, revizyonları, dönemleri,
   odaları, fiyatları ve aksiyonları silinmeden önceki halleriyle durur.
   Kapsam : kontratla birlikte (aynı transaction'da) silinen revizyon, paylaşım, ülke ve iptal koşulu geri gelir;
            kontrat silinmeden önce tek tek silinmiş olanlar silinmiş kalır. Aynı transaction'da değişen satırların
            [ValidFrom] değeri aynıdır (temporal tablo).
   Durum  : kayıt silinmeden önceki durumuyla döner; yayındaysa yeniden satılır. Bu arada yerine başka bir kontrat ya
            da revizyon yayına alınmışsa 409 döner (093 RequireValidContract; eski sistemdeki gibi).
   Liste  : yalnızca bu sistemde silinenler. Eski sistemde silinip aktarımla (094) kapanan kontrat (UpdatedBy = 0)
            burada görünmez; geçişe kadar eski sistemde geri alınır.
   Yetki  : listede 10240 okuma, geri almada 10240 Delete. 'ContractEntryOpen' = 0 iken geri alma 422 döner.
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
                (1856, N'New Revision', N'Yeni Revizyon'),
                (1857, N'Source Revision', N'Kaynak Revizyon'),
                (1858, N'Deleted Contracts', N'Silinmiş Kontratlar'),
                (1859, N'Restore', N'Geri Al'),
                (1860, N'Deleted By', N'Silen'),
                (1861, N'Deleted At', N'Silinme Zamanı')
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
    AND    [Order] BETWEEN 1856 AND 1861
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Silinen kontratlar (RevisionID 0) ve duran kontratların silinen revizyonları; son silinen başta. DeletedAt UTC'dir.
   Tarihler ve durum: kontratta ilk fiyatın, revizyonda kendisinindir. @Search: otel, operatör ya da
   kontrat numarası. */
CREATE OR ALTER PROCEDURE [contract].[GetDeletedContractsList]
(
    @UserId   int,
    @Language varchar(3)    = 'EN',
    @Search   nvarchar(100) = NULL,
    @Page     int           = NULL,
    @PageSize int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, 100, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint) * @Size);
    DECLARE @Like nvarchar(210) = NULL;

    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    WITH Deleted AS
    (
        SELECT C.[ContractID], 0 AS [RevisionID], F.[RevisionID] AS [DatesID], C.[UpdatedBy], C.[UpdatedAt]
        FROM   [contract].[Contracts] AS C
               INNER JOIN [contract].[ContractRevisions] AS F
                       ON  F.[ContractID] = C.[ContractID]
                       AND F.[RevisionNo] = 0
                       AND F.[Active] = 9
                       AND F.[ValidFrom] = C.[ValidFrom]
        WHERE  C.[Active] = 9
        AND    C.[UpdatedBy] > 0
        UNION ALL
        SELECT R.[ContractID], R.[RevisionID], R.[RevisionID], R.[UpdatedBy], R.[UpdatedAt]
        FROM   [contract].[ContractRevisions] AS R
               INNER JOIN [contract].[Contracts] AS C
                       ON  C.[ContractID] = R.[ContractID]
                       AND C.[Active] = 1
        WHERE  R.[Active] = 9
        AND    R.[RevisionNo] > 0
        AND    R.[UpdatedBy] > 0
    )
    SELECT D.[ContractID], D.[RevisionID], R.[RevisionNo],
           ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName],
           ISNULL(O.[OperatorCode], N'') AS [OperatorCode], ISNULL(S.[CommonCode], N'') AS [SeasonCode],
           ISNULL(B.[CommonCode], N'') AS [BoardCode], ISNULL(F.[FinancialCode], N'') AS [CurrencyCode], C.[UsageID],
           R.[DateFrom], R.[DateTo], R.[SalesFrom], R.[SalesTo], R.[Status],
           ISNULL(U.[FullName], N'') AS [DeletedByName], D.[UpdatedAt] AS [DeletedAt],
           ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'ContractEntryOpen'), 0) AS [EntryOpen],
           COUNT(*) OVER () AS [TotalCount]
    FROM   Deleted AS D
           INNER JOIN [contract].[Contracts] AS C
                   ON C.[ContractID] = D.[ContractID]
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON R.[RevisionID] = D.[DatesID]
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = C.[OperatorID]
           LEFT JOIN [system].[Commons] AS S
                  ON S.[CommonID] = C.[SeasonID]
           LEFT JOIN [system].[Commons] AS B
                  ON B.[CommonID] = C.[BoardID]
           LEFT JOIN [system].[Financials] AS F
                  ON F.[FinancialID] = C.[CurrencyID]
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = D.[UpdatedBy]
    WHERE  @Like IS NULL
    OR     HN.TextEN LIKE @Like ESCAPE N'\'
    OR     HN.TextUser LIKE @Like ESCAPE N'\'
    OR     H.[HotelCode] LIKE @Like ESCAPE N'\'
    OR     O.[OperatorCode] LIKE @Like ESCAPE N'\'
    OR     D.[ContractID] = TRY_CONVERT(int, @Search)
    ORDER BY D.[UpdatedAt] DESC, D.[ContractID] DESC, D.[RevisionID]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;
END
GO

/* @Request: yalnızca UPDATE; silinen kaydı geri alır. @RevisionID verilmezse (0) kontratı, verilirse duran kontratın o
   revizyonunu. */
CREATE OR ALTER PROCEDURE [contract].[CrudDeletedContracts]
(
    @ContractID   int,
    @RevisionID   int         = 0,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @HotelID   int = NULL;
    DECLARE @BuyingID  int = NULL;
    DECLARE @Message   nvarchar(1000);
    DECLARE @Active    tinyint;
    DECLARE @DeletedAt datetime2(7);
    DECLARE @Now       datetime2(7) = SYSUTCDATETIME();

    IF ISNULL(@Request, '') <> 'UPDATE'
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be UPDATE.';

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10441;
    EXECUTE [contract].[RequireEntryOpen];

    SET @RevisionID = ISNULL(@RevisionID, 0);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @HotelID = C.[HotelID]
        FROM   [contract].[Contracts] AS C
        WHERE  C.[ContractID] = @ContractID;

        IF @HotelID IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        EXECUTE [contract].[LockContractHotel] @ContractID, @HotelID;

        SELECT @Active    = C.[Active],
               @BuyingID  = C.[BuyingContractID],
               @DeletedAt = C.[ValidFrom]
        FROM   [contract].[Contracts] AS C WITH (UPDLOCK, HOLDLOCK)
        WHERE  C.[ContractID] = @ContractID
        AND   (C.[Active] = 1 OR C.[UpdatedBy] > 0);

        -- Kontrat geri alınırken silinmiş, revizyonu geri alınırken duruyor olmalıdır.
        IF ISNULL(@Active, 0) <> IIF(@RevisionID = 0, 9, 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @RevisionID > 0
        BEGIN
            UPDATE [contract].[ContractRevisions]
            SET    [Active]          = 1,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = @Now
            WHERE  [RevisionID] = @RevisionID
            AND    [ContractID] = @ContractID
            AND    [RevisionNo] > 0
            AND    [Active] = 9
            AND    [UpdatedBy] > 0;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The hotel is not valid.';

            -- Alış kontratıyla birlikte silinen satış kontratı ondan sonra geri alınır.
            IF @BuyingID IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM [contract].[Contracts] AS X
                               WHERE X.[ContractID] = @BuyingID AND X.[Active] = 1)
            BEGIN
                SET @Message = CONCAT(N'The linked buying contract ', @BuyingID, N' is deleted. Restore it first.');
                EXECUTE [system].[RaiseError] 422, 0, @Message;
            END;

            UPDATE [contract].[Contracts]
            SET    [Active]          = 1,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = @Now
            WHERE  [ContractID] = @ContractID;

            UPDATE [contract].[ContractRevisions]
            SET    [Active]          = 1,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = @Now
            WHERE  [ContractID] = @ContractID
            AND    [Active] = 9
            AND    [ValidFrom] = @DeletedAt;

            UPDATE [contract].[ContractShares]
            SET    [Active]          = 1,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = @Now
            WHERE  [ContractID] = @ContractID
            AND    [Active] = 9
            AND    [ValidFrom] = @DeletedAt;

            UPDATE [contract].[ContractMarkets]
            SET    [Active]          = 1,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = @Now
            WHERE  [ContractID] = @ContractID
            AND    [Active] = 9
            AND    [ValidFrom] = @DeletedAt;

            UPDATE [contract].[ContractCancellations]
            SET    [Active]          = 1,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = @Now
            WHERE  [ContractID] = @ContractID
            AND    [Active] = 9
            AND    [ValidFrom] = @DeletedAt;

            IF NOT EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                           WHERE R.[ContractID] = @ContractID AND R.[RevisionNo] = 0 AND R.[Active] = 1)
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        EXECUTE [contract].[RequireValidContract] @ContractID;

        -- Revizyonun odaları kontrattakilerden farklı olabilir; oda paylaşımları ve günlük kontenjan satırları uyar.
        EXECUTE [contract].[FitContractRoomShares] @ContractID, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @ContractID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

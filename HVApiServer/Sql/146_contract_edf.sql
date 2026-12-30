/* ============================================================================
   HappyVerse - EDF & Giata Control (form 10249): EDF otelleri ve kontratın EDF XML'i (29.12.2026)
   Tekrar çalıştırılabilir. Önce 093, 096, 099, 102, 106, 142 ve 145 çalışmış olmalıdır; ardından R001 çalışır.
   Tablo açmaz.

   Sayfa 1: [common].[GetEdfHotelsList], [common].[CrudEdfHotels]        EDF listesi ve listeye otel ekleme
   Sayfa 2: [contract].[GetEdfContractsList], [GetEdfDocumentsList]      kontratlar ve XML'leri

   XML, eski HAPPYCONTRACTS.[tscontract].[tspExportEdfTest] örnek alınarak yeniden yazıldı ('GetContracts',
   'GetMinStay', 'GetAllotment'); veriler [contract] tablolarından okunur. Eski ContractID yenide RevisionID'dir, eski
   MainID ise ContractID; aktarılan kayıt numarasını korur. Karşılaştırma: HVTests\Sql\K146_compare_old_edf_xml.sql.
   Eskisinden bilerek farklı:
     - Metinler XML'e uygun yazılır (&, <, >, "); eskisi adında & olan otelde bozuk XML üretiyordu.
     - Kontrat numarasına özel satırlar yoktur (eskide 104484 ve sekiz kontrat için ayrı çocuk fiyatı yazılıyordu).
     - Min konaklama revizyonda da kontratın günlerinden okunur; FileKey üç belgede aynıdır (kışta eskisi farklıydı).
     - Aynı operatörün desenlerinde her gün aynı sayıda hanedir.
     - Min konaklamanın oda kodu da kontrat ve kontenjan belgelerindeki koddur; eskisi kontrattaki eski kodu yazıyordu.
     - Bitişi başlangıcından önce olan ya da tarihi boş release aralığı yazılmaz.
     - Fiyatını başka dönemden alan dönemde 2. ve 3. çocuğun satırları da yazılır; eskisi tekrar sanıp atlıyordu.
     - En az yetişkinli fiyatı kapalı olan odanın çocuk satırları hep yazılır; eskisi önceki odadan kalan tutarla
       karşılaştırıp bazılarını, belgenin baştaki odalarında ise hepsini atlıyordu.
     - Eskide aynı oda ve güne birden çok kontenjan satırı varsa aktarım en düşüğünü tutar (108); eski belge bunlardan
       rastgele birini yazıyordu.
     - Fiyatı girilmemiş (0) dönem yazılmaz; eskisi 0,00 fiyatla yazıyordu.
     - Otelin telefonu ve şehri kısaltılmaz; eskisi 30 ve 20 karakterde kesiyordu.
     - Dönem kodu [contract].[PeriodCodes] ile hesaplanır; oda kodu oda kartındandır.
   Eskisiyle aynı tutulan: satışı bugün biten aksiyon yazılmaz; aksiyonun tutarı karttakidir (operatöre özel tutar
   değil); pansiyon farkı taslak aksiyondan da okunur.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Menü: form EDF ekranını açar. */
UPDATE S
SET    [Details]         = N'{"screen":{"source":"cores","entity":"edfcontracts","type":0}}',
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 146',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  S.[SystemID] = 10249
AND    ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'edfcontracts';
GO

/* EDF'ye aktarılan operatörler ([common].[GetEDFHotels] ile aynı; 144). */
CREATE OR ALTER FUNCTION [contract].[EdfOperators] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[OperatorID]
    FROM  (VALUES (1127), (1126), (1144), (1125), (1085)) AS V ([OperatorID]);
GO

/* Metnin XML'de öznitelik ya da eleman içine yazılacak hali. */
CREATE OR ALTER FUNCTION [contract].[XmlText]
(
    @Text nvarchar(max)
)
RETURNS nvarchar(max)
AS
BEGIN
    RETURN REPLACE(REPLACE(REPLACE(REPLACE(ISNULL(@Text, N''), N'&', N'&amp;'), N'<', N'&lt;'), N'>', N'&gt;'),
                   N'"', N'&quot;');
END
GO

/* @View 0: EDF listesindeki oteller. 1: EDF'ye aktarılan yayındaki kontratı olan oteller; listede olmayanın
   [IsListed] değeri 0'dır. Otel, eskisi gibi TruvaID ile eşleşir. [UserDate] yerel saattir. */
CREATE OR ALTER PROCEDURE [common].[GetEdfHotelsList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @View     tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('EdfHotels', 0);

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF ISNULL(@View, 0) = 0
        SELECT E.[RecordID], E.[HotelID], ISNULL(E.[HotelCode], '') AS [HotelCode],
               ISNULL(E.[HotelName], '') AS [HotelName], ISNULL(E.[GiataCode], '') AS [GiataCode], E.[TruvaID],
               CONVERT(tinyint, 1) AS [IsListed], ISNULL(U.[FullName], N'') AS [UserName], E.[UserTerminal],
               E.[UserDate]
        FROM   [common].[EDFHotels] AS E
               LEFT JOIN [system].[Users] AS U
                      ON U.[UsersID] = E.[UserID]
        WHERE  E.[IsActive] = 1
        ORDER BY E.[HotelName], E.[HotelCode], E.[RecordID];
    ELSE
        SELECT 0 AS [RecordID], H.[HotelID], H.[HotelCode], N.TextEN AS [HotelName], H.[GiataCode], H.[TruvaID],
               CONVERT(tinyint, IIF(EXISTS (SELECT 1 FROM [common].[EDFHotels] AS E
                                            WHERE E.[TruvaID] = H.[TruvaID] AND E.[IsActive] = 1), 1, 0))
                   AS [IsListed], N'' AS [UserName], '' AS [UserTerminal], CONVERT(datetime, NULL) AS [UserDate]
        FROM   [common].[Hotels] AS H
               OUTER APPLY [system].[CaptionTexts](H.[HotelName], 'EN') AS N
        WHERE  H.[Active] = 1
        AND    H.[Status] = 1
        AND    H.[Category] = 1
        AND    EXISTS (SELECT 1
                       FROM   [contract].[Contracts] AS C
                       WHERE  C.[HotelID] = H.[HotelID]
                       AND    C.[Active] = 1
                       AND   ((C.[IsExporting] = 1
                               AND C.[OperatorID] IN (SELECT O.[OperatorID] FROM [contract].[EdfOperators]() AS O))
                              OR (C.[OperatorID] NOT IN (SELECT O.[OperatorID] FROM [contract].[EdfOperators]() AS O)
                                  AND EXISTS (SELECT 1
                                              FROM   [contract].[ContractShares] AS S
                                                     INNER JOIN [contract].[EdfOperators]() AS O
                                                             ON O.[OperatorID] = S.[OperatorID]
                                              WHERE  S.[ContractID] = C.[ContractID]
                                              AND    S.[IsExporting] = 1
                                              AND    S.[Active] = 1))))
        ORDER BY N.TextEN, H.[HotelCode], H.[HotelID];
END
GO

/* @Request: yalnızca CREATE; @HotelIDs ([1,2,3]) otellerini EDF listesine ekler. Listede olan ve TruvaID'si olmayan
   otel atlanır. ItemID eklenen otel sayısıdır. */
CREATE OR ALTER PROCEDURE [common].[CrudEdfHotels]
(
    @RecordID     int           = 0,
    @HotelIDs     nvarchar(max) = N'[]',
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID int = [system].[EntityFormID]('EdfHotels', 0);
    DECLARE @Added  int = 0;

    IF ISNULL(@Request, '') <> 'CREATE'
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10441;

    IF ISNULL(ISJSON(@HotelIDs), 0) = 0 OR NOT EXISTS (SELECT 1 FROM OPENJSON(@HotelIDs))
        EXECUTE [system].[RaiseError] 400, 0, N'Select at least one hotel.';

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO [common].[EDFHotels]
               ([HotelID], [HotelCode], [GiataCode], [HotelName], [TruvaID], [Category], [Level], [Status],
                [IsActive], [UserID], [UserTerminal], [UserDate])
        SELECT H.[HotelID], H.[HotelCode], H.[GiataCode], LEFT(N.TextEN, 400), H.[TruvaID], 1, 1, 1, 1, @UserId,
               @UserTerminal, GETDATE()
        FROM   [common].[Hotels] AS H
               INNER JOIN (SELECT DISTINCT TRY_CONVERT(int, J.[value]) AS [HotelID]
                           FROM   OPENJSON(@HotelIDs) AS J) AS S
                       ON S.[HotelID] = H.[HotelID]
               OUTER APPLY [system].[CaptionTexts](H.[HotelName], 'EN') AS N
        WHERE  H.[Active] = 1
        AND    H.[Status] = 1
        AND    H.[TruvaID] > 0
        AND    NOT EXISTS (SELECT 1 FROM [common].[EDFHotels] AS E WITH (UPDLOCK, HOLDLOCK)
                           WHERE E.[TruvaID] = H.[TruvaID]);

        SET @Added = @@ROWCOUNT;

        COMMIT TRANSACTION;

        SELECT @Added AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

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

/* @View 1: seçim listeleri ([Kind] Season / Operator / Status; [IsDefault] ekranın ilk açılışındaki seçim).
   @View 0: kontratların fiyatları (revizyon başına bir satır); @OperatorID kontratın kendi ya da paylaşım operatörü,
   @Status revizyonun durumu (0 hepsi), @Search otel adı ya da kontrat / revizyon numarası. */
CREATE OR ALTER PROCEDURE [contract].[GetEdfContractsList]
(
    @UserId     int,
    @Language   varchar(3)    = 'EN',
    @View       tinyint       = 0,
    @SeasonID   int           = 0,
    @OperatorID int           = 0,
    @Status     tinyint       = 0,
    @Search     nvarchar(100) = NULL,
    @Page       int           = NULL,
    @PageSize   int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('EdfContracts', 0);

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @DefaultOperator int  = 1127;   -- VTOURS: eski ekranın ilk seçimi
    DECLARE @Today           date = GETDATE();

    IF ISNULL(@View, 0) = 1
    BEGIN
        -- İlk sezon: bugün satışta olan fiyatı en çok olan.
        DECLARE @DefaultSeason int =
            (SELECT TOP (1) C.[SeasonID]
             FROM   [contract].[Contracts] AS C
                    INNER JOIN [contract].[ContractRevisions] AS R
                            ON  R.[ContractID] = C.[ContractID]
                            AND R.[Active] = 1
                            AND R.[Status] = 1
             WHERE  C.[Active] = 1
             AND    @Today BETWEEN R.[SalesFrom] AND R.[SalesTo]
             GROUP BY C.[SeasonID]
             ORDER BY COUNT(*) DESC, C.[SeasonID] DESC);

        SELECT X.[Kind], X.[ID], X.[Code], X.[Name], X.[IsDefault]
        FROM  (SELECT 'Season' AS [Kind], S.[CommonID] AS [ID], CONVERT(nvarchar(40), S.[CommonCode]) AS [Code],
                      ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [Name],
                      CONVERT(tinyint, IIF(S.[CommonID] = @DefaultSeason, 1, 0)) AS [IsDefault], 1 AS [No],
                      ISNULL(CONVERT(int, RIGHT(S.[CommonCode], 2)
                             + IIF(S.[CommonCode] LIKE 'W%', '1', '0')) * -1, 0) AS [Sort]
               FROM   [system].[Commons] AS S
                      OUTER APPLY [system].[CaptionTexts](S.[CommonName], @Language) AS N
               WHERE  S.[CommonID] IN (SELECT C.[SeasonID] FROM [contract].[Contracts] AS C WHERE C.[Active] = 1)
               AND    S.[CommonCode] LIKE '%[0-9][0-9]'
               UNION ALL
               SELECT 'Operator', O.[OperatorID], O.[OperatorCode],
                      ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')),
                      CONVERT(tinyint, IIF(O.[OperatorID] = @DefaultOperator, 1, 0)), 2, 0
               FROM   [common].[Operators] AS O
                      OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
               WHERE  O.[OperatorID] IN (SELECT K.[OperatorID] FROM [contract].[ContractOperators]() AS K)
               UNION ALL
               SELECT P.[Kind], P.[ID], N'', COALESCE(NULLIF(N.TextUser, N''), N.TextEN, N''),
                      CONVERT(tinyint, IIF(P.[ID] = 1, 1, 0)), 3, P.[ID]
               FROM   [contract].[ContractOptions]() AS P
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = P.[CaptionID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
               WHERE  P.[Kind] = 'Status') AS X
        ORDER BY X.[No], X.[Sort], X.[Code], X.[ID];

        RETURN;
    END;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, 200, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint) * @Size);
    DECLARE @Like nvarchar(210) = NULL;

    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    SELECT R.[RevisionID], C.[ContractID], R.[RevisionNo], X.[HotelName],
           ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [RegionName],
           ISNULL(S.[CommonCode], '') AS [SeasonCode], ISNULL(O.[OperatorCode], '') AS [OperatorCode],
           ISNULL(B.[CommonCode], '') AS [BoardCode], ISNULL(F.[FinancialCode], '') AS [CurrencyCode],
           R.[DateFrom], R.[DateTo], R.[SalesFrom], R.[SalesTo], R.[Status], C.[IsExporting],
           COUNT(*) OVER () AS [TotalCount]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[Active] = 1
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           CROSS APPLY (SELECT ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName]) AS X
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = C.[OperatorID]
           LEFT JOIN [system].[Commons] AS S
                  ON S.[CommonID] = C.[SeasonID]
           LEFT JOIN [system].[Commons] AS B
                  ON B.[CommonID] = C.[BoardID]
           LEFT JOIN [system].[Financials] AS F
                  ON F.[FinancialID] = C.[CurrencyID]
    WHERE  C.[Active] = 1
    AND   (ISNULL(@SeasonID, 0) <= 0 OR C.[SeasonID] = @SeasonID)
    AND   (ISNULL(@Status, 0) = 0 OR R.[Status] = @Status)
    AND   (ISNULL(@OperatorID, 0) <= 0
           OR C.[OperatorID] = @OperatorID
           OR EXISTS (SELECT 1 FROM [contract].[ContractShares] AS K
                      WHERE K.[ContractID] = C.[ContractID] AND K.[OperatorID] = @OperatorID AND K.[Active] = 1))
    AND   (@Like IS NULL
           OR X.[HotelName] LIKE @Like ESCAPE N'\'
           OR CONVERT(nvarchar(12), C.[ContractID]) = @Search
           OR CONVERT(nvarchar(12), R.[RevisionID]) = @Search)
    ORDER BY X.[HotelName], C.[ContractID], R.[RevisionNo]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Fiyatın (@RevisionID) @OperatorID için EDF belgesi; tek satır döner, [XmlText] belgenin kendisidir.
   @Document: 1 kontrat, 2 min konaklama, 3 kontenjan. [RoomCount] 0 ise operatöre aktarılan oda yoktur
   ve [XmlText] boştur.
   Fiyat yoksa ya da kontratı operatör kullanmıyorsa 404. */
CREATE OR ALTER PROCEDURE [contract].[GetEdfDocumentsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @RevisionID int        = 0,
    @OperatorID int        = 0,
    @Document   tinyint    = 1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('EdfContracts', 0);

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF ISNULL(@Document, 0) NOT BETWEEN 1 AND 3
        EXECUTE [system].[RaiseError] 400, 0, N'Document must be 1, 2 or 3.';

    DECLARE @N     nchar(2) = NCHAR(13) + NCHAR(10);
    DECLARE @Today date     = GETDATE();

    DECLARE @ContractID int, @HotelID int, @FirstRevisionID int, @BoardID int, @IsOwner bit, @HotelTruva int,
            @DateFrom date, @DateTo date, @Pricing nchar(1), @SeasonCode varchar(20), @HotelName nvarchar(400),
            @Giata nvarchar(100), @Commons nvarchar(max), @City nvarchar(400), @Airport nvarchar(20),
            @Class nvarchar(40), @Currency nvarchar(10), @BoardCode nvarchar(20), @InfantAge numeric(6, 2);

    SELECT @ContractID = C.[ContractID], @HotelID = C.[HotelID], @FirstRevisionID = F.[RevisionID],
           @BoardID = C.[BoardID],
           @IsOwner = IIF(C.[OperatorID] = @OperatorID AND C.[IsExporting] = 1, 1, 0),
           @HotelTruva = H.[TruvaID], @DateFrom = F.[DateFrom], @DateTo = F.[DateTo],
           @Pricing = IIF(C.[PricingID] = 13950, N'P', N'O'), @SeasonCode = ISNULL(S.[CommonCode], ''),
           @HotelName = COALESCE(NULLIF(HN.TextTR, N''), HN.TextEN, N''), @Giata = H.[GiataCode],
           @Commons = IIF(ISJSON(H.[Commons]) = 1, H.[Commons], N'{}'), @City = ISNULL(GN.TextEN, N''),
           @Airport = ISNULL(NULLIF(A.[GeographicCode], ''), N'AYT'),
           @Class = REPLACE(ISNULL(K.[CommonCode], ''), '*', ''), @Currency = M.[FinancialCode],
           @BoardCode = ISNULL(B.[GroupCode], ''),
           -- Eskide operatörün oda paylaşımındaydı: bu üç operatörde hep 1,99, diğerlerinde kontratın bebek yaşı.
           @InfantAge = IIF(@OperatorID IN (1125, 1126, 1127), 1.99, C.[InfantAge])
    FROM   [contract].[ContractRevisions] AS R
           INNER JOIN [contract].[Contracts] AS C
                   ON  C.[ContractID] = R.[ContractID]
                   AND C.[Active] = 1
           INNER JOIN [contract].[ContractRevisions] AS F
                   ON  F.[ContractID] = C.[ContractID]
                   AND F.[RevisionNo] = 0
                   AND F.[Active] = 1
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], 'EN') AS HN
           LEFT JOIN [system].[Geographics] AS G
                  ON  G.[GeographicID] = H.[SubRegionID]
                  AND G.[Active] = 1
           OUTER APPLY [system].[CaptionTexts](G.[GeographicName], 'EN') AS GN
           LEFT JOIN [system].[Geographics] AS A
                  ON  A.[GeographicID] = G.[ReferID]
                  AND A.[Active] = 1
           LEFT JOIN [system].[Commons] AS S
                  ON S.[CommonID] = C.[SeasonID]
           LEFT JOIN [system].[Commons] AS K
                  ON  K.[CommonID] = H.[ClassID]
                  AND K.[CommonType] = 1171
           LEFT JOIN [system].[Commons] AS B
                  ON B.[CommonID] = C.[BoardID]
           LEFT JOIN [system].[Financials] AS M
                  ON M.[FinancialID] = C.[CurrencyID]
    WHERE  R.[RevisionID] = @RevisionID
    AND    R.[Active] = 1
    AND   (C.[OperatorID] = @OperatorID
           OR EXISTS (SELECT 1 FROM [contract].[ContractShares] AS X
                      WHERE X.[ContractID] = C.[ContractID] AND X.[OperatorID] = @OperatorID AND X.[Active] = 1));

    IF @ContractID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'The contract was not found or is not shared with this operator.';

    /* ---------- Başlıktaki kodlar ---------- */
    DECLARE @YearCode   nvarchar(2)  = RIGHT(@SeasonCode, 2);
    DECLARE @Identifier nvarchar(10) = CONCAT(UPPER(LEFT(@SeasonCode, 1)),
                                              IIF(@OperatorID IN (1065, 1106), N'20', N''), @YearCode);
    DECLARE @FileKey    nvarchar(30) = CONCAT(@HotelTruva, IIF(@SeasonCode LIKE 'W%', '1', '0'), @YearCode);
    DECLARE @HotelCode  nvarchar(20) = CONCAT(@HotelTruva, N'');
    DECLARE @SourceCode nvarchar(20) = IIF(@OperatorID = 1085, N'NOVANTAHP', N'NOVANTA');

    IF @OperatorID = 1144
    BEGIN
        SET @HotelCode = CONCAT(@HotelTruva - 1000000000, N'');
        SET @FileKey   = STUFF(@FileKey, 1, 1, N'1');
    END;

    /* ---------- Operatöre aktarılan odalar ----------
       Odalar ilk fiyattan, kapasiteleri belgenin fiyatından okunur (o fiyatta yoksa ilk fiyattan). */
    CREATE TABLE #Rooms
    (
        [No]             int            NOT NULL PRIMARY KEY,
        [RoomID]         int            NOT NULL,
        [ContractRoomID] int            NULL,
        [TruvaID]        int            NOT NULL,
        [RoomCode]       nvarchar(40)   COLLATE DATABASE_DEFAULT NOT NULL,
        [NameEN]         nvarchar(400)  COLLATE DATABASE_DEFAULT NOT NULL,
        [NameDE]         nvarchar(400)  COLLATE DATABASE_DEFAULT NOT NULL,
        [NameFR]         nvarchar(400)  COLLATE DATABASE_DEFAULT NOT NULL,
        [AdultMin]       int            NOT NULL,
        [AdultMax]       int            NOT NULL,
        [ChildMin]       int            NOT NULL,
        [ChildMax]       int            NOT NULL,
        [InfantMax]      int            NOT NULL,
        [MaxPax]         int            NOT NULL,
        [ExtraInfant]    tinyint        NOT NULL,
        [InfantAge]      numeric(6, 2)  NOT NULL,
        [ChildFrom]      int            NOT NULL,
        [ChildTo]        int            NOT NULL,
        [BlockAdult]     int            NOT NULL DEFAULT ((0)),
        [BlockChild]     int            NOT NULL DEFAULT ((0)),
        [StdAdult]       int            NOT NULL DEFAULT ((0)),
        [BoardList]      nvarchar(max)  COLLATE DATABASE_DEFAULT NOT NULL DEFAULT (N'')
    );

    INSERT INTO #Rooms ([No], [RoomID], [ContractRoomID], [TruvaID], [RoomCode], [NameEN], [NameDE], [NameFR],
                        [AdultMin], [AdultMax], [ChildMin], [ChildMax], [InfantMax], [MaxPax], [ExtraInfant],
                        [InfantAge], [ChildFrom], [ChildTo])
    SELECT ROW_NUMBER() OVER (ORDER BY IIF(@Document = 1, X.[ContractCode], ''),
                                       IIF(@Document = 1, 0, K.[TruvaID]), X.[RoomID]),
           X.[RoomID], V.[ContractRoomID], K.[TruvaID], [contract].[XmlText](K.[RoomCode]),
           [contract].[XmlText](T.[EN]), [contract].[XmlText](ISNULL(NULLIF(NULLIF(T.[DE], N'-1'), N''), T.[EN])),
           [contract].[XmlText](IIF(T.[FR] = N'-1', N'', ISNULL(NULLIF(T.[FR], N''), T.[EN]))),
           Q.[AdultMin], Q.[AdultMax], Q.[ChildMin], Q.[ChildMax], Q.[InfantMax], Q.[MaxPax], Q.[ExtraInfant],
           @InfantAge, ISNULL(G.[AgeFrom], 0), ISNULL(G.[AgeTo], 0)
    FROM   [contract].[ContractRooms] AS X
           INNER JOIN [common].[Rooms] AS K
                   ON K.[RoomID] = X.[RoomID]
           LEFT JOIN [contract].[ContractRoomShares] AS S
                  ON  S.[ContractID] = @ContractID
                  AND S.[RoomID] = X.[RoomID]
                  AND S.[OperatorID] = @OperatorID
                  AND S.[Active] = 1
           LEFT JOIN [contract].[ContractRooms] AS V
                  ON  V.[RevisionID] = @RevisionID
                  AND V.[RoomID] = X.[RoomID]
                  AND V.[Active] = 1
           INNER JOIN [contract].[ContractRooms] AS Q
                   ON Q.[ContractRoomID] = ISNULL(V.[ContractRoomID], X.[ContractRoomID])
           OUTER APPLY (SELECT ISNULL(MAX(IIF(J.[code] = 'EN', J.[name], NULL)), N'') AS [EN],
                               ISNULL(MAX(IIF(J.[code] = 'DE', J.[name], NULL)), N'') AS [DE],
                               ISNULL(MAX(IIF(J.[code] = 'FR', J.[name], NULL)), N'') AS [FR]
                        FROM   OPENJSON(IIF(ISJSON(K.[RoomName]) = 1, K.[RoomName], N'{}'), N'$.names')
                               WITH ([code] varchar(3), [name] nvarchar(400)) AS J) AS T
           OUTER APPLY (SELECT CONVERT(int, MIN(IIF(J.[Ord] = 10, J.[Age], NULL))) AS [AgeFrom],
                               CONVERT(int, MAX(J.[Age])) AS [AgeTo]
                        FROM   OPENJSON(IIF(ISJSON(Q.[Details]) = 1, Q.[Details], '{}'), '$.childAges')
                               WITH ([Age] float '$.Age', [Ord] int '$.Ord') AS J) AS G
    WHERE  X.[RevisionID] = @FirstRevisionID
    AND    X.[Active] = 1
    AND   ((S.[IsOpen] = 1 AND S.[IsExporting] = 1) OR (S.[RoomShareID] IS NULL AND @IsOwner = 1));

    DECLARE @RoomCount int = @@ROWCOUNT;

    IF @RoomCount = 0
    BEGIN
        SELECT @RevisionID AS [RevisionID], @ContractID AS [ContractID], @OperatorID AS [OperatorID],
               @Document AS [Document], @HotelName AS [HotelName], @HotelTruva AS [TruvaID], 0 AS [RoomCount],
               CONVERT(nvarchar(max), N'') AS [XmlText];
        RETURN;
    END;

    CREATE TABLE #Lines
    (
        [No]   int           NOT NULL,   -- oda; 0 belgenin başı, 1000000 sonu
        [Part] int           NOT NULL,
        [Sort] bigint        NOT NULL DEFAULT ((0)),
        [Text] nvarchar(max) COLLATE DATABASE_DEFAULT NOT NULL
    );

    /* ---------- Min konaklama ve kontenjan: gün başına bir değer ---------- */
    IF @Document IN (2, 3)
    BEGIN
        CREATE TABLE #Values ([No] int NOT NULL, [StayDate] date NOT NULL, [Value] int NOT NULL,
                              [Shown] int NOT NULL, PRIMARY KEY ([No], [StayDate]));

        WITH Digits AS
        (
            SELECT V.[D] FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS V ([D])
        ),
        Calendar AS
        (
            SELECT DATEADD(DAY, N.[Number], @DateFrom) AS [StayDate]
            FROM  (SELECT A.[D] + 10 * B.[D] + 100 * C.[D] + 1000 * D.[D] AS [Number]
                   FROM   Digits AS A CROSS JOIN Digits AS B CROSS JOIN Digits AS C CROSS JOIN Digits AS D) AS N
            WHERE  N.[Number] <= DATEDIFF(DAY, @DateFrom, @DateTo)
        )
        INSERT INTO #Values ([No], [StayDate], [Value], [Shown])
        SELECT R.[No], D.[StayDate], W.[Value], IIF(@Document = 3 AND A.[IsStopped] = 1, 0, W.[Value])
        FROM   #Rooms AS R
               CROSS JOIN Calendar AS D
               LEFT JOIN [contract].[Allotments] AS A
                      ON  A.[HotelID] = @HotelID
                      AND A.[OperatorID] = @OperatorID
                      AND A.[StayDate] = D.[StayDate]
                      AND A.[ContractID] = @ContractID
                      AND A.[RoomID] = R.[RoomID]
               -- 1076, kontenjanını 1127 ile ortak satar (eski kural).
               LEFT JOIN [contract].[Allotments] AS P
                      ON  @Document = 3
                      AND @OperatorID = 1076
                      AND P.[HotelID] = @HotelID
                      AND P.[OperatorID] = 1127
                      AND P.[StayDate] = D.[StayDate]
                      AND P.[ContractID] = @ContractID
                      AND P.[RoomID] = R.[RoomID]
               CROSS APPLY (SELECT IIF(@Document = 2, ISNULL(A.[MinStay], 0),
                                       ISNULL(A.[Allotment] - A.[Sold], 0) - ISNULL(P.[Sold], 0)) AS [Raw]) AS Z
               CROSS APPLY (SELECT IIF(Z.[Raw] < 0 OR A.[HotelID] IS NULL, 0, Z.[Raw]) AS [Value]) AS W;

        DECLARE @Root nvarchar(20) = IIF(@Document = 2, N'HotelMinStayRoot', N'HotelAllotmentRoot');
        DECLARE @List nvarchar(20) = IIF(@Document = 2, N'MinStays', N'Allotments');
        DECLARE @Item nvarchar(20) = IIF(@Document = 2, N'MinStay', N'Allotment');

        INSERT INTO #Lines ([No], [Part], [Text])
        SELECT 0, 1,
               CONCAT(N'<?xml version="1.0" encoding="UTF-8" standalone="yes"?>', @N,
                      N'<', @Root, N' SchemaVersion="1.012-C" Delta="false" xmlns="http://www.vilauma.de/edf/Hotel/',
                      @Item, N'">', @N,
                      N'    <BasicData Code="', @HotelCode, N'" FileKey="', @FileKey, N'" Usage="HotelOnly"',
                      N' TourOperatorCode="', @SourceCode, N'" Source="', @SourceCode, N'"/>', @N,
                      N'    <SellingData SeasonIdentifier="', @Identifier, N'">')
        UNION ALL
        SELECT 1000000, 1, CONCAT(N'    </SellingData>', @N, N'</', @Root, N'>');

        INSERT INTO #Lines ([No], [Part], [Text])
        SELECT R.[No], 1,
               CONCAT(N'        <', @List, N' RoomCode="',
                      IIF(@OperatorID IN (1065, 1106), CONCAT(R.[TruvaID], N''), R.[RoomCode]), N'">', @N,
                      N'            <', @Item, N' Pattern="', P.[Pattern], N'" PatternLength="', L.[Length],
                      N'" Start="', CONVERT(char(10), @DateFrom, 23), N'" End="', CONVERT(char(10), @DateTo, 23),
                      N'"/>', @N, N'        </', @List, N'>')
        FROM   #Rooms AS R
               CROSS APPLY (SELECT LEN(CONVERT(varchar(10), MAX(V.[Value]))) AS [Length]
                            FROM   #Values AS V
                            WHERE  V.[No] = R.[No]) AS L
               CROSS APPLY (SELECT STRING_AGG(D.[Digits], N'') WITHIN GROUP (ORDER BY D.[StayDate]) AS [Pattern]
                            FROM  (SELECT V.[StayDate],
                                          CONVERT(nvarchar(max), RIGHT(CONCAT(N'0000000000', V.[Shown]),
                                                                       L.[Length])) AS [Digits]
                                   FROM   #Values AS V
                                   WHERE  V.[No] = R.[No]) AS D) AS P;
    END;

    /* ---------- Kontrat ---------- */
    IF @Document = 1
    BEGIN
        INSERT INTO #Lines ([No], [Part], [Text])
        SELECT 0, 1,
               CONCAT(N'<?xml version="1.0" encoding="UTF-8" standalone="yes"?>', @N,
                      N'<HotelRoot SchemaVersion="1.012-J" xmlns="http://www.vilauma.de/edf/Hotel">', @N,
                      N'    <BasicData Code="', @HotelCode, N'" FileKey="', @FileKey, N'" TourOperatorCode="',
                      @SourceCode, N'" Usage="HotelOnly" Source="', @SourceCode, N'">', @N,
                      N'        <Name>', [contract].[XmlText](@HotelName), N'</Name>', @N,
                      N'        <References>', @N,
                      N'            <GiataCode>', [contract].[XmlText](@Giata), N'</GiataCode>', @N,
                      N'        </References>', @N,
                      N'        <Address>', @N,
                      N'            <Street>', [contract].[XmlText](J.[address]), N'</Street>', @N,
                      N'            <ZipCode>', [contract].[XmlText](J.[postcode]), N'</ZipCode>', @N,
                      N'            <City>', [contract].[XmlText](J.[city]), N'</City>', @N,
                      N'            <Country>Turkey</Country>', @N,
                      N'            <Phone>', [contract].[XmlText](J.[phone]), N'</Phone>', @N,
                      N'            <Email>', [contract].[XmlText](J.[email]), N'</Email>', @N,
                      N'            <Website>', [contract].[XmlText](J.[www]), N'</Website>', @N,
                      N'        </Address>', @N)
               + CONCAT(N'        <GeoInfos>', @N,
                      N'            <Location Type="Country" Name="Turkey"/>', @N,
                      N'            <Location Type="City" Name="', [contract].[XmlText](@City), N'"/>', @N,
                      N'        </GeoInfos>', @N,
                      N'        <ArrivalAirports>', @N,
                      N'            <Airport IataCode="', [contract].[XmlText](@Airport), N'" Package="true"/>', @N,
                      N'        </ArrivalAirports>', @N,
                      N'        <Attributes>', @N,
                      N'            <Attribute Name="Category" Value="', [contract].[XmlText](@Class),
                      N'" Language="EN"/>', @N,
                      N'        </Attributes>', @N,
                      N'    </BasicData>', @N,
                      N'    <SellingData Currency="', @Currency, N'" ChildrenAgeOrder="Descending">', @N,
                      N'        <Rounding Mode="No" DecimalPlace="1" Scope="Room"/>', @N,
                      N'        <SeasonDefinitions Start="', CONVERT(char(10), @DateFrom, 23), N'" End="',
                      CONVERT(char(10), @DateTo, 23), N'" Identifier="', @Identifier, N'">')
        FROM   OPENJSON(@Commons, N'$.commonaddress')
               WITH ([address] nvarchar(400), [postcode] nvarchar(40), [city] nvarchar(200), [www] nvarchar(400),
                     [phone] nvarchar(200) N'$.phone.main', [email] nvarchar(200) N'$.email.main') AS J;

        -- Adres bilgisi olmayan otelin belgesi yarım kalmasın.
        IF @@ROWCOUNT = 0
            EXECUTE [system].[RaiseError] 422, 0, N'The hotel card has no address; the document cannot be created.';

        INSERT INTO #Lines ([No], [Part], [Sort], [Text])
        SELECT 0, 2, DATEDIFF(DAY, '20000101', P.[DateFrom]),
               CONCAT(N'            <SeasonDefinition Start="', CONVERT(char(10), P.[DateFrom], 23), N'" End="',
                      CONVERT(char(10), P.[DateTo], 23), N'" Label="', D.[Code], N'"/>')
        FROM   [contract].[ContractPeriods] AS P
               INNER JOIN [contract].[PeriodCodes](@ContractID) AS D
                       ON D.[PeriodID] = P.[PeriodID]
        WHERE  P.[RevisionID] = @RevisionID
        AND    P.[Active] = 1;

        INSERT INTO #Lines ([No], [Part], [Text])
        VALUES (0, 3, CONCAT(N'        </SeasonDefinitions>', @N, N'        <Rooms>')),
               (1000000, 1, CONCAT(N'        </Rooms>', @N, N'    </SellingData>', @N, N'</HotelRoot>'));

        /* ---------- Günler: satışa kapalı, min konaklama, release aralıkları ---------- */
        CREATE TABLE #Days ([No] int NOT NULL, [StayDate] date NOT NULL, [MinStay] int NOT NULL,
                            [ReleaseDays] int NOT NULL, [IsStopped] int NOT NULL, PRIMARY KEY ([No], [StayDate]));

        /* Kontenjanın anahtarı otel, operatör, gün, kontrat, oda sırasındadır; oda başına okumak otelin bütün günlerini
           her oda için yeniden tarar. Kontratın satırları bu yüzden bir kez okunur, odalara sonra dağıtılır. */
        CREATE TABLE #Stays ([RoomID] int NOT NULL, [OperatorID] int NOT NULL, [StayDate] date NOT NULL,
                             [MinStay] int NOT NULL, [ReleaseDays] int NOT NULL, [IsStopped] int NOT NULL,
                             PRIMARY KEY ([RoomID], [OperatorID], [StayDate]));

        INSERT INTO #Stays ([RoomID], [OperatorID], [StayDate], [MinStay], [ReleaseDays], [IsStopped])
        SELECT A.[RoomID], A.[OperatorID], A.[StayDate], A.[MinStay], A.[ReleaseDays], A.[IsStopped]
        FROM   [contract].[Allotments] AS A
        WHERE  A.[HotelID] = @HotelID
        AND    A.[OperatorID] IN (0, @OperatorID)
        AND    A.[ContractID] = @ContractID;

        -- Operatörün satırı yoksa bütün kontratınki (operatör 0).
        INSERT INTO #Days ([No], [StayDate], [MinStay], [ReleaseDays], [IsStopped])
        SELECT R.[No], S.[StayDate], S.[MinStay], S.[ReleaseDays], S.[IsStopped]
        FROM   #Rooms AS R
               INNER JOIN #Stays AS S
                       ON S.[RoomID] = R.[RoomID]
        WHERE  S.[OperatorID] = @OperatorID
        OR     NOT EXISTS (SELECT 1 FROM #Stays AS X
                           WHERE X.[RoomID] = R.[RoomID] AND X.[OperatorID] = @OperatorID);

        CREATE TABLE #Ranges ([No] int NOT NULL, [Kind] tinyint NOT NULL, [Value] int NOT NULL,
                              [DateFrom] date NOT NULL, [DateTo] date NOT NULL);

        INSERT INTO #Ranges ([No], [Kind], [Value], [DateFrom], [DateTo])
        SELECT G.[No], G.[Kind], G.[Value], MIN(G.[StayDate]), MAX(G.[StayDate])
        FROM  (SELECT D.[No], V.[Kind], V.[Value], D.[StayDate],
                      ROW_NUMBER() OVER (PARTITION BY D.[No], V.[Kind] ORDER BY D.[StayDate])
                      - ROW_NUMBER() OVER (PARTITION BY D.[No], V.[Kind], V.[Value] ORDER BY D.[StayDate]) AS [Island]
               FROM   #Days AS D
                      CROSS APPLY (VALUES (1, D.[IsStopped]), (2, D.[MinStay]), (3, D.[ReleaseDays]))
                                  AS V ([Kind], [Value])) AS G
        WHERE  G.[Value] > 0
        OR     G.[Kind] = 3
        GROUP BY G.[No], G.[Kind], G.[Value], G.[Island];

        /* ---------- Pansiyonlar: kontratınki ve pansiyon farkı (14109) aksiyonlarınınki ---------- */
        CREATE TABLE #BoardNames ([BoardID] int NOT NULL PRIMARY KEY,
                                  [Global] nvarchar(4) COLLATE DATABASE_DEFAULT NOT NULL,
                                  [Name] nvarchar(40) COLLATE DATABASE_DEFAULT NOT NULL);
        INSERT INTO #BoardNames ([BoardID], [Global], [Name])
        VALUES (100497, N'AO', N'Room only'), (100498, N'BB', N'Bed and Breakfast'), (100499, N'HB', N'Half Board'),
               (100500, N'FB', N'Full Board'), (100501, N'AI', N'All Inclusive'),
               (100502, N'AI+', N'All Inclusive Plus'), (100503, N'XX', N'All Inclusive Plus - No Alcohol'),
               (100504, N'HB+', N'Half Board Plus'), (100505, N'FB+', N'Full Board Plus'),
               (100506, N'AP', N'Ultra All Inclusive');

        CREATE TABLE #Boards ([No] int NOT NULL, [Sort] int NOT NULL, [BoardID] int NOT NULL,
                              [Code] nvarchar(20) COLLATE DATABASE_DEFAULT NOT NULL, [DateFrom] date NOT NULL,
                              [DateTo] date NOT NULL, [Amount] numeric(15, 2) NOT NULL,
                              [ChildAmount] numeric(15, 2) NOT NULL);

        INSERT INTO #Boards ([No], [Sort], [BoardID], [Code], [DateFrom], [DateTo], [Amount], [ChildAmount])
        SELECT R.[No], ROW_NUMBER() OVER (PARTITION BY R.[No] ORDER BY A.[BoardID], D.[SalesTo], D.[DateTo],
                                                                       A.[ActionID]),
               A.[BoardID], [contract].[XmlText](B.[GroupCode]), D.[DateFrom], D.[DateTo], A.[Amount],
               A.[ChildAmount]
        FROM   [contract].[ContractActions] AS A
               INNER JOIN [contract].[ContractActionOperators] AS O
                       ON  O.[ActionID] = A.[ActionID]
                       AND O.[OperatorID] = @OperatorID
                       AND O.[Active] = 1
               INNER JOIN [contract].[ContractActionRooms] AS X
                       ON  X.[ActionID] = A.[ActionID]
                       AND X.[Active] = 1
               INNER JOIN #Rooms AS R
                       ON R.[RoomID] = X.[RoomID]
               INNER JOIN [system].[Commons] AS B
                       ON B.[CommonID] = A.[BoardID]
               CROSS APPLY (SELECT ISNULL(O.[DateFrom], A.[DateFrom]) AS [DateFrom],
                                   ISNULL(O.[DateTo], A.[DateTo]) AS [DateTo],
                                   ISNULL(O.[SalesFrom], A.[SalesFrom]) AS [SalesFrom],
                                   ISNULL(O.[SalesTo], A.[SalesTo]) AS [SalesTo]) AS D
        WHERE  A.[ContractID] = @ContractID
        AND    A.[CategoryID] = 14109
        AND    A.[Active] = 1
        AND    D.[SalesFrom] <= @Today
        AND    D.[SalesTo] > @Today;

        UPDATE R
        SET    [BoardList] = CONCAT(N'<BoardRestriction Code="', [contract].[XmlText](@BoardCode), N'"/>',
                                    (SELECT STRING_AGG(CONVERT(nvarchar(max), CONCAT(@N, N'@@<BoardRestriction Code="',
                                                                                     B.[Code], N'"/>')), N'')
                                                WITHIN GROUP (ORDER BY B.[BoardID])
                                     FROM  (SELECT DISTINCT X.[BoardID], X.[Code] FROM #Boards AS X
                                            WHERE X.[No] = R.[No] AND X.[BoardID] <> @BoardID) AS B))
        FROM   #Rooms AS R;

        /* ---------- Fiyatlar: satışa açık kombinasyonlar ---------- */
        CREATE TABLE #Prices ([No] int NOT NULL, [PeriodID] int NOT NULL, [DateFrom] date NOT NULL,
                              [DateTo] date NOT NULL, [PaxID] int NOT NULL, [PaxOrder] int NOT NULL,
                              [Adult] int NOT NULL, [Child] int NOT NULL, [IsOpen] tinyint NOT NULL,
                              [HasRate] bit NOT NULL, [AdultRate] numeric(15, 3) NOT NULL,
                              [TotalRate] numeric(15, 3) NOT NULL, [MinAge] int NOT NULL, [MaxAge] int NOT NULL,
                              [Ages] varchar(40) COLLATE DATABASE_DEFAULT NOT NULL,   -- ilk iki çocuğun yaşları
                              [Base] numeric(15, 2) NULL, [Diff] numeric(15, 2) NULL,
                              PRIMARY KEY ([No], [PeriodID], [PaxID]));

        INSERT INTO #Prices ([No], [PeriodID], [DateFrom], [DateTo], [PaxID], [PaxOrder], [Adult], [Child], [IsOpen],
                             [HasRate], [AdultRate], [TotalRate], [MinAge], [MaxAge], [Ages])
        SELECT R.[No], P.[PeriodID], P.[DateFrom], P.[DateTo], P.[ContractPaxID], P.[PaxOrder], P.[Adult], P.[Child],
               P.[IsOpen], IIF(P.[UnitRate] > 0 OR P.[IsManual] = 1, 1, 0), P.[AdultRate], P.[TotalRate],
               CASE P.[Child] WHEN 1 THEN K.[Child1From] WHEN 2 THEN K.[Child2From] WHEN 3 THEN K.[Child3From]
                              ELSE 0 END,
               CONVERT(int, CASE P.[Child] WHEN 1 THEN K.[Child1To] WHEN 2 THEN K.[Child2To] WHEN 3 THEN K.[Child3To]
                                           ELSE 0 END),
               CONCAT(K.[Child1From], '-', CONVERT(int, K.[Child1To]), '/', K.[Child2From], '-',
                      CONVERT(int, K.[Child2To]))
        FROM   [contract].[RoomPrices](@RevisionID) AS P
               INNER JOIN #Rooms AS R
                       ON R.[ContractRoomID] = P.[ContractRoomID]
               INNER JOIN [contract].[ContractRoomPaxes] AS K
                       ON K.[ContractPaxID] = P.[ContractPaxID];

        -- Kapalı kombinasyonu olan odada fiyat, açık en küçük kombinasyondan da başlayabilir.
        UPDATE R
        SET    [BlockAdult] = ISNULL(IIF(C.[Closed] > 0, O.[Adult], NULL), R.[AdultMin]),
               [BlockChild] = ISNULL(IIF(C.[Closed] > 0, O.[Child], NULL), 0)
        FROM   #Rooms AS R
               CROSS APPLY (SELECT COUNT(*) AS [Closed] FROM #Prices AS P
                            WHERE P.[No] = R.[No] AND P.[IsOpen] = 0) AS C
               OUTER APPLY (SELECT TOP (1) P.[Adult], P.[Child] FROM #Prices AS P
                            WHERE P.[No] = R.[No] AND P.[IsOpen] = 1
                            ORDER BY P.[Adult], P.[Child]) AS O;

        /* Baz fiyat (kişi başı): 1 yetişkinli kombinasyon; yoksa en az yetişkinli, yoksa açık en küçük, yoksa en az
           yetişkin ve çocuklu kombinasyon. Seçim odanın bütünü içindir. */
        CREATE TABLE #Bases ([No] int NOT NULL, [PeriodID] int NOT NULL, [DateFrom] date NOT NULL,
                             [DateTo] date NOT NULL, [Amount] numeric(15, 2) NOT NULL,
                             PRIMARY KEY ([No], [PeriodID]));

        WITH Steps AS
        (
            SELECT P.[No], P.[PeriodID], P.[DateFrom], P.[DateTo], P.[PaxOrder], P.[PaxID], P.[Adult], S.[Step],
                   CONVERT(numeric(15, 2), P.[AdultRate] / P.[Adult]) AS [Amount],
                   MIN(S.[Step]) OVER (PARTITION BY P.[No]) AS [FirstStep]
            FROM   #Prices AS P
                   INNER JOIN #Rooms AS R
                           ON R.[No] = P.[No]
                   CROSS APPLY (SELECT CASE
                                    WHEN P.[Adult] = 1 AND P.[Child] = 0 THEN 1
                                    WHEN P.[Adult] = R.[AdultMin] AND P.[Child] = 0 THEN 2
                                    WHEN P.[Adult] = R.[BlockAdult] AND P.[Child] = R.[BlockChild] THEN 3
                                    WHEN P.[Adult] = R.[AdultMin] AND P.[Child] = R.[ChildMin] THEN 4
                                END AS [Step]) AS S
            WHERE  P.[IsOpen] = 1
            AND    P.[HasRate] = 1
            AND    P.[Adult] > 0
            AND    S.[Step] IS NOT NULL
        ),
        Picked AS
        (
            SELECT S.*, ROW_NUMBER() OVER (PARTITION BY S.[No], S.[PeriodID] ORDER BY S.[PaxOrder], S.[PaxID]) AS [Row]
            FROM   Steps AS S
            WHERE  S.[Step] = S.[FirstStep]
        )
        INSERT INTO #Bases ([No], [PeriodID], [DateFrom], [DateTo], [Amount])
        SELECT P.[No], P.[PeriodID], P.[DateFrom], P.[DateTo], P.[Amount]
        FROM   Picked AS P
        WHERE  P.[Row] = 1;

        UPDATE R
        SET    [StdAdult] = IIF(EXISTS (SELECT 1 FROM #Prices AS P
                                        WHERE P.[No] = R.[No] AND P.[Adult] = 1 AND P.[Child] = 0
                                        AND   P.[IsOpen] = 1 AND P.[HasRate] = 1), 1, R.[AdultMin])
        FROM   #Rooms AS R;

        UPDATE P
        SET    [Base] = B.[Amount],
               [Diff] = P.[TotalRate] - B.[Amount] * (P.[Adult] + P.[Child])
        FROM   #Prices AS P
               INNER JOIN #Bases AS B
                       ON  B.[No] = P.[No]
                       AND B.[PeriodID] = P.[PeriodID];

        DELETE FROM #Prices WHERE [IsOpen] = 0 OR [HasRate] = 0 OR [Base] IS NULL;

        /* Kişi farkları: her kişi, kendinden önceki kişilerin farkı düşülerek yazılır (en çok 3 ek yetişkin ve
           3 çocuk). */
        CREATE TABLE #Charges ([No] int NOT NULL, [Sort] int NOT NULL, [IsChild] bit NOT NULL, [Adult] int NOT NULL,
                               [Count] int NOT NULL, [MinAge] int NOT NULL, [MaxAge] int NOT NULL,
                               [DateFrom] date NOT NULL, [DateTo] date NOT NULL, [Amount] numeric(15, 2) NOT NULL);

        INSERT INTO #Charges ([No], [Sort], [IsChild], [Adult], [Count], [MinAge], [MaxAge], [DateFrom], [DateTo],
                              [Amount])
        SELECT P.[No], ROW_NUMBER() OVER (PARTITION BY P.[No] ORDER BY P.[DateFrom], MIN(P.[PaxOrder])), 0, P.[Adult],
               P.[Adult] - R.[StdAdult], 0, 0, P.[DateFrom], P.[DateTo], A.[Amount]
        FROM   #Prices AS P
               INNER JOIN #Rooms AS R
                       ON R.[No] = P.[No]
               OUTER APPLY (SELECT TOP (1) X.[Diff] FROM #Prices AS X
                            WHERE X.[No] = P.[No] AND X.[PeriodID] = P.[PeriodID] AND X.[Child] = 0
                            AND   X.[Adult] = P.[Adult] - 1 AND X.[Adult] > R.[StdAdult]
                            ORDER BY X.[PaxOrder]) AS V
               CROSS APPLY (SELECT P.[Diff] - ISNULL(V.[Diff], 0) AS [Amount]) AS A
        WHERE  P.[Child] = 0
        AND    P.[Adult] BETWEEN R.[StdAdult] + 1 AND R.[StdAdult] + 3
        GROUP BY P.[No], P.[Adult], R.[StdAdult], P.[DateFrom], P.[DateTo], A.[Amount];

        INSERT INTO #Charges ([No], [Sort], [IsChild], [Adult], [Count], [MinAge], [MaxAge], [DateFrom], [DateTo],
                              [Amount])
        SELECT P.[No], ROW_NUMBER() OVER (PARTITION BY P.[No] ORDER BY P.[DateFrom], MIN(P.[PaxOrder]), P.[Adult]),
               1, P.[Adult], P.[Child], P.[MinAge], P.[MaxAge], P.[DateFrom], P.[DateTo], A.[Amount]
        FROM   #Prices AS P
               INNER JOIN #Rooms AS R
                       ON R.[No] = P.[No]
               -- 1. çocukta çocuksuz, 2. çocukta en düşük farklı tek çocuklu, 3. çocukta ilk iki çocuğu aynı olan
               OUTER APPLY (SELECT TOP (1) X.[Diff] FROM #Prices AS X
                            WHERE X.[No] = P.[No] AND X.[PeriodID] = P.[PeriodID] AND X.[Adult] = P.[Adult]
                            AND   X.[Child] = P.[Child] - 1 AND (P.[Child] < 3 OR X.[Ages] = P.[Ages])
                            ORDER BY X.[Diff], X.[PaxOrder]) AS V
               CROSS APPLY (SELECT P.[Diff] - ISNULL(V.[Diff], 0) AS [Amount]) AS A
        WHERE  P.[Child] BETWEEN 1 AND 3
        AND    P.[Adult] >= R.[StdAdult]
        GROUP BY P.[No], P.[Adult], P.[Child], P.[MinAge], P.[MaxAge], P.[DateFrom], P.[DateTo], A.[Amount];

        /* ---------- Oda: adları, kapasitesi, pansiyonları ---------- */
        INSERT INTO #Lines ([No], [Part], [Text])
        SELECT R.[No], 1,
               CONCAT(N'            <Room Code="', R.[RoomCode], N'" RoomKey="', R.[TruvaID],
                      N'" ExternalBookable="true">', @N,
                      N'                <Descriptions>', @N,
                      N'                    <Description Language="EN">', R.[NameEN], N'</Description>', @N,
                      N'                    <Description Language="DE">', R.[NameDE], N'</Description>', @N,
                      IIF(@OperatorID = 1085 AND R.[NameFR] <> N'',
                          CONCAT(N'                    <Description Language="FR">', R.[NameFR], N'</Description>', @N),
                          N''),
                      N'                </Descriptions>', @N,
                      N'                <Occupancies>', @N,
                      N'                    <Occupancy Min="', R.[AdultMin] + R.[ChildMin], N'" Max="', R.[MaxPax],
                      N'" MinAdult="', R.[AdultMin], N'" MaxAdult="', R.[AdultMax], N'" MinChild="', R.[ChildMin],
                      N'" MaxChild="', R.[ChildMax], N'" MinChargedPersons="', R.[AdultMin], N'">', @N,
                      N'                        <Infants MaxCount="', R.[InfantMax], N'" ApplyToOccupancy="',
                      IIF(R.[ExtraInfant] = 0, N'Yes', N'No'), N'"/>', @N,
                      N'                        <Children MinAge="', G.[MinAge], N'" MaxAge="',
                      IIF(R.[ChildMax] = 0, 17, R.[ChildTo]), N'"/>', @N,
                      C.[Text],
                      N'                    </Occupancy>', @N,
                      N'                </Occupancies>', @N)
               + CONCAT(N'                <Boards>', @N,
                      N'                    <Board Code="', [contract].[XmlText](@BoardCode), N'" GlobalType="',
                      ISNULL(IIF(@BoardID = 100506, N'AI+', B.[Global]), N'XX'), N'">', @N,
                      N'                        <Descriptions>', @N,
                      N'                            <Description Language="EN">',
                      ISNULL(IIF(@BoardID = 100506, N'All Inclusive Plus', B.[Name]), N'NA'), N'</Description>', @N,
                      N'                        </Descriptions>', @N,
                      N'                    </Board>', @N,
                      E.[Text],
                      N'                </Boards>', @N,
                      N'                <Restrictions>', @N,
                      N'                    <Restriction>', @N,
                      N'                        <DateRestrictions Condition="false" Invert="true">', @N,
                      S.[Text],
                      N'                        </DateRestrictions>', @N,
                      N'                        <BoardRestrictions>', @N,
                      N'                            ',
                      REPLACE(R.[BoardList], N'@@', N'                            '), @N,
                      N'                        </BoardRestrictions>', @N,
                      N'                    </Restriction>')
        FROM   #Rooms AS R
               LEFT JOIN #BoardNames AS B
                      ON B.[BoardID] = @BoardID
               CROSS APPLY (SELECT IIF(R.[InfantAge] > R.[ChildFrom],
                                       IIF(R.[InfantAge] IN (1.99, 2.99), 2, CONVERT(int, R.[InfantAge])),
                                       R.[ChildFrom]) AS [MinAge]) AS G
               OUTER APPLY (SELECT CONCAT(N'                        <BlockedOccupancies>', @N,
                                          STRING_AGG(CONVERT(nvarchar(max),
                                              CONCAT(N'                            <BlockedOccupancy Adult="',
                                                     X.[Adult],
                                                     N'" Child="', X.[Child], N'"/>', @N)), N'')
                                              WITHIN GROUP (ORDER BY X.[Adult], X.[Child]),
                                          N'                        </BlockedOccupancies>', @N) AS [Text]
                            FROM  (SELECT DISTINCT K.[Adult], K.[Child]
                                   FROM   [contract].[ContractRoomPaxes] AS K
                                   WHERE  K.[ContractRoomID] = R.[ContractRoomID]
                                   AND    K.[Active] = 1
                                   AND    K.[IsOpen] = 0) AS X
                            HAVING COUNT(*) > 0) AS C
               OUTER APPLY (SELECT STRING_AGG(CONVERT(nvarchar(max),
                                       CONCAT(N'                    <Board Code="', X.[Code], N'" GlobalType="',
                                              ISNULL(M.[Global], N'XX'), N'">', @N,
                                              N'                        <Descriptions>', @N,
                                              N'                            <Description Language="EN">',
                                              ISNULL(M.[Name], N'NA'), N'</Description>', @N,
                                              N'                        </Descriptions>', @N,
                                              N'                    </Board>', @N)), N'')
                                       WITHIN GROUP (ORDER BY X.[BoardID]) AS [Text]
                            FROM  (SELECT DISTINCT Y.[BoardID], Y.[Code] FROM #Boards AS Y
                                   WHERE Y.[No] = R.[No] AND Y.[BoardID] <> @BoardID) AS X
                                   LEFT JOIN #BoardNames AS M
                                          ON M.[BoardID] = X.[BoardID]) AS E
               OUTER APPLY (SELECT STRING_AGG(CONVERT(nvarchar(max),
                                       CONCAT(N'                            <DateRestriction ApplyTo="Arrival" Start="',
                                              CONVERT(char(10), X.[DateFrom], 23), N'" End="',
                                              CONVERT(char(10), X.[DateTo], 23), N'"/>', @N)), N'')
                                       WITHIN GROUP (ORDER BY X.[DateFrom]) AS [Text]
                            FROM   #Ranges AS X
                            WHERE  X.[No] = R.[No]
                            AND    X.[Kind] = 1) AS S;

        -- Min konaklama (Part 2) ve release (Part 3)
        INSERT INTO #Lines ([No], [Part], [Sort], [Text])
        SELECT X.[No], X.[Kind], DATEDIFF(DAY, '20000101', X.[DateFrom]),
               CONCAT(N'                    <Restriction>', @N,
                      N'                        <DateRestrictions',
                      IIF(X.[Kind] = 3, CONCAT(N' ReleaseTime="P', IIF(X.[Value] = 0, 0, X.[Value] - 1), N'D"'), N''),
                      N'>', @N,
                      N'                            <DateRestriction ApplyTo="Arrival" Start="',
                      CONVERT(char(10), X.[DateFrom], 23), N'" End="', CONVERT(char(10), X.[DateTo], 23), N'"/>', @N,
                      N'                        </DateRestrictions>', @N,
                      IIF(X.[Kind] = 2,
                          CONCAT(N'                        <StayRestrictions Condition="false">', @N,
                                 N'                            <StayRestriction Min="P', X.[Value], N'D"/>', @N,
                                 N'                        </StayRestrictions>', @N), N''),
                      N'                    </Restriction>')
        FROM   #Ranges AS X
        WHERE  X.[Kind] IN (2, 3);

        INSERT INTO #Lines ([No], [Part], [Text])
        SELECT R.[No], 4, CONCAT(N'                </Restrictions>', @N, N'                <Extras>')
        FROM   #Rooms AS R;

        /* ---------- Aksiyonlar ---------- */
        CREATE TABLE #Actions
        (
            [No]            int            NOT NULL,
            [Seq]           int            NOT NULL,
            [ActionID]      int            NOT NULL,
            [CategoryID]    int            NOT NULL,
            [RelationID]    int            NOT NULL,
            [CalculationEx] int            NOT NULL,
            [IsReduction]   bit            NOT NULL,
            [IsPercent]     bit            NOT NULL,
            [Amount]        numeric(15, 2) NOT NULL,
            [ChildAmount]   numeric(15, 2) NOT NULL,
            [ChildAgeFrom]  int            NOT NULL,
            [ChildAgeTo]    int            NOT NULL,
            [StayMin]       int            NOT NULL,
            [StayPay]       nvarchar(400)  COLLATE DATABASE_DEFAULT NOT NULL,
            [BoardCode]     nvarchar(20)   COLLATE DATABASE_DEFAULT NOT NULL,
            [Dates]         nvarchar(300)  COLLATE DATABASE_DEFAULT NOT NULL,
            [SalesFrom]     date           NOT NULL,
            [SalesTo]       date           NOT NULL,
            [Compatible]    nvarchar(max)  COLLATE DATABASE_DEFAULT NOT NULL DEFAULT (N''),
            [Appliances]    nvarchar(max)  COLLATE DATABASE_DEFAULT NOT NULL DEFAULT (N''),
            PRIMARY KEY ([No], [ActionID])
        );

        INSERT INTO #Actions ([No], [Seq], [ActionID], [CategoryID], [RelationID], [CalculationEx], [IsReduction],
                              [IsPercent], [Amount], [ChildAmount], [ChildAgeFrom], [ChildAgeTo], [StayMin], [StayPay],
                              [BoardCode], [Dates], [SalesFrom], [SalesTo])
        SELECT R.[No],
               ROW_NUMBER() OVER (PARTITION BY R.[No] ORDER BY G.[Kind], A.[CategoryID], D.[SalesTo], D.[DateTo],
                                                               A.[ActionID]),
               A.[ActionID], A.[CategoryID], ISNULL(A.[RelationID], 0), ISNULL(O.[CalculationEx], A.[CalculationEx]),
               IIF(A.[AffectingID] IN (13975, 13962, 13964, 13971, 13973), 1, 0), IIF(A.[AmountTypeID] = 14041, 1, 0),
               A.[Amount], A.[ChildAmount], CEILING(A.[ChildAgeFrom]), CONVERT(int, A.[ChildAgeTo]), A.[DayAgeMax],
               A.[StayPay], [contract].[XmlText](B.[GroupCode]),
               CONCAT(N'<DateRestriction ApplyTo="',
                      CASE A.[ApplicationID] WHEN 14128 THEN N'Arrival' WHEN 14130 THEN N'Within'
                                             WHEN 14131 THEN N'Departure' WHEN 14132 THEN N'StayDays' ELSE N'Stay' END,
                      N'" BookingStart="', CONVERT(char(10), D.[SalesFrom], 23), N'" BookingEnd="',
                      CONVERT(char(10), D.[SalesTo], 23), N'" Start="', CONVERT(char(10), D.[DateFrom], 23),
                      N'" End="', CONVERT(char(10), D.[DateTo], 23), N'"/>'), D.[SalesFrom], D.[SalesTo]
        FROM   [contract].[ContractActions] AS A
               INNER JOIN [contract].[ContractActionOperators] AS O
                       ON  O.[ActionID] = A.[ActionID]
                       AND O.[OperatorID] = @OperatorID
                       AND O.[IsSelling] = 1
                       AND O.[Active] = 1
               INNER JOIN [contract].[ContractActionRooms] AS X
                       ON  X.[ActionID] = A.[ActionID]
                       AND X.[Active] = 1
               INNER JOIN #Rooms AS R
                       ON R.[RoomID] = X.[RoomID]
               LEFT JOIN [system].[Commons] AS B
                      ON B.[CommonID] = A.[BoardID]
               CROSS APPLY (SELECT ISNULL(O.[DateFrom], A.[DateFrom]) AS [DateFrom],
                                   ISNULL(O.[DateTo], A.[DateTo]) AS [DateTo],
                                   ISNULL(O.[SalesFrom], A.[SalesFrom]) AS [SalesFrom],
                                   ISNULL(O.[SalesTo], A.[SalesTo]) AS [SalesTo]) AS D
               -- EB; yüzdeli SPO; tutarlı zorunlu ücret; uzun konaklama (stay/pay, tüm konaklama, indirim)
               CROSS APPLY (SELECT CASE
                                WHEN A.[CategoryID] IN (14107, 14108) THEN 1
                                WHEN A.[CategoryID] = 14116 AND A.[AmountTypeID] = 14041 THEN 2
                                WHEN A.[CategoryID] = 14117 AND A.[AmountTypeID] = 14040 THEN 3
                                WHEN A.[CategoryID] = 14106 AND A.[RelationID] = 13978 THEN 4
                                WHEN A.[CategoryID] = 14106 AND A.[RelationID] = 13980 THEN 5
                                WHEN A.[CategoryID] = 14106 AND A.[RelationID] = 13979 THEN 6
                            END AS [Kind]) AS G
        WHERE  A.[ContractID] = @ContractID
        AND    A.[Active] = 1
        AND    A.[Status] = 1
        AND    A.[IsExporting] = 1
        AND    G.[Kind] IS NOT NULL
        AND    D.[SalesTo] > @Today;

        -- Birlikte kullanılabilen aksiyonlar ve oranın uygulandığı (hesap sırası farklı) aksiyonlar
        UPDATE A
        SET    [Compatible] = ISNULL(L.[Compatible], N''),
               [Appliances] = ISNULL(L.[Appliances], N'')
        FROM   #Actions AS A
               CROSS APPLY (SELECT STRING_AGG(CONVERT(nvarchar(max),
                                       CONCAT(N'                            <CompatibleWith GroupId="', X.[ActionID],
                                              N'"/>', @N)), N'') WITHIN GROUP (ORDER BY X.[Seq]) AS [Compatible],
                                   STRING_AGG(CONVERT(nvarchar(max),
                                       IIF(X.[IsBase] = 1,
                                           CONCAT(N'                                    <Appliance Type="Extra" Code="',
                                                  X.[ActionID], N'"/>', @N), N'')), N'')
                                       WITHIN GROUP (ORDER BY X.[Seq]) AS [Appliances]
                            FROM  (SELECT Y.[ActionID], Y.[Seq],
                                          IIF(Y.[CategoryID] <> IIF(A.[CategoryID] = 14107, 14108, 14107)
                                              AND Y.[CalculationEx] <> A.[CalculationEx]
                                              AND Y.[RelationID] NOT IN (14052, 14053, 14054, 14055), 1, 0) AS [IsBase]
                                   FROM   #Actions AS Y
                                   WHERE  Y.[No] = A.[No]
                                   AND    Y.[ActionID] <> A.[ActionID]
                                   AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractActionCombos] AS K
                                                      WHERE  K.[Active] = 1
                                                      AND    K.[ActionID] = IIF(A.[ActionID] < Y.[ActionID],
                                                                                A.[ActionID], Y.[ActionID])
                                                      AND    K.[OtherActionID] = IIF(A.[ActionID] < Y.[ActionID],
                                                                                     Y.[ActionID], A.[ActionID])))
                                  AS X) AS L;

        DECLARE @FeeName nvarchar(240) =
            ISNULL((SELECT NULLIF(T.TextEN, N'')
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionID] = 14053
                    AND    C.[Active] = 1), N'Compulsory Rate');

        /* Aksiyon yetişkin ve çocuk için ayrı yazılır; stay/pay'de her gün / ödeme çifti bir kez. */
        INSERT INTO #Lines ([No], [Part], [Sort], [Text])
        SELECT A.[No], 5, A.[Seq] * CONVERT(bigint, 1000) + I.[Item],
               CONCAT(N'                    <Extra GlobalType="', T.[GlobalType], N'" ApplianceCode="', A.[ActionID],
                      N'" CombiGroupId="', A.[ActionID], N'" SortIndex="', A.[CalculationEx], N'" Type="',
                      IIF(T.[GlobalType] = N'ID', CONCAT(I.[Stay], N'*', I.[Pay]), T.[GlobalType]), N'">', @N,
                      N'                        <Restrictions>', @N,
                      N'                            <Restriction>', @N,
                      N'                                <DateRestrictions>', @N,
                      N'                                    ',
                      IIF(T.[GlobalType] = N'ID',
                          CONCAT(N'<DateRestriction Start="', CONVERT(char(10), A.[SalesFrom], 23), N'" End="',
                                 CONVERT(char(10), A.[SalesTo], 23), N'"/>'), A.[Dates]), @N,
                      N'                                </DateRestrictions>', @N,
                      IIF(W.[Text] <> N'',
                          CONCAT(N'                                <StayRestrictions>', @N,
                                 N'                                    ', W.[Text], @N,
                                 N'                                </StayRestrictions>', @N), N''),
                      N'                                <BoardRestrictions>', @N,
                      N'                                    ',
                      IIF(A.[CategoryID] = 14116, CONCAT(N'<BoardRestriction Code="', A.[BoardCode], N'"/>'),
                          REPLACE(R.[BoardList], N'@@', N'                                    ')), @N,
                      N'                                </BoardRestrictions>', @N,
                      N'                            </Restriction>', @N,
                      N'                        </Restrictions>', @N)
               + CONCAT(N'                        <CompatibleExtras>', @N,
                      N'                            <CompatibleWith GroupId="', A.[ActionID], N'"/>', @N,
                      A.[Compatible],
                      N'                        </CompatibleExtras>', @N,
                      N'                        <Descriptions>', @N,
                      N'                            <Description Language="',
                      IIF(T.[GlobalType] = N'EB', N'DE', N'EN'), N'">', [contract].[XmlText](T.[Name]),
                      N'</Description>', @N,
                      N'                        </Descriptions>', @N,
                      N'                        <', V.[Tag], N's>', @N,
                      N'                            <', V.[Tag], N' ', V.[Value], N'>', @N,
                      N'                                <Appliances>', @N,
                      N'                                    <Appliance Type="Charge" Code="ExtraDay"/>', @N,
                      N'                                    <Appliance Type="Charge" Code="Board"/>', @N,
                      N'                                    <Appliance Type="Extra" Code="', A.[ActionID], N'"/>', @N,
                      IIF(T.[GlobalType] = N'EB', A.[Appliances], N''),
                      CASE WHEN T.[GlobalType] = N'ID' THEN N''
                           WHEN T.[GlobalType] = N'EC' AND I.[Item] = 2
                           THEN CONCAT(N'                                    <Appliance Type="Person" Code="C"',
                                       N' MinAge="',
                                       A.[ChildAgeFrom], N'" MaxAge="', A.[ChildAgeTo], N'"/>', @N)
                           ELSE CONCAT(N'                                    <Appliance Type="Person" Code="',
                                       IIF(I.[Item] = 1, N'A', N'C'), N'"/>', @N) END,
                      N'                                </Appliances>', @N,
                      N'                            </', V.[Tag], N'>', @N,
                      N'                        </', V.[Tag], N's>', @N,
                      N'                    </Extra>')
        FROM   #Actions AS A
               INNER JOIN #Rooms AS R
                       ON R.[No] = A.[No]
               CROSS APPLY (SELECT CASE WHEN A.[CategoryID] = 14117 THEN N'EC'
                                        WHEN A.[RelationID] = 13978 AND A.[CategoryID] = 14106 THEN N'ID'
                                        ELSE N'EB' END AS [GlobalType],
                                   CASE A.[CategoryID]
                                       WHEN 14107 THEN N'EB Turbo'
                                       WHEN 14108 THEN N'EB Normal'
                                       WHEN 14116 THEN N'SPO'
                                       WHEN 14117 THEN IIF(A.[RelationID] IN (14054, 14055), N'Service Fee', @FeeName)
                                       ELSE CASE A.[RelationID] WHEN 13978 THEN N'Stay/pay'
                                                                WHEN 13979 THEN N'StayDiscount'
                                                                ELSE N'LongStayAll' END END AS [Name]) AS T
               CROSS APPLY (SELECT P.[Item], 0 AS [Stay], 0 AS [Pay]
                            FROM  (VALUES (1), (2)) AS P ([Item])
                            WHERE  T.[GlobalType] <> N'ID'
                            UNION ALL
                            SELECT CONVERT(int, J.[key]) + 1, S.[Stay], S.[Pay]
                            FROM   OPENJSON(IIF(ISJSON(A.[StayPay]) = 1, A.[StayPay], N'[]')) AS J
                                   CROSS APPLY OPENJSON(J.[value]) WITH ([Stay] int, [Pay] int) AS S
                            WHERE  T.[GlobalType] = N'ID'
                            AND    J.[type] = 5
                            AND    S.[Stay] > 0) AS I
               CROSS APPLY (SELECT CASE
                                WHEN T.[GlobalType] = N'ID'
                                THEN CONCAT(N'<StayRestriction Min="P', I.[Stay], N'D" Max="P', I.[Stay] + 5, N'D"/>')
                                WHEN A.[CategoryID] = 14106 OR (A.[CategoryID] = 14116 AND A.[StayMin] > 0)
                                THEN CONCAT(N'<StayRestriction ApplyTo="Stay" Min="P', A.[StayMin], N'D" Max="P99D"/>')
                                ELSE N'' END AS [Text]) AS W
               CROSS APPLY (SELECT IIF(A.[IsReduction] = 1 OR T.[GlobalType] = N'ID', N'Reduction', N'Charge') AS [Tag],
                                   CASE WHEN T.[GlobalType] = N'ID'
                                        THEN CONCAT(N'Mode="Last" Nights="', I.[Stay], N'" DiscountedNights="',
                                                    I.[Stay] - I.[Pay], N'"')
                                        WHEN A.[IsPercent] = 1
                                        THEN CONCAT(N'Percent="', A.[Amount], N'" Calculation="PN"')
                                        ELSE CONCAT(N'Amount="', IIF(T.[GlobalType] = N'EC' AND I.[Item] = 2,
                                                                     A.[ChildAmount], A.[Amount]),
                                                    N'" Calculation="', IIF(T.[GlobalType] = N'EC', N'PN', N'PS'), N'"')
                                   END AS [Value]) AS V;

        /* ---------- Fiyat blokları ---------- */
        INSERT INTO #Lines ([No], [Part], [Text])
        SELECT R.[No], 6,
               CONCAT(N'                </Extras>', @N,
                      N'                <ChargeBlocks CalculationMode="', @Pricing, N'">', @N,
                      N'                    <ChargeBlock Type="Basic">', @N,
                      N'                        <Sections>')
        FROM   #Rooms AS R
        UNION ALL
        SELECT R.[No], 8,
               CONCAT(N'                        </Sections>', @N,
                      N'                        <BoardCharges>', @N,
                      N'                            <BoardCharge Board="', [contract].[XmlText](@BoardCode),
                      N'" Amount="0.00" Start="', CONVERT(char(10), @DateFrom, 23), N'" End="',
                      CONVERT(char(10), @DateTo, 23), N'"/>')
        FROM   #Rooms AS R
        UNION ALL
        SELECT R.[No], 10,
               CONCAT(N'                        </BoardCharges>', @N, N'                        <GuestCharges>')
        FROM   #Rooms AS R
        UNION ALL
        SELECT R.[No], 13,
               CONCAT(N'                        </GuestCharges>', @N,
                      N'                    </ChargeBlock>', @N,
                      N'                </ChargeBlocks>', @N,
                      N'            </Room>')
        FROM   #Rooms AS R;

        INSERT INTO #Lines ([No], [Part], [Sort], [Text])
        SELECT B.[No], 7, DATEDIFF(DAY, '20000101', B.[DateFrom]),
               CONCAT(N'                            <Section Start="', CONVERT(char(10), B.[DateFrom], 23), N'" End="',
                      CONVERT(char(10), B.[DateTo], 23), N'">', @N,
                      N'                                <BaseCharges SeasonStrategy="Hotel" SeasonStrategyMode="Stay">',
                      @N,
                      N'                                    <BaseCharge Amount="', B.[Amount],
                      N'" Type="ExtraDay" Duration="P1D"/>', @N,
                      N'                                </BaseCharges>', @N,
                      N'                            </Section>')
        FROM   #Bases AS B;

        INSERT INTO #Lines ([No], [Part], [Sort], [Text])
        SELECT B.[No], 9, B.[Sort] * 10 + P.[Item],
               CONCAT(N'                            <BoardCharge Board="', B.[Code], N'" Amount="',
                      IIF(P.[Item] = 1, B.[Amount], B.[ChildAmount]), N'"',
                      IIF(P.[Item] = 1, N'', N' MaxCount="1" MinCount="1"'),
                      N' Start="', CONVERT(char(10), B.[DateFrom], 23), N'" End="', CONVERT(char(10), B.[DateTo], 23),
                      N'" PersonType="', IIF(P.[Item] = 1, N'A', N'C'), N'"/>')
        FROM   #Boards AS B
               CROSS JOIN (VALUES (1), (2)) AS P ([Item]);

        INSERT INTO #Lines ([No], [Part], [Sort], [Text])
        SELECT C.[No], 11, C.[Sort],
               CONCAT(N'                            <GuestCharge Type="ExtraDay" AddToBaseCharge="true" Amount="',
                      C.[Amount], N'" MaxCount="', C.[Count], N'" MinCount="', C.[Count],
                      N'" Duration="P1D" PersonType="A" Start="', CONVERT(char(10), C.[DateFrom], 23), N'" End="',
                      CONVERT(char(10), C.[DateTo], 23), N'"/>')
        FROM   #Charges AS C
        WHERE  C.[IsChild] = 0;

        /* Çocuk farkı yetişkin sayısına göre değişmiyorsa bir kez, sınırsız yazılır; değişiyorsa her yetişkin sayısı
           için ayrı ve kişi sınırıyla. */
        INSERT INTO #Lines ([No], [Part], [Sort], [Text])
        SELECT C.[No], 12, C.[Sort],
               CONCAT(N'                            <GuestCharge Type="ExtraDay" AddToBaseCharge="true" Amount="',
                      C.[Amount], N'" MaxCount="', C.[Count], N'" MinCount="', C.[Count],
                      N'" Duration="P1D" MinAge="', G.[MinAge], N'" MaxAge="', C.[MaxAge],
                      N'" PersonType="C" Start="', CONVERT(char(10), C.[DateFrom], 23), N'" End="',
                      CONVERT(char(10), C.[DateTo], 23),
                      IIF(C.[Adult] = R.[StdAdult] AND D.[Differs] = 0, N'"/>',
                          CONCAT(N'">', @N,
                                 N'                                <GuestRestrictions>', @N,
                                 N'                                    <GuestRestriction MinPerson="',
                                 IIF(C.[Adult] = R.[StdAdult], R.[AdultMin], C.[Adult]), N'" MaxPerson="', C.[Adult],
                                 N'" PersonType="A"/>', @N,
                                 N'                                    <GuestRestriction MinPerson="', C.[Count],
                                 N'" MaxPerson="', C.[Count], N'" PersonType="C"/>', @N,
                                 N'                                </GuestRestrictions>', @N,
                                 N'                            </GuestCharge>')))
        FROM   #Charges AS C
               INNER JOIN #Rooms AS R
                       ON R.[No] = C.[No]
               CROSS APPLY (SELECT IIF(R.[InfantAge] > C.[MinAge],
                                       IIF(R.[InfantAge] IN (1.99, 2.99), 2, CONVERT(int, R.[InfantAge])),
                                       C.[MinAge]) AS [MinAge]) AS G
               CROSS APPLY (SELECT MAX(X.[Differs]) AS [Differs], MAX(X.[SameAsStd]) AS [SameAsStd]
                            FROM  (SELECT IIF(Y.[Adult] > R.[StdAdult] AND Y.[Amount] <> C.[Amount], 1, 0) AS [Differs],
                                          IIF(Y.[Adult] = R.[StdAdult] AND Y.[Amount] = C.[Amount], 1, 0) AS [SameAsStd]
                                   FROM   #Charges AS Y
                                   WHERE  Y.[No] = C.[No]
                                   AND    Y.[IsChild] = 1
                                   AND    Y.[DateFrom] = C.[DateFrom]
                                   AND    Y.[DateTo] = C.[DateTo]
                                   AND    Y.[Count] = C.[Count]
                                   AND    Y.[MinAge] = C.[MinAge]
                                   AND    Y.[MaxAge] = C.[MaxAge]) AS X) AS D
        WHERE  C.[IsChild] = 1
        AND    C.[MaxAge] > G.[MinAge]
        AND   (C.[Adult] = R.[StdAdult] OR D.[SameAsStd] = 0);
    END;

    SELECT @RevisionID AS [RevisionID], @ContractID AS [ContractID], @OperatorID AS [OperatorID],
           @Document AS [Document], @HotelName AS [HotelName], @HotelTruva AS [TruvaID], @RoomCount AS [RoomCount],
           (SELECT STRING_AGG(L.[Text], @N) WITHIN GROUP (ORDER BY L.[No], L.[Part], L.[Sort])
            FROM   #Lines AS L) AS [XmlText];
END
GO

/* Kontrol: menü kaydı ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants]
FROM   [system].[System] AS S
WHERE  S.[SystemID] = 10249;
GO

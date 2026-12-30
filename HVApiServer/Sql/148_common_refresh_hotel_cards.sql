/* ============================================================================
   HappyVerse - Eski sistemde sonradan değişen otel ve oda kartları (30.12.2026)
   Kaynak: HAPPYCORESSUN2.tscommon (eski veritabanının güncel yedeği). Yeni sistemdeki kartlar 26.11.2026'daki
   haliyle duruyor; o günden sonra eskide değişen kartlar burada yenilenir. Bu script yalnızca yordamı oluşturur,
   veri değiştirmez. Tekrar çalıştırılabilir. Önce 017, 039, 041 ve 111 çalışmış olmalıdır.

   Kullanım : EXECUTE [common].[RefreshHotelCards];                               -- farkları gösterir, yazmaz
              EXECUTE [common].[RefreshHotelCards] @Apply = 1;                    -- Truva numaraları dışında yazar
              EXECUTE [common].[RefreshHotelCards] @Apply = 1, @WithTruva = 1;    -- Truva numaralarını da yazar
   Kapsam   : iki sistemde de bulunan ve eskideki değişiklik tarihi daha yeni olan kartlar. Eksik kartlar 111'dedir.
   Yazılmaz : "Kept cards" listesinde nedeniyle gösterilir:
              - Newer in the new system   : kart yeni sistemde daha sonra değişmiş.
              - Edited in both systems    : kart aktarımdan sonra yeni sistemde de değişmiş (temporal geçmişten).
              - Closed in the old system  : kart eskide kapatılmış; kontratı olabileceği için burada kapatılmaz.
              - Deleted in the new system : kart yeni sistemde silinmiş.
   Truva    : [TruvaID] (otelde [ReferenceID] de; eskide Truva numarası tutabiliyor) farkları her zaman listelenir,
              yalnızca @WithTruva = 1 ile yazılır. Kart önce Truva'sız yenilenmişse sonradan da yazılabilir.
              EDF belgesindeki RoomKey bu numaradan üretilir (146).
   Oda      : [MinPax] / [MaxPax] 111'deki kurala uyuyorsa yeni kapasiteyle yenilenir, uymuyorsa korunur.
              Yenilenen odaların kişi kombinasyonları da eskiden alınır; yeni sistemde sonradan değişen satır kalır.
              Kontrat odalarının kendi kombinasyonları ([contract].[ContractRoomPaxes]) değişmez.
   Sonuç    : 1. özet; 2. alan alan farklar (Included = bu seçeneklerle yazılan); 3. yenilenmeyen kartlar.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [common].[RefreshHotelCards]
(
    @Apply     bit = 0,
    @WithTruva bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SELECT @Apply = ISNULL(@Apply, 0), @WithTruva = ISNULL(@WithTruva, 0);

    CREATE TABLE #Differences
    (
        [Table]     varchar(10)   NOT NULL,
        [CardID]    int           NOT NULL,
        [HotelID]   int           NOT NULL,
        [Field]     nvarchar(128) NOT NULL,
        [IsTruva]   bit           NOT NULL,
        [Current]   nvarchar(max) NULL,
        [Refreshed] nvarchar(max) NULL
    );

    BEGIN TRY
        SELECT O.[HotelID], U.[At], CONVERT(binary(8), T.[Version]) AS [RowVersion],
               IIF(U.[At] > ISNULL(T.[UpdatedAt], T.[CreatedAt]), 1, 0) AS [Changed],
               CASE WHEN U.[At] < ISNULL(T.[UpdatedAt], T.[CreatedAt]) THEN 'Newer in the new system'
                    WHEN T.[Active] <> 1 THEN 'Deleted in the new system'
                    WHEN O.[IsActive] <> 1 THEN 'Closed in the old system'
                    WHEN EXISTS (SELECT 1
                                 FROM   [common].[Hotels] FOR SYSTEM_TIME ALL AS V
                                 WHERE  V.[HotelID] = O.[HotelID]
                                 AND    ABS(DATEDIFF_BIG(MINUTE, V.[UpdatedAt], V.[ValidFrom])) <= 5)
                         THEN 'Edited in both systems'
               END AS [KeptReason]
        INTO   #Hotels
        FROM   [HAPPYCORESSUN2].[tscommon].[Hotels] AS O
               INNER JOIN [common].[Hotels] AS T
                       ON T.[HotelID] = O.[HotelID]
               CROSS APPLY (SELECT CONVERT(datetime2(0), O.[UserDate] AT TIME ZONE 'Turkey Standard Time'
                                                         AT TIME ZONE 'UTC') AS [At]) AS U
        WHERE  U.[At] <> ISNULL(T.[UpdatedAt], T.[CreatedAt])
        OR     O.[TruvaID] <> T.[TruvaID] OR O.[ReferenceID] <> T.[ReferenceID];

        SELECT O.[RoomID], U.[At], CONVERT(binary(8), T.[Version]) AS [RowVersion],
               IIF(U.[At] > ISNULL(T.[UpdatedAt], T.[CreatedAt]), 1, 0) AS [Changed],
               CASE WHEN U.[At] < ISNULL(T.[UpdatedAt], T.[CreatedAt]) THEN 'Newer in the new system'
                    WHEN T.[Active] <> 1 THEN 'Deleted in the new system'
                    WHEN O.[IsActive] <> 1 THEN 'Closed in the old system'
                    WHEN EXISTS (SELECT 1
                                 FROM   [common].[Rooms] FOR SYSTEM_TIME ALL AS V
                                 WHERE  V.[RoomID] = O.[RoomID]
                                 AND    ABS(DATEDIFF_BIG(MINUTE, V.[UpdatedAt], V.[ValidFrom])) <= 5)
                         THEN 'Edited in both systems'
               END AS [KeptReason]
        INTO   #Rooms
        FROM   [HAPPYCORESSUN2].[tscommon].[Rooms] AS O
               INNER JOIN [common].[Rooms] AS T
                       ON T.[RoomID] = O.[RoomID]
               CROSS APPLY (SELECT CONVERT(datetime2(0), O.[UserDate] AT TIME ZONE 'Turkey Standard Time'
                                                         AT TIME ZONE 'UTC') AS [At]) AS U
        WHERE  U.[At] <> ISNULL(T.[UpdatedAt], T.[CreatedAt])
        OR     O.[TruvaID] <> T.[TruvaID];

        -- Yeni kartın biçimindeki eski değerler. Commons'taki iki eski alanı yeni sistem kullanmaz, taşınmaz.
        SELECT O.[HotelID], O.[HotelCode], O.[HotelName], O.[HotelHint], O.[Details], O.[Factsheet], O.[CategoryID],
               O.[ClassID], O.[SubRegionID], O.[InvoicingID], O.[PaymentID], O.[PricingID], O.[DurationID],
               O.[ChildrenID], O.[GroupID], O.[BranchID], O.[LocationID], O.[Order], O.[GiataCode], O.[AlterCode],
               O.[TaxCode], O.[TaxName], O.[AcctCode], O.[EInvoice], O.[EInvMail], O.[TruvaID], O.[ReferenceID],
               O.[RateMin], O.[RateMax], O.[StayMin], O.[StayMax], O.[Points], O.[TotalRooms], O.[TotalFloors],
               O.[TotalBlocks], O.[DistanceToCity], O.[MinutesToCity], O.[DistanceToAirport], O.[MinutesToAirport],
               O.[DateFrom], O.[DateTo], O.[DateRenovated], O.[Category], O.[Level], O.[Status], O.[IsCommon],
               O.[IsDefault], O.[IsSpecial], O.[IconID],
               IIF(ISJSON(O.[Commons]) = 1,
                   JSON_MODIFY(JSON_MODIFY(O.[Commons], '$.commonaddress.hoteladdress', NULL),
                               '$.commonaddress.hotelphone', NULL), O.[Commons]) AS [Commons]
        INTO   #HotelsSource
        FROM   [HAPPYCORESSUN2].[tscommon].[Hotels] AS O
               INNER JOIN #Hotels AS N
                       ON  N.[HotelID] = O.[HotelID]
                       AND N.[KeptReason] IS NULL
               INNER JOIN [common].[Hotels] AS T
                       ON T.[HotelID] = O.[HotelID];

        -- Elle değiştirilmiş MinPax / MaxPax korunur; kurala uyan değer kapasiteyle birlikte yenilenir.
        SELECT O.[RoomID], O.[HotelID], O.[RoomCode], O.[RoomName], O.[RoomHint], O.[Details], O.[Features],
               O.[Mappings], O.[Notes], O.[Order], O.[CategoryID], O.[ViewID], O.[AllotmentID], O.[PricingID],
               O.[DurationID], O.[ChildrenID], O.[BuildingID], O.[SellingID], O.[BaseID], O.[GroupID], O.[CommonID],
               O.[GiataCode], O.[AlterCode], O.[GroupCode], O.[HotelCode], O.[BaseCode], O.[BaseValues], O.[TruvaID],
               O.[ReferenceID], O.[RateMin], O.[RateMax], O.[InfantAge], O.[ChildAge], O.[ChildAges], O.[RoomCount],
               O.[BedRooms], O.[StandartBed], O.[AdultMin], O.[AdultMax], O.[ChildMin], O.[ChildMax], O.[InfantMin],
               O.[InfantMax], O.[InfantSts], O.[TotalBed], O.[CalcAdult], O.[CalcChild], O.[Adult], O.[Child],
               O.[Forecast], O.[OneMale], O.[TwoMale], O.[Category], O.[Level], O.[Status], O.[IsBase], O.[IsCommon],
               O.[IsDefault], O.[IsSpecial], O.[IconID],
               IIF(T.[MinPax] = T.[AdultMin], O.[AdultMin], T.[MinPax]) AS [MinPax],
               IIF(T.[MaxPax] = T.[AdultMax] + T.[ChildMax], O.[AdultMax] + O.[ChildMax], T.[MaxPax]) AS [MaxPax]
        INTO   #RoomsSource
        FROM   [HAPPYCORESSUN2].[tscommon].[Rooms] AS O
               INNER JOIN #Rooms AS N
                       ON  N.[RoomID] = O.[RoomID]
                       AND N.[KeptReason] IS NULL
               INNER JOIN [common].[Rooms] AS T
                       ON T.[RoomID] = O.[RoomID];

        INSERT INTO #Differences ([Table], [CardID], [HotelID], [Field], [IsTruva], [Current], [Refreshed])
        SELECT 'Hotels', S.[HotelID], S.[HotelID], A.[key],
               IIF(A.[key] IN (N'TruvaID', N'ReferenceID'), 1, 0), B.[value], A.[value]
        FROM   #HotelsSource AS S
               INNER JOIN [common].[Hotels] AS T
                       ON T.[HotelID] = S.[HotelID]
               CROSS APPLY (SELECT S.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER) AS SJ([Json])
               CROSS APPLY (SELECT T.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER) AS TJ([Json])
               CROSS APPLY OPENJSON(SJ.[Json]) AS A
               CROSS APPLY (SELECT K.[value] FROM OPENJSON(TJ.[Json]) AS K WHERE K.[key] = A.[key]) AS B
        WHERE  EXISTS (SELECT A.[value] COLLATE Latin1_General_BIN2
                       EXCEPT
                       SELECT B.[value] COLLATE Latin1_General_BIN2);

        INSERT INTO #Differences ([Table], [CardID], [HotelID], [Field], [IsTruva], [Current], [Refreshed])
        SELECT 'Rooms', S.[RoomID], S.[HotelID], A.[key],
               IIF(A.[key] IN (N'TruvaID'), 1, 0), B.[value], A.[value]
        FROM   #RoomsSource AS S
               INNER JOIN [common].[Rooms] AS T
                       ON T.[RoomID] = S.[RoomID]
               CROSS APPLY (SELECT S.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER) AS SJ([Json])
               CROSS APPLY (SELECT T.* FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER) AS TJ([Json])
               CROSS APPLY OPENJSON(SJ.[Json]) AS A
               CROSS APPLY (SELECT K.[value] FROM OPENJSON(TJ.[Json]) AS K WHERE K.[key] = A.[key]) AS B
        WHERE  EXISTS (SELECT A.[value] COLLATE Latin1_General_BIN2
                       EXCEPT
                       SELECT B.[value] COLLATE Latin1_General_BIN2);

        -- Eski üretici tarihi değiştirmeden değer yazdığı için kombinasyonlar tarihle değil değerle karşılaştırılır.
        SELECT O.[RoomPaxID], IIF(T.[RoomPaxID] IS NULL, 1, 0) AS [IsNew]
        INTO   #Paxes
        FROM   [HAPPYCORESSUN2].[tscommon].[RoomPaxes] AS O
               INNER JOIN #Rooms AS N
                       ON  N.[RoomID] = O.[RoomID]
                       AND N.[KeptReason] IS NULL
                       AND N.[Changed] = 1
               LEFT JOIN [common].[RoomPaxes] AS T
                      ON T.[RoomPaxID] = O.[RoomPaxID]
               CROSS APPLY (SELECT CONVERT(datetime2(0), O.[UserDate] AT TIME ZONE 'Turkey Standard Time'
                                                         AT TIME ZONE 'UTC') AS [At]) AS U
        WHERE  O.[IsActive] = 1
        AND    (T.[RoomPaxID] IS NULL OR U.[At] >= ISNULL(T.[UpdatedAt], T.[CreatedAt]))
        AND    EXISTS (SELECT O.[RoomID], O.[Order], O.[PaxOrder], O.[Adult], O.[Child], O.[Child1From], O.[Child1To],
                              O.[Child1Disc], O.[Child2From], O.[Child2To], O.[Child2Disc], O.[Child3From],
                              O.[Child3To], O.[Child3Disc], O.[Child4From], O.[Child4To], O.[Child4Disc],
                              O.[Child5From], O.[Child5To], O.[Child5Disc], O.[AdultMultiply], O.[ChildMultiply],
                              O.[HotelID], O.[RoomCode], O.[ContractCode], O.[BaseCode], O.[BaseFormula],
                              O.[Category], O.[Level], O.[Status], O.[IconID]
                       EXCEPT
                       SELECT T.[RoomID], T.[Order], T.[PaxOrder], T.[Adult], T.[Child], T.[Child1From], T.[Child1To],
                              T.[Child1Disc], T.[Child2From], T.[Child2To], T.[Child2Disc], T.[Child3From],
                              T.[Child3To], T.[Child3Disc], T.[Child4From], T.[Child4To], T.[Child4Disc],
                              T.[Child5From], T.[Child5To], T.[Child5Disc], T.[AdultMultiply], T.[ChildMultiply],
                              T.[HotelID], T.[RoomCode], T.[ContractCode], T.[BaseCode], T.[BaseFormula],
                              T.[Category], T.[Level], T.[Status], T.[IconID]);

        IF EXISTS (SELECT 1
                   FROM   #Paxes AS N
                          INNER JOIN [HAPPYCORESSUN2].[tscommon].[RoomPaxes] AS O
                                  ON O.[RoomPaxID] = N.[RoomPaxID]
                          INNER JOIN [common].[RoomPaxes] AS T
                                  ON  T.[RoomPaxID] = N.[RoomPaxID]
                                  AND T.[RoomID] <> O.[RoomID])
            EXECUTE [system].[RaiseError] 409, 0,
                N'Some room combination numbers are already used in the new system. Nothing was refreshed.';

        IF @Apply = 1
        BEGIN
            BEGIN TRANSACTION;

            UPDATE T
            SET    [HotelCode] = S.[HotelCode], [HotelName] = S.[HotelName], [HotelHint] = S.[HotelHint],
                   [Commons] = S.[Commons], [Details] = S.[Details], [Factsheet] = S.[Factsheet],
                   [CategoryID] = S.[CategoryID], [ClassID] = S.[ClassID], [SubRegionID] = S.[SubRegionID],
                   [InvoicingID] = S.[InvoicingID], [PaymentID] = S.[PaymentID], [PricingID] = S.[PricingID],
                   [DurationID] = S.[DurationID], [ChildrenID] = S.[ChildrenID], [GroupID] = S.[GroupID],
                   [BranchID] = S.[BranchID], [LocationID] = S.[LocationID], [Order] = S.[Order],
                   [GiataCode] = S.[GiataCode], [AlterCode] = S.[AlterCode], [TaxCode] = S.[TaxCode],
                   [TaxName] = S.[TaxName], [AcctCode] = S.[AcctCode], [EInvoice] = S.[EInvoice],
                   [EInvMail] = S.[EInvMail], [TruvaID] = IIF(@WithTruva = 1, S.[TruvaID], T.[TruvaID]),
                   [ReferenceID] = IIF(@WithTruva = 1, S.[ReferenceID], T.[ReferenceID]), [RateMin] = S.[RateMin],
                   [RateMax] = S.[RateMax], [StayMin] = S.[StayMin], [StayMax] = S.[StayMax], [Points] = S.[Points],
                   [TotalRooms] = S.[TotalRooms], [TotalFloors] = S.[TotalFloors], [TotalBlocks] = S.[TotalBlocks],
                   [DistanceToCity] = S.[DistanceToCity], [MinutesToCity] = S.[MinutesToCity],
                   [DistanceToAirport] = S.[DistanceToAirport], [MinutesToAirport] = S.[MinutesToAirport],
                   [DateFrom] = S.[DateFrom], [DateTo] = S.[DateTo], [DateRenovated] = S.[DateRenovated],
                   [Category] = S.[Category], [Level] = S.[Level], [Status] = S.[Status], [IsCommon] = S.[IsCommon],
                   [IsDefault] = S.[IsDefault], [IsSpecial] = S.[IsSpecial], [IconID] = S.[IconID],
                   [UpdatedBy] = O.[UserID], [UpdatedTerminal] = O.[UserTerminal], [UpdatedAt] = N.[At]
            FROM   [common].[Hotels] AS T
                   INNER JOIN #HotelsSource AS S
                           ON S.[HotelID] = T.[HotelID]
                   INNER JOIN #Hotels AS N
                           ON  N.[HotelID] = T.[HotelID]
                           AND N.[RowVersion] = T.[Version]
                   INNER JOIN [HAPPYCORESSUN2].[tscommon].[Hotels] AS O
                           ON O.[HotelID] = T.[HotelID]
            WHERE  N.[Changed] = 1
            OR     @WithTruva = 1;

            IF @@ROWCOUNT <> (SELECT COUNT(*) FROM #Hotels AS N
                              WHERE  N.[KeptReason] IS NULL AND (N.[Changed] = 1 OR @WithTruva = 1))
                EXECUTE [system].[RaiseError] 409, 0,
                    N'Some cards were changed by another user meanwhile. Nothing was refreshed; please try again.';

            UPDATE T
            SET    [HotelID] = S.[HotelID], [RoomCode] = S.[RoomCode], [RoomName] = S.[RoomName],
                   [RoomHint] = S.[RoomHint], [Details] = S.[Details], [Features] = S.[Features],
                   [Mappings] = S.[Mappings], [Notes] = S.[Notes], [Order] = S.[Order], [CategoryID] = S.[CategoryID],
                   [ViewID] = S.[ViewID], [AllotmentID] = S.[AllotmentID], [PricingID] = S.[PricingID],
                   [DurationID] = S.[DurationID], [ChildrenID] = S.[ChildrenID], [BuildingID] = S.[BuildingID],
                   [SellingID] = S.[SellingID], [BaseID] = S.[BaseID], [GroupID] = S.[GroupID],
                   [CommonID] = S.[CommonID], [GiataCode] = S.[GiataCode], [AlterCode] = S.[AlterCode],
                   [GroupCode] = S.[GroupCode], [HotelCode] = S.[HotelCode], [BaseCode] = S.[BaseCode],
                   [BaseValues] = S.[BaseValues], [TruvaID] = IIF(@WithTruva = 1, S.[TruvaID], T.[TruvaID]),
                   [ReferenceID] = S.[ReferenceID], [RateMin] = S.[RateMin], [RateMax] = S.[RateMax],
                   [InfantAge] = S.[InfantAge], [ChildAge] = S.[ChildAge], [ChildAges] = S.[ChildAges],
                   [RoomCount] = S.[RoomCount], [BedRooms] = S.[BedRooms], [StandartBed] = S.[StandartBed],
                   [AdultMin] = S.[AdultMin], [AdultMax] = S.[AdultMax], [ChildMin] = S.[ChildMin],
                   [ChildMax] = S.[ChildMax], [InfantMin] = S.[InfantMin], [InfantMax] = S.[InfantMax],
                   [InfantSts] = S.[InfantSts], [TotalBed] = S.[TotalBed], [CalcAdult] = S.[CalcAdult],
                   [CalcChild] = S.[CalcChild], [Adult] = S.[Adult], [Child] = S.[Child], [Forecast] = S.[Forecast],
                   [OneMale] = S.[OneMale], [TwoMale] = S.[TwoMale], [Category] = S.[Category], [Level] = S.[Level],
                   [Status] = S.[Status], [IsBase] = S.[IsBase], [IsCommon] = S.[IsCommon],
                   [IsDefault] = S.[IsDefault], [IsSpecial] = S.[IsSpecial], [IconID] = S.[IconID],
                   [MinPax] = S.[MinPax], [MaxPax] = S.[MaxPax],
                   [UpdatedBy] = O.[UserID], [UpdatedTerminal] = O.[UserTerminal], [UpdatedAt] = N.[At]
            FROM   [common].[Rooms] AS T
                   INNER JOIN #RoomsSource AS S
                           ON S.[RoomID] = T.[RoomID]
                   INNER JOIN #Rooms AS N
                           ON  N.[RoomID] = T.[RoomID]
                           AND N.[RowVersion] = T.[Version]
                   INNER JOIN [HAPPYCORESSUN2].[tscommon].[Rooms] AS O
                           ON O.[RoomID] = T.[RoomID]
            WHERE  N.[Changed] = 1
            OR     @WithTruva = 1;

            IF @@ROWCOUNT <> (SELECT COUNT(*) FROM #Rooms AS N
                              WHERE  N.[KeptReason] IS NULL AND (N.[Changed] = 1 OR @WithTruva = 1))
                EXECUTE [system].[RaiseError] 409, 0,
                    N'Some cards were changed by another user meanwhile. Nothing was refreshed; please try again.';

            UPDATE T
            SET    [Order] = O.[Order], [PaxOrder] = O.[PaxOrder], [Adult] = O.[Adult], [Child] = O.[Child],
                   [Child1From] = O.[Child1From], [Child1To] = O.[Child1To], [Child1Disc] = O.[Child1Disc],
                   [Child2From] = O.[Child2From], [Child2To] = O.[Child2To], [Child2Disc] = O.[Child2Disc],
                   [Child3From] = O.[Child3From], [Child3To] = O.[Child3To], [Child3Disc] = O.[Child3Disc],
                   [Child4From] = O.[Child4From], [Child4To] = O.[Child4To], [Child4Disc] = O.[Child4Disc],
                   [Child5From] = O.[Child5From], [Child5To] = O.[Child5To], [Child5Disc] = O.[Child5Disc],
                   [AdultMultiply] = O.[AdultMultiply], [ChildMultiply] = O.[ChildMultiply], [HotelID] = O.[HotelID],
                   [RoomCode] = O.[RoomCode], [ContractCode] = O.[ContractCode], [BaseCode] = O.[BaseCode],
                   [BaseFormula] = O.[BaseFormula], [Category] = O.[Category], [Level] = O.[Level],
                   [Status] = O.[Status], [IconID] = O.[IconID],
                   [UpdatedBy] = O.[UserID], [UpdatedTerminal] = O.[UserTerminal], [UpdatedAt] = U.[At]
            FROM   [common].[RoomPaxes] AS T
                   INNER JOIN #Paxes AS N
                           ON  N.[RoomPaxID] = T.[RoomPaxID]
                           AND N.[IsNew] = 0
                   INNER JOIN [HAPPYCORESSUN2].[tscommon].[RoomPaxes] AS O
                           ON O.[RoomPaxID] = T.[RoomPaxID]
                   CROSS APPLY (SELECT CONVERT(datetime2(0), O.[UserDate] AT TIME ZONE 'Turkey Standard Time'
                                                             AT TIME ZONE 'UTC') AS [At]) AS U;

            INSERT INTO [common].[RoomPaxes]
                   ([RoomPaxID], [RoomID], [Order], [PaxOrder], [Adult], [Child], [Child1From], [Child1To],
                    [Child1Disc], [Child2From], [Child2To], [Child2Disc], [Child3From], [Child3To], [Child3Disc],
                    [Child4From], [Child4To], [Child4Disc], [Child5From], [Child5To], [Child5Disc], [AdultMultiply],
                    [ChildMultiply], [HotelID], [RoomCode], [ContractCode], [BaseCode], [BaseFormula], [Category],
                    [Level], [Status], [IconID], [Active], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy],
                    [UpdatedTerminal], [UpdatedAt])
            SELECT O.[RoomPaxID], O.[RoomID], O.[Order], O.[PaxOrder], O.[Adult], O.[Child], O.[Child1From],
                   O.[Child1To], O.[Child1Disc], O.[Child2From], O.[Child2To], O.[Child2Disc], O.[Child3From],
                   O.[Child3To], O.[Child3Disc], O.[Child4From], O.[Child4To], O.[Child4Disc], O.[Child5From],
                   O.[Child5To], O.[Child5Disc], O.[AdultMultiply], O.[ChildMultiply], O.[HotelID], O.[RoomCode],
                   O.[ContractCode], O.[BaseCode], O.[BaseFormula], O.[Category], O.[Level], O.[Status], O.[IconID],
                   1, O.[UserID], O.[UserTerminal], U.[At], O.[UserID], O.[UserTerminal], U.[At]
            FROM   [HAPPYCORESSUN2].[tscommon].[RoomPaxes] AS O
                   INNER JOIN #Paxes AS N
                           ON  N.[RoomPaxID] = O.[RoomPaxID]
                           AND N.[IsNew] = 1
                   CROSS APPLY (SELECT CONVERT(datetime2(0), O.[UserDate] AT TIME ZONE 'Turkey Standard Time'
                                                             AT TIME ZONE 'UTC') AS [At]) AS U;

            COMMIT TRANSACTION;

            -- Bütün kartlar: zaten eşit olan rehber satırı değişmez.
            EXECUTE [workspace].[SyncContacts] 0, 0, 0, N'SCRIPT 148';
        END;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial') AS [Mode], @WithTruva AS [WithTruva],
               (SELECT COUNT(*) FROM #Hotels AS N WHERE N.[KeptReason] IS NULL AND N.[Changed] = 1) AS [Hotels],
               (SELECT COUNT(*) FROM #Rooms AS N WHERE N.[KeptReason] IS NULL AND N.[Changed] = 1) AS [Rooms],
               (SELECT COUNT(*) FROM #Paxes AS N WHERE N.[IsNew] = 0) AS [ChangedRoomPaxes],
               (SELECT COUNT(*) FROM #Paxes AS N WHERE N.[IsNew] = 1) AS [NewRoomPaxes],
               (SELECT COUNT(DISTINCT CONCAT(D.[Table], D.[CardID])) FROM #Differences AS D
                WHERE  D.[IsTruva] = 1) AS [CardsWithOtherTruvaID],
               (SELECT COUNT(*) FROM #Hotels AS N WHERE N.[KeptReason] IS NOT NULL)
               + (SELECT COUNT(*) FROM #Rooms AS N WHERE N.[KeptReason] IS NOT NULL) AS [KeptCards];

        SELECT D.[Table], D.[HotelID], D.[CardID], D.[Field],
               CONVERT(bit, IIF(D.[IsTruva] = 0 OR @WithTruva = 1, 1, 0)) AS [Included], D.[Current], D.[Refreshed]
        FROM   #Differences AS D
        ORDER BY D.[IsTruva] DESC, D.[Table], D.[HotelID], D.[CardID], D.[Field];

        SELECT K.[Table], K.[HotelID], K.[CardID], K.[KeptReason]
        FROM  (SELECT 'Hotels' AS [Table], N.[HotelID], N.[HotelID] AS [CardID], N.[KeptReason]
               FROM   #Hotels AS N
               UNION ALL
               SELECT 'Rooms', R.[HotelID], N.[RoomID], N.[KeptReason]
               FROM   #Rooms AS N
                      INNER JOIN [common].[Rooms] AS R
                              ON R.[RoomID] = N.[RoomID]) AS K
        WHERE  K.[KeptReason] IS NOT NULL
        ORDER BY K.[Table], K.[HotelID], K.[CardID];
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

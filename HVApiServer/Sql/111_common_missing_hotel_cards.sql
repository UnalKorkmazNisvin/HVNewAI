/* ============================================================================
   HappyVerse - Eski sistemde sonradan açılan otel ve oda kartları (26.12.2026)
   Kaynak: HAPPYCORESSUN2.tscommon (eski veritabanının güncel yedeği). Kartlar yeni sisteme 26.11.2026'daki haliyle
   gelmişti; o günden sonra açılan kartlar burada eklenir. Bu script yalnızca yordamı oluşturur, veri taşımaz.
   Tekrar çalıştırılabilir. Önce 017, 039 ve 041 çalışmış olmalıdır.

   Kullanım : EXECUTE [common].[ImportMissingHotelCards];               -- eklenecekleri gösterir, yazmaz
              EXECUTE [common].[ImportMissingHotelCards] @Apply = 1;
   Kapsam   : eskide etkin olup yeni sistemde numarası bulunmayan oteller, odalar ve o odaların kişi kombinasyonları.
              Numaralar korunur. Yeni sistemde bulunan karta dokunulmaz, eskide sonradan değişmiş olsa bile.
   Oda      : [MinPax] = en az yetişkin, [MaxPax] = en çok yetişkin + çocuk (aktarılmış bütün odalardaki kural).
   Sonraki  : iletişim rehberi eşitlenir ve üç sequence tablodaki en büyük numaranın önüne alınır. [RoomPaxID]
              geride kalmıştı (100001; tabloda 215547) ve ileride oda kaydını durdurabilirdi.
              Ardından kontrat aktarımları (094, 097, 100, 103) yeniden çalıştırılırsa bu otellerin kontratları gelir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [common].[ImportMissingHotelCards]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Sql nvarchar(max);

    BEGIN TRY
        SELECT O.[HotelID]
        INTO   #Hotels
        FROM   [HAPPYCORESSUN2].[tscommon].[Hotels] AS O
        WHERE  O.[IsActive] = 1
        AND    NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = O.[HotelID]);

        SELECT O.[RoomID], O.[HotelID]
        INTO   #Rooms
        FROM   [HAPPYCORESSUN2].[tscommon].[Rooms] AS O
        WHERE  O.[IsActive] = 1
        AND    NOT EXISTS (SELECT 1 FROM [common].[Rooms] AS R WHERE R.[RoomID] = O.[RoomID])
        AND    (EXISTS (SELECT 1 FROM #Hotels AS N WHERE N.[HotelID] = O.[HotelID])
                OR EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = O.[HotelID] AND H.[Active] = 1));

        SELECT O.[RoomPaxID]
        INTO   #Paxes
        FROM   [HAPPYCORESSUN2].[tscommon].[RoomPaxes] AS O
               INNER JOIN #Rooms AS N
                       ON N.[RoomID] = O.[RoomID]
        WHERE  O.[IsActive] = 1;

        IF EXISTS (SELECT 1
                   FROM   [common].[RoomPaxes] AS X
                          INNER JOIN #Paxes AS N
                                  ON N.[RoomPaxID] = X.[RoomPaxID])
            EXECUTE [system].[RaiseError] 409, 0,
                N'Some room combination numbers are already used in the new system. Nothing was imported.';

        IF @Apply = 1
        BEGIN
            BEGIN TRANSACTION;

            INSERT INTO [common].[Hotels]
                   ([HotelID], [HotelCode], [HotelName], [HotelHint], [Commons], [Details], [Factsheet], [CategoryID],
                    [ClassID], [SubRegionID], [InvoicingID], [PaymentID], [PricingID], [DurationID], [ChildrenID],
                    [GroupID], [BranchID], [LocationID], [Order], [GiataCode], [AlterCode], [TaxCode], [TaxName],
                    [AcctCode], [EInvoice], [EInvMail], [TruvaID], [ReferenceID], [RateMin], [RateMax], [StayMin],
                    [StayMax], [Points], [TotalRooms], [TotalFloors], [TotalBlocks], [DistanceToCity], [MinutesToCity],
                    [DistanceToAirport], [MinutesToAirport], [DateFrom], [DateTo], [DateRenovated], [Category],
                    [Level], [Status], [IsCommon], [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy],
                    [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal], [UpdatedAt])
            SELECT O.[HotelID], O.[HotelCode], O.[HotelName], O.[HotelHint], O.[Commons], O.[Details], O.[Factsheet],
                   O.[CategoryID], O.[ClassID], O.[SubRegionID], O.[InvoicingID], O.[PaymentID], O.[PricingID],
                   O.[DurationID], O.[ChildrenID], O.[GroupID], O.[BranchID], O.[LocationID], O.[Order], O.[GiataCode],
                   O.[AlterCode], O.[TaxCode], O.[TaxName], O.[AcctCode], O.[EInvoice], O.[EInvMail], O.[TruvaID],
                   O.[ReferenceID], O.[RateMin], O.[RateMax], O.[StayMin], O.[StayMax], O.[Points], O.[TotalRooms],
                   O.[TotalFloors], O.[TotalBlocks], O.[DistanceToCity], O.[MinutesToCity], O.[DistanceToAirport],
                   O.[MinutesToAirport], O.[DateFrom], O.[DateTo], O.[DateRenovated], O.[Category], O.[Level],
                   O.[Status], O.[IsCommon], O.[IsDefault], O.[IsSpecial], O.[IconID], 1, O.[UserID], O.[UserTerminal],
                   U.[At], O.[UserID], O.[UserTerminal], U.[At]
            FROM   [HAPPYCORESSUN2].[tscommon].[Hotels] AS O
                   INNER JOIN #Hotels AS N
                           ON N.[HotelID] = O.[HotelID]
                   CROSS APPLY (SELECT CONVERT(datetime2(0), O.[UserDate] AT TIME ZONE 'Turkey Standard Time'
                                                             AT TIME ZONE 'UTC') AS [At]) AS U;

            INSERT INTO [common].[Rooms]
                   ([RoomID], [HotelID], [RoomCode], [RoomName], [RoomHint], [Details], [Features], [Mappings],
                    [Notes], [Order], [CategoryID], [ViewID], [AllotmentID], [PricingID], [DurationID], [ChildrenID],
                    [BuildingID], [SellingID], [BaseID], [GroupID], [CommonID], [GiataCode], [AlterCode], [GroupCode],
                    [HotelCode], [BaseCode], [BaseValues], [TruvaID], [ReferenceID], [RateMin], [RateMax], [InfantAge],
                    [ChildAge], [ChildAges], [RoomCount], [BedRooms], [StandartBed], [AdultMin], [AdultMax],
                    [ChildMin], [ChildMax], [InfantMin], [InfantMax], [InfantSts], [TotalBed], [CalcAdult],
                    [CalcChild], [Adult], [Child], [Forecast], [OneMale], [TwoMale], [Category], [Level], [Status],
                    [IsBase], [IsCommon], [IsDefault], [IsSpecial], [IconID], [MinPax], [MaxPax], [RoomMin], [RoomMax],
                    [Active], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal], [UpdatedAt])
            SELECT O.[RoomID], O.[HotelID], O.[RoomCode], O.[RoomName], O.[RoomHint], O.[Details], O.[Features],
                   O.[Mappings], O.[Notes], O.[Order], O.[CategoryID], O.[ViewID], O.[AllotmentID], O.[PricingID],
                   O.[DurationID], O.[ChildrenID], O.[BuildingID], O.[SellingID], O.[BaseID], O.[GroupID],
                   O.[CommonID], O.[GiataCode], O.[AlterCode], O.[GroupCode], O.[HotelCode], O.[BaseCode],
                   O.[BaseValues], O.[TruvaID], O.[ReferenceID], O.[RateMin], O.[RateMax], O.[InfantAge], O.[ChildAge],
                   O.[ChildAges], O.[RoomCount], O.[BedRooms], O.[StandartBed], O.[AdultMin], O.[AdultMax],
                   O.[ChildMin], O.[ChildMax], O.[InfantMin], O.[InfantMax], O.[InfantSts], O.[TotalBed],
                   O.[CalcAdult], O.[CalcChild], O.[Adult], O.[Child], O.[Forecast], O.[OneMale], O.[TwoMale],
                   O.[Category], O.[Level], O.[Status], O.[IsBase], O.[IsCommon], O.[IsDefault], O.[IsSpecial],
                   O.[IconID], O.[AdultMin], O.[AdultMax] + O.[ChildMax], 0, 0, 1, O.[UserID], O.[UserTerminal],
                   U.[At], O.[UserID], O.[UserTerminal], U.[At]
            FROM   [HAPPYCORESSUN2].[tscommon].[Rooms] AS O
                   INNER JOIN #Rooms AS N
                           ON N.[RoomID] = O.[RoomID]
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
                   O.[ContractCode], O.[BaseCode], O.[BaseFormula], O.[Category], O.[Level], O.[Status], O.[IconID], 1,
                   O.[UserID], O.[UserTerminal], U.[At], O.[UserID], O.[UserTerminal], U.[At]
            FROM   [HAPPYCORESSUN2].[tscommon].[RoomPaxes] AS O
                   INNER JOIN #Paxes AS N
                           ON N.[RoomPaxID] = O.[RoomPaxID]
                   CROSS APPLY (SELECT CONVERT(datetime2(0), O.[UserDate] AT TIME ZONE 'Turkey Standard Time'
                                                             AT TIME ZONE 'UTC') AS [At]) AS U;

            COMMIT TRANSACTION;

            SELECT @Sql = STRING_AGG(CONCAT(N'ALTER SEQUENCE ', M.[Sequence], N' RESTART WITH ', M.[MaxID] + 1,
                                            N';'), N' ')
            FROM  (SELECT N'[common].[HotelID]' AS [Sequence], MAX(CONVERT(bigint, H.[HotelID])) AS [MaxID]
                   FROM   [common].[Hotels] AS H
                   UNION ALL
                   SELECT N'[common].[RoomID]', MAX(CONVERT(bigint, R.[RoomID])) FROM [common].[Rooms] AS R
                   UNION ALL
                   SELECT N'[common].[RoomPaxID]', MAX(CONVERT(bigint, P.[RoomPaxID]))
                   FROM   [common].[RoomPaxes] AS P) AS M
                   INNER JOIN sys.sequences AS S
                           ON S.[object_id] = OBJECT_ID(M.[Sequence])
            WHERE  CONVERT(bigint, S.[current_value]) <= M.[MaxID];

            IF @Sql IS NOT NULL
                EXECUTE sys.sp_executesql @Sql;

            -- Bütün kartlar: zaten eşit olan rehber satırı değişmez.
            EXECUTE [workspace].[SyncContacts] 0, 0, 0, N'SCRIPT 111';
        END;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial') AS [Mode], (SELECT COUNT(*) FROM #Hotels) AS [Hotels],
               (SELECT COUNT(*) FROM #Rooms) AS [Rooms], (SELECT COUNT(*) FROM #Paxes) AS [RoomPaxes];

        SELECT N.[HotelID], O.[HotelCode], (SELECT COUNT(*) FROM #Rooms AS R WHERE R.[HotelID] = N.[HotelID]) AS [Rooms]
        FROM   #Hotels AS N
               INNER JOIN [HAPPYCORESSUN2].[tscommon].[Hotels] AS O
                       ON O.[HotelID] = N.[HotelID]
        ORDER BY N.[HotelID];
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

/* ============================================================================
   HappyVerse - [operation].[Flights]: uçuş kodları (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-053 script'leri çalışmış olmalıdır.

   Yordamlar: GetFlightsList, GetFlightsItem, CrudFlights (eski yordamlar tssystem / tscommon tablolarını okuduğu
              için çalışmaz).
   Ekran   : 11254 Flight Codes (Flight Operation modülü). Tür alanı Types = form kaydının Lines değeri (1614);
             aktarılan 2 kaydın ikisi de 1614'tür. 11255 Flight Plan bu tabloya bağlanmaz (ayrı iş).
             Yetki [system].[EntityFormID]('Flights', Types); fonksiyon bu dosyada yeniden tanımlanır.
   Bağlantılar: TakeOffID / LandingID / TransferID -> Geographics 1116 (havalimanı), CarrierID -> [common].[Company]
             Category 6 (havayolu), AircraftID -> Operations 1612 (uçak modeli), ConnectionID / ReturnID -> Flights.
   Sayılar : [operation].[GetEntityTypeCounts] 'Flights' dalı (Type = Types).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve
   Flights (054) satırları (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons ekran (View) başına (019), Operations ve
   Flights tür (Types) başına, diğer operation tabloları tek satır (Type 0). Yetki istenmez (kart yetkisiz
   kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation
   tablolarını buraya devreder. Son tanım: Sql\054. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Aktif uçuş kodları. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   @Types: 1614 Flight Codes (form 11254; yetki o türün formundan istenir). @CarrierID: havayolu ([common].[Company],
   Category 6). Havalimanı adları (TakeOffName / LandingName) @Language dilinde (yoksa İngilizce) gelir. */
CREATE OR ALTER PROCEDURE [operation].[GetFlightsList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @Types     int        = 0,
    @CarrierID int        = 0,
    @Status    smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @Types = IIF(ISNULL(@Types, 0) < 0, 0, ISNULL(@Types, 0));

    DECLARE @FormID int = [system].[EntityFormID]('Flights', @Types);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT F.[FlightsID], F.[Types], F.[Code], F.[Name], F.[PortFrom], F.[TakeOff], F.[PortTo], F.[Landing],
           F.[PortTransfer], F.[TakeOffID], F.[LandingID], F.[CarrierID], F.[AircraftID],
           ISNULL(NULLIF(TT.TextUser, N''), TT.TextEN) AS [TakeOffName],
           ISNULL(NULLIF(LT.TextUser, N''), LT.TextEN) AS [LandingName],
           C.[CompanyName] AS [CarrierName],
           F.[Seats], F.[SeatsMax], F.[DateFrom], F.[DateTo], F.[Order], F.[Category], F.[Level], F.[Status],
           F.[IconID]
    FROM   [operation].[Flights] AS F
           LEFT JOIN [system].[Geographics] AS T
                  ON  T.[GeographicID] = F.[TakeOffID]
           OUTER APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS TT
           LEFT JOIN [system].[Geographics] AS L
                  ON  L.[GeographicID] = F.[LandingID]
           OUTER APPLY [system].[CaptionTexts](L.[GeographicName], @Language) AS LT
           LEFT JOIN [common].[Company] AS C
                  ON  C.[CompanyID] = F.[CarrierID]
                  AND C.[Active]    = 1
    WHERE  F.[Active] = 1
    AND    (@Types = 0 OR F.[Types] = @Types)
    AND    (ISNULL(@CarrierID, 0) <= 0 OR F.[CarrierID] = @CarrierID)
    AND    (ISNULL(@Status, -1) < 0 OR F.[Status] = @Status)
    ORDER BY F.[Code], F.[FlightsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. Yetki kaydın türünün formundan. */
CREATE OR ALTER PROCEDURE [operation].[GetFlightsItem]
(
    @UserId    int,
    @FlightsID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowType int = ISNULL((SELECT F.[Types] FROM [operation].[Flights] AS F
                                   WHERE F.[FlightsID] = @FlightsID AND F.[Active] = 1), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Flights', @RowType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT F.[FlightsID], F.[Types], F.[Code], F.[Name], F.[Order], F.[Connection], F.[AlterCode], F.[IATACode],
           F.[Notes], F.[Details], F.[PortFrom], F.[TakeOff], F.[PortTo], F.[Landing], F.[PortTransfer],
           F.[TransferLanding], F.[TransferTakeOff], F.[Count], F.[Seats], F.[SeatsMax], F.[TakeOffID], F.[LandingID],
           F.[TransferID], F.[ConnectionID], F.[ReturnID], F.[AircraftID], F.[CarrierID], F.[TruvaID],
           F.[ReferenceID], F.[OptionsID], F.[DateFrom], F.[DateTo], F.[Category], F.[Level], F.[Status], F.[IconID],
           F.[CreatedBy], F.[CreatedTerminal], F.[CreatedAt], F.[UpdatedBy], F.[UpdatedTerminal], F.[UpdatedAt]
    FROM   [operation].[Flights] AS F
    WHERE  F.[FlightsID] = @FlightsID
    AND    F.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün formu (1614 -> 11254; Create 10443, Update 10442,
   Delete 10441); tür güncelleme ve silmede kayıttan gelir ve değiştirilemez (422).
   - Tür [system].[EntityFormID] listesinde formu olan bir tür olmalıdır (bugün yalnızca 1614; 400).
   - Kod zorunludur ve aynı türdeki aktif uçuşlar arasında tekildir (409).
   - Havalimanları (TakeOffID, LandingID, TransferID) aktif Geographics 1116, havayolu (CarrierID) aktif
     [common].[Company] Category 6, uçak (AircraftID) aktif uçak modeli (Operations 1612), bağlantı ve dönüş uçuşu
     (ConnectionID, ReturnID) başka bir aktif uçuş olmalıdır. Yalnızca değer değiştiğinde denetlenir (aktarılan
     veride AircraftID 207 sözlükte yok); 0 = seçilmedi. Geçersizse 400.
   - PortFrom / PortTo / PortTransfer havalimanının kodundan (GeographicCode) yazılır; havalimanı seçilmemişse
     gönderilen değer kalır.
   - Saatler (TakeOff, Landing, TransferLanding, TransferTakeOff) boş ya da 'SS:DD' olmalıdır (400).
   - Ad boşsa koddan ve rotadan üretilir: 'XQ 0125  ( TXL - 10:30 - AYT - 13:45 )' (aktarılan verideki biçim).
   - DateTo, DateFrom'dan önce olamaz (400). Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır.
   - DELETE kaydı silinmiş işaretler (Active = 9); başka bir uçuş bağlantı ya da dönüş olarak gösteriyorsa 409.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudFlights]
(
    @FlightsID       int,
    @Types           int,
    @Code            varchar(12),
    @Name            varchar(60),
    @Order           smallint,
    @Connection      varchar(12),
    @AlterCode       varchar(20),
    @IATACode        varchar(20),
    @Notes           nvarchar(120),
    @Details         varchar(800),
    @PortFrom        varchar(4),
    @TakeOff         varchar(5),
    @PortTo          varchar(4),
    @Landing         varchar(5),
    @PortTransfer    varchar(4),
    @TransferLanding varchar(5),
    @TransferTakeOff varchar(5),
    @Count           smallint,
    @Seats           smallint,
    @SeatsMax        smallint,
    @TakeOffID       int,
    @LandingID       int,
    @TransferID      int,
    @ConnectionID    int,
    @ReturnID        int,
    @AircraftID      int,
    @CarrierID       int,
    @TruvaID         int,
    @ReferenceID     int,
    @OptionsID       int,
    @DateFrom        date,
    @DateTo          date,
    @Category        tinyint,
    @Level           tinyint,
    @Status          tinyint,
    @IconID          int,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @TypeIn     int = @Types;
    DECLARE @Row        TABLE
    (
        [Types]        int NOT NULL,
        [TakeOffID]    int NOT NULL,
        [LandingID]    int NOT NULL,
        [TransferID]   int NOT NULL,
        [ConnectionID] int NOT NULL,
        [ReturnID]     int NOT NULL,
        [AircraftID]   int NOT NULL,
        [CarrierID]    int NOT NULL
    );

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Code            = LTRIM(RTRIM(ISNULL(@Code, ''))),
                   @Name            = LTRIM(RTRIM(ISNULL(@Name, ''))),
                   @Order           = ISNULL(@Order, 0),
                   @Connection      = LTRIM(RTRIM(ISNULL(@Connection, ''))),
                   @AlterCode       = LTRIM(RTRIM(ISNULL(@AlterCode, ''))),
                   @IATACode        = LTRIM(RTRIM(ISNULL(@IATACode, ''))),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @PortFrom        = UPPER(LTRIM(RTRIM(ISNULL(@PortFrom, '')))),
                   @TakeOff         = LTRIM(RTRIM(ISNULL(@TakeOff, ''))),
                   @PortTo          = UPPER(LTRIM(RTRIM(ISNULL(@PortTo, '')))),
                   @Landing         = LTRIM(RTRIM(ISNULL(@Landing, ''))),
                   @PortTransfer    = UPPER(LTRIM(RTRIM(ISNULL(@PortTransfer, '')))),
                   @TransferLanding = LTRIM(RTRIM(ISNULL(@TransferLanding, ''))),
                   @TransferTakeOff = LTRIM(RTRIM(ISNULL(@TransferTakeOff, ''))),
                   @Count           = ISNULL(@Count, 0),
                   @Seats           = ISNULL(@Seats, 0),
                   @SeatsMax        = ISNULL(@SeatsMax, 0),
                   @TakeOffID       = IIF(ISNULL(@TakeOffID, 0) < 0, 0, ISNULL(@TakeOffID, 0)),
                   @LandingID       = IIF(ISNULL(@LandingID, 0) < 0, 0, ISNULL(@LandingID, 0)),
                   @TransferID      = IIF(ISNULL(@TransferID, 0) < 0, 0, ISNULL(@TransferID, 0)),
                   @ConnectionID    = IIF(ISNULL(@ConnectionID, 0) < 0, 0, ISNULL(@ConnectionID, 0)),
                   @ReturnID        = IIF(ISNULL(@ReturnID, 0) < 0, 0, ISNULL(@ReturnID, 0)),
                   @AircraftID      = IIF(ISNULL(@AircraftID, 0) < 0, 0, ISNULL(@AircraftID, 0)),
                   @CarrierID       = IIF(ISNULL(@CarrierID, 0) < 0, 0, ISNULL(@CarrierID, 0)),
                   @TruvaID         = ISNULL(@TruvaID, 0),
                   @ReferenceID     = ISNULL(@ReferenceID, 0),
                   @OptionsID       = ISNULL(@OptionsID, 0),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1),
                   @IconID          = ISNULL(@IconID, 188);

            IF @Code = ''
                EXECUTE [system].[RaiseError] 400, 0, N'The flight code is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            IF EXISTS (SELECT 1
                       FROM   (VALUES (@TakeOff), (@Landing), (@TransferLanding), (@TransferTakeOff)) AS T ([Value])
                       WHERE  T.[Value] <> ''
                       AND    (T.[Value] NOT LIKE '[0-2][0-9]:[0-5][0-9]' OR TRY_CONVERT(time(0), T.[Value]) IS NULL))
                EXECUTE [system].[RaiseError] 400, 0, N'Flight times must be in HH:MM format.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            INSERT INTO @Row ([Types], [TakeOffID], [LandingID], [TransferID], [ConnectionID], [ReturnID],
                              [AircraftID], [CarrierID])
            SELECT F.[Types], F.[TakeOffID], F.[LandingID], F.[TransferID], F.[ConnectionID], F.[ReturnID],
                   F.[AircraftID], F.[CarrierID]
            FROM   [operation].[Flights] AS F WITH (UPDLOCK, ROWLOCK)
            WHERE  F.[FlightsID] = @FlightsID
            AND    F.[Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@TypeIn, (SELECT R.[Types] FROM @Row AS R)) <> (SELECT R.[Types] FROM @Row AS R)
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @Types = (SELECT R.[Types] FROM @Row AS R);
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir.
        SET @FormID = [system].[EntityFormID]('Flights', ISNULL(@Types, 0));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            IF @FormID = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The type is not valid.';

            IF EXISTS (SELECT 1
                       FROM   (VALUES (@TakeOffID, 1), (@LandingID, 2), (@TransferID, 3)) AS A ([GeoID], [Slot])
                       WHERE  A.[GeoID] > 0
                       AND    NOT EXISTS (SELECT 1 FROM @Row AS R
                                          WHERE A.[GeoID] = CHOOSE(A.[Slot], R.[TakeOffID], R.[LandingID], R.[TransferID]))
                       AND    NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                                          WHERE G.[GeographicID] = A.[GeoID] AND G.[GeographicType] = 1116
                                          AND   G.[Active] = 1))
                EXECUTE [system].[RaiseError] 400, 0, N'The selected airport is not valid.';

            IF @CarrierID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[CarrierID] = @CarrierID)
                AND NOT EXISTS (SELECT 1 FROM [common].[Company] AS C
                                WHERE C.[CompanyID] = @CarrierID AND C.[Category] = 6 AND C.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected carrier is not valid.';

            IF @AircraftID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[AircraftID] = @AircraftID)
                AND NOT EXISTS (SELECT 1 FROM [operation].[Operations] AS O
                                WHERE O.[OperationID] = @AircraftID AND O.[Types] = 1612 AND O.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected aircraft is not valid.';

            IF EXISTS (SELECT 1
                       FROM   (VALUES (@ConnectionID, 1), (@ReturnID, 2)) AS L ([FlightID], [Slot])
                       WHERE  L.[FlightID] > 0
                       AND    NOT EXISTS (SELECT 1 FROM @Row AS R
                                          WHERE L.[FlightID] = CHOOSE(L.[Slot], R.[ConnectionID], R.[ReturnID]))
                       AND    (L.[FlightID] = @FlightsID
                               OR NOT EXISTS (SELECT 1 FROM [operation].[Flights] AS F
                                              WHERE F.[FlightsID] = L.[FlightID] AND F.[Active] = 1)))
                EXECUTE [system].[RaiseError] 400, 0, N'The selected connection or return flight is not valid.';

            -- Havalimanı kodları seçilen havalimanından yazılır.
            SELECT @PortFrom     = ISNULL(NULLIF((SELECT LEFT(G.[GeographicCode], 4) FROM [system].[Geographics] AS G
                                                  WHERE G.[GeographicID] = @TakeOffID), ''), @PortFrom),
                   @PortTo       = ISNULL(NULLIF((SELECT LEFT(G.[GeographicCode], 4) FROM [system].[Geographics] AS G
                                                  WHERE G.[GeographicID] = @LandingID), ''), @PortTo),
                   @PortTransfer = IIF(@PortTransfer = '', @PortTransfer,
                                       ISNULL(NULLIF((SELECT LEFT(G.[GeographicCode], 4) FROM [system].[Geographics] AS G
                                                      WHERE G.[GeographicID] = @TransferID), ''), @PortTransfer));

            IF @Name = ''
                SET @Name = LEFT(CONCAT(@Code, '  ( ', @PortFrom, ' - ', @TakeOff, ' - ', @PortTo, ' - ', @Landing, ' )'), 60);

            -- Kod aynı türdeki aktif uçuşlar arasında tekildir.
            IF EXISTS (SELECT 1
                       FROM   [operation].[Flights] AS F WITH (UPDLOCK, HOLDLOCK)
                       WHERE  F.[Active] = 1
                       AND    F.[Types]  = @Types
                       AND    F.[Code]   = @Code
                       AND    (@Request = 'CREATE' OR F.[FlightsID] <> @FlightsID))
                EXECUTE [system].[RaiseError] 409, 0, N'The flight code is already in use.';
        END
        ELSE IF EXISTS (SELECT 1 FROM [operation].[Flights] AS F
                        WHERE F.[Active] = 1 AND F.[FlightsID] <> @FlightsID
                        AND   @FlightsID IN (F.[ConnectionID], F.[ReturnID]))
            EXECUTE [system].[RaiseError] 409, 0, N'The flight is used as a connection or return flight.';

        IF @Request = 'CREATE'
        BEGIN
            SET @FlightsID = NEXT VALUE FOR [operation].[FlightsID];

            INSERT INTO [operation].[Flights]
                ([FlightsID], [Types], [Code], [Name], [Order], [Connection], [AlterCode], [IATACode], [Notes],
                 [Details], [PortFrom], [TakeOff], [PortTo], [Landing], [PortTransfer], [TransferLanding],
                 [TransferTakeOff], [Count], [Seats], [SeatsMax], [TakeOffID], [LandingID], [TransferID],
                 [ConnectionID], [ReturnID], [AircraftID], [CarrierID], [TruvaID], [ReferenceID], [OptionsID],
                 [DateFrom], [DateTo], [Category], [Level], [Status], [IconID], [Active], [CreatedBy],
                 [CreatedTerminal])
            VALUES
                (@FlightsID, @Types, @Code, @Name, @Order, @Connection, @AlterCode, @IATACode, @Notes,
                 @Details, @PortFrom, @TakeOff, @PortTo, @Landing, @PortTransfer, @TransferLanding,
                 @TransferTakeOff, @Count, @Seats, @SeatsMax, @TakeOffID, @LandingID, @TransferID,
                 @ConnectionID, @ReturnID, @AircraftID, @CarrierID, @TruvaID, @ReferenceID, @OptionsID,
                 @DateFrom, @DateTo, @Category, @Level, @Status, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Flights]
            SET    [Code] = @Code, [Name] = @Name, [Order] = @Order, [Connection] = @Connection,
                   [AlterCode] = @AlterCode, [IATACode] = @IATACode, [Notes] = @Notes, [Details] = @Details,
                   [PortFrom] = @PortFrom, [TakeOff] = @TakeOff, [PortTo] = @PortTo, [Landing] = @Landing,
                   [PortTransfer] = @PortTransfer, [TransferLanding] = @TransferLanding,
                   [TransferTakeOff] = @TransferTakeOff, [Count] = @Count, [Seats] = @Seats, [SeatsMax] = @SeatsMax,
                   [TakeOffID] = @TakeOffID, [LandingID] = @LandingID, [TransferID] = @TransferID,
                   [ConnectionID] = @ConnectionID, [ReturnID] = @ReturnID, [AircraftID] = @AircraftID,
                   [CarrierID] = @CarrierID, [TruvaID] = @TruvaID, [ReferenceID] = @ReferenceID,
                   [OptionsID] = @OptionsID, [DateFrom] = @DateFrom, [DateTo] = @DateTo, [Category] = @Category,
                   [Level] = @Level, [Status] = @Status, [IconID] = @IconID,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [FlightsID] = @FlightsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[Flights]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [FlightsID] = @FlightsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @FlightsID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor; 220 / 8115: sayı kolonun aralığını aşıyor.
        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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

/* Kontrol: yetki eşlemesi (beklenen 11254) ve aktif uçuş sayısı. */
SELECT [system].[EntityFormID]('Flights', 1614) AS [FormID],
       (SELECT COUNT(*) FROM [operation].[Flights] AS F WHERE F.[Active] = 1 AND F.[Types] = 1614) AS [Records];
GO

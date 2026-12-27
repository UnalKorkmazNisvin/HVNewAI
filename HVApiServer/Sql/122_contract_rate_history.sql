/* ============================================================================
   HappyVerse - Fiyat geçmişi ve ortalama fiyatlar (form 10243 Contract Rates; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 096 ve 099 çalışmış olmalıdır. Fiyat değiştirmez.

   Geçmiş   : bir hücrenin (oda x dönem ya da kombinasyon x dönem) fiyatının değiştiği anlar. Bu sistemdeki
              değişiklikler temporal tablolardan okunur; eski sistemdekiler [contract].[RateHistory]'dedir ve 123 ile
              gelir. Gösterilen değerleri değişmeyen kayıt listeye girmez.
   Ortalama : odanın birim fiyatının gün sayısıyla ağırlıklı ortalaması ve kontenjanın tamamı satılırsa ciro
              (kontenjan x standart yatak x birim fiyat x gün). Fiyatı başka dönemden gelen dönemin günleri de
              hesaptadır; eski pencere o günleri saymaz.
   Yetki    : okuma kontrat formlarından biri ([contract].[RequireContractRowGrant]).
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
                (1887, N'Price History', N'Fiyat Geçmişi'),
                (1888, N'Sales per Period', N'Dönem Satışı'),
                (1889, N'Turnover per Day', N'Günlük Ciro'),
                (1890, N'Turnover per Person', N'Kişi Başı Ciro'),
                (1891, N'Total Turnover', N'Toplam Ciro')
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
    AND    [Order] BETWEEN 1887 AND 1891
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Eski sistemdeki fiyat değişiklikleri; yalnızca 123 yazar. [ContractPaxID] 0 ise satır odanın birim fiyatıdır. */
IF OBJECT_ID(N'[contract].[RateHistory]', N'U') IS NULL
    CREATE TABLE [contract].[RateHistory]
    (
        [ContractRoomID]  int            NOT NULL,
        [PeriodID]        int            NOT NULL,
        [ContractPaxID]   int            NOT NULL,
        [ChangedAt]       datetime2(7)   NOT NULL,   -- UTC
        [UserID]          int            NOT NULL,
        [UserTerminal]    varchar(60)    NOT NULL,
        [BaseRate]        numeric(15, 2) NOT NULL,
        [BaseFormula]     varchar(20)    NOT NULL,
        [UnitRate]        numeric(15, 2) NOT NULL,
        [AdultMultiply]   numeric(8, 3)  NOT NULL,
        [ChildMultiply]   numeric(7, 3)  NOT NULL,
        [AdultRate]       numeric(15, 3) NOT NULL,
        [ChildRate]       numeric(15, 3) NOT NULL,
        CONSTRAINT [PK_contract_RateHistory]
            PRIMARY KEY CLUSTERED ([ContractRoomID], [PeriodID], [ContractPaxID], [ChangedAt])
            WITH (DATA_COMPRESSION = PAGE)
    );
GO

/* Bir hücrenin eski sürümleri tarih yerine numarasıyla aranır. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes AS I
               WHERE  I.[object_id] = OBJECT_ID(N'[contract].[ContractRatesHistory]')
               AND    I.[name] = N'IX_contract_ContractRatesHistory_Cell')
    CREATE INDEX [IX_contract_ContractRatesHistory_Cell]
        ON [contract].[ContractRatesHistory] ([ContractRoomID], [PeriodID]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes AS I
               WHERE  I.[object_id] = OBJECT_ID(N'[contract].[ContractRatePaxesHistory]')
               AND    I.[name] = N'IX_contract_ContractRatePaxesHistory_Cell')
    CREATE INDEX [IX_contract_ContractRatePaxesHistory_Cell]
        ON [contract].[ContractRatePaxesHistory] ([ContractPaxID], [PeriodID]) INCLUDE ([RatePaxID]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes AS I
               WHERE  I.[object_id] = OBJECT_ID(N'[contract].[ContractRoomPaxesHistory]')
               AND    I.[name] = N'IX_contract_ContractRoomPaxesHistory_Pax')
    CREATE INDEX [IX_contract_ContractRoomPaxesHistory_Pax]
        ON [contract].[ContractRoomPaxesHistory] ([ContractPaxID]);
IF NOT EXISTS (SELECT 1 FROM sys.indexes AS I
               WHERE  I.[object_id] = OBJECT_ID(N'[contract].[ContractRoomsHistory]')
               AND    I.[name] = N'IX_contract_ContractRoomsHistory_Room')
    CREATE INDEX [IX_contract_ContractRoomsHistory_Room]
        ON [contract].[ContractRoomsHistory] ([ContractRoomID]);
GO

/* Hücrenin fiyat geçmişi, son değişiklik başta. @ContractPaxID 0 ise odanın birim fiyatı (baz fiyat, formül, birim
   fiyat), değilse kombinasyonun fiyatıdır (birim fiyat, çarpanlar, yetişkin ve çocuk fiyatı).
   Kombinasyonun fiyatı odanın birim fiyatı, kombinasyonun çarpanı ya da hücrenin kendisi değişince değişir; satır,
   değişikliği yapan kaydın kullanıcısını taşır. ChangedAt UTC'dir. IsOld 1 ise değişiklik eski sistemde yapılmıştır.
   Aktarımın yazdığı ve kullanıcısı olmayan satırda UserName boştur. */
CREATE OR ALTER PROCEDURE [contract].[GetContractRateHistoryList]
(
    @UserId         int,
    @Language       varchar(3) = 'EN',
    @ContractRoomID int        = 0,
    @PeriodID       int        = 0,
    @ContractPaxID  int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10444, 'ContractRates';

    SET @ContractPaxID = ISNULL(@ContractPaxID, 0);

    -- 1: hücrenin istisnası, 2: birim fiyat, 3: kombinasyon, 4: oda (yalnızca formülü için)
    CREATE TABLE #Versions
    (
        [Kind]          tinyint        NOT NULL,
        [ValidFrom]     datetime2(7)   NOT NULL,
        [ValidTo]       datetime2(7)   NOT NULL,
        [Active]        tinyint        NOT NULL,
        [UserID]        int            NOT NULL,
        [UserTerminal]  varchar(60)    NOT NULL,
        [BaseRate]      numeric(15, 2) NULL,
        [BaseFormula]   varchar(20)    NULL,
        [UnitRate]      numeric(15, 2) NULL,
        [AdultMultiply] numeric(8, 3)  NULL,
        [ChildMultiply] numeric(7, 3)  NULL,
        [AdultRate]     numeric(15, 3) NULL,
        [ChildRate]     numeric(15, 3) NULL
    );

    INSERT INTO #Versions ([Kind], [ValidFrom], [ValidTo], [Active], [UserID], [UserTerminal], [BaseRate],
                           [BaseFormula], [UnitRate])
    SELECT 2, V.[ValidFrom], V.[ValidTo], V.[Active],
           ISNULL(IIF(V.[UpdatedTerminal] <> '', V.[UpdatedBy], V.[CreatedBy]), 0),
           ISNULL(NULLIF(V.[UpdatedTerminal], ''), V.[CreatedTerminal]), V.[BaseRate], V.[BaseFormula], V.[UnitRate]
    FROM  (SELECT T.[ValidFrom], T.[ValidTo], T.[Active], T.[CreatedBy], T.[CreatedTerminal], T.[UpdatedBy],
                  T.[UpdatedTerminal], T.[BaseRate], T.[BaseFormula], T.[UnitRate]
           FROM   [contract].[ContractRates] AS T
           WHERE  T.[ContractRoomID] = @ContractRoomID
           AND    T.[PeriodID] = @PeriodID
           AND    T.[Active] = 1
           UNION ALL
           SELECT T.[ValidFrom], T.[ValidTo], T.[Active], T.[CreatedBy], T.[CreatedTerminal], T.[UpdatedBy],
                  T.[UpdatedTerminal], T.[BaseRate], T.[BaseFormula], T.[UnitRate]
           FROM   [contract].[ContractRatesHistory] AS T
           WHERE  T.[ContractRoomID] = @ContractRoomID
           AND    T.[PeriodID] = @PeriodID
           AND    T.[ValidFrom] < T.[ValidTo]) AS V;

    IF @ContractPaxID = 0
        INSERT INTO #Versions ([Kind], [ValidFrom], [ValidTo], [Active], [UserID], [UserTerminal], [BaseFormula])
        SELECT 4, V.[ValidFrom], V.[ValidTo], 1, 0, '', V.[BaseFormula]
        FROM  (SELECT X.[ValidFrom], X.[ValidTo], X.[BaseFormula]
               FROM   [contract].[ContractRooms] AS X
               WHERE  X.[ContractRoomID] = @ContractRoomID
               UNION ALL
               SELECT X.[ValidFrom], X.[ValidTo], X.[BaseFormula]
               FROM   [contract].[ContractRoomsHistory] AS X
               WHERE  X.[ContractRoomID] = @ContractRoomID
               AND    X.[ValidFrom] < X.[ValidTo]) AS V;
    ELSE
    BEGIN
        INSERT INTO #Versions ([Kind], [ValidFrom], [ValidTo], [Active], [UserID], [UserTerminal], [AdultMultiply],
                               [ChildMultiply])
        SELECT 3, V.[ValidFrom], V.[ValidTo], V.[Active],
               ISNULL(IIF(V.[UpdatedTerminal] <> '', V.[UpdatedBy], V.[CreatedBy]), 0),
               ISNULL(NULLIF(V.[UpdatedTerminal], ''), V.[CreatedTerminal]), V.[AdultMultiply], V.[ChildMultiply]
        FROM  (SELECT K.[ValidFrom], K.[ValidTo], K.[Active], K.[CreatedBy], K.[CreatedTerminal], K.[UpdatedBy],
                      K.[UpdatedTerminal], K.[AdultMultiply], K.[ChildMultiply]
               FROM   [contract].[ContractRoomPaxes] AS K
               WHERE  K.[ContractPaxID] = @ContractPaxID
               AND    K.[ContractRoomID] = @ContractRoomID
               UNION ALL
               SELECT K.[ValidFrom], K.[ValidTo], K.[Active], K.[CreatedBy], K.[CreatedTerminal], K.[UpdatedBy],
                      K.[UpdatedTerminal], K.[AdultMultiply], K.[ChildMultiply]
               FROM   [contract].[ContractRoomPaxesHistory] AS K
               WHERE  K.[ContractPaxID] = @ContractPaxID
               AND    K.[ContractRoomID] = @ContractRoomID
               AND    K.[ValidFrom] < K.[ValidTo]) AS V;

        -- Hesaba dönen hücrenin satırı Active = 9'dur; numarası geçmişten bulunur.
        INSERT INTO #Versions ([Kind], [ValidFrom], [ValidTo], [Active], [UserID], [UserTerminal], [AdultMultiply],
                               [ChildMultiply], [AdultRate], [ChildRate])
        SELECT 1, V.[ValidFrom], V.[ValidTo], V.[Active],
               ISNULL(IIF(V.[UpdatedTerminal] <> '', V.[UpdatedBy], V.[CreatedBy]), 0),
               ISNULL(NULLIF(V.[UpdatedTerminal], ''), V.[CreatedTerminal]), V.[AdultMultiply], V.[ChildMultiply],
               V.[AdultRate], V.[ChildRate]
        FROM  (SELECT E.[ValidFrom], E.[ValidTo], E.[Active], E.[CreatedBy], E.[CreatedTerminal], E.[UpdatedBy],
                      E.[UpdatedTerminal], E.[AdultMultiply], E.[ChildMultiply], E.[AdultRate], E.[ChildRate]
               FROM   [contract].[ContractRatePaxes] AS E
               WHERE  E.[ContractPaxID] = @ContractPaxID
               AND    E.[PeriodID] = @PeriodID
               AND    E.[Active] = 1
               UNION ALL
               SELECT E.[ValidFrom], E.[ValidTo], E.[Active], E.[CreatedBy], E.[CreatedTerminal], E.[UpdatedBy],
                      E.[UpdatedTerminal], E.[AdultMultiply], E.[ChildMultiply], E.[AdultRate], E.[ChildRate]
               FROM   [contract].[ContractRatePaxes] AS E
                      INNER JOIN (SELECT DISTINCT H.[RatePaxID]
                                  FROM   [contract].[ContractRatePaxesHistory] AS H
                                  WHERE  H.[ContractPaxID] = @ContractPaxID
                                  AND    H.[PeriodID] = @PeriodID) AS D
                              ON D.[RatePaxID] = E.[RatePaxID]
               WHERE  E.[Active] <> 1
               AND    E.[ContractPaxID] = @ContractPaxID
               AND    E.[PeriodID] = @PeriodID
               UNION ALL
               SELECT E.[ValidFrom], E.[ValidTo], E.[Active], E.[CreatedBy], E.[CreatedTerminal], E.[UpdatedBy],
                      E.[UpdatedTerminal], E.[AdultMultiply], E.[ChildMultiply], E.[AdultRate], E.[ChildRate]
               FROM   [contract].[ContractRatePaxesHistory] AS E
               WHERE  E.[ContractPaxID] = @ContractPaxID
               AND    E.[PeriodID] = @PeriodID
               AND    E.[ValidFrom] < E.[ValidTo]) AS V;
    END;

    WITH Moments AS
    (
        -- Aynı anda birden çok kayıt değiştiyse satır hücreye en yakın kaydın kullanıcısını taşır.
        SELECT V.[ValidFrom] AS [ChangedAt], V.[UserID], V.[UserTerminal],
               ROW_NUMBER() OVER (PARTITION BY V.[ValidFrom] ORDER BY V.[Kind], V.[Active]) AS [No]
        FROM   #Versions AS V
        WHERE  V.[Kind] <= 3
    ),
    Changes AS
    (
        SELECT M.[ChangedAt], CONVERT(tinyint, 0) AS [IsOld], M.[UserID], M.[UserTerminal],
               ISNULL(R.[BaseRate], 0) AS [BaseRate], COALESCE(R.[BaseFormula], X.[BaseFormula], '') AS [BaseFormula],
               P.[UnitRate], P.[AdultMultiply], P.[ChildMultiply],
               ISNULL(E.[AdultRate], CONVERT(numeric(15, 3), P.[UnitRate] * P.[AdultMultiply])) AS [AdultRate],
               ISNULL(E.[ChildRate], CONVERT(numeric(15, 3), P.[UnitRate] * P.[ChildMultiply])) AS [ChildRate]
        FROM   Moments AS M
               LEFT JOIN #Versions AS R
                      ON  R.[Kind] = 2
                      AND R.[Active] = 1
                      AND R.[ValidFrom] <= M.[ChangedAt]
                      AND R.[ValidTo] > M.[ChangedAt]
               LEFT JOIN #Versions AS K
                      ON  K.[Kind] = 3
                      AND K.[Active] = 1
                      AND K.[ValidFrom] <= M.[ChangedAt]
                      AND K.[ValidTo] > M.[ChangedAt]
               LEFT JOIN #Versions AS E
                      ON  E.[Kind] = 1
                      AND E.[Active] = 1
                      AND E.[ValidFrom] <= M.[ChangedAt]
                      AND E.[ValidTo] > M.[ChangedAt]
               LEFT JOIN #Versions AS X
                      ON  X.[Kind] = 4
                      AND X.[ValidFrom] <= M.[ChangedAt]
                      AND X.[ValidTo] > M.[ChangedAt]
               CROSS APPLY (SELECT ISNULL(R.[UnitRate], 0) AS [UnitRate],
                                   COALESCE(E.[AdultMultiply], K.[AdultMultiply], 0) AS [AdultMultiply],
                                   COALESCE(E.[ChildMultiply], K.[ChildMultiply], 0) AS [ChildMultiply]) AS P
        WHERE  M.[No] = 1
        UNION ALL
        SELECT H.[ChangedAt], 1, H.[UserID], H.[UserTerminal], H.[BaseRate], H.[BaseFormula], H.[UnitRate],
               H.[AdultMultiply], H.[ChildMultiply], H.[AdultRate], H.[ChildRate]
        FROM   [contract].[RateHistory] AS H
        WHERE  H.[ContractRoomID] = @ContractRoomID
        AND    H.[PeriodID] = @PeriodID
        AND    H.[ContractPaxID] = @ContractPaxID
    ),
    Keyed AS
    (
        SELECT C.*, IIF(C.[UnitRate] = 0 AND C.[AdultRate] = 0 AND C.[ChildRate] = 0, 1, 0) AS [IsEmpty],
               IIF(@ContractPaxID = 0, CONCAT(C.[BaseRate], '|', C.[BaseFormula], '|', C.[UnitRate]),
                   CONCAT(C.[UnitRate], '|', C.[AdultMultiply], '|', C.[ChildMultiply], '|', C.[AdultRate], '|',
                          C.[ChildRate])) AS [Shown]
        FROM   Changes AS C
    ),
    Compared AS
    (
        -- Eski sistemin satırı, aynı değişikliği sonradan getiren aktarımın satırından önce gelir.
        SELECT K.*, LAG(K.[Shown]) OVER (ORDER BY K.[ChangedAt], K.[IsOld] DESC) AS [Previous]
        FROM   Keyed AS K
    )
    SELECT ROW_NUMBER() OVER (ORDER BY C.[ChangedAt] DESC, C.[IsOld]) AS [HistoryNo],
           CONVERT(datetime2(0), C.[ChangedAt]) AS [ChangedAt], C.[IsOld],
           ISNULL(U.[FullName], N'') AS [UserName], C.[UserTerminal], C.[BaseRate], C.[BaseFormula], C.[UnitRate],
           C.[AdultMultiply], C.[ChildMultiply], C.[AdultRate], C.[ChildRate],
           CONVERT(numeric(15, 3), C.[AdultRate] + C.[ChildRate]) AS [TotalRate]
    FROM   Compared AS C
           LEFT JOIN [system].[Users] AS U
                  ON  U.[UsersID] = C.[UserID]
                  AND C.[UserID] > 0
    WHERE  C.[Previous] <> C.[Shown]
    OR     (C.[Previous] IS NULL AND C.[IsEmpty] = 0)
    ORDER BY C.[ChangedAt] DESC, C.[IsOld]
    OPTION (RECOMPILE);
END
GO

/* Revizyonun ortalama fiyatları: her satır bir oda x dönem hücresidir; dönemin, odanın ve kontratın toplamları her
   satırda yinelenir.
     Beds           : kontenjan x standart yatak
     PeriodTurnover : dönemin günleri x odaların (birim fiyat x Beds) toplamı;  DayTurnover onun bir günüdür
     RoomPersonTurnover : odada bir kişinin bütün dönemlerdeki fiyatı;  RoomAverage onun gün başına düşenidir
     RoomTurnover   : RoomPersonTurnover x Beds
     AverageRate    : oda ortalamalarının Beds ile ağırlıklı ortalaması;  PersonTurnover = TotalTurnover / TotalBeds */
CREATE OR ALTER PROCEDURE [contract].[GetContractAverageRatesList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @RevisionID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10444, 'ContractRates';

    WITH Cells AS
    (
        SELECT X.[ContractRoomID], X.[RoomID], X.[Order], X.[ContractCode], X.[Allotment], X.[StandardBeds],
               X.[Allotment] * X.[StandardBeds] AS [Beds], P.[PeriodID], C.[Code], P.[DateFrom], P.[DateTo],
               DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1 AS [Days], ISNULL(T.[UnitRate], 0) AS [UnitRate]
        FROM   [contract].[ContractRevisions] AS R
               INNER JOIN [contract].[ContractRooms] AS X
                       ON  X.[RevisionID] = R.[RevisionID]
                       AND X.[Active] = 1
               INNER JOIN [contract].[ContractPeriods] AS P
                       ON  P.[RevisionID] = R.[RevisionID]
                       AND P.[Active] = 1
               LEFT JOIN [contract].[PeriodCodes](@ContractID) AS C
                      ON C.[PeriodID] = P.[PeriodID]
               LEFT JOIN [contract].[ContractRates] AS T
                      ON  T.[ContractRoomID] = X.[ContractRoomID]
                      AND T.[PeriodID] = ISNULL(P.[MainPeriodID], P.[PeriodID])
                      AND T.[Active] = 1
        WHERE  R.[ContractID] = @ContractID
        AND    R.[RevisionID] = @RevisionID
        AND    R.[Active] = 1
    ),
    Sums AS
    (
        SELECT C.*,
               SUM(C.[UnitRate] * C.[Beds]) OVER (PARTITION BY C.[PeriodID]) AS [DayTurnover],
               SUM(C.[UnitRate] * C.[Days]) OVER (PARTITION BY C.[ContractRoomID]) AS [RoomPersonTurnover],
               SUM(C.[Days]) OVER (PARTITION BY C.[ContractRoomID]) AS [TotalDays],
               SUM(C.[UnitRate] * C.[Beds] * C.[Days]) OVER () AS [TotalTurnover],
               SUM(C.[Allotment]) OVER (PARTITION BY C.[PeriodID]) AS [TotalRooms],
               SUM(C.[Beds]) OVER (PARTITION BY C.[PeriodID]) AS [TotalBeds]
        FROM   Cells AS C
    )
    SELECT S.[ContractRoomID], S.[ContractCode],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [RoomName], S.[Allotment], S.[StandardBeds],
           S.[Beds], S.[PeriodID], S.[Code], S.[DateFrom], S.[DateTo], S.[Days], S.[UnitRate],
           CONVERT(numeric(19, 2), S.[DayTurnover]) AS [DayTurnover],
           CONVERT(numeric(19, 2), S.[DayTurnover] * S.[Days]) AS [PeriodTurnover],
           CONVERT(numeric(19, 2), S.[RoomPersonTurnover]) AS [RoomPersonTurnover],
           CONVERT(numeric(19, 2), S.[RoomPersonTurnover] / S.[TotalDays]) AS [RoomAverage],
           CONVERT(numeric(19, 2), S.[RoomPersonTurnover] * S.[Beds]) AS [RoomTurnover], S.[TotalDays],
           CONVERT(numeric(19, 2), S.[TotalTurnover]) AS [TotalTurnover], S.[TotalRooms], S.[TotalBeds],
           CONVERT(numeric(19, 2), ISNULL(S.[TotalTurnover] / NULLIF(S.[TotalBeds] * S.[TotalDays], 0), 0))
               AS [AverageRate],
           CONVERT(numeric(19, 2), ISNULL(S.[TotalTurnover] / NULLIF(S.[TotalBeds], 0), 0)) AS [PersonTurnover]
    FROM   Sums AS S
           INNER JOIN [common].[Rooms] AS K
                   ON K.[RoomID] = S.[RoomID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS N
    ORDER BY S.[Order], S.[ContractRoomID], S.[DateFrom], S.[PeriodID];
END
GO

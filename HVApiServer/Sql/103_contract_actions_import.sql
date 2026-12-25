/* ============================================================================
   HappyVerse - Kontrat aksiyonlarının eski sistemden aktarımı (HAPPYCONTRACTS.tscontract.Promos ...; 25.12.2026)
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 097 ve 102 çalışmış olmalıdır.

   Kullanım : EXECUTE [contract].[ImportOldContractRooms] @Apply = 1;  -- önce kontratlar, dönemler ve odalar (094, 097)
              EXECUTE [contract].[ImportOldContractActions];             -- deneme: her şeyi yapar, sonunda geri alır
              EXECUTE [contract].[ImportOldContractActions] @Apply = 1;  -- aktarır
   Yön      : tek yön, istendiği kadar yinelenir. Yalnızca değişen satır yazılır; eskide kalkan kayıt burada da
              Active = 9 olur. Eski sisteme hiçbir şey yazılmaz.
   Kapsam   : aktarılmış kontratların etkin aksiyonları. Tarihi ters olan aksiyon ve türü tanınmayan aksiyon alınmaz.
   Odalar   : yalnızca işaretli (Status 1) ve kontratta olan odalar. Operatörler: yalnızca işaretli, alışa ya da satışa
              açık ve kontratı kullanan operatörler; değerleri karttan farklıysa yazılır.
   Ödemeler : yalnızca EB aksiyonlarında ve karttan farklı olan satırlar.
   Birleşme : yalnızca "kullanılamaz" (Combination 3) çiftleri; satır yoksa iki aksiyon birlikte kullanılır.
   Koruma   : 'ContractEntryOpen' = 1 ise çalışmaz (422); kapsamda hiç aksiyon yoksa durur. Yalnızca eski numaralı
              kayıtlara dokunur.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) gözden geçirilecek kayıtlar
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [contract].[ImportOldContractActions]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID    int         = 1000001;    -- aksiyon (102)
    DECLARE @FirstNewBigID int         = 10000001;   -- aksiyonun alt satırları (102)
    DECLARE @Terminal      varchar(60) = 'IMPORT';
    DECLARE @NoDate        date        = '19000101'; -- eskide "tarih yok" 1899-12-30'dur
    DECLARE @Result        int;

    DECLARE @Counts   TABLE ([Table] varchar(40) NOT NULL, [Action] varchar(10) NOT NULL, [Rows] int NOT NULL);
    DECLARE @Warnings TABLE ([Kind] varchar(40) NOT NULL, [ContractID] int NOT NULL, [Detail] nvarchar(300) NOT NULL);

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Contracts are entered in this system now; the import is closed.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.import', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        /* ---------- Aksiyonlar ---------- */
        SELECT O.[PromoID] AS [ActionID], O.[ContractID], O.[Order], O.[CategoryID],
               ISNULL(PA.[ID], 14129) AS [ApplicationID], O.[AmountTypeID], O.[AffectingID],
               ISNULL(PT.[ID], 14309) AS [TakenID], PR.[ID] AS [RelationID], B.[CommonID] AS [BoardID],
               PO.[ID] AS [OptionID], PN.[ID] AS [NoteID], O.[Calculation], O.[CalculationEx], O.[DateFrom], O.[DateTo],
               O.[SalesFrom], O.[SalesTo], IIF(O.[Signed] < @NoDate, NULL, O.[Signed]) AS [Signed],
               IIF(O.[Released] < @NoDate, NULL, O.[Released]) AS [Released],
               IIF(O.[Confirmed] < @NoDate, NULL, O.[Confirmed]) AS [Confirmed],
               IIF(O.[Payment] < @NoDate, NULL, O.[Payment]) AS [PaymentDate], O.[PaymentRate], O.[Amount],
               O.[Child] AS [ChildAmount], CONVERT(numeric(6, 2), O.[Child1st]) AS [ChildAgeFrom],
               CONVERT(numeric(6, 2), O.[Child2nd]) AS [ChildAgeTo], O.[DayAgeMin], O.[DayAgeMax],
               PP.[ID] AS [ChildPlaceID],
               CONVERT(tinyint, IIF(TRY_CONVERT(int, JSON_VALUE(J.[Json], '$.Obligatory[0].Status')) = 1, 1, 0))
                   AS [IsObligatory],
               ISNULL(CONVERT(varchar(400), JSON_QUERY(J.[Json], '$.Days')), '') AS [StayPay],
               CONVERT(tinyint, IIF(O.[Exporting] = 1, 1, 0)) AS [IsExporting],
               CONVERT(tinyint, IIF(O.[Category] = 2, 1, 0)) AS [AllowOverlap],
               CONVERT(tinyint, IIF(O.[Status] = 1, 1, 3)) AS [Status], O.[ReferenceID] AS [DocumentNo],
               LTRIM(RTRIM(O.[ExRemarks])) COLLATE DATABASE_DEFAULT AS [Notes],
               O.[ApplicationID] AS [OldApplication], O.[TakenID] AS [OldTaken], O.[OptionID] AS [OldOption],
               O.[RelationID] AS [OldRelation], IIF(PC.[ID] IS NULL OR PM.[ID] IS NULL OR PF.[ID] IS NULL, 0, 1)
                   AS [IsKnown],
               IIF(O.[DateFrom] > O.[DateTo] OR O.[SalesFrom] > O.[SalesTo], 0, 1) AS [IsDated]
        INTO   #Actions
        FROM   [contract].[Contracts] AS C
               INNER JOIN [HAPPYCONTRACTS].[tscontract].[Promos] AS O
                       ON  O.[ContractID] = C.[ContractID]
                       AND O.[IsActive] = 1
               CROSS APPLY (SELECT IIF(ISJSON(O.[Details]) = 1, O.[Details], '{}') AS [Json]) AS J
               LEFT JOIN [contract].[ContractOptions]() AS PC
                      ON PC.[Kind] = 'ActionCategory' AND PC.[ID] = O.[CategoryID]
               LEFT JOIN [contract].[ContractOptions]() AS PM
                      ON PM.[Kind] = 'ActionAmount' AND PM.[ID] = O.[AmountTypeID]
               LEFT JOIN [contract].[ContractOptions]() AS PF
                      ON PF.[Kind] = 'ActionAffecting' AND PF.[ID] = O.[AffectingID]
               LEFT JOIN [contract].[ContractOptions]() AS PA
                      ON PA.[Kind] = 'ActionApplication' AND PA.[ID] = O.[ApplicationID]
               LEFT JOIN [contract].[ContractOptions]() AS PT
                      ON PT.[Kind] = 'ActionTaken' AND PT.[ID] = O.[TakenID]
               LEFT JOIN [contract].[ContractOptions]() AS PR
                      ON PR.[Kind] = 'ActionRelation' AND PR.[ID] = O.[RelationID]
               LEFT JOIN [contract].[ContractOptions]() AS PO
                      ON PO.[Kind] = 'ActionOption' AND PO.[ID] = O.[OptionID]
               LEFT JOIN [contract].[ContractOptions]() AS PN
                      ON  PN.[Kind] = 'ActionNote'
                      AND PN.[ID] = CASE WHEN O.[Combination] BETWEEN 1 AND 7 THEN 22309 + O.[Combination]
                                         WHEN O.[Combination] IN (209, 210) THEN 22309 + O.[Combination] END
               LEFT JOIN [contract].[ContractOptions]() AS PP
                      ON  PP.[Kind] = 'ActionPlace'
                      AND PP.[ID] = TRY_CONVERT(int, JSON_VALUE(J.[Json], '$.Obligatory[0].Child'))
               LEFT JOIN [system].[Commons] AS B
                      ON  B.[CommonID] = O.[OptionID]
                      AND B.[CommonType] = 1151
        WHERE  C.[Active] = 1
        AND    C.[ContractID] < @FirstNewID;

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT IIF(S.[IsDated] = 0, 'ActionDatesReversed', 'ActionUnknown'), S.[ContractID],
               CONCAT(N'Action ', S.[ActionID], N' (category ', S.[CategoryID], N', stay ', S.[DateFrom], N' - ',
                      S.[DateTo], N', sales ', S.[SalesFrom], N' - ', S.[SalesTo], N') was not imported.')
        FROM   #Actions AS S
        WHERE  S.[IsDated] = 0
        OR     S.[IsKnown] = 0
        UNION ALL
        SELECT 'ActionValueDefault', S.[ContractID],
               CONCAT(N'Action ', S.[ActionID], N': ', V.[Name], N' ', V.[OldID], N' is not known; ', V.[Used], N'.')
        FROM   #Actions AS S
               CROSS APPLY (VALUES (N'application', S.[OldApplication], S.[ApplicationID], N'14129 was used'),
                                   (N'taken', S.[OldTaken], S.[TakenID], N'14309 was used'),
                                   (N'relation', NULLIF(S.[OldRelation], 0), S.[RelationID], N'it was left empty'),
                                   (N'option', NULLIF(S.[OldOption], 0), ISNULL(S.[OptionID], S.[BoardID]),
                                    N'it was left empty')) AS V ([Name], [OldID], [NewID], [Used])
        WHERE  S.[IsDated] = 1
        AND    S.[IsKnown] = 1
        AND    V.[OldID] IS NOT NULL
        AND    V.[OldID] <> ISNULL(V.[NewID], 0);

        DELETE FROM #Actions WHERE [IsDated] = 0 OR [IsKnown] = 0;

        CREATE UNIQUE CLUSTERED INDEX [IX_Actions] ON #Actions ([ActionID]);
        CREATE INDEX [IX_Actions_Contract] ON #Actions ([ContractID]);

        IF NOT EXISTS (SELECT 1 FROM #Actions)
            EXECUTE [system].[RaiseError] 422, 0,
                N'The old system has no contract action in scope. Nothing was imported.';

        /* ---------- Odalar ---------- */
        SELECT DISTINCT R.[ContractID], X.[RoomID]
        INTO   #ContractRooms
        FROM   [contract].[ContractRevisions] AS R
               INNER JOIN [contract].[ContractRooms] AS X
                       ON  X.[RevisionID] = R.[RevisionID]
                       AND X.[Active] = 1
        WHERE  R.[Active] = 1;

        CREATE UNIQUE CLUSTERED INDEX [IX_ContractRooms] ON #ContractRooms ([ContractID], [RoomID]);

        SELECT O.[PromoRoomID] AS [ActionRoomID], S.[ActionID], S.[ContractID], O.[RoomID],
               IIF(K.[RoomID] IS NULL, 0, 1) AS [IsInContract],
               ROW_NUMBER() OVER (PARTITION BY S.[ActionID], O.[RoomID] ORDER BY O.[PromoRoomID] DESC) AS [No]
        INTO   #Rooms
        FROM   #Actions AS S
               INNER JOIN [HAPPYCONTRACTS].[tscontract].[PromoRooms] AS O
                       ON  O.[ContractID] = S.[ContractID]
                       AND O.[PromoID] = S.[ActionID]
                       AND O.[Status] = 1
                       AND O.[IsActive] = 1
               LEFT JOIN #ContractRooms AS K
                      ON  K.[ContractID] = S.[ContractID]
                      AND K.[RoomID] = O.[RoomID];

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'ActionRoomNotInContract', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' is selected in ', COUNT(*),
                      N' actions but is not in the contract; it was not imported.')
        FROM   #Rooms AS S
        WHERE  S.[IsInContract] = 0
        AND    S.[No] = 1
        GROUP BY S.[ContractID], S.[RoomID];

        DELETE FROM #Rooms WHERE [IsInContract] = 0 OR [No] > 1;
        CREATE UNIQUE CLUSTERED INDEX [IX_Rooms] ON #Rooms ([ActionRoomID]);

        /* ---------- Operatörler ---------- */
        SELECT O.[ContractID], O.[OperatorID]
        INTO   #ContractOperators
        FROM   [contract].[ContractOperators]() AS O;

        CREATE UNIQUE CLUSTERED INDEX [IX_ContractOperators] ON #ContractOperators ([ContractID], [OperatorID]);

        SELECT O.[PromoShareID] AS [ActionOperatorID], S.[ActionID], S.[ContractID], O.[OperatorID],
               CONVERT(tinyint, IIF(O.[Buying] = 1, 1, 0)) AS [IsBuying],
               CONVERT(tinyint, IIF(O.[Selling] = 1, 1, 0)) AS [IsSelling],
               CONVERT(tinyint, IIF(O.[Exporting] = 1, 1, 0)) AS [IsExporting],
               NULLIF(IIF(O.[Amount] < 0, 0, O.[Amount]), S.[Amount]) AS [Amount],
               NULLIF(O.[Calculation], S.[Calculation]) AS [Calculation],
               NULLIF(O.[CalculationEx], S.[CalculationEx]) AS [CalculationEx],
               IIF(D.[IsDated] = 1, NULLIF(O.[DateFrom], S.[DateFrom]), NULL) AS [DateFrom],
               IIF(D.[IsDated] = 1, NULLIF(O.[DateTo], S.[DateTo]), NULL) AS [DateTo],
               IIF(D.[IsDated] = 1, NULLIF(O.[SalesFrom], S.[SalesFrom]), NULL) AS [SalesFrom],
               IIF(D.[IsDated] = 1, NULLIF(O.[SalesTo], S.[SalesTo]), NULL) AS [SalesTo], D.[IsDated],
               IIF(K.[OperatorID] IS NULL, 0, 1) AS [IsInContract],
               ROW_NUMBER() OVER (PARTITION BY S.[ActionID], O.[OperatorID] ORDER BY O.[PromoShareID] DESC) AS [No]
        INTO   #Operators
        FROM   #Actions AS S
               INNER JOIN [HAPPYCONTRACTS].[tscontract].[PromoShares] AS O
                       ON  O.[ContractID] = S.[ContractID]
                       AND O.[PromoID] = S.[ActionID]
                       AND O.[Status] = 1
                       AND O.[IsActive] = 1
               CROSS APPLY (SELECT IIF(O.[DateFrom] > O.[DateTo] OR O.[SalesFrom] > O.[SalesTo], 0, 1)
                                   AS [IsDated]) AS D
               LEFT JOIN #ContractOperators AS K
                      ON  K.[ContractID] = S.[ContractID]
                      AND K.[OperatorID] = O.[OperatorID]
        WHERE  O.[Buying] = 1
        OR     O.[Selling] = 1;

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'ActionOperatorNotInContract', S.[ContractID],
               CONCAT(N'Operator ', S.[OperatorID], N' is selected in ', COUNT(*),
                      N' actions but does not use the contract; it was not imported.')
        FROM   #Operators AS S
        WHERE  S.[IsInContract] = 0
        AND    S.[No] = 1
        GROUP BY S.[ContractID], S.[OperatorID]
        UNION ALL
        SELECT 'OperatorDatesReversed', S.[ContractID],
               CONCAT(N'Action ', S.[ActionID], N', operator ', S.[OperatorID],
                      N': the own dates are reversed; the dates of the action are used.')
        FROM   #Operators AS S
        WHERE  S.[IsInContract] = 1
        AND    S.[No] = 1
        AND    S.[IsDated] = 0;

        DELETE FROM #Operators WHERE [IsInContract] = 0 OR [No] > 1;
        CREATE UNIQUE CLUSTERED INDEX [IX_Operators] ON #Operators ([ActionID], [OperatorID]);
        CREATE UNIQUE INDEX [IX_Operators_ID] ON #Operators ([ActionOperatorID]);

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'ActionWithoutRoom', S.[ContractID],
               CONCAT(COUNT(*), N' actions have no room; they are never applied.')
        FROM   #Actions AS S
        WHERE  NOT EXISTS (SELECT 1 FROM #Rooms AS X WHERE X.[ActionID] = S.[ActionID])
        GROUP BY S.[ContractID]
        UNION ALL
        SELECT 'ActionWithoutOperator', S.[ContractID],
               CONCAT(COUNT(*), N' actions have no operator; they are never applied.')
        FROM   #Actions AS S
        WHERE  NOT EXISTS (SELECT 1 FROM #Operators AS X WHERE X.[ActionID] = S.[ActionID])
        GROUP BY S.[ContractID];

        /* ---------- Ödemeler: yalnızca karttan farklı olan ---------- */
        SELECT O.[PromoPayID] AS [ActionPaymentID], S.[ActionID], O.[OperatorID],
               CONVERT(tinyint, IIF(O.[Category] = 1, 1, 0)) AS [IsBuying],
               NULLIF(CONVERT(numeric(6, 2), IIF(O.[Payment] BETWEEN 0 AND 100, O.[Payment], S.[PaymentRate])),
                      S.[PaymentRate]) AS [PaymentRate],
               NULLIF(IIF(O.[DatePayment] < @NoDate, NULL, O.[DatePayment]), S.[PaymentDate]) AS [PaymentDate],
               NULLIF(IIF(O.[DateReport] < @NoDate, NULL, O.[DateReport]), ISNULL(P.[SalesFrom], S.[SalesFrom]))
                   AS [ReportDate],
               NULLIF(IIF(O.[DateStop] < @NoDate, NULL, O.[DateStop]), ISNULL(P.[DateFrom], S.[DateFrom]))
                   AS [StopDate],
               ROW_NUMBER() OVER (PARTITION BY S.[ActionID], O.[OperatorID], IIF(O.[Category] = 1, 1, 0)
                                  ORDER BY O.[PromoPayID] DESC) AS [No]
        INTO   #Payments
        FROM   #Actions AS S
               INNER JOIN [HAPPYCONTRACTS].[tscontract].[PromoPayments] AS O
                       ON  O.[ContractID] = S.[ContractID]
                       AND O.[PromoID] = S.[ActionID]
                       AND O.[Status] = 1
                       AND O.[IsActive] = 1
               INNER JOIN #Operators AS P
                       ON  P.[ActionID] = S.[ActionID]
                       AND P.[OperatorID] = O.[OperatorID]
        WHERE  S.[CategoryID] IN (14107, 14108)
        AND    IIF(O.[Category] = 1, P.[IsBuying], P.[IsSelling]) = 1;

        DELETE FROM #Payments
        WHERE  [No] > 1
        OR    ([PaymentRate] IS NULL AND COALESCE([PaymentDate], [ReportDate], [StopDate]) IS NULL);
        CREATE UNIQUE CLUSTERED INDEX [IX_Payments] ON #Payments ([ActionPaymentID]);

        /* ---------- Birlikte kullanılamayan çiftler ---------- */
        SELECT MIN(O.[ComboID]) AS [ActionComboID], V.[ActionID], V.[OtherActionID]
        INTO   #Combos
        FROM   [HAPPYCONTRACTS].[tscontract].[PromoCombos] AS O
               CROSS APPLY (SELECT IIF(O.[PromoID] < O.[PromoExID], O.[PromoID], O.[PromoExID]) AS [ActionID],
                                   IIF(O.[PromoID] < O.[PromoExID], O.[PromoExID], O.[PromoID]) AS [OtherActionID]) AS V
               INNER JOIN #Actions AS A
                       ON  A.[ActionID] = V.[ActionID]
                       AND A.[ContractID] = O.[ContractID]
               INNER JOIN #Actions AS B
                       ON  B.[ActionID] = V.[OtherActionID]
                       AND B.[ContractID] = O.[ContractID]
        WHERE  O.[IsActive] = 1
        AND    O.[Combination] = 3
        AND    O.[PromoID] <> O.[PromoExID]
        GROUP BY V.[ActionID], V.[OtherActionID];
        CREATE UNIQUE CLUSTERED INDEX [IX_Combos] ON #Combos ([ActionComboID]);

        IF EXISTS (SELECT 1 FROM #Actions AS S WHERE S.[ActionID] >= @FirstNewID)
           OR EXISTS (SELECT 1 FROM #Rooms AS S WHERE S.[ActionRoomID] >= @FirstNewBigID)
           OR EXISTS (SELECT 1 FROM #Operators AS S WHERE S.[ActionOperatorID] >= @FirstNewBigID)
           OR EXISTS (SELECT 1 FROM #Payments AS S WHERE S.[ActionPaymentID] >= @FirstNewBigID)
           OR EXISTS (SELECT 1 FROM #Combos AS S WHERE S.[ActionComboID] >= @FirstNewBigID)
            EXECUTE [system].[RaiseError] 422, 0, N'The action numbers of the old system are too big to keep.';

        /* ---------- Eskide kalkanlar: önce alt satırlar ---------- */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActionCombos] AS T
        WHERE  T.[Active] = 1
        AND    T.[ActionComboID] < @FirstNewBigID
        AND    NOT EXISTS (SELECT 1 FROM #Combos AS S WHERE S.[ActionComboID] = T.[ActionComboID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionCombos', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActionPayments] AS T
        WHERE  T.[Active] = 1
        AND    T.[ActionPaymentID] < @FirstNewBigID
        AND    NOT EXISTS (SELECT 1 FROM #Payments AS S WHERE S.[ActionPaymentID] = T.[ActionPaymentID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionPayments', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActionOperators] AS T
        WHERE  T.[Active] = 1
        AND    T.[ActionOperatorID] < @FirstNewBigID
        AND    NOT EXISTS (SELECT 1 FROM #Operators AS S WHERE S.[ActionOperatorID] = T.[ActionOperatorID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionOperators', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActionRooms] AS T
        WHERE  T.[Active] = 1
        AND    T.[ActionRoomID] < @FirstNewBigID
        AND    NOT EXISTS (SELECT 1 FROM #Rooms AS S WHERE S.[ActionRoomID] = T.[ActionRoomID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionRooms', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActions] AS T
        WHERE  T.[Active] = 1
        AND    T.[ActionID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Actions AS S WHERE S.[ActionID] = T.[ActionID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActions', 'Deleted', @@ROWCOUNT);

        /* ---------- Yazma: önce değişen, sonra yeni satırlar ---------- */
        UPDATE T
        SET    [ContractID] = S.[ContractID], [Order] = S.[Order], [CategoryID] = S.[CategoryID],
               [ApplicationID] = S.[ApplicationID], [AmountTypeID] = S.[AmountTypeID],
               [AffectingID] = S.[AffectingID], [TakenID] = S.[TakenID], [RelationID] = S.[RelationID],
               [BoardID] = S.[BoardID], [OptionID] = S.[OptionID], [NoteID] = S.[NoteID],
               [Calculation] = S.[Calculation], [CalculationEx] = S.[CalculationEx], [DateFrom] = S.[DateFrom],
               [DateTo] = S.[DateTo], [SalesFrom] = S.[SalesFrom], [SalesTo] = S.[SalesTo], [Signed] = S.[Signed],
               [Released] = S.[Released], [Confirmed] = S.[Confirmed], [PaymentDate] = S.[PaymentDate],
               [PaymentRate] = S.[PaymentRate], [Amount] = S.[Amount], [ChildAmount] = S.[ChildAmount],
               [ChildAgeFrom] = S.[ChildAgeFrom], [ChildAgeTo] = S.[ChildAgeTo], [DayAgeMin] = S.[DayAgeMin],
               [DayAgeMax] = S.[DayAgeMax], [ChildPlaceID] = S.[ChildPlaceID], [IsObligatory] = S.[IsObligatory],
               [StayPay] = S.[StayPay], [IsExporting] = S.[IsExporting], [AllowOverlap] = S.[AllowOverlap],
               [Status] = S.[Status], [DocumentNo] = S.[DocumentNo], [Notes] = S.[Notes], [Active] = 1,
               [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActions] AS T
               INNER JOIN #Actions AS S
                       ON S.[ActionID] = T.[ActionID]
        WHERE  NOT EXISTS (SELECT T.[ContractID], T.[Order], T.[CategoryID], T.[ApplicationID], T.[AmountTypeID],
                                  T.[AffectingID], T.[TakenID], T.[RelationID], T.[BoardID], T.[OptionID], T.[NoteID],
                                  T.[Calculation], T.[CalculationEx], T.[DateFrom], T.[DateTo], T.[SalesFrom],
                                  T.[SalesTo], T.[Signed], T.[Released], T.[Confirmed], T.[PaymentDate],
                                  T.[PaymentRate], T.[Amount], T.[ChildAmount], T.[ChildAgeFrom], T.[ChildAgeTo],
                                  T.[DayAgeMin], T.[DayAgeMax], T.[ChildPlaceID], T.[IsObligatory], T.[StayPay],
                                  T.[IsExporting], T.[AllowOverlap], T.[Status], T.[DocumentNo], T.[Notes], T.[Active]
                           INTERSECT
                           SELECT S.[ContractID], S.[Order], S.[CategoryID], S.[ApplicationID], S.[AmountTypeID],
                                  S.[AffectingID], S.[TakenID], S.[RelationID], S.[BoardID], S.[OptionID], S.[NoteID],
                                  S.[Calculation], S.[CalculationEx], S.[DateFrom], S.[DateTo], S.[SalesFrom],
                                  S.[SalesTo], S.[Signed], S.[Released], S.[Confirmed], S.[PaymentDate],
                                  S.[PaymentRate], S.[Amount], S.[ChildAmount], S.[ChildAgeFrom], S.[ChildAgeTo],
                                  S.[DayAgeMin], S.[DayAgeMax], S.[ChildPlaceID], S.[IsObligatory], S.[StayPay],
                                  S.[IsExporting], S.[AllowOverlap], S.[Status], S.[DocumentNo], S.[Notes], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActions', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractActions]
               ([ActionID], [ContractID], [Order], [CategoryID], [ApplicationID], [AmountTypeID], [AffectingID],
                [TakenID], [RelationID], [BoardID], [OptionID], [NoteID], [Calculation], [CalculationEx], [DateFrom],
                [DateTo], [SalesFrom], [SalesTo], [Signed], [Released], [Confirmed], [PaymentDate], [PaymentRate],
                [Amount], [ChildAmount], [ChildAgeFrom], [ChildAgeTo], [DayAgeMin], [DayAgeMax], [ChildPlaceID],
                [IsObligatory], [StayPay], [IsExporting], [AllowOverlap], [Status], [DocumentNo], [Notes],
                [CreatedTerminal])
        SELECT S.[ActionID], S.[ContractID], S.[Order], S.[CategoryID], S.[ApplicationID], S.[AmountTypeID],
               S.[AffectingID], S.[TakenID], S.[RelationID], S.[BoardID], S.[OptionID], S.[NoteID], S.[Calculation],
               S.[CalculationEx], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo], S.[Signed], S.[Released],
               S.[Confirmed], S.[PaymentDate], S.[PaymentRate], S.[Amount], S.[ChildAmount], S.[ChildAgeFrom],
               S.[ChildAgeTo], S.[DayAgeMin], S.[DayAgeMax], S.[ChildPlaceID], S.[IsObligatory], S.[StayPay],
               S.[IsExporting], S.[AllowOverlap], S.[Status], S.[DocumentNo], S.[Notes], @Terminal
        FROM   #Actions AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractActions] AS T WHERE T.[ActionID] = S.[ActionID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActions', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ActionID] = S.[ActionID], [RoomID] = S.[RoomID], [Active] = 1, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActionRooms] AS T
               INNER JOIN #Rooms AS S
                       ON S.[ActionRoomID] = T.[ActionRoomID]
        WHERE  NOT EXISTS (SELECT T.[ActionID], T.[RoomID], T.[Active]
                           INTERSECT
                           SELECT S.[ActionID], S.[RoomID], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionRooms', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractActionRooms]
               ([ActionRoomID], [ActionID], [RoomID], [CreatedTerminal])
        SELECT S.[ActionRoomID], S.[ActionID], S.[RoomID], @Terminal
        FROM   #Rooms AS S
        WHERE  NOT EXISTS (SELECT 1
                           FROM   [contract].[ContractActionRooms] AS T
                           WHERE  T.[ActionRoomID] = S.[ActionRoomID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionRooms', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ActionID] = S.[ActionID], [OperatorID] = S.[OperatorID], [IsBuying] = S.[IsBuying],
               [IsSelling] = S.[IsSelling], [IsExporting] = S.[IsExporting], [Amount] = S.[Amount],
               [Calculation] = S.[Calculation], [CalculationEx] = S.[CalculationEx], [DateFrom] = S.[DateFrom],
               [DateTo] = S.[DateTo], [SalesFrom] = S.[SalesFrom], [SalesTo] = S.[SalesTo], [Active] = 1,
               [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActionOperators] AS T
               INNER JOIN #Operators AS S
                       ON S.[ActionOperatorID] = T.[ActionOperatorID]
        WHERE  NOT EXISTS (SELECT T.[ActionID], T.[OperatorID], T.[IsBuying], T.[IsSelling], T.[IsExporting],
                                  T.[Amount], T.[Calculation], T.[CalculationEx], T.[DateFrom], T.[DateTo],
                                  T.[SalesFrom], T.[SalesTo], T.[Active]
                           INTERSECT
                           SELECT S.[ActionID], S.[OperatorID], S.[IsBuying], S.[IsSelling], S.[IsExporting],
                                  S.[Amount], S.[Calculation], S.[CalculationEx], S.[DateFrom], S.[DateTo],
                                  S.[SalesFrom], S.[SalesTo], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionOperators', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractActionOperators]
               ([ActionOperatorID], [ActionID], [OperatorID], [IsBuying], [IsSelling], [IsExporting], [Amount],
                [Calculation], [CalculationEx], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [CreatedTerminal])
        SELECT S.[ActionOperatorID], S.[ActionID], S.[OperatorID], S.[IsBuying], S.[IsSelling], S.[IsExporting],
               S.[Amount], S.[Calculation], S.[CalculationEx], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo],
               @Terminal
        FROM   #Operators AS S
        WHERE  NOT EXISTS (SELECT 1
                           FROM   [contract].[ContractActionOperators] AS T
                           WHERE  T.[ActionOperatorID] = S.[ActionOperatorID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionOperators', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ActionID] = S.[ActionID], [OperatorID] = S.[OperatorID], [IsBuying] = S.[IsBuying],
               [PaymentRate] = S.[PaymentRate], [PaymentDate] = S.[PaymentDate], [ReportDate] = S.[ReportDate],
               [StopDate] = S.[StopDate], [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActionPayments] AS T
               INNER JOIN #Payments AS S
                       ON S.[ActionPaymentID] = T.[ActionPaymentID]
        WHERE  NOT EXISTS (SELECT T.[ActionID], T.[OperatorID], T.[IsBuying], T.[PaymentRate], T.[PaymentDate],
                                  T.[ReportDate], T.[StopDate], T.[Active]
                           INTERSECT
                           SELECT S.[ActionID], S.[OperatorID], S.[IsBuying], S.[PaymentRate], S.[PaymentDate],
                                  S.[ReportDate], S.[StopDate], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionPayments', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractActionPayments]
               ([ActionPaymentID], [ActionID], [OperatorID], [IsBuying], [PaymentRate], [PaymentDate], [ReportDate],
                [StopDate], [CreatedTerminal])
        SELECT S.[ActionPaymentID], S.[ActionID], S.[OperatorID], S.[IsBuying], S.[PaymentRate], S.[PaymentDate],
               S.[ReportDate], S.[StopDate], @Terminal
        FROM   #Payments AS S
        WHERE  NOT EXISTS (SELECT 1
                           FROM   [contract].[ContractActionPayments] AS T
                           WHERE  T.[ActionPaymentID] = S.[ActionPaymentID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionPayments', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ActionID] = S.[ActionID], [OtherActionID] = S.[OtherActionID], [Active] = 1, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractActionCombos] AS T
               INNER JOIN #Combos AS S
                       ON S.[ActionComboID] = T.[ActionComboID]
        WHERE  NOT EXISTS (SELECT T.[ActionID], T.[OtherActionID], T.[Active]
                           INTERSECT
                           SELECT S.[ActionID], S.[OtherActionID], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionCombos', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractActionCombos]
               ([ActionComboID], [ActionID], [OtherActionID], [CreatedTerminal])
        SELECT S.[ActionComboID], S.[ActionID], S.[OtherActionID], @Terminal
        FROM   #Combos AS S
        WHERE  NOT EXISTS (SELECT 1
                           FROM   [contract].[ContractActionCombos] AS T
                           WHERE  T.[ActionComboID] = S.[ActionComboID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractActionCombos', 'Inserted', @@ROWCOUNT);

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial (rolled back)') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT W.[Kind], W.[ContractID], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[ContractID], W.[Detail];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

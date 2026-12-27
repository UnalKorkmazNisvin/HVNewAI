/* ============================================================================
   HappyVerse - Kontrat girişi: kontrata eklenebilecek odalar (form 10241 Contract Rooms; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 096 çalışmış olmalıdır. Tablo açmaz, kayıt değiştirmez.

   Odanın kaydı, kişi kombinasyonları ve operatör payları 096'daki yordamlarla değişir.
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
                (1885, N'Open / Close', N'Aç / Kapat'),
                (1886, N'Edit Operator Share', N'Operatör Payını Değiştir')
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
    AND    [Order] BETWEEN 1885 AND 1886
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Otelin satışa açık odalarından kontratta henüz olmayanlar. Kontratın revizyonlarından en az birinde bulunmayan
   oda listeye girer: kayıt onu eksik olduğu revizyonlara ekler ([contract].[CrudContractRooms]).
   HasCapacity 0 ise kartında kapasitesi yoktur, kontrata eklenemez. */
CREATE OR ALTER PROCEDURE [contract].[GetContractRoomCardsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10443, 'ContractRooms';

    SELECT K.[RoomID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [RoomName],
           ISNULL(K.[AlterCode], '') AS [RoomCode], K.[Order],
           IIF(K.[AdultMax] >= 1 AND K.[AdultMin] <= K.[AdultMax], 1, 0) AS [HasCapacity]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [common].[Rooms] AS K
                   ON  K.[HotelID] = C.[HotelID]
                   AND K.[Active] = 1
                   AND K.[Status] = 1
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS N
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1
    AND    EXISTS (SELECT 1
                   FROM   [contract].[ContractRevisions] AS R
                   WHERE  R.[ContractID] = C.[ContractID]
                   AND    R.[Active] = 1
                   AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS X
                                      WHERE X.[RevisionID] = R.[RevisionID] AND X.[RoomID] = K.[RoomID]
                                      AND   X.[Active] = 1))
    ORDER BY K.[Order], K.[RoomID];
END
GO

PRINT N'121_contract_room_entry: done.';

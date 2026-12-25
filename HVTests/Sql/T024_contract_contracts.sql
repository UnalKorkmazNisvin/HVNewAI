/* ============================================================================
   HappyVerse - SQL kabul testi T024: Otel kontratları ([contract], Sql\093)
   Salt okunur: hiçbir tabloya yazmaz. Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T024_contract_contracts.sql
   Kapsam: yetki eşlemesi (10240 / 10239), seçeneklerin başlıkları, geçersiz Request 400, yetkisiz kullanıcı 403,
           her aktif kontratın tek ilk fiyatı olması.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);

DECLARE @Number  int;
DECLARE @Message nvarchar(4000);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(Contracts, ', V.[Type], N')'), CONVERT(nvarchar(20), V.[FormID]),
       CONVERT(nvarchar(20), [system].[EntityFormID]('Contracts', V.[Type])),
       IIF([system].[EntityFormID]('Contracts', V.[Type]) = V.[FormID], 1, 0)
FROM  (VALUES (0, 10240), (1, 10239)) AS V ([Type], [FormID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'ContractOptions: options without a caption', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [contract].[ContractOptions]() AS P
WHERE  NOT EXISTS (SELECT 1 FROM [system].[Captions] AS T WHERE T.[CaptionID] = P.[CaptionID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Contracts without exactly one first price', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [contract].[Contracts] AS C
WHERE  C.[Active] = 1
AND    1 <> (SELECT COUNT(*) FROM [contract].[ContractRevisions] AS R
             WHERE R.[ContractID] = C.[ContractID] AND R.[RevisionNo] = 0 AND R.[Active] = 1);

BEGIN TRY
    EXECUTE [contract].[CrudContracts] @ContractID = 0, @UserId = -1, @UserTerminal = 'T024', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContracts XX -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [contract].[CrudContracts] @ContractID = 0, @UserId = -1, @UserTerminal = 'T024', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContracts CREATE -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [contract].[CrudContractRevisions] @RevisionID = 0, @UserId = -1, @UserTerminal = 'T024', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContractRevisions XX -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [contract].[CrudContractRevisions] @RevisionID = 0, @UserId = -1, @UserTerminal = 'T024', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContractRevisions CREATE -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [contract].[CrudContractShares] @ShareID = 0, @UserId = -1, @UserTerminal = 'T024', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContractShares XX -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [contract].[CrudContractShares] @ShareID = 0, @UserId = -1, @UserTerminal = 'T024', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContractShares CREATE -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [contract].[CrudContractCancellations] @CancellationID = 0, @UserId = -1, @UserTerminal = 'T024', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContractCancellations XX -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [contract].[CrudContractCancellations] @CancellationID = 0, @UserId = -1, @UserTerminal = 'T024', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContractCancellations CREATE -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [contract].[GetContractsList] @UserId = -1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetContractsList without a grant -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], IIF(R.[Passed] = 1, 'PASS', 'FAIL') AS [Result]
FROM   @Results AS R
ORDER BY R.[TestNo];

IF EXISTS (SELECT 1 FROM @Results AS R WHERE R.[Passed] = 0)
    THROW 51000, N'T024: at least one test failed.', 1;

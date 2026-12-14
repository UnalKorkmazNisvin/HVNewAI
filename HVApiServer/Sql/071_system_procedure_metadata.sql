/* ============================================================================
   HappyVerse - [system].[GetProcedureMetadata]: yordamın parametreleri ve sonuç kolonları (14.12.2026)
   Entity metadata ucu (GET v1/meta/entities/{name}) kullanır: web ve mobil istemci hangi alanı hangi tiple
   göndereceğini yordamı okumadan öğrenir.
   Tekrar çalıştırılabilir (CREATE OR ALTER). Yalnızca katalog okur; veri okumaz, yetki istemez (yalnızca
   oturum açmış kullanıcı: @UserId > 0). Şema listesi sabittir: common, excursion, operation, system, workspace.
   Sonuç 1 - parametreler (sırasıyla): Name ('@' olmadan), Type, MaxLength (karakter; -1 = MAX), Precision,
             Scale, IsOutput. Varsayılan değer T-SQL kataloğunda tutulmadığı için döndürülmez.
   Sonuç 2 - ilk sonuç kümesinin kolonları: Name, Type (ör. nvarchar(100)), Nullable. Yordam geçici tablo ya da
             dinamik SQL kullanıyorsa SQL Server kolonları çıkaramaz; bu durumda sonuç boştur.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [system].[GetProcedureMetadata]
(
    @UserId    int,
    @Schema    sysname,
    @Procedure sysname
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';
    IF @Schema NOT IN (N'common', N'excursion', N'operation', N'system', N'workspace')
        EXECUTE [system].[RaiseError] 404, 0, N'Unknown procedure.';

    DECLARE @ObjectID int = OBJECT_ID(QUOTENAME(@Schema) + N'.' + QUOTENAME(@Procedure), N'P');
    IF @ObjectID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'Unknown procedure.';

    SELECT SUBSTRING(P.[name], 2, 128) AS [Name],
           T.[name] AS [Type],
           CASE WHEN P.[max_length] > 0 AND T.[name] IN (N'nvarchar', N'nchar') THEN P.[max_length] / 2
                ELSE P.[max_length] END AS [MaxLength],
           P.[precision] AS [Precision],
           P.[scale] AS [Scale],
           P.[is_output] AS [IsOutput]
    FROM   sys.parameters AS P
           INNER JOIN sys.types AS T
                   ON T.[user_type_id] = P.[user_type_id]
    WHERE  P.[object_id] = @ObjectID
    AND    P.[parameter_id] > 0
    ORDER BY P.[parameter_id];

    SELECT D.[name] AS [Name],
           D.[system_type_name] AS [Type],
           D.[is_nullable] AS [Nullable]
    FROM   sys.dm_exec_describe_first_result_set_for_object(@ObjectID, 0) AS D
    WHERE  D.[error_number] IS NULL
    AND    D.[is_hidden] = 0
    AND    D.[name] IS NOT NULL
    ORDER BY D.[column_ordinal];
END
GO

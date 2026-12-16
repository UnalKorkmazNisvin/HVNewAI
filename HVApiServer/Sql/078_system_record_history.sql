/* ============================================================================
   HappyVerse - Kayıt geçmişi (Ö5, 16.12.2026)
   Kullanıcı kararı (16.12.2026): giriş formunda "Geçmiş": kim, ne zaman, hangi terminalden, hangi alanı
   neyden neye değiştirdi. Veri temporal tablolardan okunur (ana tablolar zaten temporal); yeni tablo yoktur.
   [system].[GetRecordHistory] yalnızca API'den çağrılır (entities/history). Yetki API'dedir: önce kaydın
   Get…Item yordamı çağrılır, kayıt okunabiliyorsa geçmişi verilir. Bu yordam yetki denetlemez.
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
GO

/* Bir kaydın sürümleri arasındaki farklar, en yenisi başta. Her değişen alan bir satırdır; oluşturma ve silme
   sürümleri alan adı olmadan tek satırdır.
     @Entity    : API'deki ad (ör. 'hotels'); aynı anahtarla birden çok tablo varsa tablo adıyla eşleşen seçilir
                  (common.Company / common.Compania).
     @Schema    : tablonun şeması; @KeyColumn: tek kolonlu birincil anahtar (API'deki KeyParam).
   Tablo yalnızca katalogdan bulunur (temporal, birincil anahtarı @KeyColumn); bulunamazsa boş sonuç döner.
   Kolonlar: VersionNo, ChangedAt (UTC; sürümün başladığı an), Action (Created | Updated | Deleted), ChangedBy,
   ChangedByName, ChangedTerminal, FieldName, OldValue, NewValue.
   Sunucu kolonları (Version, Created*, Updated*, ValidFrom / ValidTo) fark olarak listelenmez; ikili kolonlar ve
   gizli değerler (Password, Token, LicenseKey ...) hiç okunmaz. */
CREATE OR ALTER PROCEDURE [system].[GetRecordHistory]
(
    @Entity     varchar(50),
    @Schema     sysname,
    @KeyColumn  sysname,
    @RecordID   int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Table   sysname;
    DECLARE @Columns nvarchar(max);
    DECLARE @Sql     nvarchar(max);

    CREATE TABLE #Versions
    (
        [VersionNo] int           IDENTITY(1, 1) PRIMARY KEY,
        [ChangedAt] datetime2(0)  NOT NULL,
        [RowJson]   nvarchar(max) NOT NULL
    );

    SELECT TOP (1) @Table = T.[name]
    FROM   sys.tables AS T
           INNER JOIN sys.indexes AS I ON I.[object_id] = T.[object_id] AND I.[is_primary_key] = 1
    WHERE  T.[temporal_type] = 2
    AND    SCHEMA_NAME(T.[schema_id]) = @Schema
    AND    (SELECT COUNT(*) FROM sys.index_columns AS IC
            WHERE IC.[object_id] = I.[object_id] AND IC.[index_id] = I.[index_id]) = 1
    AND    EXISTS (SELECT 1
                   FROM   sys.index_columns AS IC
                          INNER JOIN sys.columns AS C ON C.[object_id] = IC.[object_id] AND C.[column_id] = IC.[column_id]
                   WHERE  IC.[object_id] = I.[object_id] AND IC.[index_id] = I.[index_id]
                   AND    C.[name] = @KeyColumn)
    ORDER BY IIF(T.[name] = @Entity, 0, 1), T.[name];

    -- Geçmişe giren kolonlar: ikili veri (dosya içeriği, rowversion), hesaplanan / period kolonları ve gizli
    -- değerler (parola, token, lisans anahtarı) hiç okunmaz.
    IF @Table IS NOT NULL
        SELECT @Columns = STRING_AGG(CAST(N'T.' + QUOTENAME(C.[name]) AS nvarchar(max)), N', ')
                          WITHIN GROUP (ORDER BY C.[column_id])
        FROM   sys.columns AS C
        WHERE  C.[object_id] = OBJECT_ID(QUOTENAME(@Schema) + N'.' + QUOTENAME(@Table))
        AND    C.[generated_always_type] = 0
        AND    C.[is_computed] = 0
        AND    TYPE_NAME(C.[system_type_id]) NOT IN ('varbinary', 'binary', 'image', 'timestamp')
        AND    C.[name] NOT IN ('Password', 'PasswordHash', 'HashScheme', 'Token', 'LicenseKey');

    IF @Columns IS NOT NULL
    BEGIN
        -- Satır JSON'a çevrilir; sürümler başlangıç anına göre numaralanır (IDENTITY, ORDER BY sırasıyla).
        SET @Sql = N'INSERT INTO #Versions ([ChangedAt], [RowJson])
SELECT T.[ValidFrom], (SELECT ' + @Columns + N' FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES)
FROM   ' + QUOTENAME(@Schema) + N'.' + QUOTENAME(@Table) + N' FOR SYSTEM_TIME ALL AS T
WHERE  T.' + QUOTENAME(@KeyColumn) + N' = @RecordID
ORDER BY T.[ValidFrom];';
        EXECUTE sys.sp_executesql @Sql, N'@RecordID int', @RecordID = @RecordID;
    END;

    WITH [Steps] AS
    (
        SELECT V.[VersionNo], V.[ChangedAt], V.[RowJson], P.[RowJson] AS [PrevJson],
               CASE WHEN P.[VersionNo] IS NULL THEN 'Created'
                    WHEN JSON_VALUE(V.[RowJson], '$.Active') = '9'
                     AND ISNULL(JSON_VALUE(P.[RowJson], '$.Active'), '') <> '9' THEN 'Deleted'
                    ELSE 'Updated' END AS [Action],
               TRY_CAST(CASE WHEN P.[VersionNo] IS NULL THEN JSON_VALUE(V.[RowJson], '$.CreatedBy')
                             ELSE JSON_VALUE(V.[RowJson], '$.UpdatedBy') END AS int) AS [ChangedBy],
               CASE WHEN P.[VersionNo] IS NULL THEN JSON_VALUE(V.[RowJson], '$.CreatedTerminal')
                    ELSE JSON_VALUE(V.[RowJson], '$.UpdatedTerminal') END AS [ChangedTerminal]
        FROM   #Versions AS V
               LEFT JOIN #Versions AS P ON P.[VersionNo] = V.[VersionNo] - 1
    ),
    [Fields] AS
    (
        -- Değişen alanlar (yalnızca güncellemede). Karşılaştırma ikili (büyük / küçük harf farkı da değişikliktir).
        SELECT S.[VersionNo], N.[key] AS [FieldName], O.[value] AS [OldValue], N.[value] AS [NewValue]
        FROM   [Steps] AS S
               CROSS APPLY OPENJSON(S.[RowJson]) AS N
               OUTER APPLY (SELECT X.[value] FROM OPENJSON(S.[PrevJson]) AS X WHERE X.[key] = N.[key]) AS O
        WHERE  S.[Action] = 'Updated'
        AND    N.[key] NOT IN ('Version', 'ValidFrom', 'ValidTo', 'CreatedBy', 'CreatedTerminal', 'CreatedAt',
                               'UpdatedBy', 'UpdatedTerminal', 'UpdatedAt')
        AND    ISNULL(N.[value], N'') COLLATE Latin1_General_BIN2 <> ISNULL(O.[value], N'') COLLATE Latin1_General_BIN2
    )
    SELECT S.[VersionNo], S.[ChangedAt], S.[Action], S.[ChangedBy], U.[FullName] AS [ChangedByName],
           S.[ChangedTerminal], F.[FieldName], F.[OldValue], F.[NewValue]
    FROM   [Steps] AS S
           LEFT JOIN [Fields] AS F ON F.[VersionNo] = S.[VersionNo]
           LEFT JOIN [system].[Users] AS U ON U.[UsersID] = S.[ChangedBy]
    -- Yalnızca kayıt zamanı değişen güncelleme (değişiklik yapılmadan kaydet) listelenmez.
    WHERE  S.[Action] <> 'Updated' OR F.[FieldName] IS NOT NULL
    ORDER BY S.[VersionNo] DESC, F.[FieldName];
END
GO

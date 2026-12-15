/* ============================================================================
   HappyVerse - [common].[Notes]: kayda bağlı notlar (otel / operatör; 05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 047_system_entityformid_fixed.sql çalışmış olmalıdır.

   Kullanıcı kararı 05.12.2026: [common].[Notes] kayda bağlı notlardır, [workspace].[Notes]'tan ayrıdır.
   Sunucudaki ad 'recordnotes' ('notes' workspace notlarıdır).
   Tür ([NotesType]) eski yordamdan (tscommon.tspGetNotes):
     101 Hotel Notes        OwnerID = HotelID
     103 Hotel Response     OwnerID = HotelID
     201 Operator Notes     OwnerID = OperatorID
     203 Operator Response  OwnerID = OperatorID
   [ReferenceID], [Category], [Level], [Status], [Details] olduğu gibi saklanır; anlamları eski yordamda
   tanımlı değildir (istemci bugün yalnızca tarih ve not metnini gösterir).
   Yetki: [system].[EntityFormID]('RecordNotes', tür) = sahibin listesi (oteller 10183, operatörler 10174).
   Liste Read (10444), CREATE 10443, UPDATE 10442, DELETE 10441 ister.

   Yordamlar: GetRecordNotesList (sahibin notları), CrudRecordNotes.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Sahibin notları bu indeksle okunur. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE [name] = N'IX_common_Notes_Owner'
               AND [object_id] = OBJECT_ID(N'[common].[Notes]'))
    CREATE INDEX [IX_common_Notes_Owner]
        ON [common].[Notes] ([OwnerID], [NotesType], [Active])
        INCLUDE ([NotesTime]);
GO

/* Sahibin (otel / operatör) notları, yeniden eskiye. @NotesType 0: sahibin bütün türleri (101 + 103 ya da
   201 + 203; sahip türü @OwnerKind ile verilir: 1 otel, 2 operatör). */
CREATE OR ALTER PROCEDURE [common].[GetRecordNotesList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @OwnerKind   tinyint,
    @OwnerID     int,
    @NotesType   smallint = 0,
    @ReferenceID int      = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('RecordNotes', @OwnerKind * 100 + 1);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT N.[NotesID], N.[NotesType], N.[OwnerID], N.[ReferenceID], N.[NotesTime], N.[Notes], N.[Details],
           N.[Category], N.[Level], N.[Status], N.[CreatedBy], ISNULL(U.[FullName], '') AS [CreatedByName],
           N.[CreatedAt], N.[UpdatedAt]
    FROM   [common].[Notes] AS N
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = N.[CreatedBy]
    WHERE  N.[OwnerID] = @OwnerID
    AND    N.[NotesType] / 100 = @OwnerKind
    AND    (ISNULL(@NotesType, 0) = 0 OR N.[NotesType] = @NotesType)
    AND    (ISNULL(@ReferenceID, 0) = 0 OR N.[ReferenceID] = @ReferenceID)
    AND    N.[Active] = 1
    ORDER BY N.[NotesTime] DESC, N.[NotesID] DESC
    OPTION (RECOMPILE);
END
GO

/* CREATE / UPDATE / DELETE. NULL gelen alan değişmez (UPDATE); tür ve sahip sonradan değişmez (422).
   Sahip aktif olmalıdır (otel 1xx, operatör 2xx). Not metni boş olamaz. Silme: Active = 9.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudRecordNotes]
(
    @NotesID      int,
    @NotesType    smallint      = NULL,
    @OwnerID      int           = NULL,
    @ReferenceID  int           = NULL,
    @NotesTime    datetime      = NULL,
    @Notes        nvarchar(1024) = NULL,
    @Details      varchar(1024) = NULL,
    @Category     tinyint       = NULL,
    @Level        tinyint       = NULL,
    @Status       tinyint       = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(10)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @Found      bit = 0;
    DECLARE @RowType    smallint;
    DECLARE @RowOwner   int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    -- Güncelleme ve silmede tür ve sahip istemciden değil kayıttan alınır.
    IF @Request <> 'CREATE'
    BEGIN
        SELECT @Found    = 1,
               @RowType  = N.[NotesType],
               @RowOwner = N.[OwnerID]
        FROM   [common].[Notes] AS N
        WHERE  N.[NotesID] = @NotesID
        AND    N.[Active] = 1;

        IF @Found = 0
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Request = 'UPDATE'
           AND (ISNULL(NULLIF(@NotesType, 0), @RowType) <> @RowType
                OR ISNULL(NULLIF(@OwnerID, 0), @RowOwner) <> @RowOwner)
            EXECUTE [system].[RaiseError] 422, 0, N'The type or owner of a note cannot be changed.';

        SET @NotesType = @RowType;
        SET @OwnerID   = @RowOwner;
    END;

    IF ISNULL(@NotesType, 0) NOT IN (101, 103, 201, 203)
        EXECUTE [system].[RaiseError] 400, 0, N'The note type is not valid.';

    SET @FormID = [system].[EntityFormID]('RecordNotes', @NotesType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    IF @Request <> 'DELETE'
    BEGIN
        IF (@Request = 'CREATE' OR @Notes IS NOT NULL) AND LTRIM(RTRIM(ISNULL(@Notes, N''))) = N''
            EXECUTE [system].[RaiseError] 400, 0, N'The note text is required.';

        IF @Request = 'CREATE'
           AND NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H
                           WHERE  @NotesType / 100 = 1 AND H.[HotelID] = @OwnerID AND H.[Active] = 1)
           AND NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O
                           WHERE  @NotesType / 100 = 2 AND O.[OperatorID] = @OwnerID AND O.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The owner of the note is not valid.';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            SET @NotesID = NEXT VALUE FOR [common].[NotesID];

            INSERT INTO [common].[Notes]
                   ([NotesID], [NotesType], [OwnerID], [ReferenceID], [NotesTime], [Notes], [Details], [Category],
                    [Level], [Status], [Active], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
            VALUES (@NotesID, @NotesType, @OwnerID, ISNULL(@ReferenceID, 0), ISNULL(@NotesTime, GETDATE()),
                    LTRIM(RTRIM(@Notes)), ISNULL(@Details, ''), ISNULL(@Category, 1), ISNULL(@Level, 1),
                    ISNULL(@Status, 1), 1, @UserId, @UserTerminal, SYSUTCDATETIME(), '');
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[Notes]
            SET    [ReferenceID]     = ISNULL(@ReferenceID, [ReferenceID]),
                   [NotesTime]       = ISNULL(@NotesTime, [NotesTime]),
                   [Notes]           = ISNULL(LTRIM(RTRIM(@Notes)), [Notes]),
                   [Details]         = ISNULL(@Details, [Details]),
                   [Category]        = ISNULL(@Category, [Category]),
                   [Level]           = ISNULL(@Level, [Level]),
                   [Status]          = ISNULL(@Status, [Status]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [NotesID] = @NotesID;
        END
        ELSE
        BEGIN
            UPDATE [common].[Notes]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [NotesID] = @NotesID;
        END;

        COMMIT TRANSACTION;

        SELECT @NotesID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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

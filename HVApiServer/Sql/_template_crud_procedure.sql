/* HappyVerse - CRUD yordamı şablonu
   Bu dosya çalıştırılmaz; yeni bir tablo için kopyalanıp <...> yerleri doldurulur.
   Örnek uygulama: 003_caption_procedures.sql ([system].[SaveCaption] + [system].[CrudCaptions]).

   Kurallar:
     1. Yetki      : yordamın başında [system].[RequireGrant] @UserId, <FormID>, <seviye>.
                     CREATE 10443, UPDATE 10442, DELETE 10441 (seviyeler kümülatiftir).
                     FormID = [system].[System].[SystemID]; istemcide formun Tag değeridir.
     2. Hata       : istemcinin görmesi gereken her durum [system].[RaiseError] <HTTP>, <CaptionID>, N'<metin>'.
                     400 geçersiz istek, 404 kayıt yok, 409 çakışma, 422 iş kuralı ihlali.
                     CaptionID: CaptionType 1005 mesaj kaydı; yoksa 0. Metinde | kullanılmaz.
     3. Sonuç      : başarıda tek satır: ItemID, RequestResult = 1. Hata sonuç koduyla değil THROW ile döner.
     4. Silme      : satır silinmez; [Active] = 9 yapılır. Okuyan her sorgu [Active] = 1 süzer.
     5. İzlenebilirlik: CREATE'te CreatedBy/CreatedTerminal, UPDATE ve DELETE'te UpdatedBy/UpdatedTerminal/UpdatedAt.
                     @UserTerminal istemci makinesinin adıdır (API: TApiRequestInfo.ClientTerminal).
     6. Transaction: SET XACT_ABORT ON. Tek ifadelik işlemde açık transaction açılmaz; okuyup yazan
                     yordamda BEGIN TRANSACTION + WITH (UPDLOCK, ROWLOCK). READ UNCOMMITTED kullanılmaz.
     7. CATCH      : IF @@TRANCOUNT > 0 ROLLBACK; iş hatası (50400-50499) dışındakiler ErrorLoger ile
                     loglanır (loglama hatası asıl hatayı örtmesin diye TRY içinde); ardından THROW.
     8. Çok dilli metin: Name/Hint kolonları {"names":[{"code":"EN","name":".."}]} JSON'udur. Metinler dil dil
                     parametre alınır ve [system].[SetCaptionText] ile işlenir; okurken [system].[CaptionTexts].
     9. Numara     : anahtar sequence'ten alınır; istemciden gelen kod/numara alanları güncellenmez.
    10. Delphi     : SQL metni yazılmaz. Repository yordamı TApiStoredProc.New(...) ile çağırır; hata
                     çevirisi TApiErrorMapper'dadır, servis metodunda try..except ile yakalanmaz. */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER PROCEDURE [<schema>].[Crud<Entity>]
(
    @<Entity>ID    int,
    -- ... tablo alanları ...
    @UserId        int,
    @UserTerminal  nvarchar(60),
    @Request       varchar(12)        -- CREATE | UPDATE | DELETE
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ItemID     int = 0;
    DECLARE @GrantLevel int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443
                                    WHEN 'UPDATE' THEN 10442
                                    WHEN 'DELETE' THEN 10441
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, <FormID>, @GrantLevel;

    BEGIN TRY
        -- Doğrulamalar (iş kuralları dahil):
        -- IF <koşul> EXECUTE [system].[RaiseError] 422, <CaptionID>, N'<English message>';

        IF @Request = 'CREATE'
        BEGIN
            SET @<Entity>ID = NEXT VALUE FOR [<schema>].[<Entity>ID];

            INSERT INTO [<schema>].[<Table>]
                ([<Entity>ID], /* ... */ [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@<Entity>ID, /* ... */ 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [<schema>].[<Table>]
            SET    /* ... */
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [<Entity>ID] = @<Entity>ID
            AND    [Active]     = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [<schema>].[<Table>]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [<Entity>ID] = @<Entity>ID
            AND    [Active]     = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        SET @ItemID = @<Entity>ID;
        SELECT @ItemID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 13535: temporal tabloda aynı satır başka bir oturumda değişmiş.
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

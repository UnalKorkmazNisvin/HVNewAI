/* ============================================================================
   010_my_profile.sql
   Oturum açan kullanıcının KENDİ profili: okuma ve değiştirme (dil, ikon).

   Yetki istemez: yordamlar kaydı her zaman token'daki kullanıcıdan (@UserId) bulur; başka bir
   kullanıcının kaydına bu yordamlarla ulaşılamaz. Parola buradan değişmez (auth/change-password).
   API: entities/item ve entities/save, Entity = 'myprofile' (uEntityRepository.C_ENTITIES).
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Kullanıcının profil formunda ve üst şeritte gösterilen bilgileri. Pasif ya da silinmiş kullanıcı
   için satır dönmez (API 404 verir). */
CREATE OR ALTER PROCEDURE [system].[GetMyProfile]
(
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT U.[UsersID], U.[LoginName], U.[FullName], U.[FirstName], U.[LastName], U.[Title], U.[EmailAddress],
           U.[PhoneNumber], U.[LanguageID], U.[LanguageCode], U.[IconID]
    FROM   [system].[Users] AS U
    WHERE  U.[UsersID] = @UserId
    AND    U.[Active]  = 1
    AND    U.[Status]  = 1;
END
GO

/* Kullanıcı kendi dilini ve ikonunu değiştirir. Diğer alanlar (ad, profil, yetki vb.) yalnızca
   kullanıcı tanım ekranından ([system].[CrudUsers]) değişir.
   @LanguageID  : [system].[Geographics] Languages (GeographicType 1118) kaydı; yalnızca sistemde
                  kullanımına izin verilen diller ([Level] = 1) seçilebilir. Kullanıcıya
                  LanguageID = GeographicID ve LanguageCode = GeographicCode yazılır.
                  NULL ya da 0: dil değişmez (dili tanımsız kullanıcı yalnızca ikonunu değiştirebilsin).
   @IconID      : ikon kütüphanesindeki sıra; 0 = ikon yok. */
CREATE OR ALTER PROCEDURE [system].[SaveMyProfile]
(
    @UserId       int,
    @UserTerminal varchar(60),
    @LanguageID   int,
    @IconID       int
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        DECLARE @GeographicCode nvarchar(10);
        DECLARE @LanguageCode   varchar(3);

        SELECT @GeographicCode = LTRIM(RTRIM(G.[GeographicCode]))
        FROM   [system].[Geographics] AS G
        WHERE  G.[GeographicID]   = @LanguageID
        AND    G.[GeographicType] = 1118
        AND    G.[Level]          = 1      -- sistemde kullanımına izin verilen diller
        AND    G.[Active]         = 1;

        IF ISNULL(@LanguageID, 0) > 0 AND @GeographicCode IS NULL
            EXECUTE [system].[RaiseError] 400, 0, N'Language is not valid.';

        -- Users.LanguageCode varchar(3): kodu daha uzun (ya da boş) olan dil kaydı kullanıcıya atanamaz.
        IF @GeographicCode IS NOT NULL AND LEN(@GeographicCode) NOT BETWEEN 2 AND 3
            EXECUTE [system].[RaiseError] 422, 0, N'The selected language has no valid language code.';

        -- Türkçe collation'da UPPER('it') = 'İT' olur; kod bu yüzden collation'dan bağımsız büyütülür.
        SET @LanguageCode = UPPER(@GeographicCode COLLATE Latin1_General_CI_AS);

        IF ISNULL(@IconID, -1) < 0
            EXECUTE [system].[RaiseError] 400, 0, N'Icon is not valid.';

        UPDATE [system].[Users]
        SET    [LanguageID]      = IIF(@LanguageCode IS NULL, [LanguageID], @LanguageID),
               [LanguageCode]    = ISNULL(@LanguageCode, [LanguageCode]),
               [IconID]          = @IconID,
               [UpdatedBy]       = @UserId,
               [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt]       = SYSUTCDATETIME()
        WHERE  [UsersID] = @UserId
        AND    [Active]  = 1
        AND    [Status]  = 1;

        IF @@ROWCOUNT = 0
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        SELECT @UserId AS ItemID, 1 AS RequestResult;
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

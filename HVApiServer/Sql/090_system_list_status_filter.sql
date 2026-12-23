/* ============================================================================
   HappyVerse - Tanım listelerinde durum süzgeci (23.12.2026)
   Kullanıcı isteği 23.12.2026: süzgeçler diğer tanım listelerinde de olacak. Sistem şemasındaki beş liste yordamı
   @Status almıyordu; sona isteğe bağlı parametre eklenir: @Status < 0 (varsayılan) ise tümü, davranış değişmez.
     GetCommonList, GetFinancialList, GetSystemList, GetUserList (007), GetGeographicList (077)
   Yordamların geri kalanı aynıdır. Servis yeni imzayı en geç 5 dakikada görür; hemen görmesi için yeniden başlatılır.
   Her yordamda @Status < 0: tümü. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ============================================================================
   [system].[Commons] - ortak tanımlar
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @CommonType <= 0: tümü. Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetCommonList]
(
    @CommonType     int = 0,
    @Language       varchar(3),
    @Status         smallint = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[CommonID], T.[CommonType], T.[CommonCode], T.[CommonDetails], T.[Group], T.[Lines], T.[Order],
           T.[TruvaID], T.[ReferenceID], T.[OptionsID], T.[GroupCode], T.[AlterCode], T.[DateFrom], T.[DateTo],
           T.[CommonFloat], T.[CommonInt], T.[Category], T.[Level], T.[Status],
           CAST(IIF(T.[IsGroup] = 1, 1, 0) AS bit) AS [IsGroup],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Commons] AS T
    CROSS APPLY [system].[CaptionTexts](T.[CommonName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[CommonHint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (ISNULL(@CommonType, 0) <= 0 OR T.[CommonType] = @CommonType)
    AND    (ISNULL(@Status, -1) < 0 OR T.[Status] = @Status)
    ORDER BY T.[Group], T.[Lines], T.[Order], T.[CommonID]
    OPTION (RECOMPILE);
END
GO

/* ============================================================================
   [system].[Financials] - finansal tanımlar
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @FinancialType <= 0: tümü. Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetFinancialList]
(
    @FinancialType   int = 0,
    @Language        varchar(3),
    @Status          smallint = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[FinancialID], T.[FinancialType], T.[FinancialCode], T.[Details], T.[Group], T.[Order],
           T.[IsoAlpha2Code],
           T.[IsoAlpha3Code],
           T.[IsoNumericCode], T.[TruvaID], T.[ReferenceID],
           T.[OptionsID], T.[GroupCode], T.[AlterCode], T.[FloatFrom], T.[FloatTo], T.[IntegerFrom], T.[IntegerTo],
           T.[Decimals], T.[Category], T.[Level], T.[Status], CAST(IIF(T.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Financials] AS T
    CROSS APPLY [system].[CaptionTexts](T.[FinancialName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[FinancialHint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (ISNULL(@FinancialType, 0) <= 0 OR T.[FinancialType] = @FinancialType)
    AND    (ISNULL(@Status, -1) < 0 OR T.[Status] = @Status)
    ORDER BY T.[Group], T.[Order], T.[FinancialID]
    OPTION (RECOMPILE);
END
GO

/* ============================================================================
   [system].[Geographics] - coğrafi tanımlar
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @GeographicType <= 0: tümü, @UpperID < 0: tümü.
   Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetGeographicList]
(
    @GeographicType            smallint = 0,
    @UpperID                   int = -1,
    @Language                  varchar(3),
    @Status                    smallint = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[GeographicID], T.[GeographicType], T.[GeographicCode], T.[Details], T.[UpperID], T.[ReferID],
           T.[AlterID], T.[IsoAlpha2Code],
           T.[IsoAlpha3Code],
           T.[IsoNumericCode], T.[TruvaID], T.[ReferenceID],
           T.[ReferenceCode], T.[GroupCode], T.[AlterCode], T.[Latitude], T.[Longitude], T.[DistanceToCityCenter],
           T.[DistanceToAirport], T.[MinutesToCityCenter], T.[MinutesToAirport], T.[TransferOrder],
           T.[ReturnTransferOrder], T.[LatestRecordedPopulation], T.[FloatFrom], T.[FloatTo], T.[IntegerFrom],
           T.[IntegerTo], T.[Category], T.[Level], T.[Status], CAST(IIF(T.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], T.[TimeZoneID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Geographics] AS T
    CROSS APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[GeographicHint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (ISNULL(@GeographicType, 0) <= 0 OR T.[GeographicType] = @GeographicType)
    AND    (ISNULL(@UpperID, -1) < 0 OR T.[UpperID] = @UpperID)
    AND    (ISNULL(@Status, -1) < 0 OR T.[Status] = @Status)
    ORDER BY T.[GeographicType], T.[UpperID], T.[GeographicID]
    OPTION (RECOMPILE);
END
GO

/* ============================================================================
   [system].[System] - sistem tanımları (ürün, modül, form, rapor)
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @Type <= 0: tümü, @Product <= 0: tümü, @Module <= 0: tümü.
   Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetSystemList]
(
    @Type          int = 0,
    @Product       int = 0,
    @Module        int = 0,
    @Language      varchar(3),
    @UserId        int = 0,
    @Status        smallint = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Tam yetkili profil (Type 1021) yalnızca tam yetkili kullanıcıya görünür; böylece kullanıcı
    -- tanıtırken ve yetki ekranında seçenekler arasında çıkmaz.
    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    SELECT T.[SystemID], T.[Type], T.[Code], T.[Details], T.[Group], T.[Lines], T.[Order], T.[Product], T.[Module],
           T.[Category], T.[Grants], T.[Delete], T.[Method], T.[Upper], T.[Refer], T.[TruvaID], T.[AlterCode],
           T.[Level], T.[Status], CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[System] AS T
    CROSS APPLY [system].[CaptionTexts](T.[Name], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[Hint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (@IsSuper = 1 OR NOT (T.[Type] = 1021 AND T.[SystemID] = @SuperProfile))
    AND    (ISNULL(@Type, 0) <= 0 OR T.[Type] = @Type)
    AND    (ISNULL(@Product, 0) <= 0 OR T.[Product] = @Product)
    AND    (ISNULL(@Module, 0) <= 0 OR T.[Module] = @Module)
    AND    (ISNULL(@Status, -1) < 0 OR T.[Status] = @Status)
    -- System tanımlarının sırası (kullanıcı kararı 02.12.2026): Type, Group, Lines, Order. İstemci bu tabloyu
    -- ada göre yeniden sıralamaz (TEntityDef.ServerOrder).
    ORDER BY T.[Type], T.[Group], T.[Lines], T.[Order], T.[SystemID]
    OPTION (RECOMPILE);
END
GO

/* ============================================================================
   [system].[Users] - kullanıcılar
   Parola ve token bu yordamlarla okunmaz ve yazılmaz: kimlik bilgisi auth şemasındadır.
   @UserId işlemi yapan kullanıcı, @UsersID üzerinde işlem yapılan kayıttır.
   ============================================================================ */

/* Aktif kullanıcılar. Süzgeçler: <= 0 tümü. Yetki: Users formunda Read. */
CREATE OR ALTER PROCEDURE [system].[GetUserList]
(
    @UserId       int,
    @UserType     smallint = 0,
    @ProfileID    int      = 0,
    @DepartmentID int      = 0,
    @UserGroup    int      = 0,     -- 0 tümü; 1031 normal, 1032 otel portal, 1033 API ([system].[UserGroupOf])
    @Status       smallint = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Her kullanıcı ekranının kendi form numarası olabilir; yoksa Users'ın genel numarası geçerlidir.
    DECLARE @FormID int = [system].[EntityFormID]('Users', ISNULL(@UserGroup, 0));
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    -- Tam yetkili profildeki kullanıcılar yalnızca tam yetkili kullanıcıya görünür.
    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    SELECT U.[UsersID], U.[FirstName], U.[LastName], U.[FullName], U.[LoginName], U.[UserType], U.[LevelID],
           U.[ProfileID], U.[ManagerID], U.[DepartmentID], U.[LanguageCode], U.[PhoneNumber], U.[EmailAddress],
           U.[Title], U.[Category], U.[Level], U.[Status],
           CAST(IIF(U.[IsBlackList] = 1, 1, 0) AS bit) AS [IsBlackList],
           CAST(IIF(U.[IsExternal] = 1, 1, 0) AS bit) AS [IsExternal],
           CAST(IIF(U.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial],
           CAST(IIF(U.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault], U.[IconID]
    FROM   [system].[Users] AS U
    WHERE  U.[Active] = 1
    AND    (@IsSuper = 1 OR U.[ProfileID] <> @SuperProfile)
    AND    (ISNULL(@UserType, 0) <= 0 OR U.[UserType] = @UserType)
    AND    (ISNULL(@ProfileID, 0) <= 0 OR U.[ProfileID] = @ProfileID)
    AND    (ISNULL(@DepartmentID, 0) <= 0 OR U.[DepartmentID] = @DepartmentID)
    AND    (ISNULL(@UserGroup, 0) <= 0 OR [system].[UserGroupOf](U.[ProfileID]) = @UserGroup)
    AND    (ISNULL(@Status, -1) < 0 OR U.[Status] = @Status)
    ORDER BY U.[FullName], U.[UsersID]
    OPTION (RECOMPILE);
END
GO

PRINT N'090: sistem liste yordamlarına @Status süzgeci eklendi';
GO

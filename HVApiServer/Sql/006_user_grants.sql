/* HappyVerse API Server - kullanıcı yetkileri ve form listesi
   Hedef: HAPPYCORES (SQL Server 2022), tablolar [system].[UsersGrants] ve [system].[System].
   000_raise_error.sql ve 003_caption_procedures.sql çalıştırılmış olmalıdır ([system].[RaiseError],
   [system].[CaptionTexts]). Tekrar çalıştırılabilir.

   Formun ya da raporun numarası (FormID) [system].[System].[SystemID] değeridir (Type 1013 form,
   1014 rapor). İstemcide formun Tag
   özelliğine yazılır; aynı numara hem başlığı ([system].[GetFormList]) hem yetkiyi belirler.

   Kurallar:
     Type 1021  profil satırı    : [User] = kullanıcının ProfileID değeri
     Type 1031  kullanıcı satırı : [User] = UsersID
     Aynı form için ikisi de varsa kullanıcı satırı profil satırını ezer (daha az yetki de verebilir).
     Yalnızca Active = 1 ve Status = 1 satırlar geçerlidir. [Group] (şirket/operatör kapsamı) şimdilik
     dikkate alınmaz; aynı form için birden fazla satır varsa GrantsID değeri en büyük olan alınır.

   [Grants] değerleri (CaptionID); seviyeler kümülatiftir, küçük numara daha yetkilidir:
     10439 Admin, 10440 Supervisor, 10441 Delete, 10442 Update, 10443 Create, 10444 Read
     Rapor satırlarında (SysType 1014): 10445 Preview, 10446 Export, 10447 Personal Data

   Yordamlar:
     [system].[GetFormList]    form ve rapor başlıkları (İngilizce + kullanıcı dili), ipucu ve ikon
     [system].[GetUserGrants]  kullanıcının geçerli yetki satırları (girişten sonra istemci için)
     [system].[RequireGrant]   yetki yoksa 50403 fırlatır; API ve diğer yordamlar işlemden önce çağırır */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Tam yetkili (sistem yöneticisi) profilin numarası: [system].[System].[SystemID], Type = 1021.
   Numara yalnızca burada yazılıdır; başka her yer bu fonksiyonu çağırır. */
CREATE OR ALTER FUNCTION [system].[SuperProfileID] ()
RETURNS int
AS
BEGIN
    RETURN 11133;
END
GO

/* Kullanıcı tam yetkili profildeyse 1. Böyle bir kullanıcı:
     - her formda ve her yordamda tam yetkilidir ([system].[RequireGrant] denetlemeden döner),
     - tam yetkili olmayanlara kullanıcı listelerinde görünmez,
     - profili de profil listelerinde görünmez ve tam yetkili olmayan biri tarafından atanamaz. */
CREATE OR ALTER FUNCTION [system].[IsSuperUser]
(
    @UsersID int
)
RETURNS bit
AS
BEGIN
    RETURN CASE WHEN EXISTS (SELECT 1
                             FROM   [system].[Users] AS U
                             WHERE  U.[UsersID]   = @UsersID
                             AND    U.[ProfileID] = [system].[SuperProfileID]()
                             AND    U.[Status]    = 1
                             AND    U.[Active]    = 1)
                THEN 1 ELSE 0 END;
END
GO

/* Kullanıcı grubu: kullanıcının profil numarasına göre hangi kullanıcı ekranında görüneceği.
     1031  normal kullanıcılar (aşağıdaki iki aralığın dışındaki tüm profiller)
     1032  otel online / portal kullanıcıları     ProfileID 11184 - 11187
     1033  operatör / entegratör API kullanıcıları ProfileID 11188 - 11191
   Aralıklar yalnızca burada yazılıdır. [system].[EntityForms] tablosunda 'Users' satırlarının
   [Type] değeri bu grup numarasıdır (ekranın form numarası ve menüdeki yeri). */
CREATE OR ALTER FUNCTION [system].[UserGroupOf]
(
    @ProfileID int
)
RETURNS int
AS
BEGIN
    RETURN CASE WHEN @ProfileID BETWEEN 11184 AND 11187 THEN 1032
                WHEN @ProfileID BETWEEN 11188 AND 11191 THEN 1033
                ELSE 1031
           END;
END
GO

CREATE OR ALTER FUNCTION [system].[UserGrantRows]
(
    @UsersID int
)
RETURNS TABLE
AS
RETURN
    SELECT G.[Form], G.[SysType], G.[Product], G.[Module], G.[Grants], G.[Delete], G.[Reports]
    FROM  (SELECT UG.[Form], UG.[SysType], UG.[Product], UG.[Module], UG.[Grants], UG.[Delete], UG.[Reports],
                  ROW_NUMBER() OVER (PARTITION BY UG.[Form]
                                     ORDER BY UG.[Type] DESC, UG.[GrantsID] DESC) AS RowNo
           FROM   [system].[Users] AS U
           INNER JOIN [system].[UsersGrants] AS UG
                   ON (UG.[Type] = 1031 AND UG.[User] = U.[UsersID])
                   OR (UG.[Type] = 1021 AND UG.[User] = U.[ProfileID] AND U.[ProfileID] > 0)
           WHERE  U.[UsersID] = @UsersID
           AND    U.[Status]  = 1
           AND    U.[Active]  = 1
           AND    UG.[Status] = 1
           AND    UG.[Active] = 1) AS G
    WHERE  G.RowNo = 1;
GO

/* Form ve rapor başlıkları. [Name] ve [Hint] kolonları caption'larla aynı JSON biçimindedir:
   {"names":[{"code":"EN","name":"..."},{"code":"TR","name":"..."}]}
   Satır sırası caption setiyle aynıdır; istemci aynı okuyucuyu kullanır. */
CREATE OR ALTER PROCEDURE [system].[GetFormList]
(
    @Language varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT S.[SystemID], S.[Type], S.[IconID], S.[Level],
           N.TextEN AS NameEN, N.TextUser AS NameUser,
           H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[System] AS S
    CROSS APPLY [system].[CaptionTexts](S.[Name], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](S.[Hint], @Language) AS H
    WHERE  S.[Type] IN (1013, 1014)   -- 1013 form, 1014 rapor
    AND    S.[Active] = 1;
END
GO

CREATE OR ALTER PROCEDURE [system].[GetUserGrants]
(
    @UsersID int
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Tam yetkili kullanıcı: tek satır, Form = 0 "tüm formlar" demektir (Admin, tüm rapor yetkileri).
    -- [system].[UsersGrants] tablosunda Form = 0 satırı bulunamaz (CrudUsersGrants kabul etmez).
    IF [system].[IsSuperUser](@UsersID) = 1
    BEGIN
        SELECT 0 AS [Form], 0 AS [SysType], 0 AS [Product], 0 AS [Module],
               10439 AS [Grants], 10439 AS [Delete], 10447 AS [Reports];
        RETURN;
    END;

    SELECT G.[Form], G.[SysType], G.[Product], G.[Module], G.[Grants], G.[Delete], G.[Reports]
    FROM   [system].[UserGrantRows](@UsersID) AS G
    ORDER BY G.[Form];
END
GO

/* @Level: işlemin gerektirdiği seviye (10439 Admin ... 10444 Read). Kullanıcının seviyesi bu değere
   eşit ya da daha yetkiliyse (daha küçükse) yordam sessizce döner; değilse 50403 fırlatır.
   Başka bir yordamın içinden de çağrılabilir:
     EXECUTE [system].[RequireGrant] @UserId, 1234, 10442;   -- 1234 numaralı formda Update yetkisi */
CREATE OR ALTER PROCEDURE [system].[RequireGrant]
(
    @UsersID int,
    @Form    int,
    @Level   int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Level IS NULL OR @Level NOT BETWEEN 10439 AND 10444
        EXECUTE [system].[RaiseError] 400, 0, N'Grant level must be between 10439 and 10444.';

    -- Tam yetkili profildeki kullanıcı hiçbir formda denetlenmez (form numarası tanımlı olmasa da).
    IF [system].[IsSuperUser](@UsersID) = 1
        RETURN;

    -- Form numarası tanımlanmamış işlem herkese kapalıdır ([system].[EntityFormID] 0 döndürmüştür).
    IF ISNULL(@Form, 0) <= 0
        EXECUTE [system].[RaiseError] 403, 0, N'The form number is not defined for this operation.';

    IF NOT EXISTS (SELECT 1
                   FROM   [system].[UserGrantRows](@UsersID) AS G
                   WHERE  G.[Form] = @Form
                   AND    G.[Grants] BETWEEN 10439 AND @Level)
        EXECUTE [system].[RaiseError] 403, 0, N'You are not authorized for this operation.';
END
GO

/* Öneri (çalıştırılmadı): tabloda yalnızca PK varsa her giriş tabloyu baştan sona tarar.
CREATE NONCLUSTERED INDEX IX_system_UsersGrants_Type_User
    ON [system].[UsersGrants] ([Type], [User])
    INCLUDE ([Form], [SysType], [Product], [Module], [Grants], [Delete], [Reports], [Status], [Active]);
*/

/* Servis hesabına verilecek yetki (hesap adını kendi ortamınıza göre değiştirin):
GRANT EXECUTE ON OBJECT::[system].[GetFormList]   TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetUserGrants] TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[RequireGrant]  TO [hv_api];
*/

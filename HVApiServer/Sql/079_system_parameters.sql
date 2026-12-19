/* ============================================================================
   HappyVerse - Sistem parametreleri (Ö8, 19.12.2026)
   Kullanıcı kararı (19.12.2026): çok kiracılık MÜŞTERİ BAŞINA VERİTABANI ile yapılır. Şemaya TenantID
   eklenmez; her müşterinin kendi veritabanı vardır, CompanyID müşteri içindeki şirketleri ayırır. Bu yüzden
   müşteriden müşteriye değişebilecek sabit numaralar kodda değil bu tabloda tutulur.
     SuperProfileID   tam yetkili profil ([system].[System].[SystemID], Type = 1021)    IntValue
     UserGroupPortal  otel online / portal kullanıcılarının profil aralığı (grup 1032)  IntValue .. IntValueTo
     UserGroupApi     operatör / entegratör API kullanıcılarının profil aralığı (1033)  IntValue .. IntValueTo
   Script yalnızca eksik satırları ekler; var olan değerlere dokunmaz. Değer değiştirmek, örneğin:
     UPDATE [system].[SystemParameters] SET [IntValue] = 11140, [UpdatedTerminal] = HOST_NAME(),
            [UpdatedAt] = SYSUTCDATETIME() WHERE [Code] = 'SuperProfileID';
   Değişiklik geçmişi [system].[SystemParametersHistory] tablosundadır (temporal).
   [system].[SuperProfileID] ve [system].[UserGroupOf] 006'dan buraya taşındı ve tabloyu okur.
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[system].[SystemParameters]', N'U') IS NULL
    CREATE TABLE [system].[SystemParameters]
    (
        [Code]             varchar(50)    NOT NULL,
        [IntValue]         int            NOT NULL,
        [IntValueTo]       int            NULL,
        [Notes]            nvarchar(200)  NULL,
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL     CONSTRAINT [DF_system_SystemParameters_CreatedBy] DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL CONSTRAINT [DF_system_SystemParameters_CreatedTerminal] DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL CONSTRAINT [DF_system_SystemParameters_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     CONSTRAINT [DF_system_SystemParameters_UpdatedBy] DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL CONSTRAINT [DF_system_SystemParameters_UpdatedTerminal] DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     CONSTRAINT [DF_system_SystemParameters_UpdatedAt] DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_system_SystemParameters] PRIMARY KEY CLUSTERED ([Code]),
        CONSTRAINT [CK_system_SystemParameters_Range] CHECK ([IntValueTo] IS NULL OR [IntValueTo] >= [IntValue]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[SystemParametersHistory]));
GO

-- Eksik satırlar eklenir; mevcut değerler korunur (müşteri veritabanında değiştirilmiş olabilir).
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [IntValueTo], [Notes])
SELECT S.[Code], S.[IntValue], S.[IntValueTo], S.[Notes]
FROM  (VALUES ('SuperProfileID',  11133, NULL,  N'Full-access profile (system.System, Type 1021)'),
              ('UserGroupPortal', 11184, 11187, N'Hotel online / portal user profiles (user group 1032)'),
              ('UserGroupApi',    11188, 11191, N'Operator / integrator API user profiles (user group 1033)'))
       AS S ([Code], [IntValue], [IntValueTo], [Notes])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = S.[Code]);
GO

/* Tam yetkili (sistem yöneticisi) profilin numarası. Satır yoksa NULL: hiç kimse tam yetkili sayılmaz. */
CREATE OR ALTER FUNCTION [system].[SuperProfileID] ()
RETURNS int
AS
BEGIN
    RETURN (SELECT P.[IntValue]
            FROM   [system].[SystemParameters] AS P
            WHERE  P.[Code] = 'SuperProfileID');
END
GO

/* Kullanıcı grubu: kullanıcının profil numarasına göre hangi kullanıcı ekranında görüneceği.
     1031  normal kullanıcılar (aşağıdaki iki aralığın dışındaki tüm profiller)
     1032  otel online / portal kullanıcıları     UserGroupPortal aralığı
     1033  operatör / entegratör API kullanıcıları UserGroupApi aralığı
   [system].[EntityForms] tablosunda 'Users' satırlarının [Type] değeri bu grup numarasıdır. */
CREATE OR ALTER FUNCTION [system].[UserGroupOf]
(
    @ProfileID int
)
RETURNS int
AS
BEGIN
    RETURN CASE WHEN EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                             WHERE  P.[Code] = 'UserGroupPortal'
                             AND    @ProfileID BETWEEN P.[IntValue] AND ISNULL(P.[IntValueTo], P.[IntValue]))
                THEN 1032
                WHEN EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                             WHERE  P.[Code] = 'UserGroupApi'
                             AND    @ProfileID BETWEEN P.[IntValue] AND ISNULL(P.[IntValueTo], P.[IntValue]))
                THEN 1033
                ELSE 1031
           END;
END
GO

-- Doğrulama: fonksiyonlar tablodaki değerleri döndürüyor mu.
SELECT [system].[SuperProfileID]()  AS [SuperProfileID],
       [system].[UserGroupOf](11184) AS [Group11184_Expect1032],
       [system].[UserGroupOf](11191) AS [Group11191_Expect1033],
       [system].[UserGroupOf](11133) AS [Group11133_Expect1031];
GO

/* ============================================================================
   HappyVerse - Yetki sorgusu index'i (İ2, 19.12.2026)
   Her API isteği [system].[RequireGrant] -> [system].[UserGrantRows] çalıştırır. [system].[UsersGrants]
   tablosunda yalnızca birincil anahtar (GrantsID) vardı; her istekte tablo baştan sona taranıyordu.
     - IX_system_UsersGrants_Type_User: (Type, User) üzerinde, sorgunun okuduğu kolonlar INCLUDE'da.
     - [system].[UserGrantRows] 006'dan buraya taşındı: kullanıcı satırları (Type 1031) ve profil satırları
       (Type 1021) iki ayrı koşulla (UNION ALL) okunur; her biri index'te seek olur. Eski OR'lu birleşim
       index'i kullanamayabiliyordu. Sonuç (öncelik: kullanıcı satırı > profil satırı, sonra büyük GrantsID)
       değişmedi.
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

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[system].[UsersGrants]')
               AND    [name] = N'IX_system_UsersGrants_Type_User')
    CREATE NONCLUSTERED INDEX [IX_system_UsersGrants_Type_User]
        ON [system].[UsersGrants] ([Type], [User])
        INCLUDE ([Form], [SysType], [Product], [Module], [Grants], [Delete], [Reports], [Status], [Active]);
GO

/* Kullanıcının geçerli yetki satırları: form başına bir satır. Kullanıcıya özel satır (Type 1031) profil
   satırından (Type 1021) önce gelir; aynı türde birden çok satır varsa en büyük GrantsID geçerlidir. */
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
           CROSS APPLY (SELECT X.[GrantsID], X.[Type], X.[Form], X.[SysType], X.[Product], X.[Module],
                               X.[Grants], X.[Delete], X.[Reports]
                        FROM   [system].[UsersGrants] AS X
                        WHERE  X.[Type]   = 1031
                        AND    X.[User]   = U.[UsersID]
                        AND    X.[Status] = 1
                        AND    X.[Active] = 1
                        UNION ALL
                        SELECT X.[GrantsID], X.[Type], X.[Form], X.[SysType], X.[Product], X.[Module],
                               X.[Grants], X.[Delete], X.[Reports]
                        FROM   [system].[UsersGrants] AS X
                        WHERE  X.[Type]   = 1021
                        AND    X.[User]   = U.[ProfileID]
                        AND    U.[ProfileID] > 0
                        AND    X.[Status] = 1
                        AND    X.[Active] = 1) AS UG
           WHERE  U.[UsersID] = @UsersID
           AND    U.[Status]  = 1
           AND    U.[Active]  = 1) AS G
    WHERE  G.RowNo = 1;
GO

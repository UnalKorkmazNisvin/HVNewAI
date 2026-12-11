/* ============================================================================
   HappyVerse - Hotel Room Mappings form kaydı (10187; 05.12.2026)
   Tekrar çalıştırılabilir. 044'ten sonra çalıştırılır.

   Oda eşleştirme ekranı (entity "mappsroom", Sql\044) Otel grubundaki 10187 form kaydına bağlanır
   (kullanıcı kararı 05.12.2026). 10196 "Room Mappings" Roundtrips grubundadır ve Roundtrip oda kodları içindir;
   ona dokunulmaz.
   1. 10187: ad düzeltilir ("Hote Rooml Mappings" -> "Hotel Room Mappings"), İngilizce açıklama yazılır, Otel
      grubunda Hotel Rooms / Code Mappings'in ardına alınır (Lines 1423, Order 3) ve açılır (Status 1).
   2. 10187'nin hiç yetki satırı yoktu: Hotel Mappings (10186) yetkileri aynı profil / kullanıcı için kopyalanır;
      zaten satırı olan profil / kullanıcıya dokunulmaz.
   Menü, istemcide girişten sonra okunur: değişiklik yeniden girişte görünür.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

BEGIN TRANSACTION;

UPDATE [system].[System]
SET    [Name]            = REPLACE([Name], N'Hote Rooml Mappings', N'Hotel Room Mappings'),
       [Hint]            = JSON_MODIFY([Hint], '$.names[0].name', N'Hotel room codes to operator room code mappings.'),
       [Lines]           = 1423,
       [Order]           = 3,
       [Status]          = 1,
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 046',
       [UpdatedAt]       = GETDATE()
WHERE  [SystemID] = 10187
AND   ([Name] LIKE N'%Hote Rooml Mappings%' OR [Lines] <> 1423 OR [Order] <> 3 OR [Status] <> 1);

INSERT INTO [system].[UsersGrants]
       ([Type], [User], [Product], [Module], [Form], [Group], [SysType], [Details], [Grants], [Delete], [Reports],
        [Status], [Active], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
SELECT G.[Type], G.[User], G.[Product], G.[Module], 10187, G.[Group], G.[SysType], G.[Details], G.[Grants],
       G.[Delete], G.[Reports], G.[Status], G.[Active], 0, 'SCRIPT 046', GETDATE(), ''
FROM   [system].[UsersGrants] AS G
WHERE  G.[Form] = 10186
AND    G.[Active] = 1
AND    NOT EXISTS (SELECT 1
                   FROM   [system].[UsersGrants] AS X
                   WHERE  X.[Form] = 10187
                   AND    X.[Type] = G.[Type]
                   AND    X.[User] = G.[User]
                   AND    X.[Active] = 1);

COMMIT TRANSACTION;
GO

/* Kontrol: form kaydı, yetki satırı ve yetki fonksiyonunun verdiği form (Sql\047). */
SELECT S.[SystemID], JSON_VALUE(S.[Name], '$.names[2].name') AS [NameEN], S.[Lines], S.[Order], S.[Status],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants],
       [system].[EntityFormID]('MappsRoom', 0) AS [EntityForm]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10187, 10196);
GO

/* ============================================================================
   HappyVerse - [common].[Rooms]: aktarılan veride Features alanı boş olan iki odanın onarımı (05.12.2026).
   10269 (otel 10001) ve 60389 (otel 31491): Features boş metin, geçerli JSON değil; CrudRooms bu odaları
   kaydetmez (400). Features aynı otelin geçerli Features'lı bir odasından kopyalanır: önce aynı oda tipi
   (CategoryID), sonra en son eklenen oda. Tekrar çalıştırılabilir: yalnızca Features'ı geçersiz olan satırı
   günceller.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

UPDATE T
SET    T.[Features]        = S.[Features],
       T.[UpdatedBy]       = 0,
       T.[UpdatedTerminal] = 'HVSCRIPT',
       T.[UpdatedAt]       = GETDATE()
FROM   [common].[Rooms] AS T
       CROSS APPLY (SELECT TOP (1) R.[Features]
                    FROM   [common].[Rooms] AS R
                    WHERE  R.[HotelID] = T.[HotelID]
                    AND    R.[RoomID] <> T.[RoomID]
                    AND    R.[Active] = 1
                    AND    ISJSON(R.[Features]) = 1
                    AND    R.[Features] <> '{}'
                    ORDER BY IIF(R.[CategoryID] = T.[CategoryID], 0, 1), R.[RoomID] DESC) AS S
WHERE  T.[RoomID] IN (10269, 60389)
AND    ISJSON(T.[Features]) = 0;

SELECT R.[RoomID], R.[HotelID], ISJSON(R.[Features]) AS FeaturesIsJson
FROM   [common].[Rooms] AS R
WHERE  R.[RoomID] IN (10269, 60389);
GO

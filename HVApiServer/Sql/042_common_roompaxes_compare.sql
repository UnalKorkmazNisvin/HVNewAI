/* ============================================================================
   HappyVerse - [common].[RoomPaxes]: aktarılan kombinasyonlarla yeni üreticinin karşılaştırması (05.12.2026)
   Önce 041_common_roompaxes.sql çalışmış ve eski RoomPaxes verisi [common].[RoomPaxes]'e aktarılmış olmalıdır.
   Hiçbir asıl kayda yazmaz: üretici @Preview = 1 ile çalışır, sonucu [common].[RoomPaxesGenerated]'a koyar.
   Tekrar çalıştırılabilir. @HotelID ile tek otel denenebilir (0 = bütün oteller; uzun sürebilir).

   Karşılaştırma anahtarı: oda, yetişkin, çocuk sayısı ve çocukların bantları (From / To). PaxOrder konumsal
   olduğu için anahtara girmez, farklıysa ayrıca gösterilir. Aktarılan tarafta yalnızca geçerli satırlar
   (Active = 1, Level = 1) alınır.
   Sonuç kümeleri:
     1. Özet: toplam satır, yalnızca aktarılanda, yalnızca üretilende, değeri farklı satır sayıları.
     2. Odalara göre fark sayıları (farkı en çok olan 200 oda).
     3. Satır farkları (ilk 2000): Side = Transferred / Generated / Different ve iki tarafın değerleri.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

DECLARE @HotelID int = 0;   -- 0 = bütün oteller

EXECUTE [common].[SetRoomPaxes] @RoomID = 0, @HotelID = @HotelID, @UserId = 0, @UserTerminal = N'HVSCRIPT',
                                @Preview = 1;

IF OBJECT_ID(N'tempdb..#Compare') IS NOT NULL
    DROP TABLE #Compare;

WITH Transferred AS
(
    SELECT X.*
    FROM   [common].[RoomPaxes] AS X
    WHERE  X.[Active] = 1
    AND    X.[Level] = 1
    AND    (@HotelID <= 0 OR X.[HotelID] = @HotelID)
),
Generated AS
(
    SELECT G.*
    FROM   [common].[RoomPaxesGenerated] AS G
    WHERE  (@HotelID <= 0 OR G.[HotelID] = @HotelID)
)
SELECT COALESCE(T.[RoomID], G.[RoomID]) AS [RoomID],
       COALESCE(T.[HotelID], G.[HotelID]) AS [HotelID],
       COALESCE(T.[Adult], G.[Adult]) AS [Adult],
       COALESCE(T.[Child], G.[Child]) AS [Child],
       CASE WHEN G.[RoomID] IS NULL THEN 'Transferred'
            WHEN T.[RoomID] IS NULL THEN 'Generated'
            ELSE 'Different'
       END AS [Side],
       T.[PaxOrder] AS [T_PaxOrder], G.[PaxOrder] AS [G_PaxOrder],
       CONCAT(T.[Child1From], '-', T.[Child1To], ' ', T.[Child2From], '-', T.[Child2To], ' ', T.[Child3From], '-',
              T.[Child3To], ' ', T.[Child4From], '-', T.[Child4To], ' ', T.[Child5From], '-', T.[Child5To])
           AS [T_Bands],
       CONCAT(G.[Child1From], '-', G.[Child1To], ' ', G.[Child2From], '-', G.[Child2To], ' ', G.[Child3From], '-',
              G.[Child3To], ' ', G.[Child4From], '-', G.[Child4To], ' ', G.[Child5From], '-', G.[Child5To])
           AS [G_Bands],
       CONCAT(T.[Child1Disc], '/', T.[Child2Disc], '/', T.[Child3Disc], '/', T.[Child4Disc], '/', T.[Child5Disc])
           AS [T_Discs],
       CONCAT(G.[Child1Disc], '/', G.[Child2Disc], '/', G.[Child3Disc], '/', G.[Child4Disc], '/', G.[Child5Disc])
           AS [G_Discs],
       T.[AdultMultiply] AS [T_AdultMultiply], G.[AdultMultiply] AS [G_AdultMultiply],
       T.[ChildMultiply] AS [T_ChildMultiply], G.[ChildMultiply] AS [G_ChildMultiply],
       T.[Category] AS [T_Category], G.[Category] AS [G_Category],
       IIF(T.[RoomID] IS NOT NULL AND G.[RoomID] IS NOT NULL AND T.[PaxOrder] <> G.[PaxOrder], 1, 0) AS [OrderDiff]
INTO   #Compare
FROM   Transferred AS T
       FULL OUTER JOIN Generated AS G
                    ON G.[RoomID] = T.[RoomID]
                   AND G.[Adult] = T.[Adult]
                   AND G.[Child] = T.[Child]
                   AND G.[Child1From] = T.[Child1From] AND G.[Child1To] = T.[Child1To]
                   AND G.[Child2From] = T.[Child2From] AND G.[Child2To] = T.[Child2To]
                   AND G.[Child3From] = T.[Child3From] AND G.[Child3To] = T.[Child3To]
                   AND G.[Child4From] = T.[Child4From] AND G.[Child4To] = T.[Child4To]
                   AND G.[Child5From] = T.[Child5From] AND G.[Child5To] = T.[Child5To]
WHERE  G.[RoomID] IS NULL
OR     T.[RoomID] IS NULL
OR     ISNULL(T.[AdultMultiply], -1) <> G.[AdultMultiply]
OR     ISNULL(T.[ChildMultiply], -1) <> G.[ChildMultiply]
OR     T.[Child1Disc] <> G.[Child1Disc] OR T.[Child2Disc] <> G.[Child2Disc] OR T.[Child3Disc] <> G.[Child3Disc]
OR     T.[Child4Disc] <> G.[Child4Disc] OR T.[Child5Disc] <> G.[Child5Disc]
OR     T.[PaxOrder] <> G.[PaxOrder];

-- 1. Özet
SELECT (SELECT COUNT(*) FROM [common].[RoomPaxes] AS X
        WHERE X.[Active] = 1 AND X.[Level] = 1 AND (@HotelID <= 0 OR X.[HotelID] = @HotelID)) AS [TransferredRows],
       (SELECT COUNT(*) FROM [common].[RoomPaxesGenerated] AS G
        WHERE @HotelID <= 0 OR G.[HotelID] = @HotelID) AS [GeneratedRows],
       SUM(IIF(C.[Side] = 'Transferred', 1, 0)) AS [OnlyTransferred],
       SUM(IIF(C.[Side] = 'Generated', 1, 0)) AS [OnlyGenerated],
       SUM(IIF(C.[Side] = 'Different' AND C.[OrderDiff] = 0, 1, 0)) AS [ValueDiff],
       SUM(IIF(C.[Side] = 'Different' AND C.[OrderDiff] = 1, 1, 0)) AS [PaxOrderDiff],
       COUNT(DISTINCT C.[RoomID]) AS [RoomsWithDiff]
FROM   #Compare AS C;

-- 2. Odalara göre
SELECT TOP (200) C.[HotelID], C.[RoomID],
       SUM(IIF(C.[Side] = 'Transferred', 1, 0)) AS [OnlyTransferred],
       SUM(IIF(C.[Side] = 'Generated', 1, 0)) AS [OnlyGenerated],
       SUM(IIF(C.[Side] = 'Different', 1, 0)) AS [Different]
FROM   #Compare AS C
GROUP BY C.[HotelID], C.[RoomID]
ORDER BY COUNT(*) DESC, C.[RoomID];

-- 3. Satır farkları
SELECT TOP (2000) C.*
FROM   #Compare AS C
ORDER BY C.[HotelID], C.[RoomID], C.[Adult], C.[Child], C.[Side], ISNULL(C.[T_PaxOrder], C.[G_PaxOrder]);
GO

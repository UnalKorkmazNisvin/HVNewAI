/* ============================================================================
   HappyVerse - Otel listesi: "Total rooms" sütununun başlığı (23.12.2026)
   Sütunun CaptionID değeri 0 olduğu için başlık her dilde İngilizce kalıyordu; 12698 (Total Rooms / Toplam Oda)
   kaydına bağlanır. Tanım masaüstü ve web için ortaktır; istemciler yeniden oturum açınca okur.
   Önce 088 çalışmış olmalıdır. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

UPDATE C
SET    C.[CaptionID]       = 12698,
       C.[UpdatedTerminal] = 'HVSERVER',
       C.[UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[ScreenColumns] AS C
       INNER JOIN [system].[ScreenDefs] AS D
               ON D.[ScreenDefID] = C.[ScreenDefID]
WHERE  D.[Entity] = 'hotels'
AND    D.[TypeValue] = 0
AND    D.[Active] = 1
AND    C.[FieldName] = 'TotalRooms'
AND    C.[Active] = 1
AND    C.[CaptionID] = 0;

PRINT CONCAT(N'089: hotels TotalRooms başlığı, güncellenen satır: ', @@ROWCOUNT);
GO

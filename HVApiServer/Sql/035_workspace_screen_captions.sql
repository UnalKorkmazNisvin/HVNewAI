/* ============================================================================
   HappyVerse - Workspace: sohbet ve bildirim ekranlarının koddaki metinleri (caption kayıtları)
   Bu metinler önceden exe içindeki tr.json sözlüğündeydi (TLocalizer.Text). Artık caption kaydıdır:
   login'de caption setiyle gelir, kodda TLocalizer.Caption(CaptionID, 'English') ile okunur; brcc32 gerekmez.
   Kayıtlar [Group] 1003, [Lines] 1003, [Order] 1340..1351 (kullanıcı kararı 05.12.2026).
   %s ve %d yer tutucuları her dilde korunmalıdır (metin Format ile yazılır).
   Tekrar çalıştırılabilir: aynı [Group] + [Lines] + [Order] değerinde kayıt varsa eklemez.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1
           FROM   [system].[Captions] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CaptionID]')
           WHERE  C.[CaptionID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CaptionID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Captions were NOT added: the next [system].[CaptionID] values are already in use.';
ELSE
BEGIN
    INSERT INTO [system].[Captions]
        ([CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level], [IconID])
    SELECT 1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                -- Bildirimler (TfrmNotifications)
                (1340, N'Mark all as read',                     N'Tümünü okundu yap'),
                (1341, N'Unread only',                          N'Yalnızca okunmamışlar'),
                (1342, N'No notifications.',                    N'Bildirim yok.'),
                (1343, N'%d unread',                            N'%d okunmamış'),
                (1344, N'Reminder, starts %s',                  N'Hatırlatma, başlangıç: %s'),
                (1345, N'Assigned to you by %s',                N'%s size atadı'),
                (1346, N'Completed by %s',                      N'%s tamamladı'),
                (1347, N'This record is no longer available.',  N'Bu kayıt artık görüntülenemiyor.'),
                -- Sohbet (TfrmChat)
                (1348, N'Load earlier messages',                N'Önceki mesajları getir'),
                (1349, N'Loading...',                           N'Yükleniyor...'),
                (1350, N'Select a conversation or start a new one.',
                       N'Bir konuşma seçin ya da yeni bir konuşma başlatın.'),
                (1351, N'No messages yet.',                     N'Henüz mesaj yok.')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                       WHERE  C.[Group] = 1003
                       AND    C.[Lines] = 1003
                       AND    C.[Order] = V.[Order]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] BETWEEN 1340 AND 1351
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

-- Denetim: eklenen kayıtlar.
SELECT C.[CaptionID], C.[CaptionCode], C.[Order], T.TextEN, T.TextTR
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS T
WHERE  C.[Group] = 1003
AND    C.[Lines] = 1003
AND    C.[Order] BETWEEN 1340 AND 1351
ORDER BY C.[Order];
GO

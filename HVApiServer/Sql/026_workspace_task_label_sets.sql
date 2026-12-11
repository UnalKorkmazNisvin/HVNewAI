/* ============================================================================
   HappyVerse - Workspace: iş durumu ve önceliği seçim listeleri (TaskStatus, TaskPriority)
   Durum ve öncelik programın mantığına bağlıdır (tamamlanma, gecikme, pano sütunları); bu yüzden kullanıcı tanımı
   (Commons) değil, sabit seçim listesidir (karar: 03.12.2026). [workspace].[Tasks].[ProgressID] / [PriorityID]
   seçilen öğenin CaptionID değerini tutar; yordamlar öğeyi set içindeki sırasından ([Order]) tanır:
     TaskStatus   ([Group] 1000, [Lines] 1061): 1 Open, 2 In Progress, 3 Waiting, 4 Completed, 5 Cancelled
     TaskPriority ([Group] 1000, [Lines] 1062): 1 Low, 2 Normal, 3 High, 4 Urgent
   Kayıtlar 008 / 009 script'lerindeki kalıptadır: set tanımı [Lines] 1003, [Order] = set numarası (237, 238),
   [LabelSets] = 'LabelSets'; ana grup [Order] 0; öğelerde [LabelSets] = set adı. [CaptionCode] = 'CAP' + numara.
   Tekrar çalıştırılabilir: aynı [Group] + [Lines] + [Order] değerinde kayıt varsa eklemez.

   Sonda: [workspace].[Tasks] tablosu BOŞSA silinir (kolonları [Priority] / [Progress] tinyint kodlarından
   [PriorityID] / [ProgressID] caption numaralarına çevrildi). Ardından 021_workspace_tables.sql yeniden
   çalıştırılmalıdır; tabloyu yeni kolonlarla o kurar. Tabloda satır varsa hiçbir şey silinmez.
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
    PRINT N'Task label sets were NOT added: the next [system].[CaptionID] values are already in use.';
ELSE
BEGIN
    -- [ReferenceID]: 21861 ana grup, 21862 öğe (var olan seçim listesi kayıtlarındaki değerler).
    INSERT INTO [system].[Captions]
        ([CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level], [IconID],
         [LabelSets])
    SELECT 1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1000, V.[Lines], V.[Order], V.[ReferenceID], V.[Category], V.[Level], V.[IconID], V.[LabelSets]
    FROM  (VALUES
                -- set tanımları
                (1003, 237, N'TaskStatus',    N'TaskStatus',     21862, 2, 1, 1361, 'LabelSets'),
                (1003, 238, N'TaskPriority',  N'TaskPriority',   21862, 2, 1, 1361, 'LabelSets'),
                -- TaskStatus: ana grup ve öğeler
                (1061,   0, N'Task Status',   N'İş Durumları',   21861, 1, 0,    0, NULL),
                (1061,   1, N'Open',          N'Açık',           21862, 2, 1,    0, 'TaskStatus'),
                (1061,   2, N'In Progress',   N'Sürüyor',        21862, 2, 1,    0, 'TaskStatus'),
                (1061,   3, N'Waiting',       N'Bekliyor',       21862, 2, 1,    0, 'TaskStatus'),
                (1061,   4, N'Completed',     N'Tamamlandı',     21862, 2, 1,    0, 'TaskStatus'),
                (1061,   5, N'Cancelled',     N'İptal',          21862, 2, 1,    0, 'TaskStatus'),
                -- TaskPriority: ana grup ve öğeler
                (1062,   0, N'Task Priority', N'İş Öncelikleri', 21861, 1, 0,    0, NULL),
                (1062,   1, N'Low',           N'Düşük',          21862, 2, 1,    0, 'TaskPriority'),
                (1062,   2, N'Normal',        N'Normal',         21862, 2, 1,    0, 'TaskPriority'),
                (1062,   3, N'High',          N'Yüksek',         21862, 2, 1,    0, 'TaskPriority'),
                (1062,   4, N'Urgent',        N'Acil',           21862, 2, 1,    0, 'TaskPriority')
          ) AS V ([Lines], [Order], [NameEN], [NameTR], [ReferenceID], [Category], [Level], [IconID], [LabelSets])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                       WHERE  C.[Group] = 1000
                       AND    C.[Lines] = V.[Lines]
                       AND    C.[Order] = V.[Order]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1000
    AND    ISNULL([CaptionCode], N'') = N''
    AND    ([Lines] IN (1061, 1062) OR ([Lines] = 1003 AND [Order] IN (237, 238)));
END;
GO

-- Denetim: iki setin kayıtları.
SELECT C.[CaptionID], C.[CaptionCode], C.[Lines], C.[Order], C.[LabelSets], T.TextEN, T.TextTR
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS T
WHERE  C.[Group] = 1000
AND    ([Lines] IN (1061, 1062) OR ([Lines] = 1003 AND [Order] IN (237, 238)))
ORDER BY C.[Lines], C.[Order];
GO

/* Boş [workspace].[Tasks] tablosu silinir; 021_workspace_tables.sql yeni kolonlarla yeniden kurar.
   Tabloda ya da geçmişinde satır varsa dokunulmaz. Tablo zaten yeni kolonları taşıyorsa da dokunulmaz. */
IF OBJECT_ID(N'[workspace].[Tasks]', N'U') IS NOT NULL
AND COL_LENGTH(N'[workspace].[Tasks]', N'ProgressID') IS NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [workspace].[Tasks])
    OR EXISTS (SELECT 1 FROM [workspace].[TasksHistory])
        PRINT N'[workspace].[Tasks] was NOT dropped: the table is not empty.';
    ELSE
    BEGIN
        ALTER TABLE [workspace].[Tasks] SET (SYSTEM_VERSIONING = OFF);
        DROP TABLE [workspace].[Tasks];
        DROP TABLE [workspace].[TasksHistory];
        PRINT N'[workspace].[Tasks] was dropped. Run 021_workspace_tables.sql to create it again.';
    END;
END;
GO

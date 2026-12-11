/* ============================================================================
   HappyVerse - Workspace tanımları: [system].[Commons] CommonType 1141 (Contact Categories),
   1143 (Task Categories), 1144 (Event Types)
   Kullanıcının rehbere eklediği kayıtların kategorisi (polis, hastane, belediye, kişisel ...);
   [workspace].[Contacts].[CategoryID] bu türdeki bir [CommonID] değeridir.
   Tekrar çalıştırılabilir: yalnızca eksik satırları ekler.

   Tanım ekranı ortak tanımlar ekranıdır (Commons, tür 1141); ayrı yordam gerekmez
   ([system].[GetCommonList] / [GetCommonItem] / [CrudCommons]).
   - Form   : 10491 (Workspace > Definitions > Contact Categories). Yetki ('Commons', 1141) satırındaki bu
              numaradan gelir; istemcide HVDesktop\Source\Core\uFormPages.pas içindeki C_PAGES satırı.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Commons', 1141, 10491, 26, N'Contact Categories', NULL, N'Others'),
            ('Commons', 1143, 10487, 27, N'Task Categories', NULL, N'Others'),
            ('Commons', 1144, 10492, 28, N'Event Types', NULL, N'Others')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[EntityForms] AS F WHERE F.[Entity] = V.[Entity] AND F.[Type] = V.[Type]);
GO

/* Başlangıç kategorileri. Numara [system].[CommonID] sequence'inden (kolon varsayılanı) alınır.
   Sequence'in vereceği sıradaki 100 numaradan biri tabloda varsa ekleme anahtar çakışması verirdi; o durumda
   satırlar eklenmez ve uyarı yazılır. (Tabloda sequence'ten büyük, dağınık eski numaralar vardır; yalnızca
   yakın aralık denetlenir.) */
IF EXISTS (SELECT 1
           FROM   [system].[Commons] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CommonID]')
           WHERE  C.[CommonID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CommonID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Contact categories were NOT added: the next [system].[CommonID] values are already in use.';
ELSE
    INSERT INTO [system].[Commons] ([CommonType], [CommonCode], [CommonName], [Order], [CreatedBy], [CreatedTerminal])
    SELECT 1141, V.[Code],
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           V.[Order], 0, 'HVSERVER'
    FROM  (VALUES
                (N'101', N'Police',       N'Polis',    1),
                (N'103', N'Hospital',     N'Hastane',  2),
                (N'105', N'Municipality', N'Belediye', 3),
                (N'107', N'Personal',     N'Kişisel',  4)
          ) AS V ([Code], [NameEN], [NameTR], [Order])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Commons] AS C
                       WHERE  C.[CommonType] = 1141
                       AND    C.[CommonCode] = V.[Code]
                       AND    C.[Active] = 1);
GO

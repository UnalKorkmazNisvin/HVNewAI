/* ============================================================================
   HappyVerse - Artık [system].[ScreenPages] tablosunun kaldırılması (29.12.2026)
   Form -> ekran eşlemesi 075'te form kaydına (Details.screen) taşındı ve tablo kaldırıldı. 23.12.2026'da script'ler
   baştan çalıştırılırken 072 tabloyu ilk içeriğiyle yeniden kurdu ve sonraki adımında durdu; tablo artık kaldı.
   Kaldırılanlar: [system].[ScreenPages], [system].[ScreenPagesHistory].
   Kaldırmadan önce denetlenir; biri tutmazsa script durur ve hiçbir şey değişmez:
     - satırların hepsi 072'nin yazdığı hâldedir (kullanıcı eklememiş, değiştirmemiş; geçmiş tablosu boş),
     - tabloyu kullanan yordam, fonksiyon, görünüm ya da yabancı anahtar yoktur.
   Yeni kurulumda tabloyu 075 kaldırdığı için bu script bir şey yapmaz. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[system].[ScreenPages]', N'U') IS NULL
    PRINT N'138: [system].[ScreenPages] yok; yapılacak iş yok.';
ELSE
BEGIN
    BEGIN TRANSACTION;

    IF EXISTS (SELECT 1
               FROM   [system].[ScreenPages] AS P WITH (TABLOCKX, HOLDLOCK)
               WHERE  P.[Active] <> 1
               OR     P.[CreatedTerminal] <> 'HVSERVER'
               OR     P.[UpdatedTerminal] <> ''
               OR     ISNULL(P.[CreatedBy], 0) <> 0
               OR     ISNULL(P.[UpdatedBy], 0) <> 0)
    OR EXISTS (SELECT 1 FROM [system].[ScreenPagesHistory])
        THROW 50000, N'138: [system].[ScreenPages] has rows that were changed after script 072; it was kept.', 1;

    IF EXISTS (SELECT 1
               FROM   sys.sql_expression_dependencies AS D
               WHERE  D.[referenced_id] IN (OBJECT_ID(N'[system].[ScreenPages]'),
                                            OBJECT_ID(N'[system].[ScreenPagesHistory]'))
               AND    D.[referencing_id] <> D.[referenced_id]
               AND    OBJECTPROPERTY(D.[referencing_id], 'IsConstraint') = 0)
    OR EXISTS (SELECT 1 FROM sys.foreign_keys AS F
               WHERE  F.[referenced_object_id] = OBJECT_ID(N'[system].[ScreenPages]'))
        THROW 50000, N'138: [system].[ScreenPages] is still used by another object; it was kept.', 1;

    ALTER TABLE [system].[ScreenPages] SET (SYSTEM_VERSIONING = OFF);
    DROP TABLE [system].[ScreenPages];
    DROP TABLE [system].[ScreenPagesHistory];

    COMMIT TRANSACTION;
    PRINT N'138: [system].[ScreenPages] ve [system].[ScreenPagesHistory] kaldırıldı.';
END;
GO

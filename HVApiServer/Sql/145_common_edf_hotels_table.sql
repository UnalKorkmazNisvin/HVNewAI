/* ============================================================================
   HappyVerse - [common].[EDFHotels] tablosu: EDF'ye aktarılan oteller (29.12.2026)
   Tablo canlıda 29.12.2026'da bu script'ten önce oluşturuldu, depoda tanımı yoktu; bu script canlıdaki yapıyı depoya
   alır. Tablo varsa hiçbir şey değişmez, yoksa boş olarak kurulur (canlıdaki kayıtlar script'te yoktur).
   Yazan yordam: [common].[SaveEDFHotels] (142); okuyan yordam: [common].[GetEDFHotels] (144).
   Canlıdan farkı: dosya grubu verilmez (canlıda HAPPYCORES_USERDATA), DEFAULT kısıtlarının adlarını sunucu verir.
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF SCHEMA_ID(N'common') IS NULL
    EXECUTE (N'CREATE SCHEMA [common];');
GO

IF OBJECT_ID(N'[common].[EDFHotels]', N'U') IS NOT NULL
    PRINT N'145: [common].[EDFHotels] zaten var; değişiklik yapılmadı.';
ELSE
BEGIN
    CREATE TABLE [common].[EDFHotels]
    (
        [RecordID]      int          NOT NULL IDENTITY (1, 1),
        [HotelID]       int          NOT NULL DEFAULT ((0)),
        [HotelCode]     varchar(40)  NULL     DEFAULT (''),
        [GiataCode]     varchar(40)  NULL     DEFAULT (''),
        [HotelName]     varchar(400) NULL,                      -- İngilizce ad (düz metin)
        [TruvaID]       int          NOT NULL DEFAULT ((0)),    -- SaveEDFHotels aynı numarayı ikinci kez eklemez
        [Category]      tinyint      NOT NULL,
        [Level]         tinyint      NOT NULL,
        [Status]        tinyint      NOT NULL,
        [IsActive]      tinyint      NOT NULL DEFAULT ((1)),
        [UserID]        int          NOT NULL DEFAULT ((10001)),
        [UserTerminal]  varchar(60)  NOT NULL DEFAULT ('MTCORESERVER'),
        [UserDate]      datetime     NOT NULL DEFAULT (GETDATE()),   -- yerel saat
        [ValidFrom]     datetime2(7) GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]       datetime2(7) GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_common_EDFHotels] PRIMARY KEY CLUSTERED ([RecordID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [common].[EDFHotelsHistory]));

    PRINT N'145: [common].[EDFHotels] oluşturuldu.';
END;
GO

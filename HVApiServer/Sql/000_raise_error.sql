/* HappyVerse API Server - iş hatalarının istemciye iletilmesi
   Hedef: HAPPYCORES (SQL Server 2022). Diğer script'lerden önce çalıştırılır. Tekrar çalıştırılabilir.

   Kural: saklı yordam, istemcinin görmesi gereken her hatayı [system].[RaiseError] ile bildirir.
     Hata numarası = 50000 + HTTP durumu   (50400 geçersiz istek, 50404 kayıt yok, 50409 çakışma, 50422 kural ihlali)
     Mesaj         = '<CaptionID>|<İngilizce metin>'
   CaptionID, [system].[Captions] tablosunda CaptionType = 1005 olan mesaj kaydıdır; istemci mesajı
   kullanıcının dilinde gösterir. Karşılığı yoksa 0 verilir ve İngilizce metin gösterilir.
   API 50400-50499 aralığını HTTP yanıtına çevirir (uApiErrorMapper.pas). Bu aralığın dışındaki her
   veritabanı hatası loglanır ve istemciye ayrıntısız HTTP 500 olarak gider.

   Kullanım:
     IF @IsStopSale = 1
         EXECUTE [system].[RaiseError] 409, 10512, N'The room type is on stop sale for the selected dates.';

   Yordam her zaman hata fırlatır; çağıranın TRY bloğundaysa akış o bloğun CATCH kısmına geçer.
   CATCH bloğunda ROLLBACK sonrası THROW ile hata aynen yukarı iletilir. */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER PROCEDURE [system].[RaiseError]
(
    @HttpStatus int,
    @CaptionID  int,
    @Message    nvarchar(1000)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Number int;
    DECLARE @Text   nvarchar(2000);

    -- Aralık dışındaki değer programlama hatasıdır; yine de istemciye anlamlı bir durum gitsin.
    IF @HttpStatus IS NULL OR @HttpStatus NOT BETWEEN 400 AND 499
        SET @HttpStatus = 400;

    SET @Number = 50000 + @HttpStatus;
    SET @Text   = CONCAT(ISNULL(@CaptionID, 0), N'|', ISNULL(@Message, N''));

    THROW @Number, @Text, 1;
END
GO
/* Servis hesabı bu yordamı doğrudan çağırmaz; diğer yordamların içinden çağrıldığı için ayrı yetki gerekmez. */

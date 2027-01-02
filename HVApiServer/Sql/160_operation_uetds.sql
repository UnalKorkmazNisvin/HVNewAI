/* ============================================================================
   HappyVerse - UETDS bildiriminin verisi (Operasyon > Transfer Operasyon; 01.01.2027)
   Tekrar çalıştırılabilir. Önce 157 ve 159 çalışmış olmalıdır. Veri değiştirmez.

   Ne yapar : bildirimi gönderen mevcut program, plan bu sisteme geçince HAPPYBOOKS.operation.GetUetds yerine bunları
              çağırır. Kolon adları ve biçimleri eskisiyle aynıdır; program yalnızca çağrıyı değiştirir.
                EXECUTE [operation].[GetUetdsTask] @PlanCode, @TaskDate, @Direction;      -- eski 'GetData'
                EXECUTE [operation].[SetUetdsNo]   @TransferTaskID, @UetdsNo;             -- eski 'SetReferansNo'
              TransferTaskID, sonuçtaki firmaSeferNo'dur. Direction: 1 geliş, 2 dönüş.
   Yetki    : API'den açılmaz. Programın SQL kullanıcısına bu iki yordam için EXECUTE yetkisi verilir:
                GRANT EXECUTE ON [operation].[GetUetdsTask] TO [kullanıcı];
                GRANT EXECUTE ON [operation].[SetUetdsNo]   TO [kullanıcı];
   Şifre    : eski yordam UETDS kullanıcı adı ve şifresini de döndürürdü (GetServiceUserData). Burada yoktur; program
              kendi ayarında şifreli saklamalıdır.
   Kişisel veri: yolcunun adı ve uyruğu, sürücünün adı ve kimlik numarası (operasyon personeli kartındaki Token) döner.
              Yolcunun kimlik alanı eskisi gibi '11111111111' gönderilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Ad, UETDS'nin kabul ettiği büyük harfli ASCII'ye çevrilir. UTF-8'i bozuk kaydedilmiş harfler de düzeltilir. */
CREATE OR ALTER FUNCTION [operation].[UetdsText] (@Text nvarchar(200))
RETURNS TABLE
AS
RETURN
    SELECT LEFT(LTRIM(RTRIM(REPLACE(C.[Text], N'~', N''))), 50) AS [Text]
    FROM  (SELECT REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                  ISNULL(@Text, N'') COLLATE Latin1_General_BIN2,
                  N'Ã¼', N'U'), N'Ãœ', N'U'), N'Ã¶', N'O'), N'Ã–', N'O'), N'Ã§', N'C'), N'Ã‡', N'C'), N'Ã¤', N'A'),
                  N'Ã„', N'A'), N'ÃŸ', N'SS'), N'Ä±', N'I'), N'Ä°', N'I'), N'ÄŸ', N'G') AS [Text]) AS A
           CROSS APPLY (SELECT REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(A.[Text], N'Ã©', N'E'), N'Ã¡', N'A'),
                                       N'Ã³', N'O'), N'Ãº', N'U'), N'Ã' + NCHAR(173), N'I'), N'ÄŒ', N'C')
                                   AS [Text]) AS A2
           CROSS APPLY (SELECT UPPER(REPLACE(REPLACE(REPLACE(A2.[Text], N'i', N'I'), N'ı', N'I'), N'ß',
                                                     N'SS')) COLLATE Latin1_General_BIN2
                                   AS [Text]) AS B
           CROSS APPLY (SELECT TRANSLATE(B.[Text], N'ÇČĆĞİIÍÌÎÏÖÓÒÔÕØŞŠŚÜÚÙÛŽŹŻÁÀÂÃÄÅĄÉÈÊËĘÑŃÝŁ-,;?"''\&<>',
                                                   N'CCCGIIIIIIOOOOOOSSSUUUUZZZAAAAAAAEEEEENNYL ~~~~~~~~~')
                                  AS [Text]) AS C;
GO

/* Görevin bildirimi: tek satır; yolcuEkle ve PersonelEkle JSON metnidir. */
CREATE OR ALTER PROCEDURE [operation].[GetUetdsTask]
(
    @PlanCode  varchar(6),
    @TaskDate  date,
    @Direction tinyint
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @AirportCity     varchar(10) = '7';       -- havaalanı tarafı eskisi gibi sabittir: Antalya / Muratpaşa
    DECLARE @AirportDistrict varchar(10) = '2039';

    IF ISNULL(@Direction, 0) NOT IN (1, 2) OR @TaskDate IS NULL OR ISNULL(@PlanCode, '') = ''
        EXECUTE [system].[RaiseError] 400, 0, N'The plan code, the date and the direction (1 or 2) are required.';

    SELECT ISNULL(T.[UetdsNo], '') AS [UetdsNo], T.[Plate] AS [aracPlaka],
           CONCAT(N'TRANSFER (', T.[PlanCode], N'-', TN.TextEN, N')') AS [seferAciklama],
           T.[TransferTaskID] AS [firmaSeferNo], FORMAT(T.[StartAt], 'dd.MM.yyyy', 'en-US') AS [hareketTarihi],
           FORMAT(T.[StartAt], 'HH:mm', 'en-US') AS [hareketSaati],
           FORMAT(T.[EndAt], 'dd.MM.yyyy', 'en-US') AS [seferBitisTarihi],
           FORMAT(T.[EndAt], 'HH:mm', 'en-US') AS [seferBitisSaati],
           CONCAT(T.[PlanCode], '-', T.[TaskNo]) AS [grupAdi],
           CONCAT(N'TRANSFER (', T.[PlanCode], N'-', TN.TextEN, N')') AS [grupAciklama], 'TR' AS [baslangicUlke],
           IIF(@Direction = 2, H.[City], @AirportCity) AS [baslangicIl],
           IIF(@Direction = 2, H.[District], @AirportDistrict) AS [baslangicIlce], 'TR' AS [bitisUlke],
           IIF(@Direction = 2, @AirportCity, H.[City]) AS [bitisIl],
           IIF(@Direction = 2, @AirportDistrict, H.[District]) AS [bitisIlce], 200 AS [grupUcret],
           (SELECT '11111111111' AS [tcKimlikPasaportno], FN.[Text] AS [adi], LN.[Text] AS [soyadi],
                   COALESCE(NULLIF(N1.[GeographicCode], N''), NULLIF(N2.[GeographicCode], N''), N'DE') AS [uyrukUlke]
            FROM   [operation].[TransferRows]() AS R
                   INNER JOIN [booking].[BookingGuests] AS P
                           ON P.[BookingGuestID] = R.[BookingGuestID]
                   INNER JOIN [booking].[Bookings] AS B
                           ON B.[BookingID] = R.[BookingID]
                   -- Adı boş yolcunun soyadındaki son kelime addır.
                   CROSS APPLY (SELECT LTRIM(RTRIM(ISNULL(P.[FirstName], N''))) AS [First],
                                       LTRIM(RTRIM(ISNULL(P.[LastName], N''))) AS [Last]) AS A
                   CROSS APPLY (SELECT IIF(A.[First] = N'', CHARINDEX(N' ', REVERSE(A.[Last])), 0) AS [At]) AS S
                   CROSS APPLY [operation].[UetdsText](IIF(S.[At] > 0, RIGHT(A.[Last], S.[At] - 1), A.[First])) AS FN
                   CROSS APPLY [operation].[UetdsText](IIF(S.[At] > 0, LEFT(A.[Last], LEN(A.[Last]) - S.[At]),
                                                           A.[Last])) AS LN
                   LEFT JOIN [system].[Geographics] AS N1
                          ON  N1.[GeographicID] = P.[NationalityID]
                          AND N1.[GeographicType] = 1112
                   LEFT JOIN [system].[Geographics] AS N2
                          ON  N2.[GeographicID] = B.[MarketID]
                          AND N2.[GeographicType] = 1112
            WHERE  R.[TransferTaskID] = T.[TransferTaskID]
            AND    R.[FlightDate] = @TaskDate
            ORDER BY R.[BookingID], R.[BookingGuestID]
            FOR JSON PATH, ROOT('yolcuEkle')) AS [yolcuEkle],
           (SELECT 0 AS [turKodu], 'TR' AS [uyrukUlke],
                   COALESCE(NULLIF(CONVERT(varchar(40), D.[Token]), ''), '11111111111') AS [tcKimlikPasaportno],
                   IIF(S.[At] > 0, LEFT(D.[Name], LEN(D.[Name]) - S.[At]), D.[Name]) AS [adi],
                   IIF(S.[At] > 0, RIGHT(RTRIM(D.[Name]), S.[At] - 1), N'') AS [soyadi]
            FROM   [operation].[Persons] AS D
                   CROSS APPLY (SELECT CHARINDEX(N' ', REVERSE(RTRIM(D.[Name]))) AS [At]) AS S
            WHERE  D.[Status] = 1
            AND    D.[TypeID] = 10348
            AND    D.[PersonID] IN (ISNULL(T.[DriverID], V1.[ID]), V2.[ID])
            ORDER BY IIF(D.[PersonID] = V2.[ID], 1, 0), D.[PersonID]
            FOR JSON PATH, ROOT('personelEkle')) AS [PersonelEkle]
    FROM   [operation].[TransferTasks] AS T
           LEFT JOIN [system].[Captions] AS C
                  ON C.[CaptionID] = T.[TypeID]
           OUTER APPLY (SELECT COALESCE(NULLIF(N.TextUser, N''), N.TextEN, N'') AS TextEN
                        FROM   [system].[CaptionTexts](C.[CaptionName], 'TR') AS N) AS TN
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = T.[SubRegionID]
           CROSS APPLY (SELECT CONVERT(varchar(10), ISNULL(TRY_CONVERT(int, G.[IsoNumericCode]), 0)) AS [City],
                               CONVERT(varchar(10), ISNULL(TRY_CONVERT(int, G.[ReferenceCode]), 0)) AS [District]) AS H
           LEFT JOIN [operation].[Vehicles] AS V
                  ON V.[VehiclesID] = T.[VehicleID]
           OUTER APPLY (SELECT MAX(IIF(J.[No] = 1, J.[ID], NULL)) AS [ID1], MAX(IIF(J.[No] = 2, J.[ID], NULL)) AS [ID2]
                        FROM   OPENJSON(IIF(ISJSON(V.[Details]) = 1, V.[Details], N'{}'), '$.Drivers')
                               WITH ([No] int, [ID] int) AS J) AS VD
           CROSS APPLY (SELECT VD.[ID1] AS [ID]) AS V1
           CROSS APPLY (SELECT VD.[ID2] AS [ID]) AS V2
    WHERE  T.[TaskDate] = @TaskDate
    AND    T.[TypeID] = 15800 + @Direction
    AND    T.[PlanCode] = @PlanCode
    AND    T.[Active] = 1;
END
GO

/* Bildirimin döndürdüğü numarayı göreve yazar; yeniden bildirimde eskisinin yerine geçer. */
CREATE OR ALTER PROCEDURE [operation].[SetUetdsNo]
(
    @TransferTaskID int,
    @UetdsNo        varchar(20)
)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'TransferEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Transfers are still planned in the old system.';

    UPDATE [operation].[TransferTasks]
    SET    [UetdsNo] = NULLIF(LTRIM(RTRIM(@UetdsNo)), ''), [UpdatedBy] = 0, [UpdatedTerminal] = 'UETDS',
           [UpdatedAt] = SYSUTCDATETIME()
    WHERE  [TransferTaskID] = @TransferTaskID
    AND    [Active] = 1;

    IF @@ROWCOUNT = 0
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
END
GO

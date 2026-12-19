/* ============================================================================
   HappyVerse - [operation].[Regions]: bölge kombinasyonları (bölgeden bölgeye transfer süresi; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-052 script'leri çalışmış olmalıdır.

   Yordamlar: GetRegionsList, GetRegionsItem, CrudRegions (eski [operation].[GetRegions] tssystem tablolarını okuduğu
              için çalışmaz; CrudRegions bu dosyada yeni imzayla yeniden tanımlanır. Eski SetRegions silinmez).
   Ekran   : 12248 Region Combinations (Region Settings grubunun altında; tek ekran, tür yok). Yetki
             [system].[EntityFormID]('Regions', 0) = 12248; fonksiyon bu dosyada 052'nin listesi + Regions
             satırıyla yeniden tanımlanır. Liste ve tek kayıt Read (10444).
   Veri    : aktarılan 211 kayıt (06.12.2026): 4 şehir (Geographics 1113, Level 1: İzmir, Aydın, Antalya, Muğla),
             bölgeler Geographics 1114. Şehir başına bölge x bölge tablosu (İzmir'de 36'dan 35). Type hep 101.
             Time 'SS:DD' ve Minutes birbirinin aynısıdır.
   Sayılar : [operation].[GetEntityTypeCounts] 'Regions' dalı (Type 0).
   SubRegions ve AirportRegions bu dosyada yok (SubRegions verisi henüz aktarılmadı).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052) ve Regions (053) satırları
   (06.12.2026). En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons için ekran (View) başına (019), Operations
   için sözlük türü (Types; 051), Vehicles ve Regions için tek satır (Type 0; 052, 053). Yetki istenmez (kart
   yetkisiz kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts]
   operation tablolarını buraya devreder. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

PRINT N'[operation].[GetRegionsList]: see 062';
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetRegionsItem]
(
    @UserId    int,
    @RegionsID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Regions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT R.[RegionsID], R.[Type], R.[CityID], R.[RegionID], R.[RegionToID], R.[Order], R.[ReturnOrder],
           R.[Kilometer], R.[ReturnKilometer], R.[Time], R.[ReturnTime], R.[Minutes], R.[ReturnMinutes],
           R.[Multiply], R.[Amount], R.[Codes], R.[Option], R.[Notes], R.[Details], R.[Category], R.[Level],
           R.[Status],
           R.[CreatedBy], R.[CreatedTerminal], R.[CreatedAt], R.[UpdatedBy], R.[UpdatedTerminal], R.[UpdatedAt]
    FROM   [operation].[Regions] AS R
    WHERE  R.[RegionsID] = @RegionsID
    AND    R.[Active] = 1;
END
GO

PRINT N'[operation].[CrudRegions]: see 062';
GO

/* Kontrol: yetki eşlemesi (beklenen 12248) ve şehir başına kombinasyon sayısı. */
SELECT [system].[EntityFormID]('Regions', 0) AS [FormID], R.[CityID], COUNT(*) AS [Combinations]
FROM   [operation].[Regions] AS R
WHERE  R.[Active] = 1
GROUP BY R.[CityID]
ORDER BY R.[CityID];
GO

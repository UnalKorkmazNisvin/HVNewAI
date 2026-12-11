/* ============================================================================
   HappyVerse - Yapay zekâ asistanının veri araçları (salt okunur)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-049 script'leri çalışmış olmalıdır.

   Asistan (HVApiServer, POST ai/ask) veri sorularını serbest SQL ile değil yalnızca bu yordamlarla cevaplar.
   Her yordam:
     - oturumdaki kullanıcıyla (@UserId, token'dan) çağrılır ve ilgili formun Read (10444) yetkisini ister:
       kullanıcının ekranda göremediği kaydı asistan da göstermez (yetki yoksa 50403);
     - yalnızca okur, en çok 50 satır döndürür; ilk kolon süzgece uyan toplam kayıt sayısıdır (TotalCount);
     - metin süzgeçlerinde LIKE joker karakterlerini (%, _, [) düz metin sayar.
   Adlar kullanıcının dilinde, yoksa İngilizce döner.

   Yordamlar: [common].[AiSearchHotels], [common].[AiSearchOperators].
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Otel arama.
   @Name      otel adı ya da kodu içinde geçen metin (İngilizce, Türkçe ya da kullanıcının dilindeki ad).
   @Region    şehir, bölge ya da alt bölge adı (Geographics 1113 / 1114 / 1115); örn. 'Antalya', 'Belek', 'Side'.
              Şehir ya da bölge verilince altındaki bütün alt bölgelerin otelleri gelir.
   @Stars     1-5: '<n>*' ve '<n>*+' sınıfları (Commons 1171).
   @ClassCode Commons 1171 kodu (örn. '1HV', 'APT', 'BTQ'); @Stars ile birlikte verilirse ikisi de uymalıdır.
   @Category  1 otel, 2 otel grubu; NULL ya da 0 tümü.
   @Status    1 aktif (varsayılan), 0 pasif, -1 tümü.
   @Top       1-50 (varsayılan 25). */
CREATE OR ALTER PROCEDURE [common].[AiSearchHotels]
(
    @UserId    int,
    @Language  varchar(3),
    @Name      nvarchar(100) = NULL,
    @Region    nvarchar(100) = NULL,
    @Stars     tinyint       = NULL,
    @ClassCode varchar(10)   = NULL,
    @Category  tinyint       = NULL,
    @Status    smallint      = 1,
    @Top       int           = 25
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Hotels', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @Stars IS NOT NULL AND @Stars NOT BETWEEN 1 AND 5
        EXECUTE [system].[RaiseError] 400, 0, N'Stars must be between 1 and 5.';

    SET @Top = IIF(@Top BETWEEN 1 AND 50, @Top, 25);

    DECLARE @NameLike nvarchar(400) =
        N'%' + REPLACE(REPLACE(REPLACE(NULLIF(LTRIM(RTRIM(@Name)), N''), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';
    DECLARE @RegionLike nvarchar(400) =
        N'%' + REPLACE(REPLACE(REPLACE(NULLIF(LTRIM(RTRIM(@Region)), N''), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';
    DECLARE @ClassCodeClean varchar(10) = NULLIF(LTRIM(RTRIM(@ClassCode)), '');

    -- Alt bölgeler, bağlı oldukları bölge ve şehirle birlikte (küçük tablo: birkaç yüz satır).
    CREATE TABLE #Sub
    (
        SubRegionID int           NOT NULL PRIMARY KEY,
        SubRegion   nvarchar(200) NOT NULL,
        Region      nvarchar(200) NOT NULL,
        City        nvarchar(200) NOT NULL,
        IsMatch     bit           NOT NULL
    );

    INSERT INTO #Sub (SubRegionID, SubRegion, Region, City, IsMatch)
    SELECT S.[GeographicID],
           COALESCE(NULLIF(ST.TextUser, N''), ST.TextEN),
           ISNULL(COALESCE(NULLIF(RT.TextUser, N''), RT.TextEN), N''),
           ISNULL(COALESCE(NULLIF(CT.TextUser, N''), CT.TextEN), N''),
           CAST(IIF(@RegionLike IS NULL
                    OR ST.TextEN LIKE @RegionLike OR ST.TextTR LIKE @RegionLike OR ST.TextUser LIKE @RegionLike
                    OR RT.TextEN LIKE @RegionLike OR RT.TextTR LIKE @RegionLike OR RT.TextUser LIKE @RegionLike
                    OR CT.TextEN LIKE @RegionLike OR CT.TextTR LIKE @RegionLike OR CT.TextUser LIKE @RegionLike,
                    1, 0) AS bit)
    FROM   [system].[Geographics] AS S
    CROSS APPLY [system].[CaptionTexts](S.[GeographicName], @Language) AS ST
    LEFT JOIN [system].[Geographics] AS R
           ON R.[GeographicID] = S.[UpperID] AND R.[GeographicType] = 1114 AND R.[Active] = 1
    OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RT
    LEFT JOIN [system].[Geographics] AS C
           ON C.[GeographicID] = R.[UpperID] AND C.[GeographicType] = 1113 AND C.[Active] = 1
    OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
    WHERE  S.[GeographicType] = 1115
    AND    S.[Active] = 1;

    SELECT TOP (@Top)
           COUNT(*) OVER ()                                   AS TotalCount,
           H.[HotelID],
           H.[HotelCode],
           COALESCE(NULLIF(N.TextUser, N''), N.TextEN)        AS HotelName,
           H.[Category]                                       AS Kind,
           ISNULL(K.[CommonCode], '')                         AS ClassCode,
           ISNULL(COALESCE(NULLIF(KT.TextUser, N''), KT.TextEN), N'') AS ClassName,
           ISNULL(COALESCE(NULLIF(GT.TextUser, N''), GT.TextEN), N'') AS HotelCategory,
           ISNULL(S.SubRegion, N'')                           AS SubRegion,
           ISNULL(S.Region, N'')                              AS Region,
           ISNULL(S.City, N'')                                AS City,
           H.[TotalRooms],
           H.[Status]
    FROM   [common].[Hotels] AS H
    CROSS APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
    LEFT JOIN #Sub AS S
           ON S.SubRegionID = H.[SubRegionID]
    LEFT JOIN [system].[Commons] AS K
           ON K.[CommonID] = H.[ClassID] AND K.[CommonType] = 1171
    OUTER APPLY [system].[CaptionTexts](K.[CommonName], @Language) AS KT
    LEFT JOIN [system].[Commons] AS G
           ON G.[CommonID] = H.[CategoryID] AND G.[CommonType] = 1172
    OUTER APPLY [system].[CaptionTexts](G.[CommonName], @Language) AS GT
    WHERE  H.[Active] = 1
    AND    (ISNULL(@Status, -1) < 0 OR H.[Status] = @Status)
    AND    (ISNULL(@Category, 0) = 0 OR H.[Category] = @Category)
    AND    (@RegionLike IS NULL OR S.IsMatch = 1)
    AND    (@Stars IS NULL OR K.[CommonCode] IN (CONCAT(@Stars, '*'), CONCAT(@Stars, '*+')))
    AND    (@ClassCodeClean IS NULL OR K.[CommonCode] = @ClassCodeClean)
    AND    (@NameLike IS NULL
            OR N.TextEN LIKE @NameLike OR N.TextTR LIKE @NameLike OR N.TextUser LIKE @NameLike
            OR H.[HotelCode] LIKE @NameLike)
    ORDER BY HotelName, H.[HotelID]
    OPTION (RECOMPILE);
END
GO

/* Tur operatörü arama.
   @Name    operatör adı ya da kodu içinde geçen metin.
   @Country ülke adı (Geographics 1112) içinde geçen metin; örn. 'Germany', 'Almanya'.
   @Market  pazar adı (Geographics 1123) içinde geçen metin.
   @Status  1 aktif (varsayılan), 0 pasif, -1 tümü.
   @Top     1-50 (varsayılan 25). */
CREATE OR ALTER PROCEDURE [common].[AiSearchOperators]
(
    @UserId   int,
    @Language varchar(3),
    @Name     nvarchar(100) = NULL,
    @Country  nvarchar(100) = NULL,
    @Market   nvarchar(100) = NULL,
    @Status   smallint      = 1,
    @Top      int           = 25
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Operators', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SET @Top = IIF(@Top BETWEEN 1 AND 50, @Top, 25);

    DECLARE @NameLike nvarchar(400) =
        N'%' + REPLACE(REPLACE(REPLACE(NULLIF(LTRIM(RTRIM(@Name)), N''), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';
    DECLARE @CountryLike nvarchar(400) =
        N'%' + REPLACE(REPLACE(REPLACE(NULLIF(LTRIM(RTRIM(@Country)), N''), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';
    DECLARE @MarketLike nvarchar(400) =
        N'%' + REPLACE(REPLACE(REPLACE(NULLIF(LTRIM(RTRIM(@Market)), N''), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SELECT TOP (@Top)
           COUNT(*) OVER ()                                   AS TotalCount,
           O.[OperatorID],
           O.[OperatorCode],
           COALESCE(NULLIF(N.TextUser, N''), N.TextEN)        AS OperatorName,
           ISNULL(COALESCE(NULLIF(TT.TextUser, N''), TT.TextEN), N'') AS OperatorType,
           ISNULL(COALESCE(NULLIF(CT.TextUser, N''), CT.TextEN), N'') AS Country,
           ISNULL(COALESCE(NULLIF(MT.TextUser, N''), MT.TextEN), N'') AS Market,
           O.[Status]
    FROM   [common].[Operators] AS O
    CROSS APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
    LEFT JOIN [system].[Captions] AS T
           ON T.[CaptionID] = O.[CategoryID]
    OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS TT
    LEFT JOIN [system].[Geographics] AS C
           ON C.[GeographicID] = O.[CountryID] AND C.[GeographicType] = 1112
    OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
    LEFT JOIN [system].[Geographics] AS M
           ON M.[GeographicID] = O.[MarketID] AND M.[GeographicType] = 1123
    OUTER APPLY [system].[CaptionTexts](M.[GeographicName], @Language) AS MT
    WHERE  O.[Active] = 1
    AND    (ISNULL(@Status, -1) < 0 OR O.[Status] = @Status)
    AND    (@NameLike IS NULL
            OR N.TextEN LIKE @NameLike OR N.TextTR LIKE @NameLike OR N.TextUser LIKE @NameLike
            OR O.[OperatorCode] LIKE @NameLike)
    AND    (@CountryLike IS NULL
            OR CT.TextEN LIKE @CountryLike OR CT.TextTR LIKE @CountryLike OR CT.TextUser LIKE @CountryLike)
    AND    (@MarketLike IS NULL
            OR MT.TextEN LIKE @MarketLike OR MT.TextTR LIKE @MarketLike OR MT.TextUser LIKE @MarketLike)
    ORDER BY OperatorName, O.[OperatorID]
    OPTION (RECOMPILE);
END
GO

/* Servis hesabına verilecek yetki (hesap adını kendi ortamınıza göre değiştirin):
GRANT EXECUTE ON OBJECT::[common].[AiSearchHotels]    TO [hv_api];
GRANT EXECUTE ON OBJECT::[common].[AiSearchOperators] TO [hv_api];
*/

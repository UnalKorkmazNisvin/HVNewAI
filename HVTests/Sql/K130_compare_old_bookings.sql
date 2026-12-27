/* ============================================================================
   HappyVerse - Karşılaştırma K130: aktarılan rezervasyonların tutarı, yeni kayıt motorunun hesabıyla aynı mı?
   Önce 128 (@Apply = 1) ve 130 çalışmış olmalıdır. Hiçbir kalıcı tabloya yazmaz; tekrar çalıştırılabilir.
     sqlcmd -S NISWIN52\MSSQLSERVER01 -d HAPPYCORES -E -b -I -f 65001 -W -s "|" -i K130_compare_old_bookings.sql

   Ne yapar: girişi bugünden sonra olan kesin odalardan en son satılan @Count tanesini kendi satış günü, tarihi,
             pansiyonu ve misafir yaşlarıyla [contract].[FillStayOffers]'a (112; [SaveBooking]'in hesabı) yeniden
             sorar ve eskinin yazdığı alış ve satışla karşılaştırır. Kontrat, odanın kayıtlı kontratıdır.
   Dışında   : elle fiyatlı, otele ödemeli, kontratı bu sistemde olmayan odalar ile yaşı bilinmeyen çocuğu olan odalar.
   Sonuç     : 1) özet   2) satış gününe göre sayılar   3) farklı çıkan odalar (en çok 50; misafir bilgisi yoktur)
             Same            : alış ve satış aynı (fark 0,05'ten az)
             Selling, Buying : yalnızca o tutar farklı; Both: ikisi de farklı
             NoOffer         : kontrat o satış gününde artık bulunmuyor (satış tarihi, operatör ya da revizyon değişmiş)
             NoPrice         : kişi kombinasyonu, fiyat ya da pansiyon yok
   Dikkat    : eski tutar satış anındaki kontratla dondurulmuştur; kontratın fiyatı ya da aksiyonu sonradan değiştiyse
             fark hata değildir. Bu yüzden en yeni satışlar seçilir ve sayılar satış gününe göre ayrılır; asıl ölçü en
             yeni günlerdir. Aktarım kontratın eski değişiklik gününü taşımadığı için bu ayrım kendiliğinden yapılamaz.
             Balayı, şirket kartı ve expedient bilgisi aktarılmaz; bu aksiyonlardan yararlanan odalar da farklı çıkar.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Count int = 500;
DECLARE @No int = 1, @OperatorID int, @HotelID int, @RoomID int, @BoardID int, @ContractID int, @SoldDate date;
DECLARE @ArrivalDate date, @Nights smallint, @Adult smallint, @AdultAges varchar(100), @ChildAges varchar(100);

DROP TABLE IF EXISTS #StayOffers, #Cases;
CREATE TABLE #StayOffers
(
    [OfferID]          int            NOT NULL PRIMARY KEY,
    [ContractID]       int            NOT NULL,
    [RevisionID]       int            NOT NULL,
    [BuyingContractID] int            NULL,
    [BuyingRevisionID] int            NULL,
    [RoomID]           int            NOT NULL,
    [BoardID]          int            NOT NULL,
    [CurrencyID]       int            NOT NULL,
    [ContractPaxID]    int            NULL,
    [BuyingPaxID]      int            NULL,
    [Adult]            smallint       NOT NULL DEFAULT ((0)),
    [Child]            smallint       NOT NULL DEFAULT ((0)),
    [Infant]           smallint       NOT NULL DEFAULT ((0)),
    [SellingTotal]     numeric(15, 3) NULL,
    [BuyingTotal]      numeric(15, 3) NULL,
    [FreeRooms]        int            NOT NULL DEFAULT ((0)),
    [State]            tinyint        NOT NULL DEFAULT ((0)),
    [NextContractID]       int  NULL,
    [NextRevisionID]       int  NULL,
    [NextDate]             date NULL,
    [NextBoardID]          int  NULL,
    [NextPaxID]            int  NULL,
    [NextBuyingContractID] int  NULL,
    [NextBuyingRevisionID] int  NULL,
    [NextBuyingPaxID]      int  NULL
);

SELECT TOP (@Count) IDENTITY(int, 1, 1) AS [No], R.[BookingID], R.[BookingRoomID], B.[OperatorID], R.[HotelID],
       R.[RoomID], R.[BoardID], V.[ContractID], R.[SoldDate], R.[ArrivalDate], CONVERT(smallint,
           R.[Nights]) AS [Nights],
       P.[Adult], P.[AdultAges], P.[ChildAges], A.[OldSelling], A.[OldBuying],
       CONVERT(numeric(15, 2), NULL) AS [NewSelling], CONVERT(numeric(15, 2), NULL) AS [NewBuying],
       CONVERT(tinyint, NULL) AS [State], CONVERT(varchar(10), '') AS [Result]
INTO   #Cases
FROM   [booking].[BookingRooms] AS R
       INNER JOIN [booking].[Bookings] AS B
               ON  B.[BookingID] = R.[BookingID]
               AND B.[Active] = 1
               AND B.[OperatorID] IS NOT NULL
       INNER JOIN [contract].[ContractRevisions] AS V
               ON V.[RevisionID] = R.[RevisionID]
       CROSS APPLY (SELECT CONVERT(smallint, SUM(IIF(G.[GuestType] = 1, 1, 0))) AS [Adult], COUNT(*) AS [Guests],
                           SUM(IIF(G.[GuestType] > 1 AND Y.[Age] IS NULL, 1, 0)) AS [Unknown],
                           ISNULL(STRING_AGG(IIF(G.[GuestType] = 1, CONVERT(varchar(3), Y.[Age]), NULL), ','), '')
                               AS [AdultAges],
                           ISNULL(STRING_AGG(IIF(G.[GuestType] > 1, CONVERT(varchar(3), Y.[Age]), NULL), ','), '')
                               AS [ChildAges]
                    FROM   [booking].[BookingRoomGuests] AS L
                           INNER JOIN [booking].[BookingGuests] AS G
                                   ON  G.[BookingGuestID] = L.[BookingGuestID]
                                   AND G.[Active] = 1
                           CROSS APPLY [booking].[StayAge](G.[BirthDate], G.[Age], R.[ArrivalDate]) AS Y
                    WHERE  L.[BookingRoomID] = R.[BookingRoomID]) AS P
       CROSS APPLY (SELECT SUM(IIF(X.[TypeID] = 201, X.[Amount], 0)) AS [OldSelling],
                           SUM(IIF(X.[TypeID] = 101, X.[Amount], 0)) AS [OldBuying]
                    FROM   [booking].[BookingAmounts] AS X
                    WHERE  X.[BookingRoomID] = R.[BookingRoomID]
                    AND    X.[TypeID] IN (101, 201)
                    AND    X.[Active] = 1) AS A
WHERE  R.[Active] = 1
AND    R.[Status] = 1
AND    R.[ArrivalDate] > CONVERT(date, SYSDATETIME())
AND    R.[Nights] BETWEEN 1 AND 365
AND    R.[RoomID] IS NOT NULL
AND    R.[IsSpecialPrice] = 0
AND    R.[IsDirectPayment] = 0
AND    P.[Unknown] = 0
AND    P.[Guests] = R.[Adult] + R.[Child] + R.[Infant]
AND    A.[OldSelling] > 0
ORDER BY R.[SoldDate] DESC, R.[BookingRoomID] DESC;

SET @Count = (SELECT COUNT(*) FROM #Cases);

WHILE @No <= @Count   -- 112 bir konaklamayı fiyatlar
BEGIN
    SELECT @OperatorID = C.[OperatorID], @HotelID = C.[HotelID], @RoomID = C.[RoomID], @BoardID = C.[BoardID],
           @ContractID = C.[ContractID], @SoldDate = C.[SoldDate], @ArrivalDate = C.[ArrivalDate], @Nights = C.[Nights],
           @Adult = C.[Adult], @AdultAges = C.[AdultAges], @ChildAges = C.[ChildAges]
    FROM   #Cases AS C
    WHERE  C.[No] = @No;

    DELETE FROM #StayOffers;
    EXECUTE [contract].[FillStayOffers] @OperatorID = @OperatorID, @HotelID = @HotelID, @RoomID = @RoomID,
            @BoardID = @BoardID, @SoldDate = @SoldDate, @ArrivalDate = @ArrivalDate, @Nights = @Nights, @Adult = @Adult,
            @AdultAges = @AdultAges, @ChildAges = @ChildAges;

    -- Kontenjan durumu (3 - 8) burada önemli değildir; fiyat yine hesaplanır.
    UPDATE C
    SET    [NewSelling] = O.[SellingTotal], [NewBuying] = O.[BuyingTotal], [State] = O.[State]
    FROM   #Cases AS C
           CROSS APPLY (SELECT TOP (1) X.[SellingTotal], X.[BuyingTotal], X.[State]
                        FROM   #StayOffers AS X
                        WHERE  X.[ContractID] = C.[ContractID]
                        ORDER BY X.[OfferID]) AS O
    WHERE  C.[No] = @No;

    SET @No += 1;
END;

UPDATE C
SET    [Result] = CASE WHEN C.[State] IS NULL THEN 'NoOffer'
                       WHEN C.[State] IN (1, 2, 9) THEN 'NoPrice'
                       WHEN ABS(C.[NewSelling] - C.[OldSelling]) < 0.05 AND ABS(C.[NewBuying] - C.[OldBuying]) < 0.05
                           THEN 'Same'
                       WHEN ABS(C.[NewBuying] - C.[OldBuying]) < 0.05 THEN 'Selling'
                       WHEN ABS(C.[NewSelling] - C.[OldSelling]) < 0.05 THEN 'Buying'
                       ELSE 'Both' END
FROM   #Cases AS C;

SELECT C.[Result], COUNT(*) AS [Rooms], SUM(C.[OldSelling]) AS [OldSelling], SUM(C.[NewSelling]) AS [NewSelling],
       SUM(C.[OldBuying]) AS [OldBuying], SUM(C.[NewBuying]) AS [NewBuying]
FROM   #Cases AS C
GROUP BY C.[Result]
ORDER BY COUNT(*) DESC;

SELECT C.[SoldDate], COUNT(*) AS [Rooms], SUM(IIF(C.[Result] = 'Same', 1, 0)) AS [Same],
       SUM(IIF(C.[Result] = 'Selling', 1, 0)) AS [Selling], SUM(IIF(C.[Result] = 'Buying', 1, 0)) AS [Buying],
       SUM(IIF(C.[Result] = 'Both', 1, 0)) AS [Both], SUM(IIF(C.[Result] = 'NoOffer', 1, 0)) AS [NoOffer],
       SUM(IIF(C.[Result] = 'NoPrice', 1, 0)) AS [NoPrice]
FROM   #Cases AS C
GROUP BY C.[SoldDate]
ORDER BY C.[SoldDate] DESC;

SELECT TOP (50) C.[Result], C.[BookingID], C.[BookingRoomID], C.[ContractID], C.[OperatorID], C.[HotelID], C.[RoomID],
       C.[SoldDate], C.[ArrivalDate], C.[Nights], C.[State], C.[OldSelling], C.[NewSelling], C.[OldBuying],
       C.[NewBuying]
FROM   #Cases AS C
WHERE  C.[Result] <> 'Same'
ORDER BY C.[SoldDate] DESC, C.[BookingID];
GO

unit uContractFileLayout;

interface

// Otelden gelen kontrat dosyasının düzeni. Dosyanın düzeni değişirse yalnızca bu birim değişir; okuyucu
// (uContractFileReader) hücre adresi bilmez. Aynı şablonun dosyalarında satır ve kolonlar kayabildiği için bölümler
// sabit adresle değil başlık metniyle bulunur. Metinler küçük harfli, tek boşlukludur ve hücrenin başıyla
// karşılaştırılır. Kaynak: 2022 yazı için iki dosya (makrolu .xlsm, "front" sayfası).

const
  C_FILE_SHEET            = 'front';

  // Üst bilgi: değer, başlığın sağındaki ilk dolu hücredir
  C_FILE_HOTEL            = 'hotel :';
  C_FILE_HOTEL_CODE       = 'hotel code';
  C_FILE_GIATA_CODE       = 'giata-code';
  C_FILE_PARTIES          = 'contract parties';        // altındaki satırda acentenin adı
  C_FILE_DURATION         = 'duration of the contract';
  C_FILE_SEASON           = 'season';                  // C_FILE_DURATION'ın altında, aynı kolonda
  C_FILE_YEAR             = 'year';
  C_FILE_DATE_FROM        = 'from';
  C_FILE_CURRENCY         = 'all rates quoted';        // döviz metnin son sözcüğüdür
  C_FILE_PAYMENT_TEXT     = 'payments are in';         // hücrenin içinde aranır
  C_FILE_PRICE_TYPE       = 'all prices are';          // üç seçenek; işaretli olanın satırında X vardır
  C_FILE_MARK             = 'x';

  // Odalar: başlık satırı, her oda iki satır (değerler, altında açıklama)
  C_FILE_ROOM_CODE        = 'type of room';
  C_FILE_ALLOTMENT        = 'allotment';
  C_FILE_MIN_PAX          = 'min. occupancy';
  C_FILE_MAX_PAX          = 'max.occupancy';
  C_FILE_BOARD            = 'boarding';
  C_FILE_ROOMS_END        = 'total room';              // aynı satırda toplam kontenjan

  // Dönemler: "Season A" başlığı, altında From ve To, tarih satırları, release sayısı ve "Release days"
  C_FILE_PERIOD           = 'season ';
  C_FILE_DATE_TO          = 'to';
  C_FILE_RELEASE          = 'release';

  // Kişi ve çocuk satırları
  C_FILE_CHILD            = 'child';
  C_FILE_CHILD_ROWS       = 'child reductions';
  C_FILE_YEARS            = 'years';
  C_FILE_REDUCTION        = 'reduction';
  C_FILE_RATE             = 'rate';
  C_FILE_ALL_PERIODS      = 'at all periods';

  // Aksiyonlar ve kontratın sonu
  C_FILE_EARLY_BOOKING    = 'early - bird';
  C_FILE_LONG_STAY        = 'long stay';
  C_FILE_EXPEDIENT        = 'expedient';               // son aksiyon satırı; notlar altında başlar
  C_FILE_PLACE            = 'place';                   // imza yeri ve tarihi başlıkların üstündedir
  C_FILE_DATE             = 'date';
  C_FILE_SIGNATURE        = 'signature';
  /// Aktarılmayan satırlar; içlerinde tutar varsa önizlemede gösterilir.
  C_FILE_OTHERS: array[0..10] of string = ('christmas', 'new year', 'turbo', 'special offers', 'senior',
    'group booking', C_FILE_EXPEDIENT, 'discount', 'contribution for marketing', 'contribution for representative',
    'in,1adult');
  /// Notlar bu satırlardan birinde biter.
  C_FILE_NOTES_END: array[0..4] of string = ('no stop sale', 'discount', 'contribution', 'competitors', 'signature');

implementation

end.

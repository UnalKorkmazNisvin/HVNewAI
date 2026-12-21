unit uMobileIcons;

// Kayıt ikonları (IconID): masaüstünün ikon paketindeki (HVDesktop\Assets\HVIcons.hvpack) ikonların 96 px PNG
// karşılıkları uygulamayla dağıtılan tek bir dosyada (Assets\hv-mobile-icons.hvpng) durur. IconID ikonun paketteki
// sırasıdır (masaüstü TIconLibrary ile aynı); 0 "ikon yok" demektir. FMX kullanmaz; HVTests dener.
//
// Paket biçimi: başlık (Magic 'HVIP', sürüm 1, adet, piksel boyutu; 4'er bayt LE), sonra her ikon için
// ad uzunluğu (2 bayt), ad (UTF-8), PNG uzunluğu (4 bayt), PNG.

interface

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils;

type
  EMobileIconPack = class(Exception);

  TMobileIconPack = class
  strict private
    FData: TBytes;
    FIconSize: Integer;
    FNames: TArray<string>;
    FOffsets: TArray<Integer>;
    FSizes: TArray<Integer>;
  public
    /// Paketi çözümler; biçim tanınmazsa EMobileIconPack. Önceki içerik silinir.
    procedure LoadFromBytes(const AData: TBytes);
    /// Paketi dosyadan okur; dosya yoksa ya da bozuksa False döner,
    /// AError hata metnidir (loglamak çağıranın işi).
    function LoadFromFile(const AFileName: string; out AError: string): Boolean;
    procedure Clear;
    function Loaded: Boolean;
    function Count: Integer;
    /// AIconID pakette bir ikon mu (0 "ikon yok", geçerli değildir)?
    function IsValid(AIconID: Integer): Boolean;
    function NameOf(AIconID: Integer): string;
    /// Gösterilecek ad: alt çizgiler boşluk olur ("air_tube_carrier" -> "air tube carrier").
    function TitleOf(AIconID: Integer): string;
    /// İkonun PNG baytları; geçersiz numarada boş.
    function PngBytes(AIconID: Integer): TBytes;
    /// Adı metni içeren ya da numarası metne eşit olan ikonlar (masaüstü TfrmIconPicker.ApplyFilter);
    /// 0 listelenmez. AMax > 0 ise en çok AMax sonuç döner; ATotal bütün eşleşmelerin sayısıdır.
    function Filter(const ASearch: string; AMax: Integer; out ATotal: Integer): TArray<Integer>;
    property IconSize: Integer read FIconSize;
  end;

const
  C_NO_ICON = 0;

implementation

const
  C_PACK_MAGIC     = $50495648;  // 'HVIP'
  C_PACK_VERSION   = 1;
  C_HEADER_SIZE    = 16;

function ReadUInt32(const AData: TBytes; AOffset: Integer): Cardinal;
begin
  Result := Cardinal(AData[AOffset]) or (Cardinal(AData[AOffset + 1]) shl 8) or
    (Cardinal(AData[AOffset + 2]) shl 16) or (Cardinal(AData[AOffset + 3]) shl 24);
end;

function ReadUInt16(const AData: TBytes; AOffset: Integer): Word;
begin
  Result := Word(AData[AOffset]) or (Word(AData[AOffset + 1]) shl 8);
end;

{ TMobileIconPack }

procedure TMobileIconPack.Clear;
begin
  FData     := nil;
  FNames    := nil;
  FOffsets  := nil;
  FSizes    := nil;
  FIconSize := 0;
end;

procedure TMobileIconPack.LoadFromBytes(const AData: TBytes);
var
  LCount: Cardinal;
  LIndex: Integer;
  LNameSize: Integer;
  LOffset: Integer;
  LPngSize: Cardinal;
begin
  Clear;
  if (Length(AData) < C_HEADER_SIZE) or (ReadUInt32(AData, 0) <> C_PACK_MAGIC) or
    (ReadUInt32(AData, 4) <> C_PACK_VERSION) then
    raise EMobileIconPack.Create('Icon pack is not recognized or its version is not supported');
  LCount := ReadUInt32(AData, 8);
  if LCount > Cardinal(Length(AData)) then
    raise EMobileIconPack.Create('Icon pack is corrupt (count)');
  SetLength(FNames, LCount);
  SetLength(FOffsets, LCount);
  SetLength(FSizes, LCount);
  LOffset := C_HEADER_SIZE;
  for LIndex := 0 to Integer(LCount) - 1 do
  begin
    if LOffset + SizeOf(Word) > Length(AData) then
      raise EMobileIconPack.Create('Icon pack is corrupt (name length)');
    LNameSize := ReadUInt16(AData, LOffset);
    Inc(LOffset, SizeOf(Word));
    if LOffset + LNameSize + SizeOf(Cardinal) > Length(AData) then
      raise EMobileIconPack.Create('Icon pack is corrupt (name)');
    FNames[LIndex] := TEncoding.UTF8.GetString(AData, LOffset, LNameSize);
    Inc(LOffset, LNameSize);
    LPngSize := ReadUInt32(AData, LOffset);
    Inc(LOffset, SizeOf(Cardinal));
    if Int64(LOffset) + LPngSize > Length(AData) then
      raise EMobileIconPack.Create('Icon pack is corrupt (PNG)');
    FOffsets[LIndex] := LOffset;
    FSizes[LIndex]   := LPngSize;
    Inc(LOffset, LPngSize);
  end;
  FData     := AData;
  FIconSize := ReadUInt32(AData, 12);
end;

function TMobileIconPack.LoadFromFile(const AFileName: string; out AError: string): Boolean;
begin
  Result := False;
  AError := '';
  try
    LoadFromBytes(TFile.ReadAllBytes(AFileName));
    Result := True;
  except
    on E: Exception do
    begin
      Clear;
      AError := E.ClassName + ': ' + E.Message;
    end;
  end;
end;

function TMobileIconPack.Loaded: Boolean;
begin
  Result := FData <> nil;
end;

function TMobileIconPack.Count: Integer;
begin
  Result := Length(FNames);
end;

function TMobileIconPack.IsValid(AIconID: Integer): Boolean;
begin
  Result := (AIconID > C_NO_ICON) and (AIconID < Length(FNames));
end;

function TMobileIconPack.NameOf(AIconID: Integer): string;
begin
  Result := '';
  if IsValid(AIconID) then
    Result := FNames[AIconID];
end;

function TMobileIconPack.TitleOf(AIconID: Integer): string;
begin
  Result := NameOf(AIconID).Replace('_', ' ');
end;

function TMobileIconPack.PngBytes(AIconID: Integer): TBytes;
begin
  Result := nil;
  if IsValid(AIconID) and (FSizes[AIconID] > 0) then
    Result := Copy(FData, FOffsets[AIconID], FSizes[AIconID]);
end;

function TMobileIconPack.Filter(const ASearch: string; AMax: Integer; out ATotal: Integer): TArray<Integer>;
var
  LFilter: string;
  LIndex: Integer;
  LName: string;
begin
  Result  := nil;
  ATotal  := 0;
  LFilter := ASearch.Trim.ToLower;
  for LIndex := C_NO_ICON + 1 to High(FNames) do
  begin
    LName := FNames[LIndex].ToLower;
    if (LFilter = '') or LName.Contains(LFilter) or LName.Replace('_', ' ').Contains(LFilter) or
      (IntToStr(LIndex) = LFilter) then
    begin
      Inc(ATotal);
      if (AMax <= 0) or (Length(Result) < AMax) then
        Result := Result + [LIndex];
    end;
  end;
end;

end.

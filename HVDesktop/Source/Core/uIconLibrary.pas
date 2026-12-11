unit uIconLibrary;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.VirtualImageList,
  SVGIconImageCollection;

type
  EIconLibrary = class(Exception);

  /// Uygulamanın SVG ikon kütüphanesi. İkonlar exe içinde tek bir sıkıştırılmış kaynak (HV_ICONS)
  /// olarak durur; ilk kullanımda bellekte açılıp TSVGIconImageCollection'a yüklenir.
  /// İkonların sırası eski svc1101 koleksiyonuyla aynıdır; veritabanındaki IconID değerleri
  /// bu sıraya göre çalışmaya devam eder.
  /// Yalnızca ana thread'den kullanılır.
  TIconLibrary = class
  strict private
    class var FCollection: TSVGIconImageCollection;
    class var FNames: TArray<string>;
    class var FImageLists: TObjectDictionary<Integer, TVirtualImageList>;
    class var FLoadMs: Int64;
    class var FPackBytes: Integer;
    class var FRawBytes: Integer;
    class function ReadPack(out ACount: Integer): TBytes; static;
    class procedure Fill(const ARaw: TBytes; ACount: Integer); static;
  public
    class destructor Destroy;
    /// Paketi açar ve koleksiyonu doldurur. Tekrar çağrılırsa bir şey yapmaz.
    class procedure Load; static;
    class function IsLoaded: Boolean; static;
    class function Count: Integer; static;
    class function NameOf(AIndex: Integer): string; static;
    /// İkonun sıra numarası; bulunamazsa -1. Aynı adı taşıyan ikonlarda ilki döner.
    class function IndexOf(const AName: string): Integer; static;
    /// Kütüphanedeki tüm ikonları aynı sırayla içeren, ASize piksellik bir image list oluşturur
    /// (gerekirse kütüphaneyi yükler). Bileşenlerin Images özelliğine atanır; ImageIndex = IconID olur.
    /// Liste AOwner ile birlikte serbest bırakılır.
    class function CreateImageList(AOwner: TComponent; ASize: Integer): TVirtualImageList; static;
    /// Uygulama genelinde paylaşılan, ASize piksellik image list. İlk istekte oluşturulur ve
    /// kütüphaneyle birlikte serbest bırakılır; formlar bunu kullanmalı, kendi listesini oluşturmamalıdır.
    class function ImageList(ASize: Integer): TVirtualImageList; static;
    /// Image list'lere (TSVGIconVirtualImageList, TVirtualImageList) ImageCollection olarak atanır.
    class property Collection: TSVGIconImageCollection read FCollection;
    class property LoadMs: Int64 read FLoadMs;
    class property PackBytes: Integer read FPackBytes;
    class property RawBytes: Integer read FRawBytes;
  end;

implementation

uses
  Winapi.Windows,
  System.Diagnostics,
  System.ZLib,
  SVGIconItems;

const
  C_RESOURCE_NAME = 'HV_ICONS';
  C_PACK_MAGIC    = $43495648;  // 'HVIC'
  C_PACK_VERSION  = 1;
  C_MAX_RAW_BYTES = 64 * 1024 * 1024;

type
  TPackHeader = packed record
    Magic: Cardinal;
    Version: Cardinal;
    RawSize: Cardinal;
    Count: Cardinal;
  end;

class destructor TIconLibrary.Destroy;
begin
  // Listeler koleksiyona bağlı olduğu için önce onlar serbest bırakılır.
  FImageLists.Free;
  FCollection.Free;
end;

class function TIconLibrary.IsLoaded: Boolean;
begin
  Result := FCollection <> nil;
end;

class function TIconLibrary.Count: Integer;
begin
  Result := Length(FNames);
end;

class function TIconLibrary.NameOf(AIndex: Integer): string;
begin
  if (AIndex < 0) or (AIndex >= Length(FNames)) then
    Exit('');
  Result := FNames[AIndex];
end;

class function TIconLibrary.IndexOf(const AName: string): Integer;
var
  LIndex: Integer;
begin
  Result := -1;
  for LIndex := 0 to High(FNames) do
  begin
    if (Result < 0) and SameText(FNames[LIndex], AName) then
      Result := LIndex;
  end;
end;

class function TIconLibrary.ReadPack(out ACount: Integer): TBytes;
var
  LHeader: TPackHeader;
  LResource: TResourceStream;
  LZip: TZDecompressionStream;
begin
  LResource := TResourceStream.Create(HInstance, C_RESOURCE_NAME, RT_RCDATA);
  try
    FPackBytes := LResource.Size;
    LResource.ReadBuffer(LHeader, SizeOf(LHeader));
    if (LHeader.Magic <> C_PACK_MAGIC) or (LHeader.Version <> C_PACK_VERSION) or
      (LHeader.RawSize = 0) or (LHeader.RawSize > C_MAX_RAW_BYTES) then
      raise EIconLibrary.Create('Icon pack is not recognized or its version is not supported');
    ACount    := LHeader.Count;
    FRawBytes := LHeader.RawSize;
    SetLength(Result, LHeader.RawSize);
    LZip := TZDecompressionStream.Create(LResource);
    try
      LZip.ReadBuffer(Result[0], LHeader.RawSize);
    finally
      LZip.Free;
    end;
  finally
    LResource.Free;
  end;
end;

// Kayıt biçimi: ad uzunluğu (2 bayt), ad (UTF-8), SVG uzunluğu (4 bayt), SVG (UTF-8).
class procedure TIconLibrary.Fill(const ARaw: TBytes; ACount: Integer);
var
  LIndex: Integer;
  LItem: TSVGIconItem;
  LNameSize: Word;
  LOffset: Integer;
  LSvgSize: Cardinal;
begin
  SetLength(FNames, ACount);
  LOffset := 0;
  FCollection.SVGIconItems.BeginUpdate;
  try
    for LIndex := 0 to ACount - 1 do
    begin
      if LOffset + SizeOf(LNameSize) > Length(ARaw) then
        raise EIconLibrary.Create('Icon pack is corrupt (name length)');
      Move(ARaw[LOffset], LNameSize, SizeOf(LNameSize));
      Inc(LOffset, SizeOf(LNameSize));
      if LOffset + LNameSize + SizeOf(LSvgSize) > Length(ARaw) then
        raise EIconLibrary.Create('Icon pack is corrupt (name)');
      FNames[LIndex] := TEncoding.UTF8.GetString(ARaw, LOffset, LNameSize);
      Inc(LOffset, LNameSize);
      Move(ARaw[LOffset], LSvgSize, SizeOf(LSvgSize));
      Inc(LOffset, SizeOf(LSvgSize));
      if Int64(LOffset) + LSvgSize > Length(ARaw) then
        raise EIconLibrary.Create('Icon pack is corrupt (SVG)');
      LItem          := FCollection.SVGIconItems.Add as TSVGIconItem;
      LItem.IconName := FNames[LIndex];
      LItem.SVGText  := TEncoding.UTF8.GetString(ARaw, LOffset, LSvgSize);
      Inc(LOffset, LSvgSize);
    end;
  finally
    FCollection.SVGIconItems.EndUpdate;
  end;
end;

class procedure TIconLibrary.Load;
var
  LCount: Integer;
  LRaw: TBytes;
  LWatch: TStopwatch;
begin
  if IsLoaded then
    Exit;
  LWatch      := TStopwatch.StartNew;
  LRaw        := ReadPack(LCount);
  FCollection := TSVGIconImageCollection.Create(nil);
  try
    Fill(LRaw, LCount);
  except
    FreeAndNil(FCollection);
    FNames := nil;
    raise;
  end;
  FLoadMs := LWatch.ElapsedMilliseconds;
end;

class function TIconLibrary.CreateImageList(AOwner: TComponent; ASize: Integer): TVirtualImageList;
begin
  Load;
  Result := TVirtualImageList.Create(AOwner);
  try
    Result.SetSize(ASize, ASize);
    Result.ImageCollection := FCollection;
    // Koleksiyondaki tüm ikonlar aynı sırayla eklenir; böylece indeks = IconID kalır.
    Result.AutoFill := True;
  except
    Result.Free;
    raise;
  end;
end;

class function TIconLibrary.ImageList(ASize: Integer): TVirtualImageList;
begin
  if FImageLists = nil then
    FImageLists := TObjectDictionary<Integer, TVirtualImageList>.Create([doOwnsValues]);
  if not FImageLists.TryGetValue(ASize, Result) then
  begin
    Result := CreateImageList(nil, ASize);
    FImageLists.Add(ASize, Result);
  end;
end;

end.

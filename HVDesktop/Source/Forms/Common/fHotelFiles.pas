unit fHotelFiles;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  Vcl.Dialogs;

type
  /// Otel dosyaları ([common].[HotelFiles]; Sql\049, kullanıcı kararı 05.12.2026: dosya veritabanında, en çok
  /// 10 MB). Otel giriş formunun Documents sekmesine gömülür. Tabloda dosyalar (ad, açıklama, boyut, tarih,
  /// ekleyen); Add File dosya seçip ekler, Open geçici klasöre indirip ilişkili programla açar, Save as
  /// seçilen yere kaydeder, Delete siler. Düğmeler giriş formunun Save'inden bağımsızdır, hemen yazar. Yeni
  /// (henüz kaydedilmemiş) otelde sayfa kapalıdır. Yetki: giriş formunun FormID'si (Hotels 10183).
  ///   FetchData : FFilesJson := TfrmHotelFiles.FetchJson(RecordID);   (arka plan)
  ///   LoadData  : FFiles := TfrmHotelFiles.CreateEmbedded(tabFiles, Tag) (ilk yüklemede);
  ///               FFiles.LoadFiles(RecordID, FFilesJson);
  TfrmHotelFiles = class(TForm)
    grdFiles: TDrawGrid;
    pnlButtons: TPanel;
    btnAdd: TButton;
    btnOpen: TButton;
    btnSaveAs: TButton;
    btnDelete: TButton;
    lblInfo: TLabel;
    procedure btnAddClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnOpenClick(Sender: TObject);
    procedure btnSaveAsClick(Sender: TObject);
    procedure grdFilesDblClick(Sender: TObject);
    procedure grdFilesDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdFilesSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
  strict private
    FFormID: Integer;
    FHotelID: Integer;
    // Dosyalar (paralel diziler, sunucunun sırasıyla) ve seçili dosyanın sırası (-1 = yok)
    FIDs: TArray<Integer>;
    FNames: TArray<string>;
    FDetails: TArray<string>;
    FSizes: TArray<string>;
    FTimes: TArray<string>;
    FUsers: TArray<string>;
    FCurrent: Integer;
    function DownloadCurrent(out AName: string): TBytes;
    procedure EmbeddedResize(Sender: TObject);
    procedure FillGrid;
    procedure ReadFiles(const AJson: string);
    procedure Reload(ASelectID: Integer);
    procedure SelectFile(AIndex: Integer);
    procedure ShowInfo(const AText: string);
    procedure SizeColumns;
    procedure UpdateButtons;
  public
    /// Otelin dosya listesini okur (JSON, dosyaların kendisi olmadan). Arka plan thread'inden çağrılabilir;
    /// AHotelID <= 0 ise boş döner.
    class function FetchJson(AHotelID: Integer): string; static;
    /// Dosyalar sayfasını AParent'a gömer. Dönen form AParent'a aittir, ayrıca serbest bırakılmaz.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer): TfrmHotelFiles; static;
    /// Sayfayı otelin dosyalarıyla doldurur (FetchJson'ın sonucu). AHotelID <= 0: yeni kayıt, sayfa kapalı.
    procedure LoadFiles(AHotelID: Integer; const AJson: string);
    destructor Destroy; override;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.JSON,
  System.Math,
  System.IOUtils,
  System.DateUtils,
  System.NetEncoding,
  System.Generics.Collections,
  Vcl.Graphics,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fMessage;

const
  C_ENTITY_NAME      = 'hotelfiles';   // sunucudaki ad (Sql\049)
  C_FIELD_LANGUAGE   = 'Language';
  C_FIELD_ITEMS      = 'items';
  C_FIELD_ITEM       = 'item';
  C_FIELD_HOTEL_ID   = 'HotelID';
  C_FIELD_FILE_ID    = 'FileID';
  C_FIELD_FILE_PATH  = 'FilePath';
  C_FIELD_FILE_DETAIL = 'FileDetail';
  C_FIELD_FILE_SIZE  = 'FileSize';
  C_FIELD_CONTENT    = 'FileContent';
  C_FIELD_CREATED_AT = 'CreatedAt';
  C_FIELD_USER       = 'CreatedByName';
  C_TIME_FORMAT      = 'dd.mm.yyyy hh:nn';
  C_NO_FILE          = -1;
  C_MAX_BYTES        = 10 * 1024 * 1024;   // 10 MB (sunucu da denetler)
  C_MAX_NAME         = 80;                 // [FilePath] varchar(80)
  C_TEMP_FOLDER      = 'HappyVerse';
  C_KB               = 1024;

  C_MESSAGE_CONFIRM_DELETE = 20882;        // silme onayı (fBaseEdit ile aynı)
  C_CAP_SAVED              = 23727;        // Saved. (Sql\064)
  C_CONFIRM_FOCUS_NO       = 2;

  // Tablo: ad, açıklama, boyut, tarih, ekleyen.
  C_COL_NAME   = 0;
  C_COL_DETAIL = 1;
  C_COL_SIZE   = 2;
  C_COL_TIME   = 3;
  C_COL_USER   = 4;
  C_COL_COUNT  = 5;
  C_COLUMN_CAPTIONS: array[C_COL_NAME..C_COL_USER] of Integer = (10587, 10915, 11296, 10741, 10344);
  C_COLUMN_TEXTS: array[C_COL_NAME..C_COL_USER] of string = ('Name', 'Description', 'Size', 'Date', 'User');
  // Ad ve açıklama kalan genişliği paylaşır; diğerleri sabittir (96 dpi).
  C_COLUMN_WIDTHS: array[C_COL_NAME..C_COL_USER] of Integer = (0, 0, 80, 130, 140);
  C_NAME_PERCENT = 55;
  C_FIXED_ROWS = 1;
  C_TEXT_PAD   = 6;
  C_BASE_PPI   = 96;

// Bayt sayısı okunur biçimde ("512 B", "38 KB", "2,4 MB").
function SizeText(ABytes: Int64): string;
begin
  if ABytes < C_KB then
    Result := Format('%d B', [ABytes])
  else if ABytes < C_KB * C_KB then
    Result := Format('%d KB', [Ceil(ABytes / C_KB)])
  else
    Result := FormatFloat('0.0', ABytes / (C_KB * C_KB)) + ' MB';
end;

// Dosya adı kolona (80) sığacak biçimde kısaltılır; uzantı korunur.
function ShortName(const AFileName: string): string;
var
  LExt: string;
begin
  Result := ExtractFileName(AFileName);
  if Length(Result) > C_MAX_NAME then
  begin
    LExt   := ExtractFileExt(Result);
    Result := Copy(ChangeFileExt(Result, ''), 1, C_MAX_NAME - Length(LExt)) + LExt;
  end;
end;

{ TfrmHotelFiles }

class function TfrmHotelFiles.FetchJson(AHotelID: Integer): string;
var
  LFilter: TJSONObject;
begin
  Result := '';
  if AHotelID <= 0 then
    Exit;
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_HOTEL_ID, TJSONNumber.Create(AHotelID));
    Result := TAppContext.Client.EntityList(C_ENTITY_NAME, LFilter.ToJSON);
  finally
    LFilter.Free;
  end;
end;

class function TfrmHotelFiles.CreateEmbedded(AParent: TWinControl; AFormID: Integer): TfrmHotelFiles;
begin
  Result := TfrmHotelFiles.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.FFormID     := AFormID;
    Result.FCurrent    := C_NO_FILE;
    Result.OnResize    := Result.EmbeddedResize;
    TAppTheme.ApplyTo(Result);
    TLocalizer.Apply(Result);
    Result.lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

// Kapanış: tablo yok edilirken olaylar tetiklenmesin (HV-Gelistirme-Kurallari: gömülü formların kapanışı).
destructor TfrmHotelFiles.Destroy;
begin
  OnResize := nil;
  if grdFiles <> nil then
  begin
    grdFiles.OnDrawCell   := nil;
    grdFiles.OnSelectCell := nil;
    grdFiles.OnDblClick   := nil;
  end;
  inherited;
end;

procedure TfrmHotelFiles.LoadFiles(AHotelID: Integer; const AJson: string);
begin
  FHotelID := AHotelID;
  ReadFiles(AJson);
  FillGrid;
  if FHotelID <= 0 then
    ShowInfo(TLocalizer.Text('HotelFiles.SaveFirst', 'Files can be added after the hotel is saved.'))
  else
    ShowInfo('');
  SelectFile(IfThen(Length(FIDs) > 0, 0, C_NO_FILE));
end;

// Dosya listesini ({"items":[{...}, ...]}) dizilere açar.
procedure TfrmHotelFiles.ReadFiles(const AJson: string);
var
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
  LSize: TJSONValue;
  LTime: TDateTime;
begin
  FIDs     := nil;
  FNames   := nil;
  FDetails := nil;
  FSizes   := nil;
  FTimes   := nil;
  FUsers   := nil;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      SetLength(FIDs, TJSONArray(LItems).Count);
      SetLength(FNames, TJSONArray(LItems).Count);
      SetLength(FDetails, TJSONArray(LItems).Count);
      SetLength(FSizes, TJSONArray(LItems).Count);
      SetLength(FTimes, TJSONArray(LItems).Count);
      SetLength(FUsers, TJSONArray(LItems).Count);
      LCount := 0;
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          FIDs[LCount]     := TJsonHelper.Int(LItem, C_FIELD_FILE_ID);
          FNames[LCount]   := TJsonHelper.Str(LItem, C_FIELD_FILE_PATH);
          FDetails[LCount] := TJsonHelper.Str(LItem, C_FIELD_FILE_DETAIL);
          FSizes[LCount]   := '';
          LSize := TJsonHelper.Find(LItem, C_FIELD_FILE_SIZE);
          if LSize is TJSONNumber then
            FSizes[LCount] := SizeText(TJSONNumber(LSize).AsInt64);
          FTimes[LCount] := TJsonHelper.Str(LItem, C_FIELD_CREATED_AT);
          // Sunucu tarihi ISO 8601 metni olarak verir; çözülemezse olduğu gibi gösterilir.
          if TryISO8601ToDate(FTimes[LCount], LTime, False) then
            FTimes[LCount] := FormatDateTime(C_TIME_FORMAT, LTime);
          FUsers[LCount] := TJsonHelper.Str(LItem, C_FIELD_USER);
          Inc(LCount);
        end;
      end;
      SetLength(FIDs, LCount);
      SetLength(FNames, LCount);
      SetLength(FDetails, LCount);
      SetLength(FSizes, LCount);
      SetLength(FTimes, LCount);
      SetLength(FUsers, LCount);
    end;
  finally
    LRoot.Free;
  end;
end;

// Liste yeniden okunur (eklemeden, silmeden sonra) ve ASelectID'li dosya seçilir (yoksa ilki).
procedure TfrmHotelFiles.Reload(ASelectID: Integer);
var
  LIndex: Integer;
  LSelect: Integer;
begin
  ReadFiles(FetchJson(FHotelID));
  FillGrid;
  LSelect := IfThen(Length(FIDs) > 0, 0, C_NO_FILE);
  for LIndex := 0 to High(FIDs) do
  begin
    if FIDs[LIndex] = ASelectID then
      LSelect := LIndex;
  end;
  SelectFile(LSelect);
end;

procedure TfrmHotelFiles.EmbeddedResize(Sender: TObject);
begin
  SizeColumns;
end;

procedure TfrmHotelFiles.SizeColumns;
var
  LCol: Integer;
  LRest: Integer;
begin
  grdFiles.ColCount := C_COL_COUNT;
  LRest := grdFiles.ClientWidth - GetSystemMetrics(SM_CXVSCROLL);
  for LCol := C_COL_SIZE to C_COL_USER do
  begin
    grdFiles.ColWidths[LCol] := MulDiv(C_COLUMN_WIDTHS[LCol], CurrentPPI, C_BASE_PPI);
    LRest := LRest - grdFiles.ColWidths[LCol];
  end;
  grdFiles.ColWidths[C_COL_NAME]   := Max(grdFiles.DefaultColWidth, MulDiv(LRest, C_NAME_PERCENT, 100));
  grdFiles.ColWidths[C_COL_DETAIL] := Max(grdFiles.DefaultColWidth, LRest - grdFiles.ColWidths[C_COL_NAME]);
end;

procedure TfrmHotelFiles.FillGrid;
begin
  SizeColumns;
  grdFiles.RowCount := Max(C_FIXED_ROWS + 1, Length(FIDs) + C_FIXED_ROWS);
  grdFiles.Invalidate;
end;

procedure TfrmHotelFiles.SelectFile(AIndex: Integer);
begin
  FCurrent := C_NO_FILE;
  if (AIndex >= 0) and (AIndex <= High(FIDs)) then
  begin
    FCurrent := AIndex;
    grdFiles.OnSelectCell := nil;
    try
      grdFiles.Row := FCurrent + C_FIXED_ROWS;
    finally
      grdFiles.OnSelectCell := grdFilesSelectCell;
    end;
  end;
  grdFiles.Invalidate;
  UpdateButtons;
end;

procedure TfrmHotelFiles.UpdateButtons;
var
  LHasFile: Boolean;
begin
  LHasFile := (FHotelID > 0) and (FCurrent <> C_NO_FILE);
  btnAdd.Enabled    := (FHotelID > 0) and TUserGrants.Can(FFormID, gaCreate);
  btnOpen.Enabled   := LHasFile;
  btnSaveAs.Enabled := LHasFile;
  btnDelete.Enabled := LHasFile and TUserGrants.Can(FFormID, gaDelete);
end;

procedure TfrmHotelFiles.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
end;

// Seçili dosya sunucudan okunur (Base64) ve çözülür. Çağıran hataları yakalar.
function TfrmHotelFiles.DownloadCurrent(out AName: string): TBytes;
var
  LItem: TJSONValue;
  LJson: string;
  LRoot: TJSONValue;
begin
  Result := nil;
  AName  := FNames[FCurrent];
  LJson  := TAppContext.Client.EntityItem(C_ENTITY_NAME, FIDs[FCurrent], TLocalizer.Language);
  LRoot  := TJSONObject.ParseJSONValue(LJson);
  try
    // Tek kayıt yanıtı {"item": {...}} biçimindedir (TEntityRepository.FillItem).
    LItem := nil;
    if LRoot is TJSONObject then
      LItem := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEM);
    if LItem is TJSONObject then
      Result := TNetEncoding.Base64.DecodeStringToBytes(TJsonHelper.Str(TJSONObject(LItem), C_FIELD_CONTENT));
  finally
    LRoot.Free;
  end;
  if Length(Result) = 0 then
    raise Exception.Create(TLocalizer.Text('HotelFiles.Empty', 'The file could not be read.'));
end;

// Seçilen dosya Base64 olarak gönderilir; 10 MB'tan büyük dosya gönderilmez.
procedure TfrmHotelFiles.btnAddClick(Sender: TObject);
var
  LBase64: TBase64Encoding;
  LBytes: TBytes;
  LData: TJSONObject;
  LDialog: TOpenDialog;
  LID: Integer;
begin
  LDialog := TOpenDialog.Create(nil);
  try
    LDialog.Options := LDialog.Options + [ofFileMustExist];
    if LDialog.Execute(Handle) then
    begin
      if TFile.GetSize(LDialog.FileName) > C_MAX_BYTES then
        ShowInfo(TLocalizer.Text('HotelFiles.TooLarge', 'The file is larger than 10 MB.'))
      else
      begin
        LBytes  := TFile.ReadAllBytes(LDialog.FileName);
        // Varsayılan Base64 76 karakterde satır böler; burada tek satır gerekir.
        LBase64 := TBase64Encoding.Create(0);
        try
          LData := TJSONObject.Create;
          try
            LData.AddPair(C_FIELD_HOTEL_ID, TJSONNumber.Create(FHotelID));
            LData.AddPair(C_FIELD_FILE_PATH, ShortName(LDialog.FileName));
            LData.AddPair(C_FIELD_CONTENT, LBase64.EncodeBytesToString(LBytes));
            Screen.Cursor := crHourGlass;
            try
              try
                LID := TAppContext.Client.EntitySave(C_ENTITY_NAME, 0, LData.ToJSON);
                Reload(LID);
                ShowInfo(TLocalizer.Caption(C_CAP_SAVED, 'Saved.'));
              except
                on E: Exception do
                  ShowInfo(E.Message);
              end;
            finally
              Screen.Cursor := crDefault;
            end;
          finally
            LData.Free;
          end;
        finally
          LBase64.Free;
        end;
      end;
    end;
  finally
    LDialog.Free;
  end;
end;

// Dosya geçici klasöre (%TEMP%\HappyVerse) indirilir ve ilişkili programla açılır.
procedure TfrmHotelFiles.btnOpenClick(Sender: TObject);
var
  LBytes: TBytes;
  LFolder: string;
  LName: string;
  LPath: string;
begin
  if FCurrent = C_NO_FILE then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    try
      LBytes  := DownloadCurrent(LName);
      LFolder := TPath.Combine(TPath.GetTempPath, C_TEMP_FOLDER);
      TDirectory.CreateDirectory(LFolder);
      // Aynı adlı farklı dosyalar karışmasın diye ada dosya numarası eklenir.
      LPath := TPath.Combine(LFolder, Format('%d_%s', [FIDs[FCurrent], LName]));
      TFile.WriteAllBytes(LPath, LBytes);
      ShellExecute(Handle, 'open', PChar(LPath), nil, nil, SW_SHOWNORMAL);
      ShowInfo('');
    except
      on E: Exception do
        ShowInfo(E.Message);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmHotelFiles.btnSaveAsClick(Sender: TObject);
var
  LBytes: TBytes;
  LDialog: TSaveDialog;
  LName: string;
begin
  if FCurrent = C_NO_FILE then
    Exit;
  LDialog := TSaveDialog.Create(nil);
  try
    LDialog.FileName := FNames[FCurrent];
    LDialog.Options  := LDialog.Options + [ofOverwritePrompt];
    if LDialog.Execute(Handle) then
    begin
      Screen.Cursor := crHourGlass;
      try
        try
          LBytes := DownloadCurrent(LName);
          TFile.WriteAllBytes(LDialog.FileName, LBytes);
          ShowInfo(TLocalizer.Caption(C_CAP_SAVED, 'Saved.'));
        except
          on E: Exception do
            ShowInfo(E.Message);
        end;
      finally
        Screen.Cursor := crDefault;
      end;
    end;
  finally
    LDialog.Free;
  end;
end;

procedure TfrmHotelFiles.btnDeleteClick(Sender: TObject);
begin
  if FCurrent = C_NO_FILE then
    Exit;
  if TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
  begin
    try
      TAppContext.Client.EntityDelete(C_ENTITY_NAME, FIDs[FCurrent]);
      Reload(0);
      ShowInfo('');
    except
      on E: Exception do
        ShowInfo(E.Message);
    end;
  end;
end;

procedure TfrmHotelFiles.grdFilesDblClick(Sender: TObject);
begin
  if btnOpen.Enabled then
    btnOpenClick(btnOpen);
end;

procedure TfrmHotelFiles.grdFilesSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  if (ARow - C_FIXED_ROWS >= 0) and (ARow - C_FIXED_ROWS <= High(FIDs)) then
    SelectFile(ARow - C_FIXED_ROWS);
end;

procedure TfrmHotelFiles.grdFilesDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LIndex: Integer;
  LText: string;
  LTextRect: TRect;
begin
  LIndex := ARow - C_FIXED_ROWS;
  grdFiles.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    grdFiles.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if (LIndex = FCurrent) and (FCurrent <> C_NO_FILE) then
    grdFiles.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdFiles.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdFiles.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  grdFiles.Canvas.Font.Assign(grdFiles.Font);
  grdFiles.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  LText := '';
  if ARow < C_FIXED_ROWS then
  begin
    if ACol < C_COL_COUNT then
      LText := TLocalizer.Caption(C_COLUMN_CAPTIONS[ACol], C_COLUMN_TEXTS[ACol]);
  end
  else if (LIndex >= 0) and (LIndex <= High(FIDs)) then
  begin
    case ACol of
      C_COL_NAME:
        LText := FNames[LIndex];
      C_COL_DETAIL:
        LText := FDetails[LIndex];
      C_COL_SIZE:
        LText := FSizes[LIndex];
      C_COL_TIME:
        LText := FTimes[LIndex];
      C_COL_USER:
        LText := FUsers[LIndex];
    end;
  end;
  if LText <> '' then
  begin
    LTextRect := ARect;
    LTextRect.Inflate(-MulDiv(C_TEXT_PAD, CurrentPPI, C_BASE_PPI), 0);
    grdFiles.Canvas.Brush.Style := bsClear;
    DrawText(grdFiles.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

end.

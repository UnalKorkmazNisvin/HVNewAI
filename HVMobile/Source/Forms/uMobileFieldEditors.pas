unit uMobileFieldEditors;

// Genel kayıt formunun denetimleri (web RecordPanel FieldInput'un FMX karşılığı): alan türüne göre TEdit, TMemo,
// TDateEdit, anahtar ya da TComboBox kodla oluşturulur. Değerler uMobileRecordForm'daki metin biçimindedir.
// Evet / hayır alanları platform stiline bırakılmaz: marka renkli, her platformda aynı görünen bir anahtar çizilir.
// Art arda gelen evet / hayır alanları (Samsung ayarları gibi) tek beyaz kartta toplanır; satırlar ince çizgiyle
// ayrılır.
// İkon alanı (IconID) seçili ikonu ve adını gösteren bir karttır; dokununca OnPickIcon ile ikon arama ekranı açılır.

interface

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  System.Classes,
  FMX.Types,
  FMX.Controls,
  FMX.Layouts,
  FMX.Graphics,
  FMX.Objects,
  FMX.StdCtrls,
  uMobileRecordForm,
  uMobileIcons;

type
  /// İkon alanına dokunuldu: AFieldIndex alanın sırası, ACurrent seçili ikon (0 ikon yok).
  TIconPickEvent = procedure(AFieldIndex: Integer; ACurrent: Integer) of object;

  TMobileFieldEditors = class
  strict private
    FContainer: TLayout;
    FEditors: TArray<TControl>;
    FFields: TArray<TFieldSpec>;
    FIconImages: TArray<TImage>;
    FIconLabels: TArray<TLabel>;
    FIcons: TMobileIconPack;
    FLookupIDs: TArray<TArray<Integer>>;
    FOnPickIcon: TIconPickEvent;
    FUiTexts: TMobileUiTexts;
    function UiText(const AEnglish: string): string;
    function AddRow(AHeight: Single): TLayout;
    function AddCaption(ARow: TLayout; const AText: string; AAlign: TAlignLayout): TControl;
    function AddGroupCard(ARowCount: Integer): TRectangle;
    function AddGroupRow(ACard: TRectangle; APosition: Integer): TLayout;
    class function ToggleRunLength(const AFields: TArray<TFieldSpec>; AStart: Integer): Integer; static;
    function CreateToggle(ARow: TLayout; AChecked: Boolean; AReadOnly: Boolean): TRectangle;
    procedure PaintToggle(ATrack: TRectangle);
    procedure ToggleClick(Sender: TObject);
    function CreateIconCard(AIndex: Integer; ARow: TLayout; const AValue: string; AReadOnly: Boolean): TRectangle;
    procedure IconCardClick(Sender: TObject);
    procedure RefreshIcon(AIndex: Integer);
    function CreateEditor(AIndex: Integer; ARow: TLayout; const AValue: string;
      const AOptions: TArray<TLookupOption>; AReadOnly: Boolean): TControl;
  public
    constructor Create(AContainer: TLayout);
    procedure Clear;
    /// Alanları AContainer'ın içine kurar ve AContainer'ın yüksekliğini içeriğe göre ayarlar.
    /// AOptions: seçim listesi alanlarının seçenekleri (alan sırasıyla; seçim listesi olmayan alanda boş).
    procedure Build(const AFields: TArray<TFieldSpec>; const AValues: TArray<string>;
      const AOptions: TArray<TArray<TLookupOption>>; AReadOnly: Boolean);
    function Values: TArray<string>;
    /// İkon arama ekranında seçilen ikonu alana yazar (0 ikonu kaldırır).
    procedure SetIconValue(AFieldIndex: Integer; AIconID: Integer);
    /// PNG baytlarını ABitmap'e yükler; baytlar boşsa ya da okunamazsa False.
    class function LoadPng(ABitmap: TBitmap; const ABytes: TBytes): Boolean; static;
    /// İkon paketi (formun; bu sınıf serbest bırakmaz).
    property Icons: TMobileIconPack read FIcons write FIcons;
    property OnPickIcon: TIconPickEvent read FOnPickIcon write FOnPickIcon;
    /// Arayüz metinleri sözlüğü (formun; bu sınıf serbest bırakmaz). nil ise metinler İngilizce kalır.
    property UiTexts: TMobileUiTexts read FUiTexts write FUiTexts;
  end;

implementation

uses
  FMX.Edit,
  FMX.Memo,
  FMX.DateTimeCtrls,
  FMX.ListBox,
  uMobileTheme;

const
  C_ROW_SPACING      = 8;
  C_CAPTION_HEIGHT   = 20;
  C_CAPTION_SIZE     = 14;
  C_EDITOR_SIZE      = 16;
  C_EDIT_HEIGHT      = 40;
  C_MEMO_HEIGHT      = 90;
  C_GROUP_ROW_HEIGHT = 48;
  C_GROUP_PADDING    = 14;
  C_GROUP_LINE       = 1;
  C_SWITCH_LABEL     = 16;
  C_TOGGLE_WIDTH     = 46;
  C_TOGGLE_HEIGHT    = 26;
  C_TOGGLE_INSET     = 3;
  C_READ_ONLY_ALPHA  = 0.5;
  C_ICON_CARD_HEIGHT = 48;
  C_ICON_PREVIEW     = 32;
  C_ICON_PADDING     = 10;
  C_CARD_RADIUS      = 10;
  C_ICON_CHOOSE      = 'Choose';
  C_CHOOSE_MARK      = ' ›';
  C_CHOOSE_WIDTH     = 80;
  C_TEXT_NO_ICON     = 'No icon';
  C_DATE_FORMAT      = 'yyyy-mm-dd';
  C_DATE_TIME_PROMPT = 'YYYY-MM-DD HH:MM';
  // Sözlükte parantezsiz aranır, çeviriye parantez eklenir.
  C_LOOKUP_NONE      = 'none';
  C_ACTIVE_TEXT      = '1';
  C_TOGGLE_KINDS     = [fkBool, fkStatus];

constructor TMobileFieldEditors.Create(AContainer: TLayout);
begin
  inherited Create;
  FContainer := AContainer;
end;

procedure TMobileFieldEditors.Clear;
var
  LIndex: Integer;
begin
  for LIndex := FContainer.ChildrenCount - 1 downto 0 do
    FContainer.Children[LIndex].Free;
  FEditors    := nil;
  FFields     := nil;
  FLookupIDs  := nil;
  FIconImages := nil;
  FIconLabels := nil;
  FContainer.Height := 0;
end;

function TMobileFieldEditors.UiText(const AEnglish: string): string;
begin
  Result := AEnglish;
  if FUiTexts <> nil then
    Result := FUiTexts.Translate(AEnglish);
end;

function TMobileFieldEditors.AddRow(AHeight: Single): TLayout;
begin
  // Satırlar hizalamaya (Align = Top) bırakılmaz: FMX Top hizalı kardeşleri konumlarına göre yeniden sıralayabiliyor
  // ve satırlar yordamın sırasından kayıyordu. Her satır elle alt alta konur, genişliği çapalarla kaba uyar.
  Result := TLayout.Create(FContainer);
  Result.Parent  := FContainer;
  Result.Align   := TAlignLayout.None;
  Result.SetBounds(0, FContainer.Height + C_ROW_SPACING, FContainer.Width, AHeight);
  Result.Anchors := [TAnchorKind.akLeft, TAnchorKind.akTop, TAnchorKind.akRight];
  FContainer.Height := FContainer.Height + AHeight + C_ROW_SPACING;
end;

function TMobileFieldEditors.AddCaption(ARow: TLayout; const AText: string; AAlign: TAlignLayout): TControl;
var
  LLabel: TLabel;
begin
  LLabel := TLabel.Create(ARow);
  LLabel.Parent := ARow;
  LLabel.Align  := AAlign;
  LLabel.Height := C_CAPTION_HEIGHT;
  LLabel.Text   := AText;
  LLabel.StyledSettings := LLabel.StyledSettings - [TStyledSetting.FontColor, TStyledSetting.Size];
  // Evet / hayır satırında başlık alanın kendisidir: koyu ve büyük; diğer alanlarda kutunun üstünde ikincil renk.
  if AAlign = TAlignLayout.Client then
  begin
    LLabel.TextSettings.Font.Size := C_SWITCH_LABEL;
    LLabel.TextSettings.FontColor := TMobileTheme.TextPrimary;
  end
  else
  begin
    LLabel.TextSettings.Font.Size := C_CAPTION_SIZE;
    LLabel.TextSettings.FontColor := TMobileTheme.TextSecondary;
  end;
  Result := LLabel;
end;

function TMobileFieldEditors.AddGroupCard(ARowCount: Integer): TRectangle;
var
  LRow: TLayout;
begin
  LRow := AddRow(ARowCount * C_GROUP_ROW_HEIGHT);
  // Kart da satır gibi elle konur: Align = Client henüz hizalanmadan genişliği 0 olur ve içindeki satırların
  // çapaları yanlış genişlikten hesaplanır.
  Result := TRectangle.Create(LRow);
  Result.Parent  := LRow;
  Result.Align   := TAlignLayout.None;
  Result.SetBounds(0, 0, LRow.Width, LRow.Height);
  Result.Anchors := [TAnchorKind.akLeft, TAnchorKind.akTop, TAnchorKind.akRight];
  Result.HitTest := False;
  Result.XRadius := C_CARD_RADIUS;
  Result.YRadius := C_CARD_RADIUS;
  Result.Fill.Kind    := TBrushKind.Solid;
  Result.Fill.Color   := TMobileTheme.SurfaceCard;
  Result.Stroke.Kind  := TBrushKind.Solid;
  Result.Stroke.Color := TMobileTheme.Border;
end;

function TMobileFieldEditors.AddGroupRow(ACard: TRectangle; APosition: Integer): TLayout;
var
  LLine: TLine;
begin
  Result := TLayout.Create(ACard);
  Result.Parent := ACard;
  Result.Align  := TAlignLayout.None;
  Result.SetBounds(C_GROUP_PADDING, APosition * C_GROUP_ROW_HEIGHT, ACard.Width - 2 * C_GROUP_PADDING,
    C_GROUP_ROW_HEIGHT);
  Result.Anchors := [TAnchorKind.akLeft, TAnchorKind.akTop, TAnchorKind.akRight];
  // İlk satır dışında her satırın üstünde ince ayırıcı çizgi.
  if APosition > 0 then
  begin
    LLine := TLine.Create(Result);
    LLine.Parent   := Result;
    LLine.Align    := TAlignLayout.Top;
    LLine.Height   := C_GROUP_LINE;
    LLine.LineType := TLineType.Top;
    LLine.HitTest  := False;
    LLine.Stroke.Color := TMobileTheme.Border;
  end;
end;

class function TMobileFieldEditors.ToggleRunLength(const AFields: TArray<TFieldSpec>; AStart: Integer): Integer;
var
  LIndex: Integer;
  LInRun: Boolean;
begin
  // AStart'tan başlayıp art arda gelen evet / hayır alanlarının sayısı.
  Result := 0;
  LInRun := True;
  for LIndex := AStart to High(AFields) do
  begin
    LInRun := LInRun and (AFields[LIndex].Kind in C_TOGGLE_KINDS);
    if LInRun then
      Inc(Result);
  end;
end;

function TMobileFieldEditors.CreateToggle(ARow: TLayout; AChecked: Boolean; AReadOnly: Boolean): TRectangle;
var
  LHolder: TLayout;
  LThumb: TCircle;
begin
  // Anahtarı satırda dikey ortalamak için sağda sabit genişlikte bir taşıyıcı.
  LHolder := TLayout.Create(ARow);
  LHolder.Parent := ARow;
  LHolder.Align  := TAlignLayout.Right;
  LHolder.Width  := C_TOGGLE_WIDTH;

  Result := TRectangle.Create(LHolder);
  Result.Parent  := LHolder;
  Result.Align   := TAlignLayout.VertCenter;
  Result.Height  := C_TOGGLE_HEIGHT;
  Result.XRadius := C_TOGGLE_HEIGHT / 2;
  Result.YRadius := C_TOGGLE_HEIGHT / 2;
  Result.Stroke.Kind := TBrushKind.None;
  // Durum Tag'de: 1 açık, 0 kapalı.
  if AChecked then
    Result.Tag := 1
  else
    Result.Tag := 0;
  Result.Cursor := crHandPoint;

  LThumb := TCircle.Create(Result);
  LThumb.Parent  := Result;
  LThumb.Align   := TAlignLayout.None;
  LThumb.Width   := C_TOGGLE_HEIGHT - 2 * C_TOGGLE_INSET;
  LThumb.Height  := C_TOGGLE_HEIGHT - 2 * C_TOGGLE_INSET;
  LThumb.HitTest := False;
  LThumb.Stroke.Kind := TBrushKind.None;
  LThumb.Fill.Kind   := TBrushKind.Solid;
  LThumb.Fill.Color  := TMobileTheme.SurfaceCard;

  if AReadOnly then
  begin
    Result.HitTest := False;
    Result.Opacity := C_READ_ONLY_ALPHA;
  end
  else
    Result.OnClick := ToggleClick;
  PaintToggle(Result);
end;

procedure TMobileFieldEditors.PaintToggle(ATrack: TRectangle);
var
  LThumb: TControl;
begin
  ATrack.Fill.Kind := TBrushKind.Solid;
  if ATrack.Tag = 1 then
    ATrack.Fill.Color := TMobileTheme.BrandPrimary
  else
    ATrack.Fill.Color := TMobileTheme.Border;
  if (ATrack.ChildrenCount > 0) and (ATrack.Children[0] is TControl) then
  begin
    LThumb := TControl(ATrack.Children[0]);
    if ATrack.Tag = 1 then
      LThumb.Position.Point := PointF(C_TOGGLE_WIDTH - LThumb.Width - C_TOGGLE_INSET, C_TOGGLE_INSET)
    else
      LThumb.Position.Point := PointF(C_TOGGLE_INSET, C_TOGGLE_INSET);
  end;
end;

procedure TMobileFieldEditors.ToggleClick(Sender: TObject);
var
  LTrack: TRectangle;
begin
  if not (Sender is TRectangle) then
    Exit;
  LTrack := TRectangle(Sender);
  LTrack.Tag := 1 - LTrack.Tag;
  PaintToggle(LTrack);
end;

function TMobileFieldEditors.CreateIconCard(AIndex: Integer; ARow: TLayout; const AValue: string;
  AReadOnly: Boolean): TRectangle;
var
  LChoose: TLabel;
  LImage: TImage;
  LName: TLabel;
begin
  Result := TRectangle.Create(ARow);
  Result.Parent  := ARow;
  Result.Align   := TAlignLayout.Top;
  Result.Height  := C_ICON_CARD_HEIGHT;
  Result.XRadius := C_CARD_RADIUS;
  Result.YRadius := C_CARD_RADIUS;
  Result.Fill.Kind    := TBrushKind.Solid;
  Result.Fill.Color   := TMobileTheme.SurfaceCard;
  Result.Stroke.Kind  := TBrushKind.Solid;
  Result.Stroke.Color := TMobileTheme.Border;
  Result.Padding.Rect := RectF(C_ICON_PADDING, 0, C_ICON_PADDING, 0);
  // Seçili ikon numarası Tag'de.
  Result.Tag := StrToIntDef(AValue, C_NO_ICON);

  LImage := TImage.Create(Result);
  LImage.Parent  := Result;
  LImage.Align   := TAlignLayout.Left;
  LImage.Width   := C_ICON_PREVIEW;
  LImage.Margins.Top    := (C_ICON_CARD_HEIGHT - C_ICON_PREVIEW) / 2;
  LImage.Margins.Bottom := (C_ICON_CARD_HEIGHT - C_ICON_PREVIEW) / 2;
  LImage.HitTest := False;
  LImage.WrapMode := TImageWrapMode.Fit;

  LChoose := TLabel.Create(Result);
  LChoose.Parent   := Result;
  LChoose.Align    := TAlignLayout.Right;
  LChoose.Width    := C_CHOOSE_WIDTH;
  LChoose.HitTest  := False;
  LChoose.Text     := UiText(C_ICON_CHOOSE) + C_CHOOSE_MARK;
  LChoose.Visible  := not AReadOnly;
  LChoose.StyledSettings := LChoose.StyledSettings - [TStyledSetting.FontColor, TStyledSetting.Size,
    TStyledSetting.Style];
  LChoose.TextSettings.Font.Size  := C_CAPTION_SIZE;
  LChoose.TextSettings.Font.Style := [TFontStyle.fsBold];
  LChoose.TextSettings.FontColor  := TMobileTheme.BrandPrimary;
  LChoose.TextSettings.HorzAlign  := TTextAlign.Trailing;

  LName := TLabel.Create(Result);
  LName.Parent  := Result;
  LName.Align   := TAlignLayout.Client;
  LName.Margins.Left := C_ICON_PADDING;
  LName.HitTest := False;
  LName.TextSettings.WordWrap := False;
  LName.TextSettings.Trimming := TTextTrimming.Character;
  LName.StyledSettings := LName.StyledSettings - [TStyledSetting.Size, TStyledSetting.FontColor];
  LName.TextSettings.Font.Size := C_EDITOR_SIZE;

  FIconImages[AIndex] := LImage;
  FIconLabels[AIndex] := LName;
  if AReadOnly then
  begin
    Result.HitTest := False;
    Result.Opacity := C_READ_ONLY_ALPHA;
  end
  else
  begin
    Result.Cursor  := crHandPoint;
    Result.OnClick := IconCardClick;
  end;
  // RefreshIcon numarayı FEditors'tan okur; Build atamayı bu fonksiyon döndükten sonra yapar.
  FEditors[AIndex] := Result;
  RefreshIcon(AIndex);
end;

procedure TMobileFieldEditors.RefreshIcon(AIndex: Integer);
var
  LIconID: Integer;
  LValid: Boolean;
begin
  if (FEditors[AIndex] = nil) or (FIconImages[AIndex] = nil) or (FIconLabels[AIndex] = nil) then
    Exit;
  LIconID := FEditors[AIndex].Tag;
  LValid  := (FIcons <> nil) and FIcons.IsValid(LIconID);
  FIconImages[AIndex].Bitmap.SetSize(0, 0);
  if LValid then
    LoadPng(FIconImages[AIndex].Bitmap, FIcons.PngBytes(LIconID));
  if LIconID = C_NO_ICON then
  begin
    FIconLabels[AIndex].Text := UiText(C_TEXT_NO_ICON);
    FIconLabels[AIndex].TextSettings.FontColor := TMobileTheme.TextSecondary;
  end
  else
  begin
    if LValid then
      FIconLabels[AIndex].Text := Format('%s (%d)', [FIcons.TitleOf(LIconID), LIconID])
    else
      FIconLabels[AIndex].Text := '#' + IntToStr(LIconID);
    FIconLabels[AIndex].TextSettings.FontColor := TMobileTheme.TextPrimary;
  end;
end;

procedure TMobileFieldEditors.IconCardClick(Sender: TObject);
var
  LIndex: Integer;
begin
  if not Assigned(FOnPickIcon) then
    Exit;
  for LIndex := 0 to High(FEditors) do
  begin
    if FEditors[LIndex] = Sender then
      FOnPickIcon(LIndex, FEditors[LIndex].Tag);
  end;
end;

procedure TMobileFieldEditors.SetIconValue(AFieldIndex: Integer; AIconID: Integer);
begin
  if (AFieldIndex < 0) or (AFieldIndex > High(FFields)) or (FFields[AFieldIndex].Kind <> fkIcon) then
    Exit;
  FEditors[AFieldIndex].Tag := AIconID;
  RefreshIcon(AFieldIndex);
end;

class function TMobileFieldEditors.LoadPng(ABitmap: TBitmap; const ABytes: TBytes): Boolean;
var
  LStream: TBytesStream;
begin
  Result := False;
  if Length(ABytes) = 0 then
    Exit;
  LStream := TBytesStream.Create(ABytes);
  try
    try
      ABitmap.LoadFromStream(LStream);
      Result := True;
    except
      // Bozuk PNG: ikon boş kalır, form çalışmaya devam eder.
      on EStreamError do
        Result := False;
    end;
  finally
    LStream.Free;
  end;
end;

function TMobileFieldEditors.CreateEditor(AIndex: Integer; ARow: TLayout; const AValue: string;
  const AOptions: TArray<TLookupOption>; AReadOnly: Boolean): TControl;
var
  LCombo: TComboBox;
  LDate: TDateTime;
  LDateEdit: TDateEdit;
  LEdit: TEdit;
  LIDs: TArray<Integer>;
  LCurrent: Integer;
  LKnown: Boolean;
  LMemo: TMemo;
  LOption: TLookupOption;
  LPosition: Integer;
begin
  case FFields[AIndex].Kind of
    fkTextArea:
      begin
        LMemo := TMemo.Create(ARow);
        LMemo.Parent   := ARow;
        LMemo.Align    := TAlignLayout.Top;
        LMemo.Height   := C_MEMO_HEIGHT;
        LMemo.WordWrap := True;
        LMemo.Text     := AValue;
        LMemo.ReadOnly := AReadOnly;
        LMemo.StyledSettings := LMemo.StyledSettings - [TStyledSetting.Size];
        LMemo.TextSettings.Font.Size := C_EDITOR_SIZE;
        Result := LMemo;
      end;
    fkDate:
      begin
        LDateEdit := TDateEdit.Create(ARow);
        LDateEdit.Parent  := ARow;
        LDateEdit.Align   := TAlignLayout.Top;
        LDateEdit.Height  := C_EDIT_HEIGHT;
        LDateEdit.Format  := C_DATE_FORMAT;
        // Değer "yyyy-mm-dd" (uMobileRecordForm); bölgesel tarih biçiminden bağımsız okunur.
        if (AValue <> '') and TryEncodeDate(StrToIntDef(AValue.Substring(0, 4), 0),
          StrToIntDef(AValue.Substring(5, 2), 0), StrToIntDef(AValue.Substring(8, 2), 0), LDate) then
          LDateEdit.Date := LDate;
        // Boş tarih: kayıtta NULL kalır.
        LDateEdit.IsEmpty := AValue = '';
        LDateEdit.Enabled := not AReadOnly;
        Result := LDateEdit;
      end;
    fkBool, fkStatus:
      Result := CreateToggle(ARow, AValue = C_ACTIVE_TEXT, AReadOnly);
    fkIcon:
      Result := CreateIconCard(AIndex, ARow, AValue, AReadOnly);
    fkLookup:
      begin
        LCombo := TComboBox.Create(ARow);
        LCombo.Parent := ARow;
        LCombo.Align  := TAlignLayout.Top;
        LCombo.Height := C_EDIT_HEIGHT;
        LCurrent := StrToIntDef(AValue, 0);
        LIDs     := [0];
        LCombo.Items.Add('(' + UiText(C_LOOKUP_NONE) + ')');
        LKnown := LCurrent = 0;
        for LOption in AOptions do
        begin
          LKnown := LKnown or (LOption.ID = LCurrent);
        end;
        // Seçili değer seçeneklerde yoksa (pasif kayıt) numarasıyla gösterilir, kaybolmaz.
        if not LKnown then
        begin
          LCombo.Items.Add('#' + IntToStr(LCurrent));
          LIDs := LIDs + [LCurrent];
        end;
        for LOption in AOptions do
        begin
          LCombo.Items.Add(LOption.Name);
          LIDs := LIDs + [LOption.ID];
        end;
        LCombo.ItemIndex := 0;
        for LPosition := 0 to High(LIDs) do
        begin
          if (LCurrent <> 0) and (LIDs[LPosition] = LCurrent) then
            LCombo.ItemIndex := LPosition;
        end;
        FLookupIDs[AIndex] := LIDs;
        LCombo.Enabled := not AReadOnly;
        Result := LCombo;
      end;
  else
    begin
      LEdit := TEdit.Create(ARow);
      LEdit.Parent   := ARow;
      LEdit.Align    := TAlignLayout.Top;
      LEdit.Height   := C_EDIT_HEIGHT;
      LEdit.Text     := AValue;
      LEdit.ReadOnly := AReadOnly;
      LEdit.StyledSettings := LEdit.StyledSettings - [TStyledSetting.Size];
      LEdit.TextSettings.Font.Size := C_EDITOR_SIZE;
      case FFields[AIndex].Kind of
        fkInt:
          begin
            LEdit.KeyboardType := TVirtualKeyboardType.NumberPad;
            LEdit.FilterChar   := '-0123456789';
          end;
        fkDecimal:
          begin
            LEdit.KeyboardType := TVirtualKeyboardType.DecimalNumberPad;
            LEdit.FilterChar   := '-0123456789.,';
          end;
        fkDateTime:
          LEdit.TextPrompt := C_DATE_TIME_PROMPT;
      end;
      Result := LEdit;
    end;
  end;
end;

procedure TMobileFieldEditors.Build(const AFields: TArray<TFieldSpec>; const AValues: TArray<string>;
  const AOptions: TArray<TArray<TLookupOption>>; AReadOnly: Boolean);
var
  LCard: TRectangle;
  LGroupRow: Integer;
  LHeight: Single;
  LIndex: Integer;
  LOptions: TArray<TLookupOption>;
  LReadOnly: Boolean;
  LRow: TLayout;
  LValue: string;
begin
  Clear;
  FFields := AFields;
  SetLength(FEditors, Length(AFields));
  SetLength(FLookupIDs, Length(AFields));
  SetLength(FIconImages, Length(AFields));
  SetLength(FIconLabels, Length(AFields));
  LCard     := nil;
  LGroupRow := 0;
  for LIndex := 0 to High(AFields) do
  begin
    LValue := '';
    if LIndex <= High(AValues) then
      LValue := AValues[LIndex];
    LOptions := nil;
    if LIndex <= High(AOptions) then
      LOptions := AOptions[LIndex];
    LReadOnly := AReadOnly or AFields[LIndex].ReadOnly;
    if AFields[LIndex].Kind in C_TOGGLE_KINDS then
    begin
      // Evet / hayır alanı kartta tek satır: solda başlık, sağda anahtar. Grubun ilk alanında kart, grubun
      // bütün satırlarını alacak yükseklikte açılır.
      if LCard = nil then
      begin
        LCard     := AddGroupCard(ToggleRunLength(AFields, LIndex));
        LGroupRow := 0;
      end;
      LRow := AddGroupRow(LCard, LGroupRow);
      Inc(LGroupRow);
      AddCaption(LRow, AFields[LIndex].LabelText, TAlignLayout.Client);
    end
    else
    begin
      LCard := nil;
      if AFields[LIndex].Kind = fkTextArea then
        LHeight := C_CAPTION_HEIGHT + C_MEMO_HEIGHT
      else if AFields[LIndex].Kind = fkIcon then
        LHeight := C_CAPTION_HEIGHT + C_ICON_CARD_HEIGHT
      else
        LHeight := C_CAPTION_HEIGHT + C_EDIT_HEIGHT;
      LRow := AddRow(LHeight);
      AddCaption(LRow, AFields[LIndex].LabelText, TAlignLayout.Top);
    end;
    FEditors[LIndex] := CreateEditor(LIndex, LRow, LValue, LOptions, LReadOnly);
  end;
end;

function TMobileFieldEditors.Values: TArray<string>;
var
  LCombo: TComboBox;
  LDateEdit: TDateEdit;
  LIndex: Integer;
begin
  SetLength(Result, Length(FFields));
  for LIndex := 0 to High(FFields) do
  begin
    if FEditors[LIndex] is TMemo then
      Result[LIndex] := TMemo(FEditors[LIndex]).Text
    else if FEditors[LIndex] is TDateEdit then
    begin
      LDateEdit := TDateEdit(FEditors[LIndex]);
      if LDateEdit.IsEmpty then
        Result[LIndex] := ''
      else
        Result[LIndex] := FormatDateTime(C_DATE_FORMAT, LDateEdit.Date);
    end
    else if FFields[LIndex].Kind = fkIcon then
      Result[LIndex] := IntToStr(FEditors[LIndex].Tag)
    else if FEditors[LIndex] is TRectangle then
    begin
      if FEditors[LIndex].Tag = 1 then
        Result[LIndex] := '1'
      else
        Result[LIndex] := '0';
    end
    else if FEditors[LIndex] is TComboBox then
    begin
      LCombo := TComboBox(FEditors[LIndex]);
      if (LCombo.ItemIndex > 0) and (LCombo.ItemIndex <= High(FLookupIDs[LIndex])) then
        Result[LIndex] := IntToStr(FLookupIDs[LIndex][LCombo.ItemIndex])
      else
        Result[LIndex] := '';
    end
    else if FEditors[LIndex] is TEdit then
      Result[LIndex] := TEdit(FEditors[LIndex]).Text;
  end;
end;

end.

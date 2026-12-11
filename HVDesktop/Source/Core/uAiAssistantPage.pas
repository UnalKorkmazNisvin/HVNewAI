unit uAiAssistantPage;

interface

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.WinXCtrls;

type
  /// Genel yapay zekâ asistanı sayfası (ana formun içerik alanına gömülür): altta soru kutusu, üstte bu
  /// oturumda sorulan sorular ve yanıtları. Soru sunucunun ai/ask ucuna gider; anahtar ve model sunucudadır.
  /// "Nasıl yaparım" soruları kullanım kılavuzundan, veri soruları (otel, operatör) kullanıcının yetkisiyle
  /// sınırlı araçlarla yanıtlanır. Geçmiş yalnızca ekranda tutulur; her soru sunucuda ayrı yanıtlanır.
  /// Kullanım:
  ///   FAssistant        := TAiAssistantPage.Create(Self);
  ///   FAssistant.Parent := FFrame;
  ///   FAssistant.Align  := alClient;
  TAiAssistantPage = class(TPanel)
  strict private
    class var FLive: TList<TAiAssistantPage>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(APage: TAiAssistantPage): Boolean; static;
  strict private
    FAsk: TButton;
    FBusy: Boolean;
    FBusyIndicator: TActivityIndicator;
    FExamples: TPanel;
    FHistory: TMemo;
    FInput: TPanel;
    FQuestion: TEdit;
    FSubtitle: TLabel;
    FTitle: TLabel;
    procedure AddExample(const AText: string);
    procedure AppendEntry(const AQuestion: string; const AAnswer: string);
    procedure AskClick(Sender: TObject);
    procedure AskQuestion(const AQuestion: string);
    procedure ExampleClick(Sender: TObject);
    procedure QuestionKeyPress(Sender: TObject; var Key: Char);
    procedure ShowAnswer(const AQuestion: string; const AJson: string; AErrorStatus: Integer;
      const AError: string);
    procedure SetBusy(ABusy: Boolean);
    function ScalePx(AValue: Integer): Integer;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// Sayfa gösterildiğinde soru kutusuna odaklanır.
    procedure FocusQuestion;
    /// Sunucudan yanıt bekleniyor.
    property Busy: Boolean read FBusy;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  System.UITypes,
  System.SysUtils,
  System.JSON,
  System.Threading,
  Vcl.Forms,
  Vcl.Graphics,
  uApiClient,
  uAppContext,
  uLocalizer,
  uNavPane;

const
  C_BASE_PPI          = 96;
  C_PAGE_MARGIN       = 24;
  C_TITLE_HEIGHT      = 40;
  C_SUBTITLE_HEIGHT   = 24;
  C_INPUT_HEIGHT      = 40;
  C_EXAMPLES_HEIGHT   = 28;
  C_BUTTON_WIDTH      = 96;
  C_INDICATOR_WIDTH   = 32;
  C_GAP               = 8;
  C_TITLE_FONT_HEIGHT = -24;
  C_MAX_QUESTION      = 2000;
  C_HTTP_TOO_MANY     = 429;
  C_HTTP_NOT_ENABLED  = 501;
  C_SEPARATOR         = '------------------------------------------------------------';

{ TAiAssistantPage }

class constructor TAiAssistantPage.CreateLive;
begin
  FLive := TList<TAiAssistantPage>.Create;
end;

class destructor TAiAssistantPage.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TAiAssistantPage.IsLive(APage: TAiAssistantPage): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(APage);
end;

constructor TAiAssistantPage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter  := bvNone;
  ShowCaption := False;
  if FLive <> nil then
    FLive.Add(Self);

  FTitle                  := TLabel.Create(Self);
  FTitle.Parent           := Self;
  FTitle.AutoSize         := False;
  FTitle.Align            := alTop;
  FTitle.Height           := ScalePx(C_TITLE_HEIGHT);
  FTitle.Layout           := tlCenter;
  FTitle.AlignWithMargins := True;
  FTitle.Margins.SetBounds(ScalePx(C_PAGE_MARGIN), ScalePx(C_PAGE_MARGIN div 2), ScalePx(C_PAGE_MARGIN), 0);
  FTitle.Font.Height      := -MulDiv(-C_TITLE_FONT_HEIGHT, CurrentPPI, C_BASE_PPI);
  FTitle.Caption          := TLocalizer.Text('Assistant.Title', 'Assistant');

  FSubtitle                  := TLabel.Create(Self);
  FSubtitle.Parent           := Self;
  FSubtitle.AutoSize         := False;
  FSubtitle.Align            := alTop;
  FSubtitle.Height           := ScalePx(C_SUBTITLE_HEIGHT);
  FSubtitle.Layout           := tlCenter;
  FSubtitle.AlignWithMargins := True;
  FSubtitle.Margins.SetBounds(ScalePx(C_PAGE_MARGIN), 0, ScalePx(C_PAGE_MARGIN), 0);
  FSubtitle.Font.Color       := C_NAV_COLOR_SUBTLE;
  FSubtitle.Caption          := TLocalizer.Text('Assistant.Subtitle',
    'Ask how to use the program, or search hotels and tour operators. Answers can contain mistakes.');

  // Alt: örnek sorular ve soru kutusu.
  FInput                  := TPanel.Create(Self);
  FInput.Parent           := Self;
  FInput.Align            := alBottom;
  FInput.Height           := ScalePx(C_INPUT_HEIGHT);
  FInput.BevelOuter       := bvNone;
  FInput.ShowCaption      := False;
  FInput.ParentBackground := True;
  FInput.AlignWithMargins := True;
  FInput.Margins.SetBounds(ScalePx(C_PAGE_MARGIN), ScalePx(C_GAP), ScalePx(C_PAGE_MARGIN), ScalePx(C_PAGE_MARGIN));

  FAsk           := TButton.Create(Self);
  FAsk.Parent    := FInput;
  FAsk.Align     := alRight;
  FAsk.Width     := ScalePx(C_BUTTON_WIDTH);
  FAsk.Caption   := TLocalizer.Text('Assistant.Ask', 'Ask');
  FAsk.OnClick   := AskClick;

  FBusyIndicator                  := TActivityIndicator.Create(Self);
  FBusyIndicator.Parent           := FInput;
  FBusyIndicator.Align            := alRight;
  FBusyIndicator.Width            := ScalePx(C_INDICATOR_WIDTH);
  FBusyIndicator.AlignWithMargins := True;
  FBusyIndicator.IndicatorSize    := aisSmall;
  FBusyIndicator.Visible          := False;

  FQuestion                  := TEdit.Create(Self);
  FQuestion.Parent           := FInput;
  FQuestion.Align            := alClient;
  FQuestion.AlignWithMargins := True;
  FQuestion.Margins.SetBounds(0, 0, ScalePx(C_GAP), 0);
  FQuestion.MaxLength        := C_MAX_QUESTION;
  FQuestion.TextHint         := TLocalizer.Text('Assistant.QuestionHint',
    'Type your question and press Enter, e.g. 4-star hotels in Side');
  FQuestion.OnKeyPress       := QuestionKeyPress;

  FExamples                  := TPanel.Create(Self);
  FExamples.Parent           := Self;
  // alBottom: önce oluşturulan en altta durur; örnekler soru kutusunun üstündedir.
  FExamples.Align            := alBottom;
  FExamples.Height           := ScalePx(C_EXAMPLES_HEIGHT);
  FExamples.BevelOuter       := bvNone;
  FExamples.ShowCaption      := False;
  FExamples.ParentBackground := True;
  FExamples.AlignWithMargins := True;
  FExamples.Margins.SetBounds(ScalePx(C_PAGE_MARGIN), ScalePx(C_GAP), ScalePx(C_PAGE_MARGIN), 0);
  // Sağdan sola eklenir (alLeft sırası): önce eklenen en solda kalsın diye ters sırada.
  AddExample(TLocalizer.Text('Assistant.Example3', 'Active tour operators from Germany'));
  AddExample(TLocalizer.Text('Assistant.Example2', '4-star hotels in Side'));
  AddExample(TLocalizer.Text('Assistant.Example1', 'How do I define a hotel?'));

  FHistory                  := TMemo.Create(Self);
  FHistory.Parent           := Self;
  FHistory.Align            := alClient;
  FHistory.AlignWithMargins := True;
  FHistory.Margins.SetBounds(ScalePx(C_PAGE_MARGIN), ScalePx(C_GAP), ScalePx(C_PAGE_MARGIN), 0);
  FHistory.ReadOnly         := True;
  FHistory.WordWrap         := True;
  FHistory.ScrollBars       := ssVertical;
  FHistory.BorderStyle      := bsNone;
end;

destructor TAiAssistantPage.Destroy;
begin
  // Yanıt beklenirken sayfa serbest kalırsa arka plan sonucu uygulanmaz (IsLive).
  if FLive <> nil then
    FLive.Remove(Self);
  if FQuestion <> nil then
    FQuestion.OnKeyPress := nil;
  inherited Destroy;
end;

function TAiAssistantPage.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

procedure TAiAssistantPage.AddExample(const AText: string);
var
  LLabel: TLabel;
begin
  LLabel                  := TLabel.Create(Self);
  LLabel.Parent           := FExamples;
  LLabel.Align            := alLeft;
  LLabel.Layout           := tlCenter;
  LLabel.AlignWithMargins := True;
  LLabel.Margins.SetBounds(0, 0, ScalePx(C_PAGE_MARGIN), 0);
  LLabel.Caption          := AText;
  LLabel.Font.Color       := C_NAV_COLOR_ACCENT;
  LLabel.Font.Style       := [fsUnderline];
  LLabel.Cursor           := crHandPoint;
  LLabel.OnClick          := ExampleClick;
end;

procedure TAiAssistantPage.FocusQuestion;
begin
  if FQuestion.CanFocus then
    FQuestion.SetFocus;
end;

procedure TAiAssistantPage.SetBusy(ABusy: Boolean);
begin
  FBusy                   := ABusy;
  FAsk.Enabled            := not ABusy;
  FBusyIndicator.Visible  := ABusy;
  FBusyIndicator.Animate  := ABusy;
end;

procedure TAiAssistantPage.AppendEntry(const AQuestion: string; const AAnswer: string);
begin
  FHistory.Lines.BeginUpdate;
  try
    if FHistory.Lines.Count > 0 then
    begin
      FHistory.Lines.Add('');
      FHistory.Lines.Add(C_SEPARATOR);
      FHistory.Lines.Add('');
    end;
    FHistory.Lines.Add(TLocalizer.Text('Assistant.You', 'You') + ': ' + AQuestion);
    FHistory.Lines.Add('');
    FHistory.Lines.Add(AdjustLineBreaks(AAnswer, tlbsCRLF));
  finally
    FHistory.Lines.EndUpdate;
  end;
  // Son yanıta kaydırılır.
  FHistory.SelStart := Length(FHistory.Text);
  FHistory.Perform(EM_SCROLLCARET, 0, 0);
end;

procedure TAiAssistantPage.ExampleClick(Sender: TObject);
begin
  if FBusy or not (Sender is TLabel) then
    Exit;
  FQuestion.Text := TLabel(Sender).Caption;
  AskQuestion(FQuestion.Text);
end;

procedure TAiAssistantPage.AskClick(Sender: TObject);
begin
  AskQuestion(string(FQuestion.Text));
end;

procedure TAiAssistantPage.QuestionKeyPress(Sender: TObject; var Key: Char);
begin
  if Key <> #13 then
    Exit;
  // Enter soruyu gönderir; tuş sesi çıkmasın diye karakter yutulur.
  Key := #0;
  AskQuestion(string(FQuestion.Text));
end;

procedure TAiAssistantPage.AskQuestion(const AQuestion: string);
var
  LLanguage: string;
  LQuestion: string;
  LSelf: TAiAssistantPage;
begin
  if FBusy or (Trim(AQuestion) = '') then
    Exit;
  LQuestion := Trim(AQuestion);
  LLanguage := TAppContext.Client.Session.LanguageCode;
  LSelf     := Self;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
      LStatus: Integer;
    begin
      // Arka planda TLocalizer'a dokunulmaz; hata metni ana thread'de seçilir (ShowAnswer).
      LError  := '';
      LResult := '';
      LStatus := 0;
      try
        LResult := TAppContext.Client.AskAssistant(LQuestion, LLanguage);
      except
        on E: EApiError do
        begin
          LStatus := E.StatusCode;
          LError  := E.Message;
        end;
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Sayfa yanıt beklenirken serbest kaldıysa sonuç atılır.
          if IsLive(LSelf) then
          begin
            LSelf.SetBusy(False);
            LSelf.ShowAnswer(LQuestion, LResult, LStatus, LError);
          end;
        end);
    end);
end;

procedure TAiAssistantPage.ShowAnswer(const AQuestion: string; const AJson: string; AErrorStatus: Integer;
  const AError: string);
var
  LAnswer: string;
  LJson: TJSONValue;
  LRefused: Boolean;
  LTruncated: Boolean;
begin
  LAnswer    := '';
  LRefused   := False;
  LTruncated := False;
  if AErrorStatus = C_HTTP_NOT_ENABLED then
    LAnswer := TLocalizer.Text('Assistant.NotEnabled', 'The assistant is not enabled on the server.')
  else if AErrorStatus = C_HTTP_TOO_MANY then
    LAnswer := TLocalizer.Text('Assistant.TooMany',
      'You asked too many questions in a short time. Please wait a minute.')
  else if AError <> '' then
    LAnswer := AError
  else
  begin
    LJson := TJSONObject.ParseJSONValue(AJson);
    try
      if LJson is TJSONObject then
      begin
        LAnswer    := TJSONObject(LJson).GetValue<string>('answer', '');
        LRefused   := TJSONObject(LJson).GetValue<Boolean>('refused', False);
        LTruncated := TJSONObject(LJson).GetValue<Boolean>('truncated', False);
      end;
    finally
      LJson.Free;
    end;
    if LRefused then
      LAnswer := TLocalizer.Text('Assistant.Refused', 'The assistant cannot answer this question.')
    else if LAnswer = '' then
      LAnswer := TLocalizer.Text('Assistant.NoAnswer',
        'The answer could not be completed. Please ask a narrower question.')
    else if LTruncated then
      LAnswer := LAnswer + sLineBreak + sLineBreak + TLocalizer.Text('Assistant.Truncated',
        '(The answer is incomplete. Please ask a narrower question.)');
  end;
  AppendEntry(AQuestion, LAnswer);
  if AError = '' then
    FQuestion.Text := '';
  FocusQuestion;
end;

end.

unit uFactsheetExtractor;

interface

uses
  System.SysUtils,
  uApiSettings;

type
  /// Aynı anda okunan belge sayısı sınırda.
  EFactsheetExtractorBusy = class(Exception);

  /// Factsheet PDF'ini Claude'a okutur (Sql\092). Start "okunuyor" kaydını açıp hemen döner; okuma dakikalar
  /// sürebildiği için arka plan thread'inde yapılır ve sonucu öneri kaydına yazılır. İstemci öneri listesini
  /// aralıklarla okur. Hiçbir değer factsheet'e kendiliğinden yazılmaz: satırları kullanıcı seçip ekler.
  /// Belge maskelenemez (PDF); yalnızca kullanıcı isteyince gönderilir. Loga belge ve yanıt metni yazılmaz.
  TFactsheetExtractor = class
  strict private
    class var FRunning: Integer;
  public
    /// Öneri kaydının numarası. Yetki, taslak ve dosya denetimi yordamdadır (403, 404, 422, 409, 400).
    /// EAiNotConfigured: API anahtarı yok. EFactsheetExtractorBusy: sınır dolu.
    class function Start(ASettings: TApiSettings; AUsersID: Integer; const ATerminal: string; AFactsheetID: Integer;
      AFileID: Integer): Integer; static;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.JSON,
  System.SyncObjs,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  uAiClaude,
  uApiDatabase,
  uApiLog,
  uApiStoredProc,
  uFactsheetPrompt;

const
  C_MAX_RUNNING       = 2;
  // Model bazen birkaç satırdan sonra yanıtı normal biçimde bitiriyor; böyle bir bölüm okuması bir kez yinelenir.
  C_MAX_READS         = 2;
  // Akışta iki veri arasındaki en uzun bekleme; aiTimeoutSeconds sohbet soruları içindir.
  C_TIMEOUT_SECONDS   = 300;
  C_SCHEMA            = 'common';
  C_PROC_CHOICES      = 'GetHotelFactsheetsList';
  C_PROC_START        = 'StartHotelFactsheetProposal';
  C_PROC_SAVE         = 'SaveHotelFactsheetProposal';
  C_VIEW_CHOICES      = 1;
  C_KIND_FEATURE      = 'Feature';
  C_KIND_VIEW         = 'View';
  C_LANGUAGE          = 'EN';
  C_STATUS_READY      = 2;
  C_STATUS_FAILED     = 3;
  C_MAX_MODEL         = 60;
  C_MAX_USER_TERMINAL = 60;
  C_ERROR_FAILED      = 'The document could not be read. Please try again.';
  C_ERROR_BUSY        = 'The AI service is busy. Please try again shortly.';
  C_ERROR_ACCOUNT     = 'The AI service account must be checked (API key or credit). Contact your administrator.';
  C_ERROR_REFUSED     = 'The AI service did not read this document.';
  C_ERROR_TOO_LONG    = 'The document is too long to be read at once.';

type
  /// Thread'e geçen iş. Ayarlar kopyalanır: servis dururken TApiSettings serbest kalabilir.
  TExtractionJob = class
  public
    ApiKey: string;
    Model: string;
    ServerFallback: Boolean;
    ProposalID: Integer;
    Data: TFactsheetPromptData;
    Pdf: TBytes;
  end;

  TExtractionResult = record
    Status: Integer;
    Error: string;
    Response: TAiResponse;
    DurationMs: Integer;
  end;

// Modele verilecek standart özellikler ve manzaralar (İngilizce); kullanıcının okuma yetkisiyle okunur.
procedure ReadTerms(AConnection: TFDConnection; AUsersID: Integer; var AData: TFactsheetPromptData);
var
  LKind: string;
  LProc: TFDStoredProc;
  LTerm: TFactsheetTerm;
begin
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_CHOICES);
  try
    TApiStoredProc.Param(LProc, 'UserId').Value   := AUsersID;
    TApiStoredProc.Param(LProc, 'Language').Value := C_LANGUAGE;
    TApiStoredProc.Param(LProc, 'View').Value     := C_VIEW_CHOICES;
    LProc.Open;
    while not LProc.Eof do
    begin
      LKind := LProc.FieldByName('Kind').AsString;
      LTerm := TFactsheetTerm.Create(LProc.FieldByName('ID').AsInteger, LProc.FieldByName('Section').AsInteger,
        LProc.FieldByName('Name').AsString);
      if LKind = C_KIND_FEATURE then
        AData.Features := AData.Features + [LTerm]
      else if LKind = C_KIND_VIEW then
        AData.Views := AData.Views + [LTerm];
      LProc.Next;
    end;
  finally
    LProc.Free;
  end;
end;

procedure SaveResult(AProposalID: Integer; const AResult: TExtractionResult);
var
  LConnection: TFDConnection;
  LProc: TFDStoredProc;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LProc := TApiStoredProc.New(LConnection, C_SCHEMA, C_PROC_SAVE);
    try
      TApiStoredProc.Param(LProc, 'ProposalID').Value   := AProposalID;
      TApiStoredProc.Param(LProc, 'Status').Value       := AResult.Status;
      TApiStoredProc.Param(LProc, 'Content').Value      := AResult.Response.Text;
      TApiStoredProc.Param(LProc, 'Error').Value        := AResult.Error;
      TApiStoredProc.Param(LProc, 'Model').Value        := Copy(AResult.Response.Model, 1, C_MAX_MODEL);
      TApiStoredProc.Param(LProc, 'InputTokens').Value  := AResult.Response.InputTokens;
      TApiStoredProc.Param(LProc, 'OutputTokens').Value := AResult.Response.OutputTokens;
      TApiStoredProc.Param(LProc, 'DurationMs').Value   := AResult.DurationMs;
      LProc.Open;
    finally
      LProc.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

// Yalnızca end_turn ile biten ve JSON nesnesi olan yanıt kullanılır: yarım kalan yanıt eksik satır demektir.
procedure CheckResponse(var AResult: TExtractionResult);
var
  LJson: TJSONValue;
begin
  if AResult.Response.StopReason = C_AI_STOP_REFUSAL then
    AResult.Error := C_ERROR_REFUSED
  else if AResult.Response.StopReason = C_AI_STOP_MAX_TOKENS then
    AResult.Error := C_ERROR_TOO_LONG
  else if AResult.Response.StopReason = C_AI_STOP_END_TURN then
  begin
    LJson := TJSONObject.ParseJSONValue(AResult.Response.Text);
    try
      if LJson is TJSONObject then
      begin
        AResult.Status := C_STATUS_READY;
        AResult.Error  := '';
      end;
    finally
      LJson.Free;
    end;
  end;
end;

// Belgenin bir bölüm grubunu okutur. Yanıt boş ya da yarım kaldıysa bir kez daha okutur; token sayıları önceki
// okumaların üstüne eklenir (önbelleğe yazılan ve önbellekten okunanlar da girdidir). İkinci okuma da boşsa sonuç
// başarısızdır, yarımsa eldeki satırlar kullanılır.
procedure ReadPart(AJob: TExtractionJob; APart: Integer; var AResult: TExtractionResult);
var
  LAttempt: Integer;
  LBody: TStream;
  LInputTokens: Integer;
  LOutputTokens: Integer;
  LPdf: TBytesStream;
  LReading: TFactsheetReading;
  LRepeat: Boolean;
begin
  LAttempt      := 0;
  LInputTokens  := AResult.Response.InputTokens;
  LOutputTokens := AResult.Response.OutputTokens;
  LPdf := TBytesStream.Create(AJob.Pdf);
  try
    LBody := TFactsheetPrompt.BuildBody(AJob.Model, AJob.ServerFallback, AJob.Data, APart, LPdf);
  finally
    LPdf.Free;
  end;
  try
    repeat
      Inc(LAttempt);
      LRepeat        := False;
      AResult.Status := C_STATUS_FAILED;
      AResult.Error  := C_ERROR_FAILED;
      AResult.Response := TAiResponse.ParseStream(TClaudeApi.Send(AJob.ApiKey, LBody, C_TIMEOUT_SECONDS,
        AJob.ServerFallback));
      Inc(LInputTokens, AResult.Response.InputTokens + AResult.Response.CacheReadTokens +
        AResult.Response.CacheWriteTokens);
      Inc(LOutputTokens, AResult.Response.OutputTokens);
      TApiLog.Info(Format('Factsheet proposal %d: part %d/%d, reading %d, tokens in %d / cache write %d / ' +
        'cache read %d / out %d',
        [AJob.ProposalID, APart + 1, C_FACTSHEET_PART_COUNT, LAttempt, AResult.Response.InputTokens,
        AResult.Response.CacheWriteTokens, AResult.Response.CacheReadTokens, AResult.Response.OutputTokens]));
      AResult.Response.InputTokens  := LInputTokens;
      AResult.Response.OutputTokens := LOutputTokens;
      CheckResponse(AResult);
      if AResult.Status = C_STATUS_READY then
      begin
        LReading := TFactsheetPrompt.Reading(AResult.Response.Text);
        if LReading in [frEmpty, frPartial] then
        begin
          TApiLog.Warn(Format('Factsheet proposal %d: part %d, reading %d is not complete (%d characters)',
            [AJob.ProposalID, APart + 1, LAttempt, Length(AResult.Response.Text)]));
          LRepeat := LAttempt < C_MAX_READS;
          if LReading = frEmpty then
          begin
            AResult.Status := C_STATUS_FAILED;
            AResult.Error  := C_ERROR_FAILED;
          end;
        end;
      end;
    until not LRepeat;
  finally
    LBody.Free;
  end;
end;

// Belgeyi bölüm bölüm okutur ve yanıtları birleştirir. Bir bölüm okunamazsa eksik satırla devam edilmez.
procedure ReadDocument(AJob: TExtractionJob; var AResult: TExtractionResult);
var
  LPart: Integer;
  LParts: TArray<string>;
begin
  LPart := 0;
  repeat
    ReadPart(AJob, LPart, AResult);
    LParts := LParts + [AResult.Response.Text];
    Inc(LPart);
  until (LPart = C_FACTSHEET_PART_COUNT) or (AResult.Status <> C_STATUS_READY);
  if AResult.Status = C_STATUS_READY then
  begin
    AResult.Response.Text := TFactsheetPrompt.Merge(LParts);
    if TFactsheetPrompt.Reading(AResult.Response.Text) in [frEmpty, frNothing] then
    begin
      AResult.Status := C_STATUS_FAILED;
      AResult.Error  := C_ERROR_FAILED;
    end;
  end;
end;

procedure RunJob(AJob: TExtractionJob);
var
  LResult: TExtractionResult;
  LWatch: TStopwatch;
begin
  LWatch         := TStopwatch.StartNew;
  LResult        := Default(TExtractionResult);
  LResult.Status := C_STATUS_FAILED;
  LResult.Error  := C_ERROR_FAILED;
  try
    ReadDocument(AJob, LResult);
  except
    on E: EAiProviderBusy do
    begin
      LResult.Error := C_ERROR_BUSY;
      TApiLog.Warn(Format('Factsheet proposal %d: %s', [AJob.ProposalID, E.Message]));
    end;
    on E: EAiProviderAccount do
    begin
      LResult.Error := C_ERROR_ACCOUNT;
      TApiLog.Error(Format('Factsheet proposal %d: %s', [AJob.ProposalID, E.Message]));
    end;
    on E: Exception do
    begin
      // Önceki bölümden "hazır" kalmış olabilir.
      LResult.Status := C_STATUS_FAILED;
      LResult.Error  := C_ERROR_FAILED;
      TApiLog.Error(Format('Factsheet proposal %d: %s: %s', [AJob.ProposalID, E.ClassName, E.Message]));
    end;
  end;
  LResult.DurationMs := Integer(LWatch.ElapsedMilliseconds);
  try
    SaveResult(AJob.ProposalID, LResult);
    TApiLog.Info(Format('Factsheet proposal %d: status %d, stop %s, model %s, tokens in %d / out %d, %d ms',
      [AJob.ProposalID, LResult.Status, LResult.Response.StopReason, LResult.Response.Model,
      LResult.Response.InputTokens, LResult.Response.OutputTokens, LResult.DurationMs]));
  except
    // Yazılamazsa kayıt "okunuyor" kalır; yordam 30 dakika sonra başarısız sayar.
    on E: Exception do
      TApiLog.Error(Format('Factsheet proposal %d could not be saved: %s: %s', [AJob.ProposalID, E.ClassName,
        E.Message]));
  end;
end;

{ TFactsheetExtractor }

class function TFactsheetExtractor.Start(ASettings: TApiSettings; AUsersID: Integer; const ATerminal: string;
  AFactsheetID: Integer; AFileID: Integer): Integer;
var
  LConnection: TFDConnection;
  LJob: TExtractionJob;
  LProc: TFDStoredProc;
begin
  if (ASettings = nil) or (Trim(ASettings.AiApiKey) = '') then
    raise EAiNotConfigured.Create('AI is not configured');
  if TInterlocked.Increment(FRunning) > C_MAX_RUNNING then
  begin
    TInterlocked.Decrement(FRunning);
    raise EFactsheetExtractorBusy.Create('Other documents are being read. Please try again shortly.');
  end;
  LJob := TExtractionJob.Create;
  try
    LJob.ApiKey         := ASettings.AiApiKey;
    LJob.Model          := ASettings.AiFactsheetModel;
    LJob.ServerFallback := ASettings.AiServerFallback;
    LConnection := TApiDatabase.NewConnection;
    try
      ReadTerms(LConnection, AUsersID, LJob.Data);
      LProc := TApiStoredProc.New(LConnection, C_SCHEMA, C_PROC_START);
      try
        TApiStoredProc.Param(LProc, 'FactsheetID').Value  := AFactsheetID;
        TApiStoredProc.Param(LProc, 'FileID').Value       := AFileID;
        TApiStoredProc.Param(LProc, 'UserId').Value       := AUsersID;
        TApiStoredProc.Param(LProc, 'UserTerminal').Value := Copy(ATerminal, 1, C_MAX_USER_TERMINAL);
        LProc.Open;
        if LProc.Eof then
          raise Exception.CreateFmt('%s returned no result', [C_PROC_START]);
        LJob.ProposalID     := LProc.FieldByName('ProposalID').AsInteger;
        LJob.Data.HotelName := LProc.FieldByName('HotelName').AsString;
        LJob.Pdf            := LProc.FieldByName('Content').AsBytes;
      finally
        LProc.Free;
      end;
    finally
      LConnection.Free;
    end;
    Result := LJob.ProposalID;
    TApiLog.Info(Format('Factsheet proposal %d started: factsheet %d, file %d (%d bytes), user %d',
      [Result, AFactsheetID, AFileID, Length(LJob.Pdf), AUsersID]));
    TThread.CreateAnonymousThread(
      procedure
      begin
        try
          RunJob(LJob);
        finally
          LJob.Free;
          TInterlocked.Decrement(FRunning);
        end;
      end).Start;
  except
    LJob.Free;
    TInterlocked.Decrement(FRunning);
    raise;
  end;
end;

end.

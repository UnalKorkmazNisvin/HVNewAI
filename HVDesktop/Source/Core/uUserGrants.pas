unit uUserGrants;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

const
  // [system].[UsersGrants].[Grants] değerleri (CaptionID). Seviyeler kümülatiftir: küçük numara
  // daha yetkilidir ve kendisinden büyük numaraların işlemlerini de yapar.
  C_GRANT_ADMIN      = 10439;
  C_GRANT_SUPERVISOR = 10440;
  C_GRANT_DELETE     = 10441;
  C_GRANT_UPDATE     = 10442;
  C_GRANT_CREATE     = 10443;
  C_GRANT_READ       = 10444;
  // Rapor seviyeleri: büyük numara bir öncekini kapsar.
  C_REPORT_PREVIEW   = 10445;
  C_REPORT_EXPORT    = 10446;
  C_REPORT_PERSONAL  = 10447;

  /// Tag değeri verilmemiş form: yetki kontrolü yapılmaz.
  C_NO_FORM = 0;
  /// Sunucudan Form = 0 satırı gelirse "tüm formlar" demektir: tam yetkili profildeki kullanıcı
  /// ([system].[IsSuperUser]). Formun kendi satırı yoksa bu satır geçerli olur.
  C_ALL_FORMS = 0;

type
  TGrantAction = (gaRead, gaCreate, gaUpdate, gaDelete, gaSupervise, gaAdmin);

  /// Bir form ya da rapor için kullanıcının geçerli yetkisi.
  TFormGrant = record
    FormID: Integer;
    SysType: Integer;
    ProductID: Integer;
    ModuleID: Integer;
    /// Grants kolonu: C_GRANT_... (form) ya da C_REPORT_... (rapor satırı).
    Level: Integer;
    /// Delete kolonu; sunucudan geldiği gibi tutulur.
    DeleteLevel: Integer;
    /// Reports kolonu: formun rapor çıktıları için C_REPORT_... seviyesi.
    ReportLevel: Integer;
    function Can(AAction: TGrantAction): Boolean;
    function CanPreview: Boolean;
    function CanExport: Boolean;
    function CanSeePersonalData: Boolean;
  end;

  /// Oturum açan kullanıcının yetkileri. Girişten sonra sunucudan bir kez yüklenir
  /// (THVApiClient.GetGrants -> LoadFromJson) ve uygulamanın her yerinden okunur:
  ///
  ///   if TUserGrants.Can(C_FORM_RESERVATION, gaUpdate) then ...
  ///   btnExport.Enabled := TUserGrants.Grant(C_FORM_RESERVATION).CanExport;
  ///
  /// FormID formların Tag özelliğinde durur ([system].[System].[SystemID]; başlık da oradan gelir):
  ///   TUserGrants.Can(Tag, gaUpdate)
  /// Listede olmayan form için hiçbir yetki yoktur. TfrmBaseEdit'ten türeyen formlarda Tag vermek
  /// yeterlidir; New / Update / Delete düğmeleri kendiliğinden ayarlanır.
  /// Buradaki kontrol arayüz içindir; asıl kontrol sunucudadır ([system].[RequireGrant]).
  /// LoadFromJson ve Clear ana thread'den çağrılır.
  TUserGrants = class
  strict private
    class var FItems: TDictionary<Integer, TFormGrant>;
    class constructor Create;
    class destructor Destroy;
  public
    /// Sunucu yanıtını yükler: {"items":[[Form, SysType, Product, Module, Grants, Delete, Reports], ...]}
    class procedure LoadFromJson(const AJson: string); static;
    class procedure Clear; static;
    class function Count: Integer; static;
    class function TryGet(AFormID: Integer; out AGrant: TFormGrant): Boolean; static;
    /// Form listede yoksa yetkisiz (Level = 0) bir kayıt döner.
    class function Grant(AFormID: Integer): TFormGrant; static;
    class function Can(AFormID: Integer; AAction: TGrantAction): Boolean; static;
    /// Formu açma (okuma) yetkisi.
    class function CanOpen(AFormID: Integer): Boolean; static;
  end;

implementation

uses
  System.JSON;

const
  C_REQUIRED_LEVEL: array[TGrantAction] of Integer =
    (C_GRANT_READ, C_GRANT_CREATE, C_GRANT_UPDATE, C_GRANT_DELETE, C_GRANT_SUPERVISOR, C_GRANT_ADMIN);

  // Yanıt satırındaki alan sırası
  C_COL_FORM    = 0;
  C_COL_SYSTYPE = 1;
  C_COL_PRODUCT = 2;
  C_COL_MODULE  = 3;
  C_COL_GRANTS  = 4;
  C_COL_DELETE  = 5;
  C_COL_REPORTS = 6;
  C_COL_COUNT   = 7;

{ TFormGrant }

function TFormGrant.Can(AAction: TGrantAction): Boolean;
begin
  Result := (Level >= C_GRANT_ADMIN) and (Level <= C_REQUIRED_LEVEL[AAction]);
end;

// Rapor satırında seviye Grants kolonundadır; form satırında Reports kolonundadır.
function EffectiveReportLevel(const AGrant: TFormGrant): Integer;
begin
  if (AGrant.Level >= C_REPORT_PREVIEW) and (AGrant.Level <= C_REPORT_PERSONAL) then
    Result := AGrant.Level
  else if (AGrant.ReportLevel >= C_REPORT_PREVIEW) and (AGrant.ReportLevel <= C_REPORT_PERSONAL) then
    Result := AGrant.ReportLevel
  else
    Result := 0;
end;

function TFormGrant.CanPreview: Boolean;
begin
  Result := EffectiveReportLevel(Self) >= C_REPORT_PREVIEW;
end;

function TFormGrant.CanExport: Boolean;
begin
  Result := EffectiveReportLevel(Self) >= C_REPORT_EXPORT;
end;

function TFormGrant.CanSeePersonalData: Boolean;
begin
  Result := EffectiveReportLevel(Self) >= C_REPORT_PERSONAL;
end;

{ TUserGrants }

class constructor TUserGrants.Create;
begin
  FItems := TDictionary<Integer, TFormGrant>.Create;
end;

class destructor TUserGrants.Destroy;
begin
  FItems.Free;
end;

class procedure TUserGrants.Clear;
begin
  FItems.Clear;
end;

class function TUserGrants.Count: Integer;
begin
  Result := FItems.Count;
end;

class procedure TUserGrants.LoadFromJson(const AJson: string);
var
  LGrant: TFormGrant;
  LItem: TJSONValue;
  LItems: TJSONValue;
  LRoot: TJSONValue;
  LRow: TJSONArray;
begin
  FItems.Clear;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LRoot is TJSONObject) then
      raise EArgumentException.Create('Grants: unexpected response from the server');
    LItems := TJSONObject(LRoot).FindValue('items');
    if not (LItems is TJSONArray) then
      raise EArgumentException.Create('Grants: unexpected response from the server');
    for LItem in TJSONArray(LItems) do
    begin
      if (LItem is TJSONArray) and (TJSONArray(LItem).Count >= C_COL_COUNT) then
      begin
        LRow               := TJSONArray(LItem);
        LGrant.FormID      := LRow.Items[C_COL_FORM].GetValue<Integer>;
        LGrant.SysType     := LRow.Items[C_COL_SYSTYPE].GetValue<Integer>;
        LGrant.ProductID   := LRow.Items[C_COL_PRODUCT].GetValue<Integer>;
        LGrant.ModuleID    := LRow.Items[C_COL_MODULE].GetValue<Integer>;
        LGrant.Level       := LRow.Items[C_COL_GRANTS].GetValue<Integer>;
        LGrant.DeleteLevel := LRow.Items[C_COL_DELETE].GetValue<Integer>;
        LGrant.ReportLevel := LRow.Items[C_COL_REPORTS].GetValue<Integer>;
        FItems.AddOrSetValue(LGrant.FormID, LGrant);
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

class function TUserGrants.TryGet(AFormID: Integer; out AGrant: TFormGrant): Boolean;
begin
  Result := FItems.TryGetValue(AFormID, AGrant);
  if not Result then
  begin
    // Tam yetkili kullanıcı: tek satır tüm formlar için geçerlidir.
    Result := FItems.TryGetValue(C_ALL_FORMS, AGrant);
    if Result then
      AGrant.FormID := AFormID;
  end;
end;

class function TUserGrants.Grant(AFormID: Integer): TFormGrant;
begin
  if not TryGet(AFormID, Result) then
  begin
    Result        := Default(TFormGrant);
    Result.FormID := AFormID;
  end;
end;

class function TUserGrants.Can(AFormID: Integer; AAction: TGrantAction): Boolean;
begin
  Result := Grant(AFormID).Can(AAction);
end;

class function TUserGrants.CanOpen(AFormID: Integer): Boolean;
begin
  Result := Can(AFormID, gaRead);
end;

end.

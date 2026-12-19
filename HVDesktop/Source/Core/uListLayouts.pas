unit uListLayouts;

interface

type
  /// Liste ekranlarında kullanıcının gizlediği sütunlar. Dosya: %AppData%\HappyVerse\Desktop\list-layouts.json.
  /// Aynı Windows hesabında birden çok HappyVerse kullanıcısı oturum açabildiği için kayıtlar kullanıcı adına
  /// göre ayrılır: { "<kullanıcı>": { "<liste anahtarı>": ["FieldA", "FieldB"] } }.
  /// Dosya okunamaz ya da yazılamazsa liste tüm sütunlarla açılır; hata yalnızca loglanır.
  TListLayouts = class
  public
    /// AJson içinden kullanıcının o listede gizlediği alanlar (bulunamazsa boş).
    class function ReadHidden(const AJson: string; const AUser: string; const AKey: string): TArray<string>; static;
    /// AJson'a kullanıcının o listedeki gizli alanlarını yazar ve yeni JSON'u döner; boş liste kaydı siler.
    class function WriteHidden(const AJson: string; const AUser: string; const AKey: string;
      const AFields: TArray<string>): string; static;
    class function HiddenFields(const AUser: string; const AKey: string): TArray<string>; static;
    class procedure SetHiddenFields(const AUser: string; const AKey: string; const AFields: TArray<string>); static;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  uClientLog,
  uClientPaths;

const
  C_FILE_NAME = 'list-layouts.json';

function LayoutFile: string;
begin
  Result := ClientDataFolder + C_FILE_NAME;
end;

function UserKey(const AUser: string): string;
begin
  Result := AnsiLowerCase(Trim(AUser));
end;

class function TListLayouts.ReadHidden(const AJson: string; const AUser: string; const AKey: string): TArray<string>;
var
  LFields: TJSONValue;
  LItem: TJSONValue;
  LJson: TJSONValue;
  LUser: TJSONValue;
begin
  Result := nil;
  if Trim(AJson) = '' then
    Exit;
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) then
      Exit;
    LUser := TJSONObject(LJson).GetValue(UserKey(AUser));
    if not (LUser is TJSONObject) then
      Exit;
    LFields := TJSONObject(LUser).GetValue(AKey);
    if not (LFields is TJSONArray) then
      Exit;
    for LItem in TJSONArray(LFields) do
    begin
      if LItem is TJSONString then
        Result := Result + [LItem.Value];
    end;
  finally
    LJson.Free;
  end;
end;

class function TListLayouts.WriteHidden(const AJson: string; const AUser: string; const AKey: string;
  const AFields: TArray<string>): string;
var
  LArray: TJSONArray;
  LField: string;
  LJson: TJSONValue;
  LRoot: TJSONObject;
  LUser: TJSONObject;
  LValue: TJSONValue;
begin
  LJson := nil;
  if Trim(AJson) <> '' then
    LJson := TJSONObject.ParseJSONValue(AJson);
  // Bozuk ya da beklenmeyen içerik baştan kurulur.
  if not (LJson is TJSONObject) then
  begin
    LJson.Free;
    LJson := TJSONObject.Create;
  end;
  try
    LRoot  := TJSONObject(LJson);
    LValue := LRoot.GetValue(UserKey(AUser));
    if LValue is TJSONObject then
      LUser := TJSONObject(LValue)
    else
    begin
      LRoot.RemovePair(UserKey(AUser)).Free;
      LUser := TJSONObject.Create;
      LRoot.AddPair(UserKey(AUser), LUser);
    end;
    LUser.RemovePair(AKey).Free;
    if Length(AFields) > 0 then
    begin
      LArray := TJSONArray.Create;
      LUser.AddPair(AKey, LArray);
      for LField in AFields do
        LArray.Add(LField);
    end;
    Result := LRoot.ToJSON;
  finally
    LJson.Free;
  end;
end;

class function TListLayouts.HiddenFields(const AUser: string; const AKey: string): TArray<string>;
begin
  Result := nil;
  try
    if TFile.Exists(LayoutFile) then
      Result := ReadHidden(TFile.ReadAllText(LayoutFile, TEncoding.UTF8), AUser, AKey);
  except
    on E: Exception do
      TClientLog.Error('List layout could not be read: ' + E.Message);
  end;
end;

class procedure TListLayouts.SetHiddenFields(const AUser: string; const AKey: string; const AFields: TArray<string>);
var
  LJson: string;
begin
  try
    LJson := '';
    if TFile.Exists(LayoutFile) then
      LJson := TFile.ReadAllText(LayoutFile, TEncoding.UTF8);
    TFile.WriteAllText(LayoutFile, WriteHidden(LJson, AUser, AKey, AFields), TEncoding.UTF8);
  except
    on E: Exception do
      TClientLog.Error('List layout could not be saved: ' + E.Message);
  end;
end;

end.

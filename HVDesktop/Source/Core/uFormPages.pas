unit uFormPages;

interface

type
  /// Bir form kaydının ([system].[System], Type 1013) istemcide açtığı ekran.
  ///   FormID      form kaydının numarası (yan menü öğesi ve yetki bu numarayladır)
  ///   Entity      sunucudaki tablo adı ('excursions', 'commons', ...)
  ///   RecordType  tablonun alt türü (0: alt türü yok)
  TFormPage = record
    FormID: Integer;
    Entity: string;
    RecordType: Integer;
  end;

  /// Form numarası -> ekran eşlemesi. Eşleme sunucudadır ([system].[ScreenPages], Ö3): oturum açılınca
  /// TScreenDefs.Load ile okunur. Menü öğesi form numarasını taşır, açılacak ekran buradan bulunur. Yeni bir ekran
  /// yazıldığında satırı [system].[ScreenPages] tablosuna yeni numaralı bir SQL script'iyle eklenir; listede olmayan
  /// form menüde görünür ama "henüz hazır değil" bilgisiyle açılır.
  /// Kullanım:
  ///   if TFormPages.TryFind(LFormID, LPage) then ...
  TFormPages = class
  public
    class function TryFind(AFormID: Integer; out APage: TFormPage): Boolean; static;
    /// Tablonun (AEntity) alt türünü (ARecordType) açan ilk ekran; ör. bildirimden kaydın formunu bulmak için.
    class function TryFindEntity(const AEntity: string; ARecordType: Integer; out APage: TFormPage): Boolean; static;
    /// Listenin tamamı.
    class function Pages: TArray<TFormPage>; static;
  end;

implementation

uses
  System.SysUtils,
  uScreenDefs;

class function TFormPages.TryFind(AFormID: Integer; out APage: TFormPage): Boolean;
var
  LPage: TFormPage;
begin
  Result := False;
  APage  := Default(TFormPage);
  if AFormID <= 0 then
    Exit;
  for LPage in TScreenDefs.Pages do
  begin
    if LPage.FormID = AFormID then
    begin
      APage := LPage;
      Exit(True);
    end;
  end;
end;

class function TFormPages.TryFindEntity(const AEntity: string; ARecordType: Integer; out APage: TFormPage): Boolean;
var
  LPage: TFormPage;
begin
  Result := False;
  APage  := Default(TFormPage);
  for LPage in TScreenDefs.Pages do
  begin
    if SameText(LPage.Entity, AEntity) and (LPage.RecordType = ARecordType) then
    begin
      APage := LPage;
      Exit(True);
    end;
  end;
end;

class function TFormPages.Pages: TArray<TFormPage>;
begin
  Result := TScreenDefs.Pages;
end;

end.

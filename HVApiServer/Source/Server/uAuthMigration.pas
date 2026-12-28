unit uAuthMigration;

interface

type
  /// [system].[Users].Password içindeki eski MD5 değerlerini PBKDF2 ile sarıp auth.UserCredential'a taşır.
  /// Kimse parola sıfırlamak zorunda kalmaz; kullanıcı ilk başarılı girişinde kayıt doğrudan
  /// PBKDF2(parola) biçimine yükseltilir. Tekrar çalıştırılabilir: yalnızca kaydı olmayanları işler.
  /// Çağırmadan önce TApiDatabase.Configure ve TApiRuntime.Initialize yapılmış olmalıdır.
  TAuthMigration = class
  public
    class function ImportLegacyPasswords: Integer; static;
  end;

implementation

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  uApiDatabase,
  uApiLog,
  uApiRuntime,
  uAuthRepository;

class function TAuthMigration.ImportLegacyPasswords: Integer;
var
  LConnection: TFDConnection;
  LRepository: TAuthRepository;
  LUser: TAuthLegacyUser;
  LUsers: TArray<TAuthLegacyUser>;
begin
  Result      := 0;
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LUsers := LRepository.ListLegacyUsers;
      for LUser in LUsers do
      begin
        LRepository.SaveCredential(LUser.UsersID, TApiRuntime.Hasher.Hash(LUser.LegacyPassword),
          C_SCHEME_LEGACY_MD5, False);
        Inc(Result);
      end;
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  TApiLog.Info(Format('Legacy password import: %d user(s) processed', [Result]));
end;

end.

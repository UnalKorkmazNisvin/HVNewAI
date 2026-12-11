unit GrantService;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Oturum açan kullanıcının yetkileri ([system].[UsersGrants]). İstemci girişten sonra bir kez çağırır
  /// ve formlarda düğmeleri buna göre açar. Kullanıcı yalnızca kendi yetkilerini okuyabilir: kullanıcı
  /// numarası token'dan alınır, parametre olarak verilmez.
  ///
  /// Yanıt (application/json):
  ///   {"format":1,"items":[[Form, SysType, Product, Module, Grants, Delete, Reports], ...]}
  ///   Grants: 10439 Admin, 10440 Supervisor, 10441 Delete, 10442 Update, 10443 Create, 10444 Read
  ///   Rapor satırlarında (SysType 1014): 10445 Preview, 10446 Export, 10447 Personal Data
  ///   Listede olmayan form için yetki yoktur.
  [ServiceContract]
  [Route('grants')]
  IGrantService = interface(IInvokable)
    ['{6B0E3C52-9C1D-4E0B-8F5A-2D7A1B94C3E6}']
    [Authorize]
    [HttpGet, Route('')]
    function GetGrants: TStream;
    /// Form ve rapor listesi ([system].[System], Type 1013 form, 1014 rapor): GET grants/forms?Language=TR
    /// Formun numarası istemcide formun Tag değeridir; başlık, ipucu ve ikon buradan gelir.
    /// Yanıt: {"language":"TR","items":[[SystemID, Type, IconID, Level, "NameEN", "NameUser", "HintEN", "HintUser"], ...]}
    [Authorize]
    [HttpGet, Route('forms')]
    function GetForms(Language: string): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IGrantService));

end.

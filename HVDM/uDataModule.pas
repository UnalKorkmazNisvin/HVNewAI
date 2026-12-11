{******************************************************************************}
{                                                                              }
{      Happyverse AI Enterprise for Travel Industry                            }
{                                                                              }
{                                                                              }
{      Happyverse  Main Data Module Form                                       }
{                                                                              }
{                                                                              }
{      Copyright © 2022, 2029 Nisvin Teknoloji A.Þ.  Antalya, Türkiye          }
{                      All rights reserved.                                    }
{                                                                              }
{******************************************************************************}

// 2022-05-15 - Created

unit uDataModule;

interface

uses
  System.SysUtils, System.Classes, FireDAC.Stan.Intf, FireDAC.Stan.Option,
  FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS, FireDAC.Phys.Intf,
  FireDAC.DApt.Intf, FireDAC.Stan.StorageBin, Data.DB, FireDAC.Comp.DataSet,
  FireDAC.Comp.Client, FireDAC.Stan.StorageJSON, FireDAC.Stan.StorageXML,
  FireDAC.Stan.ExprFuncs, FireDAC.Phys.SQLiteDef, FireDAC.UI.Intf,
  FireDAC.Stan.Def, FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Phys,
  FireDAC.Phys.SQLite, FireDAC.VCLUI.Wait, FireDAC.DApt, System.Variants,
  FireDAC.Phys.SQLiteVDataSet, FireDAC.Comp.BatchMove.Text, System.IOUtils,
  FireDAC.Comp.BatchMove, FireDAC.Comp.BatchMove.DataSet, System.StrUtils,
  FireDAC.Phys.SQLiteWrapper.Stat, FireDAC.Phys.MSSQL, FireDAC.Phys.MSSQLDef,
  FireDAC.Phys.ODBCBase, FireDAC.Comp.UI,
  Vcl.BaseImageCollection,
  Vcl.Dialogs, Vcl.Forms,
  HVCursorHandler,
  HappyVerseSettings,
  HappyVerseSettingsHandler,
  JclSysInfo, JclFileUtils,
  JsonDataObjects,
  CaptionService,
  Generics.Collections,
  SVGIconImageCollection, System.ImageList, Vcl.ImgList, Vcl.Controls,
  SVGIconImageListBase, SVGIconVirtualImageList, FireDAC.Comp.BatchMove.JSON,
  REST.Types, REST.Response.Adapter, REST.Client, Data.Bind.Components,
  Data.Bind.ObjectScope, SVGIconImageList, Vcl.VirtualImageList,
  TMS.TMSFNCCustomDataLink, TMS.TMSFNCDataLinkJSON, TMS.TMSFNCDataSet,
  Aurelius.Bind.BaseDataset, Aurelius.Bind.Dataset;

type
  THVActiveUser = class(TObject)
  private
    FCode: string;
    FUserCore: Integer;
    FUserid: string;
    FPassword: AnsiString;
    FUsername: String;
    FLanguageId: Smallint;
    FLanguageText: String;
    FUserTheme: string;
    FMacaddress: string;
    FTerminalName: String;
    FProfileImage: String;
    FLoggedOn: TDateTime;
    FLoginMessage: String;
    FIsBirthday: Boolean;
    FSession: Integer;
    FIsHVAdmin: Smallint;
    FLoginStatus: Smallint;
    FHVBuild: String;
    FLoginCompany: String;
    FLoginModule: String;
    FConnectionId: String;
    FConnectionConns: String;
    FConnectionName: String;
    FConnectionType: String;
    FConnectionServer: String;
    FConnectionDB: String;
    FExtConnection: Boolean;
    FExtConnType: String;
    FReportFooter: String;
    FLogoPath: String;
    FReportPath: String;
    FPicturePath: String;
    FUserGender: String;
    FUserGroup: String;
    FUserType: Smallint;
    FRequestType: Smallint;
    FUserAvatar: Smallint;
  public
    property Code: string read FCode write FCode;
    property UserCore: Integer read FUserCore write FUserCore;
    property Userid: string read FUserid write FUserid;
    property Username: string read FUsername write FUsername;
    property Password: AnsiString read FPassword write FPassword;
    property LanguageId: Smallint read FLanguageId write FLanguageId;
    property LanguageText: string read FLanguageText write FLanguageText;
    property UserTheme: string read FUserTheme write FUserTheme;
    property Macaddress: string read FMacaddress write FMacaddress;
    property TerminalName: string read FTerminalName write FTerminalName;
    property ProfileImage: string read FProfileImage write FProfileImage;
    property LoggedOn: TDateTime read FLoggedOn write FLoggedOn;
    property LoginMessage: string read FLoginMessage write FLoginMessage;
    property IsBirthday: Boolean read FIsBirthday write FIsBirthday;
    property Session: Integer read FSession write FSession;
    property IsHVAdmin: Smallint read FIsHVAdmin write FIsHVAdmin;
    property LoginStatus: Smallint read FLoginStatus write FLoginStatus;
    property HVBuild: string read FHVBuild write FHVBuild;
    property LoginCompany: string read FLoginCompany write FLoginCompany;
    property LoginModule: string read FLoginModule write FLoginModule;
    property ConnectionId: string read FConnectionId write FConnectionId;
    property ConnectionConns: string read FConnectionConns write FConnectionConns;
    property ConnectionName: string read FConnectionName write FConnectionName;
    property ConnectionType: string read FConnectionType write FConnectionType;
    property ConnectionServer: string read FConnectionServer write FConnectionServer;
    property ConnectionDB: string read FConnectionDB write FConnectionDB;
    property ExtConnection: Boolean read FExtConnection write FExtConnection;
    property ExtConnType: string read FExtConnType write FExtConnType;
    property ReportFooter: string read FReportFooter write FReportFooter;
    property LogoPath: string read FLogoPath write FLogoPath;
    property ReportPath: string read FReportPath write FReportPath;
    property PicturePath: string read FPicturePath write FPicturePath;
    property UserGender: string read FUserGender write FUserGender;
    property UserGroup: string read FUserGroup write FUserGroup;
    property UserType: Smallint read FUserType write FUserType;
    property RequestType: Smallint read FRequestType write FRequestType;
    property UserAvatar: Smallint read FUserAvatar write FUserAvatar;
    constructor Create();
    destructor Destroy();  override;
  published
    function CheckFields(): Boolean;
    function Login(): Boolean;
    function Logout(): Boolean;
  end;

type
  THVSystemInfo = class(TObject)
  private
    FLocalComputerName: string;
    FLocalUserName: string;
    FVolumeSerialNumber: string;
    FIPAddress: String;
    FDomainName: String;
    FMacAddresses: String;
    FOSVersionString: string;
    FBuildNumber: String;
    FProductName : String;
    FVersion: String;
    FCopyright: String;
    FCompanyName: String;
    FTruvaRunPath: String;
    FDescription: String;
  public
    property LocalComputerName: string read FLocalComputerName write FLocalComputerName;
    property LocalUserName: string read FLocalUserName write FLocalUserName;
    property VolumeSerialNumber: string read FVolumeSerialNumber write FVolumeSerialNumber;
    property IPAddress: String read FIPAddress write FIPAddress;
    property DomainName: String read FDomainName write FDomainName;
    property MacAddresses: String read FMacAddresses write FMacAddresses;
    property OSVersionString: string read FOSVersionString write FOSVersionString;
    property BuildNumber: string read FBuildNumber write FBuildNumber;
    property ProductName: string read FProductName write FProductName;
    property Version: string read FVersion write FVersion;
    property Copyright: string read FCopyright write FCopyright;
    property CompanyName: string read FCompanyName write FCompanyName;
    property TruvaRunPath: string read FTruvaRunPath write FTruvaRunPath;
    property Description: string read FDescription write FDescription;
    constructor Create();
    destructor Destroy();  override;
  published

  end;

type
  TfDataModule = class(TDataModule)
    fmtLabels: TFDMemTable;
    svl1132: TSVGIconVirtualImageList;
    svc1101: TSVGIconImageCollection;
    svl1124: TSVGIconVirtualImageList;
    SVGIconImageCollection2: TSVGIconImageCollection;
    SVGIconVirtualImageList1: TSVGIconVirtualImageList;
    SVGIconVirtualImageList2: TSVGIconVirtualImageList;
    svl1116: TSVGIconVirtualImageList;
    fod1001: TFileOpenDialog;
    rsc1001: TRESTClient;
    req1001: TRESTRequest;
    res1001: TRESTResponse;
    rda1001: TRESTResponseDataSetAdapter;
    fmt1001: TFDMemTable;
    fmtLabelGroups: TFDMemTable;
    fmtLabelGroupItems: TFDMemTable;
    fmtLabelSets: TFDMemTable;
    fsd1001: TSaveDialog;
    SVGIconVirtualImageList3: TSVGIconVirtualImageList;
    SVGIconImageCollection1: TSVGIconImageCollection;
    SVGIconImageCollection3: TSVGIconImageCollection;
    SVGIconImageList1: TSVGIconImageList;
    FDStanStorageJSONLink1: TFDStanStorageJSONLink;
    FDBatchMove1: TFDBatchMove;
    FDBatchMoveJSONWriter1: TFDBatchMoveJSONWriter;
    FDBatchMoveDataSetWriter1: TFDBatchMoveDataSetWriter;
    FDTableAdapter1: TFDTableAdapter;
    ads1101: TAureliusDataset;
    tds1001: TTMSFNCDataSet;
    procedure DataModuleCreate(Sender: TObject);
  private
    { Private declarations }
  public
    { Public declarations }
    procedure InitializeDatabase;
    function InitializeConnection(AConnection : String) : String;
 end;
 function JSONToMemTable(QueryResult: TStream): TFDMemTable;

var
  fDataModule: TfDataModule;
  TSFormBaseType : Smallint;
  TSFormDefMain, TSFormDefItem : Integer;
  HVFormBaseType : Smallint;
  HVFormRefID, HVFormDefID, HVSelID, HVSelIcon : Integer;
  HVFormRefDate : TDate;
  HVAccountCode,HVAccountName : String;
  HVReferenceID, HVContractID, HVItemID,HVAccountID,

  HVKeepsInvoiceID, HVKeepsRegionID, HVKeepsInvoTypeID, HVKeepsOperatorID, HVKeepsHotelID, HVKeepsBookingID, HVKeepsHotelsID,
  HVKeepsCompanyAccID, HVKeepsCompanyRefID, HVKeepsCompanyID,HVKeepsPageID,HVKeepsInvoiceTypes:Integer;
  HVKeepsInvoiceDate, HVKeepsDate: TDate;
  HVHotelName, HVOperatorName, HVVoucher, HVClientName, HVClients, HVClientAges  : String;
  HVBookingID, HVOperatorID, HVHotelID, HVGuideID, HVOperatorIcon, HVHotelIcon, HVHotelsID, HVClientID : Integer;
  HVAdult, HVChild, HVInfant, HVRooms, HVNights : Smallint;

  tblHasBalance : Boolean;
  TSFormBaseItem : String;
  HVParameters, HVSelCode, HVSelName : String;
  tshSettings   : THappyVerseSettings;
  tsiSysInfo    : THVSystemInfo;
  tslStyleList  : TStringList;
  tslSerialList : TStringList;

  tslSystemTypes : TStringList;
  tslCommonTypes : TStringList;
  tslFinancialTypes : TStringList;
  tslGeographicalTypes : TStringList;

  tshActiveUser : THVActiveUser;
  vstValue,
  vstPictureTruva,
  vstPictureReport,
  vstPictureActive :String;


  TSLabels : TList<THVCaption>;
  TSLabelGroups : TList<THVCaption>;
  TSLabelGroupItems : TList<THVCaption>;
  TSLabelSets : TList<THVCaption>;
//  TSLanguages : TList<THVLanguage>;

  TSMessages : TList<THVCaption>;
  TSMessageGroups : TList<THVCaption>;
  TSMessageGroupItems : TList<THVCaption>;

implementation

{%CLASSGROUP 'Vcl.Controls.TControl'}
{$R *.dfm}


constructor THVActiveUser.Create;
begin
  inherited;
  FCode             := '';
  FUserCore         := -1;
  FUserid           := '';
  FPassword         := '';
  FUsername         := '';
  FLanguageId       := -1;
  FLanguageText     := 'en';
  FUserTheme        := 'Lilac';
  FMacaddress       := '';
  FTerminalName     := '';
  FProfileImage     := '';
  FLoggedOn         := Now;
  FLoginMessage     := '';
  FIsBirthday       := False;
  FSession          := -1;
  FIsHVAdmin     := -1;
  FLoginStatus      := -1;
  FHVBuild       := '';
  FLoginCompany     := '';
  FLoginModule      := '';
  FConnectionId     := '';
  FConnectionConns  := '';
  FConnectionName   := '';
  FConnectionType   := '';
  FConnectionServer := '';
  FConnectionDB     := '';
  FExtConnection    := False;
  FExtConnType      := '';
  FReportFooter     := '';
  FLogoPath         := '';
  FReportPath       := '';
  FPicturePath      := '';
  FUserGender       := '';
  FUserGroup        := '';
  FUserType         := -1;
  FRequestType      := -1;
  FUserAvatar       := -1;
end;

destructor THVActiveUser.Destroy;
begin
//
end;

function JSONToMemTable(QueryResult: TStream): TFDMemTable;
//  var OList : TJsonObject;
begin
//  OList  := TJsonObject.Parse(QueryResult.ToString) as TJsonObject;
  Result := TFDMemTable.Create(nil);
  Result.LoadFromStream(QueryResult, sfJSON);
  Result.First;
//  while not Result.Eof do
//  begin
//    Result.Next;
//  end;
end;


function THVActiveUser.CheckFields():  Boolean;
  var smiError : Smallint;
begin
  Result   :=  False;
  smiError := 0;
  if FRequestType = 1 then
  begin
    if (FCode = '')     then smiError := 1 else
    if (FPassword = '') then smiError := 2;
    Result :=  (FCode <> '') and (FPassword <> '');
  end else if FRequestType = 3 then
  begin
    if (FUserid   = '') then smiError := 11 else
    if (FSession <=  0) then smiError := 12;
    Result :=  (FUserid <> '') and (FSession >= 1);
  end;
  case smiError of
     1 : ShowMessage('UserCode is missing!!');
     2 : ShowMessage('Password is missing!!');
    11 : ShowMessage('User id is missing!!');
    12 : ShowMessage('Session id is missing!!');
  end;
end;

function THVActiveUser.Login(): Boolean;
  var smiError : Smallint;
      tstExternalConn, tstExternalType, strPassword : AnsiString;
begin
  tstExternalConn := '';
  AutoCursor(crHourGlass);
  Result := False;
  FExtConnection          := False;
  try
    if (ConnectionName <> '') and (ConnectionConns <> '') then
    begin
    end;
  finally
    try
      Result   := smiError = 1;
      if not Result then
      begin
        case smiError of
           4 : ShowMessage('Module permission is not found!!');
           5 : ShowMessage('User session count is over!!');
        end;
        FLoginMessage := 'HappyVerse RestServer connection is not established...  ' +Chr(10) + Chr(13) +
        '> Rest Server : ' + tshActiveUser.ConnectionConns + ' > DB Server : '+ tshActiveUser.ConnectionServer + ' > DB Name : '+ tshActiveUser.ConnectionDB;
      end else
      begin
        FLoginMessage := 'HappyVerse RestServer connection is established...  ' +Chr(10) + Chr(13) +
        '> Rest Server : ' + tshActiveUser.ConnectionConns + ' > DB Server : '+ tshActiveUser.ConnectionServer + ' > DB Name : '+ tshActiveUser.ConnectionDB;
        tshSettings.ServerUserName := FCode;
        tshSettings.ServerPassword := FPassword;
        tshSettings.LicenseKey     := FConnectionName;
        FTerminalName              := tsiSysInfo.LocalComputerName;
        FProfileImage              := '';
        FLoggedOn                  := Now;
        FHVBuild                   := tsiSysInfo.BuildNumber;
        FReportFooter              := FUsername + ', ' + FTerminalName + ', ' + FHVBuild;
        vstPictureTruva      := FLogoPath + '\' + FPicturePath;
        vstPictureReport     := FLogoPath + '\' + FReportPath;
        vstPictureActive     := FLogoPath + '\' + FReportPath;
        if tshSettings.ServerHosts[10] = '1' then
        begin
          tstExternalConn := tshSettings.ServerUrls[10];
          tstExternalType := tshSettings.ServerUrls[10];
        end else if tshSettings.ServerHosts[11] = '1' then
        begin
          tstExternalConn := tshSettings.ServerUrls[11];
          tstExternalType := tshSettings.ServerUrls[11];
        end;
      end;
    except
      Result := False;
    end;
  end;
end;

function THVActiveUser.Logout(): Boolean;
  var smiError : Smallint;
begin
  AutoCursor(crHourGlass);
  Result := False;
  try
//    TSDM0000.SDS1.Close;
//    TSDM0000.SDS1.SQL.Clear;
//    TSDM0000.SDS1.SQL.Add(' EXEC [dbo].[tspTruvaUsers] :pinTruvaUsers, :pinTruvaLangs,');
//    TSDM0000.SDS1.SQL.Add(' :pinTruvaStyle, :psiTruvaIcons, :pvcTruvaNames,');
//    TSDM0000.SDS1.SQL.Add(' :pvcTruvaPwcur, :pvcTruvaPwnew, :pvcTruvaTerml,');
//    TSDM0000.SDS1.SQL.Add(' :pvcTruvaParam, :pvcTruvaLangs, :pvcTruvaReque');
//    TSDM0000.SDS1.Params.ParamByName('pinTruvaUsers').AsInteger := FUserCore;
//    TSDM0000.SDS1.Params.ParamByName('pinTruvaLangs').AsInteger := 0;
//    TSDM0000.SDS1.Params.ParamByName('psiTruvaIcons').AsInteger := 0;
//    TSDM0000.SDS1.Params.ParamByName('pinTruvaStyle').AsInteger := FSession;
//    TSDM0000.SDS1.Params.ParamByName('pvcTruvaNames').AsString  := FCode;
//    TSDM0000.SDS1.Params.ParamByName('pvcTruvaPwcur').AsString  := '';
//    TSDM0000.SDS1.Params.ParamByName('pvcTruvaPwnew').AsString  := '';
//    TSDM0000.SDS1.Params.ParamByName('pvcTruvaTerml').AsString  := FTerminalName;
//    TSDM0000.SDS1.Params.ParamByName('pvcTruvaParam').AsString  := '';
//    TSDM0000.SDS1.Params.ParamByName('pvcTruvaLangs').AsString  := '';
//    TSDM0000.SDS1.Params.ParamByName('pvcTruvaReque').AsString  := 'trqUserLogout';
//    TSDM0000.SDS1.Open;
//    smiError := TSDM0000.SDS1.FieldByName('finTSUserStats').AsInteger;
    Result   := smiError = 1;
    if not Result then
    begin
      case smiError of
        9 : ShowMessage('Server reported an error for logout operation, please contact to HappyVerse supervisor!!');
      end;
    end else
    begin
    end;
  except
    Result := False;
  end;
end;

constructor THVSystemInfo.Create;
begin
//
end;

destructor THVSystemInfo.Destroy;
begin
//
end;

function TfDataModule.InitializeConnection(AConnection: String): String;
var
  aResponse: String;
  rsc9001: TRESTClient;
  req9001: TRESTRequest;
  res9001: TRESTResponse;
  rda9001: TRESTResponseDataSetAdapter;
  fmt9001: TFDMemTable;
begin
  rsc9001 := TRESTClient.Create(nil);
  try
    req9001 := TRESTRequest.Create(nil);
    try
      res9001 := TRESTResponse.Create(nil);
      try
        rda9001 := TRESTResponseDataSetAdapter.Create(nil);
        try
          fmt9001 := TFDMemTable.Create(nil);
          try
            req9001.Client   := rsc9001;
            req9001.Response := res9001;
            rda9001.Response := res9001;
            rda9001.Dataset  := fmt9001;

            rsc9001.BaseURL     := AConnection + 'connection?Category=ConnectionTest';
            res9001.RootElement := '';
            req9001.Execute;

            aResponse := 'ServerName : ' + fmt9001.FieldByName('ConnectionName').AsString;
            aResponse := aResponse + ' ServerTime : ' + fmt9001.FieldByName('ConnectionTime').AsString;
            aResponse := aResponse + ' ServerKey : ' + fmt9001.FieldByName('ConnectionKey').AsString;
            Result := aResponse;
          finally
            fmt9001.Free;
          end;
        finally
          rda9001.Free;
        end;
      finally
        res9001.Free;
      end;
    finally
      req9001.Free;
    end;
  finally
    rsc9001.Free;
  end;
end;

procedure TfDataModule.DataModuleCreate(Sender: TObject);
 var tslAdres : TStringList;
 VersionInfo: TJclFileVersionInfo;
begin
  tslAdres             := TStringList.Create;
  tslSystemTypes       := TStringList.Create;
  tslCommonTypes       := TStringList.Create;
  tslFinancialTypes    := TStringList.Create;
  tslGeographicalTypes := TStringList.Create;

  tslSystemTypes.Add('1011,1012,1013,1014');
  tslGeographicalTypes.Add('1111,1112,1113,1114,1115,1116,1117,1118,1119,1120,1121,1122');
  tslFinancialTypes.Add('1131,1132,1133,1134,1135,1136,1137,1138,1139');
  tslCommonTypes.Add('1151,1152,1153,1154,1155,1156,1157,1158,1159,1160,1161, 1171,1172,1173,1174,1175,1176,1177,1178,1179,1180,1181,1182, 1201');
  TSFormBaseType := 0;

  tsiSysInfo                    := THVSystemInfo.Create;
  tshActiveUser                 := THVActiveUser.Create;
  tshSettings                   := THappyVerseSettingsHandler.LoadFromFile();
  tsiSysInfo.LocalComputerName  := GetLocalComputerName;
  tsiSysInfo.LocalUserName      := GetLocalUserName;
  tsiSysInfo.VolumeSerialNumber := GetVolumeSerialNumber('C');
  tsiSysInfo.IPAddress          := GetIPAddress(tsiSysInfo.LocalComputerName);
  tsiSysInfo.DomainName         := GetDomainName;
//  GetMacAddresses(tsiSysInfo.LocalComputerName, tslAdres);
//  if tslAdres.Count > 0 then
//  tsiSysInfo.MacAddresses       := tslAdres[0];
  tsiSysInfo.OSVersionString    :=  GetOSVersionString + ' - ' + GetWindowsEditionString;
  tsiSysInfo.TruvaRunPath       :=  ExtractFileDir(Application.ExeName)+'\';
  VersionInfo := TJclFileVersionInfo.Create(Application.ExeName);
  try
    tsiSysInfo.BuildNumber := Trim(VersionInfo.FileVersionBuild);
    tsiSysInfo.ProductName := VersionInfo.ProductName;
    tsiSysInfo.Version     := Trim(VersionInfo.FileVersion);
    tsiSysInfo.Copyright   := Trim(VersionInfo.LegalCopyright);
    tsiSysInfo.CompanyName := Trim(VersionInfo.CompanyName);
    tsiSysInfo.Description := Trim(VersionInfo.FileDescription);
  finally
    VersionInfo.Free;
  end;

end;

procedure TfDataModule.InitializeDatabase;
begin
  rsc1001.BaseURL := tshSettings.ServerUrls[0] + 'captions?Category=SystemMessages&Language=TR&Id=0';
  req1001.Execute;
end;


end.


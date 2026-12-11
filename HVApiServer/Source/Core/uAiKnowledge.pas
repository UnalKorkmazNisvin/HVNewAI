unit uAiKnowledge;

interface

uses
  System.SysUtils;

type
  EAiKnowledge = class(Exception);

  /// Asistanın "nasıl yaparım" sorularında kullandığı bilgi tabanı: klasördeki .md ve .txt dosyaları
  /// (kullanım kılavuzu vb.), ad sırasıyla birleştirilip system isteminin ikinci bloğu olur (önbelleğe alınır).
  /// Klasör: settings.json "aiKnowledgeFolder"; boşsa %ProgramData%\HappyVerse\ApiServer\ai\knowledge\.
  /// Dosya eklemek / değiştirmek için kod değişmez; servis yeniden başlatılır.
  /// Load servis başlarken bir kez çağrılır; sonrasında Text yalnızca okunur (kilitsiz).
  TAiKnowledge = class
  strict private
    class var FFileCount: Integer;
    class var FText: string;
  public
    /// Klasördeki dosyaları <document name="..."> blokları olarak birleştirir. Toplam AMaxChars karakteri
    /// aşarsa EAiKnowledge fırlatır (yanlışlıkla büyük dosya konup her soruda maliyet artmasın).
    /// Klasör yoksa boş döner.
    class function ReadFolder(const AFolder: string; AMaxChars: Integer; out AFileCount: Integer): string; static;
    class function DefaultFolder: string; static;
    class procedure Load(const AFolder: string); static;
    class procedure Clear; static;
    class property FileCount: Integer read FFileCount;
    class property Text: string read FText;
  end;

const
  C_AI_KNOWLEDGE_MAX_CHARS = 400000;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  uApiConsts;

const
  C_KNOWLEDGE_SUBFOLDER = 'ai\knowledge';
  C_MASK_MARKDOWN       = '*.md';
  C_MASK_TEXT           = '*.txt';

class function TAiKnowledge.DefaultFolder: string;
begin
  Result := ApiDataFolder + C_KNOWLEDGE_SUBFOLDER + PathDelim;
end;

class function TAiKnowledge.ReadFolder(const AFolder: string; AMaxChars: Integer; out AFileCount: Integer): string;
var
  LBuilder: TStringBuilder;
  LFile: string;
  LFiles: TList<string>;
begin
  Result     := '';
  AFileCount := 0;
  if (Trim(AFolder) = '') or not TDirectory.Exists(AFolder) then
    Exit;
  LFiles := TList<string>.Create;
  try
    LFiles.AddRange(TDirectory.GetFiles(AFolder, C_MASK_MARKDOWN, TSearchOption.soTopDirectoryOnly));
    LFiles.AddRange(TDirectory.GetFiles(AFolder, C_MASK_TEXT, TSearchOption.soTopDirectoryOnly));
    // Ad sırası (00_, 10_ ... önekleriyle) her açılışta aynı metni üretir; önbellek bozulmaz.
    LFiles.Sort(TComparer<string>.Construct(
      function(const ALeft, ARight: string): Integer
      begin
        Result := CompareText(ExtractFileName(ALeft), ExtractFileName(ARight));
      end));
    LBuilder := TStringBuilder.Create;
    try
      LBuilder.Append('<documents>').Append(sLineBreak);
      for LFile in LFiles do
      begin
        LBuilder.Append('<document name="').Append(ExtractFileName(LFile)).Append('">').Append(sLineBreak);
        LBuilder.Append(Trim(TFile.ReadAllText(LFile, TEncoding.UTF8))).Append(sLineBreak);
        LBuilder.Append('</document>').Append(sLineBreak);
        Inc(AFileCount);
        if LBuilder.Length > AMaxChars then
          raise EAiKnowledge.CreateFmt('AI knowledge files exceed %d characters (folder %s)', [AMaxChars, AFolder]);
      end;
      LBuilder.Append('</documents>');
      if AFileCount > 0 then
        Result := LBuilder.ToString;
    finally
      LBuilder.Free;
    end;
  finally
    LFiles.Free;
  end;
end;

class procedure TAiKnowledge.Load(const AFolder: string);
var
  LCount: Integer;
  LFolder: string;
begin
  LFolder := Trim(AFolder);
  if LFolder = '' then
    LFolder := DefaultFolder;
  FText      := ReadFolder(LFolder, C_AI_KNOWLEDGE_MAX_CHARS, LCount);
  FFileCount := LCount;
end;

class procedure TAiKnowledge.Clear;
begin
  FText      := '';
  FFileCount := 0;
end;

end.

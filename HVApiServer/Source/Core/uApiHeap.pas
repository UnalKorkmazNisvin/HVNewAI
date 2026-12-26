unit uApiHeap;

/// Bellek yöneticisi olarak Windows heap'i (26.12.2026). Delphi'nin yöneticisi kilit beklerken iş parçacığını uyutur
/// (Windows'ta en az ~15 ms); 32 eşzamanlı aramada yanıtların bir kısmı yüzlerce ms bekliyordu. Windows heap'i küçük
/// blokları iş parçacıklarına dağıttığı için bu bekleme olmaz.
///
/// Projenin uses listesinde İLK unit olmalıdır: daha önce alınmış blok başka yöneticiye verilemez. Bu yüzden başka
/// unit kullanmaz ve Windows işlevlerini kendisi tanımlar. Komut satırında /delphiheap varsa kurulmaz (karşılaştırma).
/// ReportMemoryLeaksOnShutdown bu yöneticiyle çalışmaz.

interface

/// Windows heap'i kuruldu mu?
function IsWindowsHeap: Boolean;

implementation

const
  C_HEAP_ZERO_MEMORY = 8;
  C_KERNEL = 'kernel32.dll';
  C_SWITCH: PWideChar = '/delphiheap';

function GetCommandLineW: PWideChar; stdcall; external C_KERNEL;
function GetProcessHeap: THandle; stdcall; external C_KERNEL;
function HeapAlloc(AHeap: THandle; AFlags: Cardinal; ASize: NativeUInt): Pointer; stdcall; external C_KERNEL;
function HeapFree(AHeap: THandle; AFlags: Cardinal; ABlock: Pointer): LongBool; stdcall; external C_KERNEL;
function HeapReAlloc(AHeap: THandle; AFlags: Cardinal; ABlock: Pointer; ASize: NativeUInt): Pointer; stdcall;
  external C_KERNEL;

var
  GHeap: THandle;

function BlockGet(ASize: NativeInt): Pointer;
begin
  Result := HeapAlloc(GHeap, 0, NativeUInt(ASize));
end;

function BlockGetZero(ASize: NativeInt): Pointer;
begin
  Result := HeapAlloc(GHeap, C_HEAP_ZERO_MEMORY, NativeUInt(ASize));
end;

function BlockFree(ABlock: Pointer): Integer;
begin
  Result := 0;
  if not HeapFree(GHeap, 0, ABlock) then
    Result := -1;
end;

function BlockResize(ABlock: Pointer; ASize: NativeInt): Pointer;
begin
  Result := HeapReAlloc(GHeap, 0, ABlock, NativeUInt(ASize));
end;

function LeakIgnored(ABlock: Pointer): Boolean;
begin
  Result := False;
end;

function HasSwitch: Boolean;
var
  LCount: Integer;
  LText: PWideChar;
begin
  Result := False;
  LText := GetCommandLineW;
  while (LText^ <> #0) and not Result do
  begin
    LCount := 0;
    while (C_SWITCH[LCount] <> #0) and (LText[LCount] = C_SWITCH[LCount]) do
      Inc(LCount);
    Result := C_SWITCH[LCount] = #0;
    Inc(LText);
  end;
end;

function IsWindowsHeap: Boolean;
begin
  Result := GHeap <> 0;
end;

procedure Install;
var
  LManager: TMemoryManagerEx;
begin
  GHeap := GetProcessHeap;
  LManager.GetMem := BlockGet;
  LManager.FreeMem := BlockFree;
  LManager.ReallocMem := BlockResize;
  LManager.AllocMem := BlockGetZero;
  LManager.RegisterExpectedMemoryLeak := LeakIgnored;
  LManager.UnregisterExpectedMemoryLeak := LeakIgnored;
  SetMemoryManager(LManager);
end;

initialization
  if not HasSwitch then
    Install;

end.

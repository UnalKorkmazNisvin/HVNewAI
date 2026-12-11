# -*- coding: utf-8 -*-
# [workspace].[Contacts] giriş formu: kullanıcının rehbere eklediği kayıt (polis, hastane, belediye, kişisel ...).
# Etiket numaraları [system].[Captions] kayıtlarıdır (03.12.2026'da tablodan metinle bulundu).
# Karttan gelen satırlar (SourceType > 0) bu formda yalnızca görüntülenir: kaydetme ve silme kapalıdır (sunucu da
# 422 ile reddeder); onlar kartında düzenlenir. SourceType gizli kutuda taşınır; yordamda parametresi olmadığı
# için kaydederken dikkate alınmaz. OwnerType / OwnerID formda yoktur; buradan açılan kayıt bağımsızdır (0).
E, S, L = 'edt', 'spn', 'lkp'
SPEC = {
    'unit': 'fContactEdit', 'form': 'frmContactEdit', 'cls': 'TfrmContactEdit',
    'entity': 'contacts', 'caption': 'Contact', 'dir': 'Source/Forms/Workspace',
    'doc': '[workspace].[Contacts] giriş formu: iletişim rehberi kaydı.',
    'extra_uses': '''
uses
  uLocalizer;
''',
    'extra_const': '''  C_CAP_FROM_CARD  = 23683;   // "This contact comes from a card and is edited on that card."
  C_TEXT_FROM_CARD = 'This contact comes from a card and is edited on that card.';
''',
    'extra_decl': '''    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    function AllowDelete: Boolean; override;
    /// True: kayıt bir karttan gelir (SourceType > 0: otel, operatör, şirket, kullanıcı, kişi).
    function FromCard: Boolean;
''',
    'extra_impl': '''
// Karttan gelen kayıtlar kartında düzenlenir; rehberde yalnızca görüntülenir. Yeni kayıtta gizli kutu
// tasarımdaki değeriyle (boş) gelir.
function TfrmContactEdit.FromCard: Boolean;
begin
  Result := StrToIntDef(Trim(string(edtSourceType.Text)), 0) > 0;
end;

// Karttan gelen kayıtta kullanıcıya neden değiştiremediği baştan söylenir.
procedure TfrmContactEdit.LoadData;
begin
  inherited;
  if FromCard then
    ShowInfo(TLocalizer.Caption(C_CAP_FROM_CARD, C_TEXT_FROM_CARD));
end;

// Sunucu da reddeder (422); istek gönderilmeden burada durdurulur.
function TfrmContactEdit.ValidateData(out AMessage: string): Boolean;
begin
  Result := inherited ValidateData(AMessage);
  if Result and FromCard then
  begin
    AMessage := TLocalizer.Caption(C_CAP_FROM_CARD, C_TEXT_FROM_CARD);
    Result   := False;
  end;
end;

function TfrmContactEdit.AllowDelete: Boolean;
begin
  Result := inherited AllowDelete and not FromCard;
end;
''',
    'rows': [
        [('hid', 'SourceType', '', 0, {})],
        [(E, 'ContactName', 'Contact name', 10593, {'span': 2, 'maxlen': 160}),
         (E, 'OwnerName', 'Organisation', 11008, {'span': 2, 'maxlen': 160})],
        [(E, 'Title', 'Title', 13077, {'span': 2, 'maxlen': 100}),
         (L, 'CategoryID', 'Category', 10910, {}),
         (L, 'GeographicID', 'Region', 10538, {})],
        [(E, 'Phone', 'Phone', 10661, {'maxlen': 100}),
         (E, 'Phone2', 'Phone 2', 12489, {'maxlen': 60}),
         (E, 'Fax', 'Fax', 10662, {'maxlen': 60}),
         (L, 'IconID', 'Icon', 10835, {'tag': 373})],
        [(E, 'Email', 'E-Mail', 10660, {'span': 2, 'maxlen': 240}),
         (S, 'Order', 'Order no', 11869, {'max': 32767})],
        [(E, 'PostalAddress', 'Address', 10666, {'span': 4, 'maxlen': 300})],
        [(E, 'Notes', 'Notes', 11035, {'span': 4, 'maxlen': 1024})],
    ],
    'checks': [
        [('IsPrivate', 'Private', 10818, False), ('IsDefault', 'Default', 10652, False),
         ('IsSpecial', 'Special status', 15240, False)],
    ],
}

unit uWorkspaceEntities;

interface

uses
  uEntityRepository;

type
  /// [workspace] şemasındaki tabloların (rehber, ajanda, iş, not ...) genel "entities" uçlarına kaydı.
  /// Kalıp uCommonEntities ile aynıdır: tabloya özel servis ya da SQL metni yoktur; yordamın parametreleri
  /// veritabanından okunur. Yeni bir tablo = Sql klasöründe Get<X>List / Get<X>Item / Crud<X> yordamları +
  /// C_ENTITIES listesine bir satır. Yetki ve iş kuralları yordamların içindedir.
  TWorkspaceEntities = class
  public
    /// Ad büyük/küçük harfe bakılmadan aranır; tablo bu listede yoksa False döner.
    class function TryFind(const AName: string; out AInfo: TEntityInfo): Boolean; static;
    /// Listedeki tüm tablolar (metadata ucu: GET v1/meta/entities).
    class function All: TArray<TEntityInfo>; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_SCHEMA = 'workspace';

  C_ENTITIES: array[0..10] of TEntityInfo = (
    // İletişim rehberi (Sql\022_workspace_contacts_procedures.sql). Liste ve tek kayıt Read yetkisi ister;
    // kişisel kayıtları yalnızca sahibi görür.
    (Name: 'contacts'; Schema: C_SCHEMA; ListProc: 'GetContactsList'; ItemProc: 'GetContactsItem';
     CrudProc: 'CrudContacts'; KeyParam: 'ContactID'),
    // İş takibi (Sql\027_workspace_tasks_procedures.sql): işler, talepler ve tekrarlayan iş şablonları.
    // Liste hangi ekrandan açıldığını @View ile alır; yetki ekranın formundan istenir.
    (Name: 'tasks'; Schema: C_SCHEMA; ListProc: 'GetTasksList'; ItemProc: 'GetTasksItem';
     CrudProc: 'CrudTasks'; KeyParam: 'TaskID'),
    // Ajanda (Sql\029_workspace_events_procedures.sql): etkinlik, hatırlatma ve nöbet kayıtları.
    // Liste hangi ekrandan açıldığını @View ile alır; tarih ve saat ayrı alanlarda gidip gelir.
    (Name: 'events'; Schema: C_SCHEMA; ListProc: 'GetEventsList'; ItemProc: 'GetEventsItem';
     CrudProc: 'CrudEvents'; KeyParam: 'EventID'),
    // Notlar (Sql\030_workspace_notes_procedures.sql): not, vardiya devir notu ve mesaj şablonu.
    // Liste hangi ekrandan açıldığını @View ile alır (kaydın Category değeri).
    (Name: 'notes'; Schema: C_SCHEMA; ListProc: 'GetNotesList'; ItemProc: 'GetNotesItem';
     CrudProc: 'CrudNotes'; KeyParam: 'NoteID'),
    // Dağıtım listeleri (Sql\031_workspace_lists_procedures.sql). Üyeler kayıtla birlikte gidip gelir
    // (MembersJson); ayrı ucu yoktur.
    (Name: 'lists'; Schema: C_SCHEMA; ListProc: 'GetListsList'; ItemProc: 'GetListsItem';
     CrudProc: 'CrudLists'; KeyParam: 'ListID'),
    // Mesajlaşma (Sql\032_workspace_messaging_procedures.sql). channels: birebir yazışma, kanal ve duyuru
    // konuşmaları (@View). messages: bir konuşmanın mesajları (liste @ChannelID, @AfterID, @BeforeID, @Take
    // alır; tek kayıt ucu yoktur; yalnızca yeni mesaj yazılır). unread: kullanıcının okunmamış sayıları.
    // Kayıtlardan sonra üyelere anlık olay gider (EntityServiceImp -> uRealtimeHub).
    (Name: 'channels'; Schema: C_SCHEMA; ListProc: 'GetChannelsList'; ItemProc: 'GetChannelsItem';
     CrudProc: 'CrudChannels'; KeyParam: 'ChannelID'),
    (Name: 'messages'; Schema: C_SCHEMA; ListProc: 'GetMessagesList'; ItemProc: '';
     CrudProc: 'CrudMessages'; KeyParam: 'MessageID'),
    (Name: 'unread'; Schema: C_SCHEMA; ListProc: 'GetUnreadSummary'; ItemProc: '';
     CrudProc: ''; KeyParam: ''),
    // Yeni yazışma ve kanal üyesi seçilirken listelenen kullanıcılar (Sql\033_workspace_chat_users.sql);
    // salt okunur, yetki ekranın formundan (@View).
    (Name: 'chatusers'; Schema: C_SCHEMA; ListProc: 'GetChatUsersList'; ItemProc: '';
     CrudProc: ''; KeyParam: ''),
    // Bildirimler (Sql\034_workspace_notifications.sql): kullanıcının kendi bildirimleri. Liste @UnreadOnly,
    // @BeforeID, @Take alır. Bildirimi servis üretir; kayıt ucu yalnızca okundu bilgisidir: UPDATE okundu,
    // CREATE hepsini okundu yapar, DELETE siler. Okunmamış sayısı 'unread' ucunda (View 4).
    (Name: 'notifications'; Schema: C_SCHEMA; ListProc: 'GetNotificationsList'; ItemProc: '';
     CrudProc: 'CrudNotifications'; KeyParam: 'NotificationID'),
    // Bildirim ayarları (Sql\037_workspace_notification_settings.sql): kullanıcının kendi ayarları, tek satır.
    // Liste yetki istemez; kayıt (CREATE / UPDATE aynı) 10170 Update ister, anahtar yok sayılır.
    (Name: 'notificationsettings'; Schema: C_SCHEMA; ListProc: 'GetNotificationSettings'; ItemProc: '';
     CrudProc: 'CrudNotificationSettings'; KeyParam: 'UsersID'));

class function TWorkspaceEntities.TryFind(const AName: string; out AInfo: TEntityInfo): Boolean;
var
  LIndex: Integer;
begin
  Result := False;
  AInfo  := Default(TEntityInfo);
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
  begin
    if not Result and SameText(C_ENTITIES[LIndex].Name, Trim(AName)) then
    begin
      AInfo  := C_ENTITIES[LIndex];
      Result := True;
    end;
  end;
end;

class function TWorkspaceEntities.All: TArray<TEntityInfo>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(C_ENTITIES));
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
    Result[LIndex - Low(C_ENTITIES)] := C_ENTITIES[LIndex];
end;

end.

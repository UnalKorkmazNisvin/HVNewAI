// Mesajlaşma ekranının saf mantığı (masaüstü TfrmChat, TfrmChannelEdit). Konuşma türü (View / Category):
// 1 birebir yazışma (Chat), 2 kanal, 3 duyuru.
import type { EntityRow } from '../../api/entities';
import { parseServerDate } from './notifications';

export const C_VIEW_CHAT = 1;
export const C_VIEW_CHANNELS = 2;
export const C_VIEW_ANNOUNCEMENTS = 3;
export const C_ROLE_ADMIN = 2;
export const C_MESSAGES_TAKE = 50;
/** CrudMessages ile aynı sınır. */
export const C_MAX_BODY = 4000;

export interface ChatChannel {
  id: number;
  category: number;
  peerUserId: number;
  unreadCount: number;
  /** 0 üye değil (duyuru okuyucusu), 1 üye, 2 yönetici. */
  myRole: number;
  isClosed: boolean;
  lastMessageAt: Date | null;
  name: string;
  topic: string;
  lastText: string;
}

export interface ChatMessage {
  id: number;
  senderId: number;
  isMine: boolean;
  createdAt: Date | null;
  senderName: string;
  body: string;
}

export type MessageLoad = 'initial' | 'newer' | 'older';

const bool = (AValue: unknown) => AValue === true || AValue === 1 || AValue === '1' || AValue === 'true';

export function parseChannels(ARows: EntityRow[]): ChatChannel[] {
  return ARows.map((R) => ({
    id: Number(R.ChannelID ?? 0),
    category: Number(R.Category ?? 0),
    peerUserId: Number(R.PeerUserID ?? 0),
    unreadCount: Number(R.UnreadCount ?? 0),
    myRole: Number(R.MyRole ?? 0),
    isClosed: bool(R.IsClosed),
    lastMessageAt: parseServerDate(R.LastMessageAt),
    name: String(R.ChannelName ?? ''),
    topic: String(R.Topic ?? ''),
    lastText: String(R.LastText ?? ''),
  }));
}

export function parseMessages(ARows: EntityRow[]): ChatMessage[] {
  return ARows.map((R) => ({
    id: Number(R.MessageID ?? 0),
    senderId: Number(R.SenderID ?? 0),
    isMine: bool(R.IsMine),
    createdAt: parseServerDate(R.CreatedAt),
    senderName: String(R.SenderName ?? ''),
    body: String(R.Body ?? ''),
  }));
}

/** Yeni okunan mesajlar listeye katılır: eskiden yeniye, aynı numara bir kez. */
export function mergeMessages(ACurrent: ChatMessage[], AIncoming: ChatMessage[], AMode: MessageLoad): ChatMessage[] {
  if (AMode === 'initial') return [...AIncoming].sort((A, B) => A.id - B.id);
  const LById = new Map<number, ChatMessage>();
  for (const LMessage of [...ACurrent, ...AIncoming]) LById.set(LMessage.id, LMessage);
  return [...LById.values()].sort((A, B) => A.id - B.id);
}

/** messages listesinin süzgeci: ilk açılışta son mesajlar, yeni gelenler AfterID, eskiler BeforeID ile. */
export function messagesFilter(AChannelId: number, AMessages: ChatMessage[], AMode: MessageLoad): Record<string, number> {
  const LFirst = AMessages.length > 0 ? AMessages[0].id : 0;
  const LLast = AMessages.length > 0 ? AMessages[AMessages.length - 1].id : 0;
  const LMode: MessageLoad = AMode === 'newer' && LLast === 0 ? 'initial' : AMode;
  return {
    ChannelID: AChannelId,
    AfterID: LMode === 'newer' ? LLast : 0,
    BeforeID: LMode === 'older' ? LFirst : 0,
    Take: C_MESSAGES_TAKE,
  };
}

/** Yazma kutusu: kapalı konuşmada yok; duyuruda yalnızca yönetici yazar. */
export function canWrite(AChannel: ChatChannel | undefined): boolean {
  if (!AChannel || AChannel.isClosed) return false;
  return AChannel.category !== C_VIEW_ANNOUNCEMENTS || AChannel.myRole === C_ROLE_ADMIN;
}

export function filterChannels(AChannels: ChatChannel[], AText: string): ChatChannel[] {
  const LText = AText.trim().toLocaleLowerCase('tr');
  if (!LText) return AChannels;
  return AChannels.filter((C) => `${C.name} ${C.topic} ${C.lastText}`.toLocaleLowerCase('tr').includes(LText));
}

// --- Konuşma açma / kanal ayrıntısı -----------------------------------------------------------------

export interface ChatUser {
  id: number;
  name: string;
}

export interface ChannelDetail {
  name: string;
  topic: string;
  isAdmin: boolean;
  status: number;
  iconId: number;
  isClosed: number;
  members: Set<number>;
  /** Yöneticiler üyelikten çıkarılamaz (sunucu da çıkarmaz). */
  locked: Set<number>;
}

export function parseChatUsers(ARows: EntityRow[]): ChatUser[] {
  return ARows.map((R) => ({ id: Number(R.UsersID ?? 0), name: String(R.FullName ?? '') })).filter((U) => U.id > 0);
}

/** channels kaydı ({"item":{..}} içinden): MembersJson [{"UsersID":..,"Role":..}]. */
export function parseChannelDetail(AItem: EntityRow | null): ChannelDetail {
  const LDetail: ChannelDetail = { name: '', topic: '', isAdmin: false, status: 1, iconId: 0, isClosed: 0, members: new Set(), locked: new Set() };
  if (!AItem) return LDetail;
  LDetail.name = String(AItem.ChannelName ?? '');
  LDetail.topic = String(AItem.Topic ?? '');
  LDetail.isAdmin = Number(AItem.MyRole ?? 0) === C_ROLE_ADMIN;
  LDetail.status = AItem.Status === undefined ? 1 : Number(AItem.Status);
  LDetail.iconId = Number(AItem.IconID ?? 0);
  LDetail.isClosed = bool(AItem.IsClosed) ? 1 : 0;
  try {
    const LMembers = JSON.parse(String(AItem.MembersJson ?? '[]')) as Array<{ UsersID?: number; Role?: number }>;
    for (const LMember of Array.isArray(LMembers) ? LMembers : []) {
      const LId = Number(LMember?.UsersID ?? 0);
      if (LId <= 0) continue;
      LDetail.members.add(LId);
      if (Number(LMember.Role ?? 0) === C_ROLE_ADMIN) LDetail.locked.add(LId);
    }
  } catch {
    // Bozuk üye listesi: üyesiz gösterilir, yönetici kaydederken sunucu yöneticileri yine korur.
  }
  return LDetail;
}

/** Birebir yazışma açma: iki kişi arasında yazışma varsa sunucu onun numarasını döndürür. */
export function chatBody(APeerUserId: number): EntityRow {
  return { View: C_VIEW_CHAT, PeerUserID: APeerUserId };
}

/** Kanal / duyuru kaydı: değiştirilmeyen alanlar (IsClosed, Status, IconID) aynen geri gönderilir. */
export function channelBody(AView: number, ADetail: ChannelDetail): EntityRow {
  return {
    View: AView,
    ChannelName: ADetail.name.trim(),
    Topic: ADetail.topic.trim(),
    IsClosed: ADetail.isClosed,
    Status: ADetail.status,
    IconID: ADetail.iconId,
    MembersJson: JSON.stringify([...ADetail.members]),
  };
}

export function messageBody(AChannelId: number, AText: string): EntityRow {
  return { ChannelID: AChannelId, Body: AText.trim(), ReplyToID: 0 };
}

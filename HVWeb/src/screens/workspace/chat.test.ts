import { describe, expect, it } from 'vitest';
import { canWrite, channelBody, mergeMessages, messagesFilter, parseChannelDetail, parseChannels, parseMessages } from './chat';

const LMessages = parseMessages([
  { MessageID: 10, SenderID: 1, IsMine: true, Body: 'a', CreatedAt: '2026-12-20T10:00:00' },
  { MessageID: 11, SenderID: 2, IsMine: false, Body: 'b', SenderName: 'Ayşe' },
]);

describe('chat', () => {
  it('builds message filters for first, newer and older loads', () => {
    expect(messagesFilter(4, [], 'newer')).toEqual({ ChannelID: 4, AfterID: 0, BeforeID: 0, Take: 50 });
    expect(messagesFilter(4, LMessages, 'newer')).toMatchObject({ AfterID: 11, BeforeID: 0 });
    expect(messagesFilter(4, LMessages, 'older')).toMatchObject({ AfterID: 0, BeforeID: 10 });
  });

  it('merges without duplicates in id order', () => {
    const LOlder = parseMessages([{ MessageID: 8 }, { MessageID: 9 }]);
    const LNewer = parseMessages([{ MessageID: 11 }, { MessageID: 12 }]);
    expect(mergeMessages(LMessages, LOlder, 'older').map((M) => M.id)).toEqual([8, 9, 10, 11]);
    expect(mergeMessages(LMessages, LNewer, 'newer').map((M) => M.id)).toEqual([10, 11, 12]);
    expect(mergeMessages(LMessages, LNewer, 'initial').map((M) => M.id)).toEqual([11, 12]);
  });

  it('lets only admins write announcements and nobody write closed ones', () => {
    const [LChat, LAnn, LClosed] = parseChannels([
      { ChannelID: 1, Category: 1, MyRole: 1 },
      { ChannelID: 2, Category: 3, MyRole: 1 },
      { ChannelID: 3, Category: 2, MyRole: 2, IsClosed: true },
    ]);
    expect(canWrite(LChat)).toBe(true);
    expect(canWrite(LAnn)).toBe(false);
    expect(canWrite({ ...LAnn, myRole: 2 })).toBe(true);
    expect(canWrite(LClosed)).toBe(false);
  });

  it('reads channel members and echoes unchanged fields', () => {
    const LDetail = parseChannelDetail({ ChannelName: 'Ops', Topic: 't', MyRole: 2, Status: 1, IconID: 4, IsClosed: false, MembersJson: '[{"UsersID":5,"Role":2},{"UsersID":6,"Role":1}]' });
    expect([...LDetail.members]).toEqual([5, 6]);
    expect([...LDetail.locked]).toEqual([5]);
    expect(channelBody(2, { ...LDetail, name: ' Ops 2 ' })).toEqual({ View: 2, ChannelName: 'Ops 2', Topic: 't', IsClosed: 0, Status: 1, IconID: 4, MembersJson: '[5,6]' });
  });
});

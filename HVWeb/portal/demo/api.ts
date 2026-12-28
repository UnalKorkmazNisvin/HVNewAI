// `npm run demo:portal`: portal, uydurma otel ve isteklerle, HVApiService olmadan açılır. Veritabanına, mail servisine ve
// ağa hiçbir istek gitmez; veri bellektedir, sunucu yeniden başlayınca ilk hâline döner. Derlenen pakete girmez.
// Yanıtlar hotel/... ve auth/... uçlarının biçimindedir (HotelPortalService.pas, Sql\136, 137).

export const C_DEMO_PORT = 5175;
export const C_DEMO_EMAIL = 'otel@deneme.test';
export const C_DEMO_PASSWORD = 'deneme';

const C_TOKEN = 'demo';
const C_MIN_PASSWORD = 10;
const C_LINK_LIFE_MS = 60 * 60 * 1000;
const C_DAY_MS = 24 * 60 * 60 * 1000;
const C_HOTELS = [
  { hotelID: 1, hotelCode: 'DNM1', hotelName: 'Deneme Otel Side' },
  { hotelID: 2, hotelCode: 'DNM2', hotelName: 'Örnek Resort Belek' },
];
const C_GUESTS = ['ANNA MUSTER', 'JAN VOORBEELD', 'EVA PRZYKLAD', 'TOM SAMPLE', 'LENA BEISPIEL', 'PIET MODEL'];
const C_ROOMS = ['Standard Land View', 'Standard Sea View', 'Family Room'];

export interface DemoReply {
  status: number;
  body?: unknown;
}

const day = (AOffset: number) => new Date(Date.now() + AOffset * C_DAY_MS).toISOString().slice(0, 10);
const hour = (AOffset: number) => new Date(Date.now() + AOffset * 60 * 60 * 1000).toISOString();
const ok = (ABody: unknown): DemoReply => ({ status: 200, body: ABody });
const fail = (AStatus: number, AMessage: string): DemoReply => ({ status: AStatus, body: { error: { code: '0', message: AMessage } } });

function createRequests() {
  return Array.from({ length: 14 }, (_, I) => {
    const LHotel = C_HOTELS[I % 2];
    const LNights = 7 + (I % 3) * 2;
    // Son dördü cevaplanmıştır; bekleyenlerin her beşincisi iptaldir.
    const LStatus = I < 10 ? 1 : I === 13 ? 3 : 2;
    return {
      confirmationID: 1001 + I,
      rowVersion: 1,
      requestType: I % 5 === 4 ? 3 : 1 + (I % 2),
      status: LStatus,
      hotelID: LHotel.hotelID,
      hotelName: LHotel.hotelName,
      voucher: `DNM-${5001 + I}`,
      operatorCode: 'OPR',
      guestName: C_GUESTS[I % C_GUESTS.length],
      roomName: C_ROOMS[I % C_ROOMS.length],
      boardCode: 'AI',
      arrivalDate: day(3 + I * 2),
      departureDate: day(3 + I * 2 + LNights),
      nights: LNights,
      adult: 2,
      child: I % 3 === 0 ? 1 : 0,
      infant: 0,
      sentAt: hour(-30 + I * 2),
      dueAt: hour(-6 + I * 2),
      answeredAt: LStatus === 1 ? null : hour(-I),
      confirmationNo: LStatus === 2 ? `K-${700 + I}` : '',
      reason: LStatus === 3 ? 'Bu tarihte oda yok' : '',
    };
  });
}

type DemoRequest = ReturnType<typeof createRequests>[number];

export function createDemoApi(ALog: (AText: string) => void) {
  const LRequests = createRequests();
  const LLinks = new Map<string, number>();
  let LPassword = C_DEMO_PASSWORD;

  const withOverdue = (R: DemoRequest) => ({ ...R, isOverdue: R.status === 1 && R.dueAt < new Date().toISOString() });
  const session = () => ({
    AccessToken: C_TOKEN, RefreshToken: C_TOKEN, TokenType: 'Bearer', ExpiresIn: 900, UsersID: 1, LoginName: C_DEMO_EMAIL,
    FullName: 'Deneme Kullanıcısı', UserType: 1033, LevelID: 0, LanguageCode: 'TR', MustChangePassword: false,
  });

  /** Sunucudaki kuralın (uApiPasswordPolicy) kabası: portalın iki iletisini de göstermeye yeter. */
  function passwordProblem(AValue: string): string {
    if (AValue.length < C_MIN_PASSWORD) return `The new password must be at least ${C_MIN_PASSWORD} and at most 1024 characters long`;
    return /^(\d+|(.)\2+|(otel|hotel|deneme|parola).*)$/i.test(AValue) ? 'The new password is too easy to guess' : '';
  }

  function list(AFilter: Record<string, any>): DemoReply {
    const LSearch = String(AFilter.search ?? '').toLocaleUpperCase('tr');
    const LRows = LRequests.filter((R) =>
      (AFilter.view === 'cancelled' ? R.requestType === 3 : AFilter.view === 'answered' ? R.status !== 1 : R.status === 1)
      && (!AFilter.hotelID || R.hotelID === AFilter.hotelID)
      && (!AFilter.arrivalFrom || R.arrivalDate >= AFilter.arrivalFrom)
      && (!AFilter.arrivalTo || R.arrivalDate <= AFilter.arrivalTo)
      && `${R.voucher} ${R.guestName} ${R.confirmationNo}`.toLocaleUpperCase('tr').includes(LSearch));
    const LStart = ((AFilter.page ?? 1) - 1) * (AFilter.pageSize ?? 50);
    return ok({ items: LRows.slice(LStart, LStart + (AFilter.pageSize ?? 50)).map((R) => ({ ...withOverdue(R), totalCount: LRows.length })) });
  }

  function detail(AID: number): DemoReply {
    const LRow = LRequests.find((R) => R.confirmationID === AID);
    if (!LRow) return fail(404, 'The request was not found.');
    const [LFirst, LLast] = LRow.guestName.split(' ');
    const LFlight = { flightCode: 'XX 123', takeOff: '06:00', landing: '10:30' };
    return ok({
      ...withOverdue(LRow), countryCode: 'DE', isHoneymoon: AID % 4 === 0, isDirectPayment: false,
      guests: [
        { firstName: LFirst, lastName: LLast, guestType: 1, age: 41 },
        { firstName: 'ALEX', lastName: LLast, guestType: 1, age: 39 },
        ...(LRow.child ? [{ firstName: 'MIA', lastName: LLast, guestType: 2, age: 7 }] : []),
      ],
      flights: [
        { ...LFlight, direction: 1, flightDate: LRow.arrivalDate, portFrom: 'DUS', portTo: 'AYT' },
        { ...LFlight, direction: 2, flightDate: LRow.departureDate, portFrom: 'AYT', portTo: 'DUS' },
      ],
    });
  }

  function answer(AAnswers: Record<string, any>[]): DemoReply {
    const LFound = AAnswers.map((A) => ({ A, R: LRequests.find((R) => R.confirmationID === A.confirmationID) }));
    if (LFound.some(({ R }) => !R)) return fail(404, 'The request was not found.');
    if (LFound.some(({ A, R }) => A.rowVersion !== R!.rowVersion)) return fail(409, 'The request was changed by another user.');
    if (LFound.some(({ A, R }) => !A.isConfirmed && R!.status === 2)) return fail(422, 'The request is already confirmed.');
    LFound.forEach(({ A, R }) => Object.assign(R!, {
      status: A.isConfirmed ? 2 : 3, confirmationNo: A.confirmationNo ?? '', reason: A.reason ?? '',
      answeredAt: new Date().toISOString(), rowVersion: R!.rowVersion + 1,
    }));
    return ok({ answered: AAnswers.length });
  }

  return function handle(APath: string, ABody: Record<string, any>, AToken: string): DemoReply {
    switch (APath) {
      case 'auth/login':
        return String(ABody.UserName).toLowerCase() === C_DEMO_EMAIL && ABody.Password === LPassword
          ? ok(session()) : fail(401, 'Invalid user name or password');
      case 'auth/refresh':
        return ABody.RefreshToken === C_TOKEN ? ok(session()) : fail(401, 'Invalid session');
      case 'auth/logout':
        return { status: 204 };
      case 'auth/portal-link':
        // Gerçekte maille gider; burada yalnızca konsola yazılır.
        if (String(ABody.Email).toLowerCase() === C_DEMO_EMAIL) {
          const LToken = crypto.randomUUID();
          LLinks.set(LToken, Date.now() + C_LINK_LIFE_MS);
          ALog(`Parola bağlantısı: http://localhost:${C_DEMO_PORT}/#/password/${LToken}`);
        }
        return { status: 204 };
      case 'auth/portal-password': {
        if ((LLinks.get(ABody.Token) ?? 0) < Date.now()) return fail(410, 'The link is not valid any more');
        const LProblem = passwordProblem(String(ABody.NewPassword));
        if (LProblem) return fail(400, LProblem);
        LLinks.clear();
        LPassword = String(ABody.NewPassword);
        return { status: 204 };
      }
    }
    if (AToken !== `Bearer ${C_TOKEN}`) return fail(401, 'Not signed in');
    switch (APath) {
      case 'auth/change-password': {
        if (ABody.CurrentPassword !== LPassword) return fail(401, 'Invalid password');
        const LProblem = passwordProblem(String(ABody.NewPassword));
        if (LProblem) return fail(400, LProblem);
        LPassword = String(ABody.NewPassword);
        return { status: 204 };
      }
      case 'hotel/me':
        return ok({
          fullName: 'Deneme Kullanıcısı', isOpen: true,
          hotels: C_HOTELS.map((H) => {
            const LWaiting = LRequests.filter((R) => R.hotelID === H.hotelID && R.status === 1).map(withOverdue);
            return { ...H, waiting: LWaiting.length, overdue: LWaiting.filter((R) => R.isOverdue).length };
          }),
        });
      case 'hotel/confirmations/list':
        return list(ABody);
      case 'hotel/confirmations/answer':
        return answer(ABody.answers ?? []);
    }
    const LMatch = /^hotel\/confirmations\/(\d+)$/.exec(APath);
    return LMatch ? detail(Number(LMatch[1])) : fail(404, 'Not found');
  };
}

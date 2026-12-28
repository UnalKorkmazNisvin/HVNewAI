import { ApiError, C_CODE_NETWORK, C_CODE_TIMEOUT } from '../../src/api/http';

export type Language = 'TR' | 'EN';

const C_EN = {
  loading: 'Loading…',
  signIn: 'Sign in',
  signingIn: 'Signing in…',
  signInHint: 'Sign in with the e-mail address of your hotel account.',
  email: 'E-mail address',
  password: 'Password',
  remember: 'Remember me',
  signOut: 'Sign out',
  language: 'Language',
  changePassword: 'Change password',
  mustChangePassword: 'You must change your password to continue.',
  currentPassword: 'Current password',
  newPassword: 'New password',
  repeatPassword: 'Confirm new password',
  passwordTooShort: 'The new password must be at least {0} characters long.',
  passwordMismatch: 'The new passwords do not match.',
  passwordSignsOut: 'Changing your password signs you out on all devices; you will sign in again.',
  saving: 'Saving…',
  cancel: 'Cancel',
  close: 'Close',
  title: 'Reservation confirmations',
  waiting: 'Waiting',
  answered: 'Answered',
  cancelled: 'Cancellations',
  allHotels: 'All hotels',
  hotel: 'Hotel',
  search: 'Guest, voucher or confirmation no',
  arrivalFrom: 'Arrival from',
  arrivalTo: 'to',
  refresh: 'Refresh',
  select: 'Select',
  selectAll: 'Select all',
  type: 'Request',
  typeNew: 'New',
  typeChange: 'Change',
  typeCancel: 'Cancellation',
  guest: 'Guest',
  voucher: 'Voucher',
  room: 'Room',
  board: 'Board',
  arrival: 'Arrival',
  departure: 'Departure',
  nights: 'Nights',
  pax: 'Adults + children + infants',
  paxShort: 'Pax',
  dueAt: 'Answer by',
  overdue: 'Overdue',
  answer: 'Answer',
  status: 'Status',
  statusWaiting: 'Waiting',
  statusConfirmed: 'Confirmed',
  statusRejected: 'Rejected',
  answeredAt: 'Answered at',
  sentAt: 'Sent at',
  confirmationNo: 'Confirmation no',
  confirmationNoHint: 'Optional',
  reason: 'Reason',
  reasonRequired: 'Reason of the rejection',
  operator: 'Tour operator',
  country: 'Market',
  honeymoon: 'Honeymoon',
  directPayment: 'Guest pays at the hotel',
  yes: 'Yes',
  guests: 'Guests',
  age: 'Age',
  adult: 'Adult',
  child: 'Child',
  infant: 'Infant',
  flights: 'Flights',
  flightArrival: 'Arrival',
  flightDeparture: 'Departure',
  confirm: 'Confirm',
  confirmCancellation: 'Confirm the cancellation',
  reject: 'Reject',
  sendRejection: 'Send the rejection',
  saveNumber: 'Save the number',
  confirmSelected: 'Confirm the selected',
  bulkQuestion: 'Confirm the selected requests without a confirmation number?',
  noWaiting: 'No request is waiting for your answer.',
  noRows: 'Nothing was found.',
  noHotel: 'No hotel is linked to your account. Please contact us.',
  notOpen: 'This portal is not in use yet. Please keep answering in the current portal.',
  previous: 'Previous',
  next: 'Next',
  retry: 'Retry',
  errorLogin: 'The e-mail address or the password is not correct.',
  errorLocked: 'The account is temporarily locked; please try again later.',
  errorPassword: 'The current password is not correct.',
  errorNotHotel: 'This account is not a hotel account.',
  errorNotFound: 'The request was not found.',
  errorChanged: 'The reservation or its answer has changed in the meantime. The list was refreshed; please check it and answer again.',
  errorConfirmed: 'A confirmed request cannot be rejected here. Please contact us.',
  errorTooMany: 'Too many requests; please try again in a minute.',
  errorNetwork: 'The server cannot be reached. Please check your connection and try again.',
  errorUnexpected: 'An unexpected error occurred. Please try again.',
};

export type Texts = Record<keyof typeof C_EN, string>;

const C_TR: Texts = {
  loading: 'Yükleniyor…',
  signIn: 'Giriş yap',
  signingIn: 'Giriş yapılıyor…',
  signInHint: 'Otel hesabınızın e-posta adresiyle giriş yapın.',
  email: 'E-posta adresi',
  password: 'Parola',
  remember: 'Beni hatırla',
  signOut: 'Çıkış yap',
  language: 'Dil',
  changePassword: 'Parolayı değiştir',
  mustChangePassword: 'Devam etmek için parolanızı değiştirmelisiniz.',
  currentPassword: 'Şimdiki parola',
  newPassword: 'Yeni parola',
  repeatPassword: 'Yeni parola (tekrar)',
  passwordTooShort: 'Yeni parola en az {0} karakter olmalı.',
  passwordMismatch: 'Yeni parolalar aynı değil.',
  passwordSignsOut: 'Parola değişince bütün cihazlardaki oturumlar kapanır; yeniden giriş yaparsınız.',
  saving: 'Kaydediliyor…',
  cancel: 'Vazgeç',
  close: 'Kapat',
  title: 'Rezervasyon teyitleri',
  waiting: 'Bekleyenler',
  answered: 'Cevaplananlar',
  cancelled: 'İptaller',
  allHotels: 'Bütün oteller',
  hotel: 'Otel',
  search: 'Misafir, voucher ya da teyit no',
  arrivalFrom: 'Giriş tarihi',
  arrivalTo: 'ile',
  refresh: 'Yenile',
  select: 'Seç',
  selectAll: 'Hepsini seç',
  type: 'İstek',
  typeNew: 'Yeni',
  typeChange: 'Değişiklik',
  typeCancel: 'İptal',
  guest: 'Misafir',
  voucher: 'Voucher',
  room: 'Oda',
  board: 'Pansiyon',
  arrival: 'Giriş',
  departure: 'Çıkış',
  nights: 'Gece',
  pax: 'Yetişkin + çocuk + bebek',
  paxShort: 'Kişi',
  dueAt: 'Son cevap',
  overdue: 'Süresi geçti',
  answer: 'Cevap',
  status: 'Durum',
  statusWaiting: 'Bekliyor',
  statusConfirmed: 'Teyitli',
  statusRejected: 'Reddedildi',
  answeredAt: 'Cevap zamanı',
  sentAt: 'Gönderim zamanı',
  confirmationNo: 'Teyit no',
  confirmationNoHint: 'İsteğe bağlı',
  reason: 'Neden',
  reasonRequired: 'Ret nedeni',
  operator: 'Tur operatörü',
  country: 'Pazar',
  honeymoon: 'Balayı',
  directPayment: 'Ödemeyi misafir otele yapar',
  yes: 'Evet',
  guests: 'Misafirler',
  age: 'Yaş',
  adult: 'Yetişkin',
  child: 'Çocuk',
  infant: 'Bebek',
  flights: 'Uçuşlar',
  flightArrival: 'Geliş',
  flightDeparture: 'Dönüş',
  confirm: 'Teyit et',
  confirmCancellation: 'İptali teyit et',
  reject: 'Reddet',
  sendRejection: 'Reddi gönder',
  saveNumber: 'Numarayı kaydet',
  confirmSelected: 'Seçilenleri teyit et',
  bulkQuestion: 'Seçilen istekler teyit numarası olmadan teyit edilsin mi?',
  noWaiting: 'Cevabınızı bekleyen istek yok.',
  noRows: 'Kayıt bulunamadı.',
  noHotel: 'Hesabınıza bağlı otel yok. Lütfen bizimle iletişime geçin.',
  notOpen: 'Bu portal henüz kullanıma açılmadı. Lütfen şimdiki portaldan cevap vermeye devam edin.',
  previous: 'Önceki',
  next: 'Sonraki',
  retry: 'Yeniden dene',
  errorLogin: 'E-posta adresi ya da parola hatalı.',
  errorLocked: 'Hesap geçici olarak kilitlendi; lütfen daha sonra yeniden deneyin.',
  errorPassword: 'Şimdiki parola hatalı.',
  errorNotHotel: 'Bu hesap bir otel hesabı değil.',
  errorNotFound: 'İstek bulunamadı.',
  errorChanged: 'Rezervasyon ya da cevabı bu arada değişti. Liste yenilendi; lütfen denetleyip yeniden cevaplayın.',
  errorConfirmed: 'Teyit edilmiş istek buradan reddedilemez. Lütfen bizimle iletişime geçin.',
  errorTooMany: 'Çok fazla istek gönderildi; lütfen bir dakika sonra yeniden deneyin.',
  errorNetwork: 'Sunucuya ulaşılamıyor. Bağlantınızı denetleyip yeniden deneyin.',
  errorUnexpected: 'Beklenmeyen bir hata oluştu. Lütfen yeniden deneyin.',
};

export const C_TEXTS: Record<Language, Texts> = { EN: C_EN, TR: C_TR };

/** İlk açılışta tarayıcının dili; kullanıcının seçimi sonra saklanır. */
export function browserLanguage(ALanguage: string): Language {
  return ALanguage.toLowerCase().startsWith('tr') ? 'TR' : 'EN';
}

export type ErrorSource = 'login' | 'password' | 'load' | 'answer';

/** Sunucunun İngilizce hata metni yerine portalın dilinde metin; tanınmayan 400'de sunucunun metni kalır. */
export function errorText(E: unknown, ATexts: Texts, ASource: ErrorSource): string {
  if (!(E instanceof ApiError)) return ATexts.errorUnexpected;
  if (E.status === 0 && (E.code === C_CODE_NETWORK || E.code === C_CODE_TIMEOUT)) return ATexts.errorNetwork;
  switch (E.status) {
    case 401:
      return ASource === 'password' ? ATexts.errorPassword : ATexts.errorLogin;
    case 403:
      return ATexts.errorNotHotel;
    case 404:
      return ATexts.errorNotFound;
    case 409:
      return ATexts.errorChanged;
    case 422:
      return ATexts.errorConfirmed;
    case 423:
      return ATexts.errorLocked;
    case 429:
      return ATexts.errorTooMany;
    case 400: {
      // En kısa uzunluk sunucunun ayarıdır (MinPasswordLength); yalnızca hata metninde gelir.
      const LLength = ASource === 'password' ? /\d+/.exec(E.message)?.[0] : undefined;
      return LLength ? ATexts.passwordTooShort.replace('{0}', LLength) : E.message;
    }
    default:
      return ATexts.errorUnexpected;
  }
}

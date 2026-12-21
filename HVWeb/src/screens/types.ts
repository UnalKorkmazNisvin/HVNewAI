import type { FormPage } from '../lib/catalog';

/** Kendi ekranı olan formlara (masaüstü TfrmMain.FormItem) verilen bilgiler. */
export interface CustomScreenProps {
  page: FormPage;
  formId: number;
  title: string;
  listLanguage: string;
}

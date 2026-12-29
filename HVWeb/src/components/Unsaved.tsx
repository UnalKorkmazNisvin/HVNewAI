import { createContext, useContext, useEffect, useId } from 'react';

/** Açık ekrandaki bir form, kaydedilmemiş değişikliği olduğunu ya da kalmadığını bildirir. */
export type ReportUnsaved = (AKey: string, AUnsaved: boolean) => void;

/** Modül sayfası dinler: Dashboard'a dönmeden önce sorar (masaüstü TfrmModuleMain.CanLeave). */
export const UnsavedContext = createContext<ReportUnsaved>(() => undefined);

/** Kaydedilmemiş değişikliği modül sayfasına bildirir; form kapanınca bildirim kalkar. */
export function useReportUnsaved(AUnsaved: boolean): void {
  const report = useContext(UnsavedContext);
  const key = useId();
  useEffect(() => {
    report(key, AUnsaved);
    return () => report(key, false);
  }, [report, key, AUnsaved]);
}

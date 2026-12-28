import { createContext, useContext } from 'react';
import markUrl from '@brand/hv-mark.svg';

/** Kurulumun kendi markası (yalnızca otel portalı, portal/src/brand.ts). Verilmezse HappyVerse görünür. */
export interface CustomBrand {
  name: string;
  logoUrl: string | null;
  footer: string;
}

export const BrandContext = createContext<CustomBrand | null>(null);

/** Marka işareti (HVDesktop/Assets/hv-mark.svg). Yanında ad yazılıysa alternatif metin boştur. */
export function BrandMark({ size, decorative = true }: { size: number; decorative?: boolean }) {
  const LCustom = useContext(BrandContext);
  if (LCustom) {
    if (!LCustom.logoUrl) return null;
    // Müşterinin logosu kare olmayabilir: yükseklik sabit, genişlik logonun oranıyla.
    return <img className="brand-mark brand-mark-custom" src={LCustom.logoUrl} height={size} alt={decorative ? '' : LCustom.name} />;
  }
  return <img className="brand-mark" src={markUrl} width={size} height={size} alt={decorative ? '' : 'HappyVerse'} />;
}

/** "HappyVerse" yazısı: "Verse" marka mavisiyle (logo ve banner'lardaki gibi). */
export function BrandName({ className = '' }: { className?: string }) {
  const LCustom = useContext(BrandContext);
  if (LCustom) return <span className={`brand-name ${className}`.trim()}>{LCustom.name}</span>;
  return (
    <span className={`brand-name ${className}`.trim()}>
      Happy<span className="brand-verse">Verse</span>
    </span>
  );
}

export const C_BRAND_TAGLINE = 'The entire universe of tourism, on one platform';

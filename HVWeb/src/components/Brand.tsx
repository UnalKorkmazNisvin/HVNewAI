import markUrl from '@brand/hv-mark.svg';

/** Marka işareti (HVDesktop/Assets/hv-mark.svg). Yanında ad yazılıysa alternatif metin boştur. */
export function BrandMark({ size, decorative = true }: { size: number; decorative?: boolean }) {
  return <img className="brand-mark" src={markUrl} width={size} height={size} alt={decorative ? '' : 'HappyVerse'} />;
}

/** "HappyVerse" yazısı: "Verse" marka mavisiyle (logo ve banner'lardaki gibi). */
export function BrandName({ className = '' }: { className?: string }) {
  return (
    <span className={`brand-name ${className}`.trim()}>
      Happy<span className="brand-verse">Verse</span>
    </span>
  );
}

export const C_BRAND_TAGLINE = 'The entire universe of tourism, on one platform';

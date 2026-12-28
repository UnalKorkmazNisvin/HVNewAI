import { iconSvg, type IconName } from '../lib/icons';

/** Gömülü SVG simge (src/lib/icons.ts); rengi yazı renginden alır. İçerik pakette sabittir, dışarıdan gelmez. */
export function Glyph({ glyph }: { glyph: IconName }) {
  return <span className="glyph" aria-hidden dangerouslySetInnerHTML={{ __html: iconSvg(glyph) }} />;
}

import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';
import { fileURLToPath, URL } from 'node:url';
import { C_DEMO_PORT } from './demo/api.ts';
import { demoServer } from './demo/server.ts';

const C_WEB = fileURLToPath(new URL('..', import.meta.url));
const C_REPO = fileURLToPath(new URL('../..', import.meta.url));

// Otel portalı: HVWeb'in ortak parçalarını kullanan ayrı uygulama. Kendi klasörüne derlenir (dist-portal) ve HVWeb'den
// ayrı yayımlanır; iç ekranlar bu pakete girmez (portal/src/imports.test.ts).
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, C_WEB, '');
  // `npm run demo:portal`: uydurma veri, API'ye bağlanmaz (demo/server.ts).
  const isDemo = mode === 'demo';
  return {
    root: fileURLToPath(new URL('.', import.meta.url)),
    envDir: C_WEB,
    // Verilmezse HVWeb'in önbelleği kullanılır; aynı anda açık sunucular birbirinin dosyalarını siler.
    cacheDir: `${C_WEB}node_modules/.vite-portal-${isDemo ? 'demo' : 'dev'}`,
    // Göreli adres ve HashRouter: portal herhangi bir klasörden, sunucuda yönlendirme kuralı olmadan açılır.
    base: './',
    // Yalnızca portal/public (IIS'in web.config'i); HVWeb/public'teki kayıt ikonları otele gitmez.
    publicDir: 'public',
    plugins: isDemo ? [react(), demoServer()] : [react()],
    define: {
      'import.meta.env.VITE_HV_PORTAL': JSON.stringify('1'),
      // .env'de tam adres yazılı olsa da deneme gerçek API'ye gitmez.
      ...(isDemo ? { 'import.meta.env.VITE_HV_API_BASE': JSON.stringify('/hv/api/') } : {}),
    },
    resolve: {
      alias: {
        '@design': fileURLToPath(new URL('../../Design/build', import.meta.url)),
        '@brand': fileURLToPath(new URL('../../HVDesktop/Assets', import.meta.url)),
      },
    },
    build: { outDir: fileURLToPath(new URL('../dist-portal', import.meta.url)), emptyOutDir: true },
    server: {
      // Yalnızca bu bilgisayardan açılır. Port doluysa başka porta geçmez, hata verir.
      host: 'localhost',
      port: isDemo ? C_DEMO_PORT : 5174,
      strictPort: true,
      fs: { allow: [C_REPO] },
      proxy: isDemo ? undefined : { '/hv/api': { target: env.HV_API_TARGET || 'http://127.0.0.1:2301', changeOrigin: true } },
    },
  };
});

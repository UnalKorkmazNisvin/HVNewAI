import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';
import { fileURLToPath, URL } from 'node:url';

const C_WEB = fileURLToPath(new URL('..', import.meta.url));
const C_REPO = fileURLToPath(new URL('../..', import.meta.url));

// Otel portalı: HVWeb'in ortak parçalarını kullanan ayrı uygulama. Kendi klasörüne derlenir (dist-portal) ve HVWeb'den
// ayrı yayımlanır; iç ekranlar bu pakete girmez (portal/src/imports.test.ts).
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, C_WEB, '');
  return {
    root: fileURLToPath(new URL('.', import.meta.url)),
    envDir: C_WEB,
    // Göreli adres ve HashRouter: portal herhangi bir klasörden, sunucuda yönlendirme kuralı olmadan açılır.
    base: './',
    // Yalnızca portal/public (IIS'in web.config'i); HVWeb/public'teki kayıt ikonları otele gitmez.
    publicDir: 'public',
    plugins: [react()],
    define: { 'import.meta.env.VITE_HV_PORTAL': JSON.stringify('1') },
    resolve: {
      alias: {
        '@design': fileURLToPath(new URL('../../Design/build', import.meta.url)),
        '@brand': fileURLToPath(new URL('../../HVDesktop/Assets', import.meta.url)),
      },
    },
    build: { outDir: fileURLToPath(new URL('../dist-portal', import.meta.url)), emptyOutDir: true },
    server: {
      port: 5174,
      fs: { allow: [C_REPO] },
      proxy: { '/hv/api': { target: env.HV_API_TARGET || 'http://127.0.0.1:2301', changeOrigin: true } },
    },
  };
});

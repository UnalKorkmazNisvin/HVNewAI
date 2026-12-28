import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';
import { fileURLToPath, URL } from 'node:url';

// Geliştirmede tarayıcı yalnızca Vite'a konuşur; /hv/api istekleri HVApiService'e aktarılır.
// Böylece geliştirme sırasında CORS beyaz listesine (corsOrigins) giriş gerekmez.
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), '');
  const apiTarget = env.HV_API_TARGET || 'http://127.0.0.1:2301';
  return {
    plugins: [react()],
    resolve: {
      alias: {
        // Tasarım belirteçleri tek kaynaktan (Design/tokens.json -> Design/build/tokens.css) gelir.
        '@design': fileURLToPath(new URL('../Design/build', import.meta.url)),
        // Logo ve banner'lar masaüstüyle aynı dosyalardan (HVDesktop/Assets) gelir.
        '@brand': fileURLToPath(new URL('../HVDesktop/Assets', import.meta.url)),
      },
    },
    server: {
      port: 5173,
      proxy: {
        '/hv/api': {
          target: apiTarget,
          changeOrigin: true,
          ws: true,
          // Soket el sıkışmasında tarayıcının Origin'i (localhost:5173) corsOrigins'te olmadığı için sunucu 403
          // döner; geliştirmede istek Vite'tan geldiği için başlık kaldırılır. Üretimde kaynak corsOrigins'e eklenir.
          configure: (proxy) => {
            proxy.on('proxyReqWs', (proxyReq) => proxyReq.removeHeader('origin'));
          },
        },
      },
    },
    test: {
      environment: 'jsdom',
      include: ['src/**/*.test.ts', 'portal/src/**/*.test.ts'],
    },
  };
});

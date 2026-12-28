import type { Plugin } from 'vite';
import { C_DEMO_EMAIL, C_DEMO_PASSWORD, createDemoApi, type DemoReply } from './api.ts';

// Deneme verisini (api.ts) Vite'ın geliştirme sunucusuna takar; derlemede çalışmaz (apply: 'serve').
const C_API = '/hv/api/';

export function demoServer(): Plugin {
  return {
    name: 'hv-portal-demo',
    apply: 'serve',
    configureServer(AServer) {
      const LLog = (AText: string) => AServer.config.logger.info(`  ${AText}`);
      const LHandle = createDemoApi(LLog);
      AServer.httpServer?.once('listening', () =>
        LLog(`DENEME: veri uydurmadır, API'ye bağlanmaz. Giriş: ${C_DEMO_EMAIL} / ${C_DEMO_PASSWORD}`));
      AServer.middlewares.use((ARequest, AResponse, ANext) => {
        const LPath = (ARequest.url ?? '').split('?')[0];
        const send = (AReply: DemoReply) => {
          AResponse.statusCode = AReply.status;
          AResponse.setHeader('Content-Type', 'application/json; charset=utf-8');
          AResponse.end(AReply.body === undefined ? undefined : JSON.stringify(AReply.body));
        };
        if (LPath === '/customer/brand.json') {
          send({ status: 200, body: { name: 'Otel Portalı - DENEME', color: '#8A3FFC', footer: 'Deneme verisi: hiçbir şey kaydedilmez, mail gitmez' } });
          return;
        }
        if (!LPath.startsWith(C_API)) {
          ANext();
          return;
        }
        let LText = '';
        ARequest.on('data', (AChunk) => (LText += AChunk));
        ARequest.on('end', () => {
          try {
            send(LHandle(LPath.slice(C_API.length), LText ? JSON.parse(LText) : {}, ARequest.headers.authorization ?? ''));
          } catch {
            send({ status: 400, body: { error: { code: '0', message: 'Request body is not valid' } } });
          }
        });
      });
    },
  };
}

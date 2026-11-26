import { fileURLToPath } from 'node:url';
import { createServer, createServerModuleRunner } from 'vite';
import blaten from '@blaten/compiler/vite';

const root = fileURLToPath(new URL('.', import.meta.url));
const server = await createServer({
  root, configFile: false, plugins: [blaten()],
  cacheDir: fileURLToPath(new URL('./.vite', import.meta.url)),
  server: { middlewareMode: true, hmr: false, watch: null }, appType: 'custom',
  ssr: { external: ['@blaten/core', '@blaten/datasets', '@blaten/typegpu', 'typegpu', 'webgpu'] },
});
const runner = createServerModuleRunner(server.environments.ssr, { hmr: false });
try { await (await runner.import('/src/main.ts')).main(root) }
finally { await runner.close(); await server.close() }

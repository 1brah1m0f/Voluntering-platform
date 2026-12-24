import process from 'node:process';
import { defineConfig, loadEnv, type Plugin } from 'vite';
import react from '@vitejs/plugin-react';
import { resolveBackendConfig } from './src/lib/backendConfig.ts';

/** /test is shared in chats, so it gets a preview of its own: the same page with another title and picture (vercel.json). */
const testPage: Plugin = {
  name: 'openly-test-page',
  apply: 'build',
  enforce: 'post',
  generateBundle(_, bundle) {
    const index = bundle['index.html'];
    if (index?.type !== 'asset') throw new Error('index.html is missing from the build');
    const [title, about] = ['Sən hansı könüllüsən?', '5 sual, 1 dəqiqə. Tipini öyrən, sənə uyğun proqramları gör və dostlarınla paylaş.'];
    const source = String(index.source)
      .replace(/<title>[^<]*/, `<title>${title} | Openly`)
      .replace(/(<meta (?:property="og|name="twitter):title" content=")[^"]*/g, `$1${title}`)
      .replace(/(<meta (?:name="description|property="og:description|name="twitter:description)" content=")[^"]*/g, `$1${about}`)
      .replace(/(<meta property="og:image:alt" content=")[^"]*/, `$1${title}`)
      .replace(/og-image\.png/g, 'og-test.png')
      .replace(/(<link rel="canonical" href="|<meta property="og:url" content=")[^"]*/g, '$1https://www.openlyapply.com/test');
    this.emitFile({ type: 'asset', fileName: 'test.html', source });
  },
};

export default defineConfig(({ command, mode }) => {
  const env = loadEnv(mode, process.cwd(), 'VITE_');
  resolveBackendConfig({
    url: env.VITE_SUPABASE_URL,
    key: env.VITE_SUPABASE_ANON_KEY,
    enableDemo: env.VITE_ENABLE_DEMO,
    production: command === 'build',
  });
  return { plugins: [react(), testPage], build: { target: 'es2022' } };
});

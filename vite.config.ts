import process from 'node:process';
import { defineConfig, loadEnv, type Plugin } from 'vite';
import react from '@vitejs/plugin-react';
import { resolveBackendConfig } from './src/lib/backendConfig.ts';

/** Pages that are shared in chats get a preview of their own: the same page with another title, text and picture (vercel.json). */
const PREVIEWS = [
  { path: 'test', title: 'Sən hansı könüllüsən?', about: '5 sual, 1 dəqiqə. Tipini öyrən, sənə uyğun proqramları gör və dostlarınla paylaş.', image: 'og-test.png' },
  { path: 'programs', title: 'Azərbaycanda könüllülük proqramları', about: 'Hansı proqram indi könüllü qəbul edir, minimum şərtlər nədir, necə müraciət olunur.', image: 'og-image.png' },
];
const previews: Plugin = {
  name: 'openly-previews',
  apply: 'build',
  enforce: 'post',
  generateBundle(_, bundle) {
    const index = bundle['index.html'];
    if (index?.type !== 'asset') throw new Error('index.html is missing from the build');
    for (const { path, title, about, image } of PREVIEWS) {
      const source = String(index.source)
        .replace(/<title>[^<]*/, `<title>${title} | Openly`)
        .replace(/(<meta (?:property="og|name="twitter):title" content=")[^"]*/g, `$1${title}`)
        .replace(/(<meta (?:name="description|property="og:description|name="twitter:description)" content=")[^"]*/g, `$1${about}`)
        .replace(/(<meta property="og:image:alt" content=")[^"]*/, `$1${title}`)
        .replace(/og-image\.png/g, image)
        .replace(/(<link rel="canonical" href="|<meta property="og:url" content=")[^"]*/g, `$1https://www.openlyapply.com/${path}`);
      this.emitFile({ type: 'asset', fileName: `${path}.html`, source });
    }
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
  return { plugins: [react(), previews], build: { target: 'es2022' } };
});

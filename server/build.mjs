// Bundles the server into deploy/ for hosts that just run `node <file>`
// (e.g. Plesk Node.js / Passenger): no node_modules or build step needed there.
import { build } from 'esbuild';
import { cpSync, mkdirSync, rmSync, writeFileSync, readFileSync } from 'node:fs';

rmSync('deploy', { recursive: true, force: true });
mkdirSync('deploy', { recursive: true });

const common = {
  bundle: true,
  platform: 'node',
  target: 'node20',
  format: 'esm',
  sourcemap: false,
  legalComments: 'none',
  // Some CommonJS deps call require(); give ESM bundles one.
  banner: { js: "import { createRequire as __cr } from 'node:module'; const require = __cr(import.meta.url);" },
  logLevel: 'warning',
};
await build({ ...common, entryPoints: ['src/index.ts'], outfile: 'deploy/server.mjs' });
await build({ ...common, entryPoints: ['src/db/migrate-cli.ts'], outfile: 'deploy/migrate.mjs' });
cpSync('drizzle', 'deploy/drizzle', { recursive: true });
// Plesk/Passenger: a CommonJS startup file that loads the ESM bundle, and
// tmp/ for restart.txt. No public/ here: the web UI is uploaded there by FTP
// (scripts/deploy-web.sh) and a Git deploy must never overwrite it.
writeFileSync('deploy/app.cjs', "// Startup file for Plesk / Passenger.\nimport('./server.mjs').catch((e) => {\n  console.error(e);\n  process.exit(1);\n});\n");
mkdirSync('deploy/tmp', { recursive: true });
writeFileSync('deploy/tmp/.keep', '');

const pkg = JSON.parse(readFileSync('package.json', 'utf8'));
writeFileSync(
  'deploy/package.json',
  JSON.stringify(
    {
      name: pkg.name,
      version: pkg.version,
      private: true,
      license: pkg.license,
      type: 'module',
      engines: { node: '>=20' },
      main: 'app.cjs',
      scripts: { start: 'node app.cjs', migrate: 'node migrate.mjs' },
    },
    null,
    2,
  ) + '\n',
);
writeFileSync(
  'deploy/.env.example',
  `# Copy to .env next to server.mjs (or set these in the hosting panel).
DATABASE_URL=mysql://USER:PASSWORD@localhost:3306/DBNAME
BETTER_AUTH_SECRET=  # openssl rand -base64 32
BETTER_AUTH_URL=https://api.example.com
CORS_ORIGINS=https://example.com
NODE_ENV=production
`,
);
console.log('deploy/ ready: server.mjs, migrate.mjs, drizzle/, package.json');

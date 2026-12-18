// Carga en el navegador/webview los SQL reales del repo (una sola fuente de verdad, sin copias).
import { boot } from './engine'
import { demoFixture } from './scenario'

const migrations = import.meta.glob('../../../supabase/migrations/*.sql', { query: '?raw', import: 'default', eager: true }) as Record<string, string>
import stub from '../../../supabase/tests/support/00_supabase_stub.sql?raw'
import seed from '../../../supabase/seed.sql?raw'

export const bootDemo = () => boot({ stub, seed: seed + '\n' + demoFixture, migrations: Object.keys(migrations).sort().map((k) => migrations[k]) })

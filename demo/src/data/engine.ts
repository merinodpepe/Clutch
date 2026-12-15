// Motor de datos de la demo: Postgres real (PGlite) con las migraciones y el seed reales del repo.
// Las reglas de negocio viven en las RPC/triggers/RLS; aquí solo se cambia de actor y se traducen errores.
import { PGlite } from '@electric-sql/pglite'
import { btree_gist } from '@electric-sql/pglite/contrib/btree_gist'

export type Actor = { uid: string; kind?: 'ai_agent' } | 'service'
export type Row = Record<string, any>
export type Q = (sql: string, params?: unknown[]) => Promise<Row[]>

/** Error de negocio de las RPC (SQLSTATE CL001, mensaje = clave estable). */
export class BusinessError extends Error {
  constructor(public key: string) { super(key) }
}
export class PermissionError extends Error {}

export type SqlSources = { stub: string; migrations: string[]; seed: string }

export async function boot(src: SqlSources): Promise<PGlite> {
  const db = new PGlite({ extensions: { btree_gist } })
  await db.exec('create schema if not exists extensions; create extension if not exists btree_gist with schema extensions;')
  for (const sql of [src.stub, ...src.migrations, src.seed]) await db.exec(sql)
  return db
}

export async function run<T>(db: PGlite, actor: Actor, fn: (q: Q) => Promise<T>): Promise<T> {
  try {
    return await db.transaction(async (tx) => {
      const claims = actor === 'service'
        ? { role: 'service_role' }
        : { sub: actor.uid, role: 'authenticated', ...(actor.kind ? { actor_kind: actor.kind } : {}) }
      await tx.query(`select set_config('request.jwt.claims', $1, true), set_config('request.jwt.claim.sub', $2, true)`,
        [JSON.stringify(claims), actor === 'service' ? '' : actor.uid])
      await tx.exec(actor === 'service' ? 'set local role service_role' : 'set local role authenticated')
      return fn(async (sql, params) => (await tx.query(sql, params as any[])).rows as Row[])
    })
  } catch (e: any) {
    if (e?.code === 'CL001') throw new BusinessError(e.message)
    if (e?.code === '42501') throw new PermissionError(e.message)
    throw e
  }
}

import { useEffect, useMemo, useState } from 'react'
import type { PGlite } from '@electric-sql/pglite'
import { ACTORS, type ActorKey } from './data/actors'
import { makeApi } from './data/api'
import { bootDemo } from './data/sources'
import { C, Phone, type Msg } from './ui/kit'
import { SecretariaApp } from './ui/Secretaria'
import { ProfesorApp } from './ui/Profesor'
import { AlumnoApp } from './ui/Alumno'

export function App() {
  const [db, setDb] = useState<PGlite>(); const [tick, setTick] = useState(0); const [who, setWho] = useState<ActorKey>('sara')
  const [inbox, setInbox] = useState<Msg[]>([]); const [t, setT] = useState<{ t: string; bad?: boolean }>()
  const start = async () => { setDb(undefined); setInbox([]); setDb(await bootDemo()) }
  useEffect(() => { start() }, [])
  const api = useMemo(() => db && makeApi(db), [db])
  useEffect(() => { if (t) { const h = setTimeout(() => setT(undefined), 3500); return () => clearTimeout(h) } }, [t])
  if (!api) return <div className="grid h-screen place-items-center text-stone-500">Preparando la base de datos de la demo…</div>
  const actor = ACTORS[who]
  const ctx = { api, tick, bump: () => setTick((x) => x + 1), actor, inbox, send: (m: Omit<Msg, 'id'>) => setInbox((i) => [...i, { ...m, id: i.length }]), toast: (x: string, bad?: boolean) => setT({ t: x, bad }) }
  return (
    <C.Provider value={ctx}>
      <div className="flex h-screen flex-col">
        <div className="flex items-center gap-2 border-b border-stone-200 bg-white px-4 py-2 text-sm">
          <span className="mr-2 font-semibold">Ver como:</span>
          {(Object.keys(ACTORS) as ActorKey[]).map((k) => <button key={k} onClick={() => setWho(k)} className={`rounded-full px-3 py-1 ${who === k ? 'bg-brand text-white' : 'bg-stone-100 hover:bg-stone-200'}`}>{ACTORS[k].name} <span className="opacity-70">· {ACTORS[k].sub}</span></button>)}
          <button onClick={start} className="ml-auto text-xs text-stone-500 underline">Reiniciar demo</button>
          <span className="text-xs text-stone-400">Datos ficticios · *@demo.invalid</span>
        </div>
        <div key={who} className="min-h-0 flex-1 overflow-auto bg-stone-100">
          {actor.role === 'secretaria' ? <div className="h-full bg-paper"><SecretariaApp /></div> : <div className="py-4"><Phone>{actor.role === 'profesor' ? <ProfesorApp /> : <AlumnoApp />}</Phone></div>}
        </div>
        {t && <div className={`fixed bottom-6 left-1/2 -translate-x-1/2 rounded-lg px-4 py-2 text-sm text-white shadow-lg ${t.bad ? 'bg-red-600' : 'bg-stone-900'}`}>{t.t}</div>}
      </div>
    </C.Provider>)
}

import { useEffect, useMemo, useState } from 'react'
import type { PGlite } from '@electric-sql/pglite'
import { ACTORS, type ActorKey } from './data/actors'
import { makeApi } from './data/api'
import { bootDemo } from './data/sources'
import { C, Icon, Logo, Phone, type Msg } from './ui/kit'
import { SecretariaApp } from './ui/Secretaria'
import { ProfesorApp } from './ui/Profesor'
import { AlumnoApp } from './ui/Alumno'

export function App() {
  const [db, setDb] = useState<PGlite>(); const [tick, setTick] = useState(0); const [who, setWho] = useState<ActorKey>('sara')
  const [inbox, setInbox] = useState<Msg[]>([]); const [t, setT] = useState<{ t: string; bad?: boolean; n: number }>()
  const start = async () => { setDb(undefined); setInbox([]); setDb(await bootDemo()) }
  useEffect(() => { start() }, [])
  const api = useMemo(() => db && makeApi(db), [db])
  useEffect(() => { if (t) { const h = setTimeout(() => setT(undefined), 4000); return () => clearTimeout(h) } }, [t])
  if (!api) return (
    <div className="grid h-screen place-items-center bg-paper">
      <div className="flex flex-col items-center gap-4 text-center">
        <span className="grid size-14 place-items-center rounded-2xl bg-ink text-white"><Logo className="size-8 animate-pulse" /></span>
        <div><div className="font-road text-xl font-bold">Clutch</div><p className="mt-1 text-sm text-muted" role="status">Preparando la autoescuela de prueba…</p></div>
      </div>
    </div>)
  const actor = ACTORS[who]
  const ctx = { api, tick, bump: () => setTick((x) => x + 1), actor, inbox, send: (m: Omit<Msg, 'id'>) => setInbox((i) => [...i, { ...m, id: i.length }]), toast: (x: string, bad?: boolean) => setT({ t: x, bad, n: Date.now() }) }
  return (
    <C.Provider value={ctx}>
      <div className="flex h-screen flex-col">
        <div className="flex items-center gap-3 border-b border-white/10 bg-ink px-4 py-2.5 text-white">
          <span className="flex w-52 shrink-0 items-center gap-2 pl-1.5"><Logo className="size-6 text-white" /><span className="font-road text-lg font-extrabold tracking-[-0.02em]">Clutch</span><span className="rounded-md bg-white/10 px-1.5 py-0.5 text-[10px] font-bold tracking-wide text-stone-300">DEMO</span></span>
          <span id="ver-como" className="text-[13px] font-semibold text-stone-400">Ver como</span>
          <div role="group" aria-labelledby="ver-como" className="flex gap-1 rounded-2xl bg-white/[0.07] p-1">
            {(Object.keys(ACTORS) as ActorKey[]).map((k) => { const on = who === k; return (
              <button key={k} aria-pressed={on} onClick={() => setWho(k)}
                className={`flex min-h-10 items-center gap-2.5 rounded-xl px-3 text-left whitespace-nowrap transition-[background-color,box-shadow,color] duration-150 ${on ? 'bg-white text-ink shadow-[0_1px_3px_rgba(0,0,0,0.3)]' : 'text-stone-300 hover:bg-white/10 hover:text-white'}`}>
                <span className={`grid size-7 place-items-center rounded-full text-xs font-bold ${on ? 'bg-brand-dark text-white' : 'bg-white/10 text-stone-300'}`} aria-hidden="true">{ACTORS[k].name[0]}</span>
                <span className="leading-tight"><span className="block text-[13px] font-semibold">{ACTORS[k].name}</span><span className={`block text-[11px] ${on ? 'text-muted' : 'text-stone-400'}`}>{ACTORS[k].sub}</span></span>
              </button>) })}
          </div>
          <span className="ml-auto hidden text-xs text-stone-400 2xl:inline">Datos ficticios · *@demo.invalid</span>
          <button onClick={start} className="inline-flex min-h-10 items-center gap-1.5 rounded-xl px-3 text-[13px] font-medium text-stone-300 transition-colors duration-150 hover:bg-white/10 hover:text-white max-2xl:ml-auto"><Icon n="reset" className="size-4" />Reiniciar demo</button>
        </div>
        <div key={who} className="min-h-0 flex-1 overflow-auto bg-[#e4e6e3]">
          {actor.role === 'secretaria' ? <div className="h-full bg-paper"><SecretariaApp /></div> : <div className="py-5"><Phone>{actor.role === 'profesor' ? <ProfesorApp /> : <AlumnoApp />}</Phone></div>}
        </div>
        <div aria-live="polite" role="status">
          {t && <div key={t.n} className={`toast fixed bottom-6 left-1/2 flex -translate-x-1/2 items-center gap-2.5 rounded-2xl py-3 pr-5 pl-3.5 text-sm font-medium text-white shadow-[0_12px_32px_-8px_rgba(28,25,23,0.5)] ${t.bad ? 'bg-red-700' : 'bg-ink'}`}>
            <span className={`grid size-6 place-items-center rounded-full ${t.bad ? 'bg-white/20' : 'bg-brand'}`}><Icon n={t.bad ? 'x' : 'check'} className="size-3.5" /></span>{t.t}</div>}
        </div>
      </div>
    </C.Provider>)
}

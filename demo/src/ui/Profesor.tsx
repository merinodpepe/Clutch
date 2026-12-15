import { useState } from 'react'
import { AppHeader, Badge, Btn, Card, Empty, Loading, Row, TabBar, Time, dayKey, dayLbl, hour, iso, relDay, useAct, useC, useData } from './kit'

const SK: [string, string][] = [['roundabouts', 'Rotondas'], ['parking_parallel', 'Aparcar en línea'], ['intersections_priority', 'Intersecciones'], ['mirrors_signals', 'Retrovisores y señales'], ['anticipation', 'Anticipación']]

/** Puntuación 1–5 como grupo de botones con estado accesible. */
function Score({ label, value, onChange, strong }: { label: string; value?: number; onChange: (v: number) => void; strong?: boolean }) {
  return (
    <div role="group" aria-label={label} className="flex items-center justify-between gap-3">
      <span className={`text-sm ${strong ? 'font-semibold' : ''}`}>{label}</span>
      <span className="flex gap-1">{[1, 2, 3, 4, 5].map((v) => (
        <button key={v} aria-pressed={value === v} aria-label={`${v} de 5`} onClick={() => onChange(v)}
          className={`tnum grid size-10 place-items-center rounded-lg font-road text-sm font-bold transition-[background-color,border-color,color,transform] duration-150 active:scale-[0.94] ${value === v ? (strong ? 'bg-ink text-white' : 'bg-brand-dark text-white') : 'border border-line bg-white text-muted hover:border-stone-400 hover:text-ink'}`}>{v}</button>))}</span>
    </div>)
}

function Evaluar({ l, onDone }: { l: any; onDone: () => void }) {
  const { api, actor } = useC(); const act = useAct()
  const [sc, setSc] = useState<Record<string, number>>({}); const [overall, setOverall] = useState(4); const [ready, setReady] = useState(false); const [txt, setTxt] = useState('')
  return (
    <div className="reveal mt-3 space-y-3 rounded-xl bg-stone-50 p-4">
      {SK.map(([k, n]) => <Score key={k} label={n} value={sc[k]} onChange={(v) => setSc({ ...sc, [k]: v })} />)}
      <div className="border-t border-line pt-3"><Score strong label="Nota global" value={overall} onChange={setOverall} /></div>
      <label className="block text-[13px] font-medium">Comentario para el alumno
        <textarea name="comentario" value={txt} onChange={(e) => setTxt(e.target.value)} rows={2} placeholder="Ej.: buena incorporación, revisar retrovisor al girar…" className="mt-1.5 w-full rounded-lg border border-line bg-white p-2.5 text-sm font-normal placeholder:text-stone-400" /></label>
      <label className="flex min-h-11 cursor-pointer items-center gap-3 rounded-lg text-sm"><input type="checkbox" checked={ready} onChange={(e) => setReady(e.target.checked)} className="size-5 accent-brand-dark" />Proponer para examen</label>
      <div className="flex gap-2"><Btn size="lg" className="flex-1" icon="check" onClick={() => act(async () => { await api.evaluate(actor, l.id, (actor as any).instructorId, l.student_id, overall, txt, '', ready, sc); onDone() }, 'Evaluación guardada')}>Guardar evaluación</Btn>
        <Btn size="lg" kind="ghost" onClick={onDone}>Ahora no</Btn></div>
    </div>)
}

/** Resumen del día dentro de la cabecera: cuántas, la siguiente y si hay algo por cerrar. */
function Summary({ les }: { les: any[] }) {
  const t = dayKey(new Date()); const now = new Date()
  const today = les.filter((l) => dayKey(l.starts_at) === t && !String(l.status).startsWith('cancelled'))
  const due = les.filter((l) => l.status === 'scheduled' && new Date(l.starts_at) < now).length
  const next = les.filter((l) => l.status === 'scheduled' && new Date(l.starts_at) > now)[0]
  return (
    <div className="mt-5 grid grid-cols-3 divide-x divide-white/10 rounded-2xl bg-white/[0.06]">
      {[['Hoy', today.length, ''], ['Por cerrar', due, due ? 'text-brand' : ''], ['Siguiente', next ? <>{hour(next.starts_at)}{dayKey(next.starts_at) !== t && <span className="mt-1 block font-sans text-[11px] font-semibold text-stone-400">{relDay(next.starts_at).toLowerCase()}</span>}</> : '–', '']].map(([l, v, c]) => (
        <div key={l as string} className="min-w-0 px-3 py-3"><div className="text-[11px] font-medium text-stone-400">{l}</div><div className={`tnum mt-0.5 font-road text-2xl leading-none font-extrabold ${c}`}>{v}</div></div>))}
    </div>)
}

export function ProfesorApp() {
  const { api, actor } = useC(); const act = useAct(); const iid = (actor as any).instructorId as string
  const [tab, setTab] = useState<'dia' | 'disp'>('dia'); const [open, setOpen] = useState<string | null>(null)
  const les = useData(() => api.instructorLessons(actor, iid)); const ev = useData(() => api.evaluatedLessonIds(actor, iid)); const av = useData(() => api.availability(actor, iid))
  const today = dayKey(new Date())
  const DAYS = ['', 'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo']
  const byDay = new Map<string, any[]>(); les?.forEach((l) => { const k = dayKey(l.starts_at); byDay.set(k, [...(byDay.get(k) ?? []), l]) })
  return (<>
    <main className="flex-1 overflow-y-auto overscroll-contain">
    <AppHeader sub="Profesor · Autoescuela Demo" title={actor.name}>{tab === 'dia' && les && <Summary les={les} />}</AppHeader>
    <div className="space-y-3 p-3">
      {tab === 'dia' && <>
        {!les ? <Card><Loading /></Card> : !les.length && <Card><Empty icon="calendar" t="No tienes prácticas próximas. Cuando un alumno reserve contigo, aparecerá aquí." /></Card>}
        {[...byDay.entries()].map(([k, list]) => (
          <Card key={k} title={relDay(list[0].starts_at)} hint={k === today ? `${list.length} ${list.length === 1 ? 'práctica' : 'prácticas'} hoy` : dayLbl(list[0].starts_at)}>
            <div className="relative"><span aria-hidden="true" className="lane-dash-y absolute top-6 bottom-6 left-[9px] w-0.5" />
            {list.map((l) => { const started = new Date(l.starts_at) < new Date(); const due = l.status === 'scheduled' && started; return (
              <div key={l.id} className={`relative py-3 pl-8 ${due ? 'my-1 -mr-2 rounded-xl bg-brand-wash pr-2' : ''}`}>
                <span aria-hidden="true" className={`absolute top-[23px] left-[3px] z-10 size-3.5 rounded-full border-[3px] ${due ? 'border-brand-dark bg-white ring-4 ring-brand/25' : l.status === 'completed' ? 'border-emerald-600 bg-emerald-600' : l.status === 'scheduled' ? 'border-sign bg-white' : 'border-stone-300 bg-stone-300'}`} />
                <div className="flex items-center gap-4">
                  <Time at={l.starts_at} className={`w-[68px] shrink-0 text-2xl ${due ? 'text-brand-dark' : ''}`} />
                  <div className="min-w-0 flex-1"><div className="truncate text-sm font-semibold">{l.student}</div>
                    <div className="text-xs text-muted">{due ? 'Ya ha empezado: ciérrala' : l.status === 'scheduled' ? 'Podrás cerrarla cuando empiece' : `${hour(l.starts_at)}–${hour(l.ends_at)}`}</div></div>
                  {l.status !== 'scheduled' && <Badge s={l.status} />}
                </div>
                {due && <div className="mt-3 flex gap-2"><Btn size="lg" className="flex-1" icon="check" onClick={() => act(() => api.close(actor, l.id, 'completed'), 'Práctica cerrada: completada')}>Completada</Btn><Btn size="lg" kind="ghost" className="flex-1" onClick={() => act(() => api.close(actor, l.id, 'no_show'), 'Práctica cerrada: no se presentó')}>No se presentó</Btn></div>}
                {l.status === 'completed' && !ev?.has(l.id) && open !== l.id && <Btn kind="ghost" size="sm" icon="star" className="mt-3 min-h-11" onClick={() => setOpen(l.id)}>Evaluar práctica</Btn>}
                {open === l.id && <Evaluar l={l} onDone={() => setOpen(null)} />}
              </div>) })}</div>
          </Card>))}
      </>}
      {tab === 'disp' && <>
        <Card title="Disponibilidad" hint="Los alumnos solo pueden reservar dentro de estas horas y según las reglas de la escuela.">
          {!av ? <Loading /> : !av.length ? <Empty icon="clock" t="Sin horario definido todavía." /> : av.map((a) => <Row key={a.id} className="min-h-12 py-2.5">
            <span className={`flex-1 text-sm ${a.kind === 'block' ? 'font-semibold text-red-700' : 'font-medium'}`}>{a.kind === 'recurring' ? DAYS[a.weekday] : a.kind === 'block' ? 'No disponible' : 'Horas extra'}</span>
            <span className="tnum text-right text-sm text-muted">{a.kind === 'recurring' ? `${String(a.start_time).slice(0, 5)}–${String(a.end_time).slice(0, 5)}` : <>{dayLbl(a.starts_at)} {hour(a.starts_at)}–{hour(a.ends_at)}{a.reason && <span className="block text-xs">{a.reason}</span>}</>}</span></Row>)}
        </Card>
        <Btn kind="ghost" size="lg" icon="plus" className="w-full" onClick={() => { const s = new Date(Date.now() + 2 * 864e5); s.setHours(9, 0, 0, 0); const e = new Date(s); e.setHours(11); act(() => api.addBlock(actor, iid, iso(s), iso(e), 'Cita médica'), 'Bloqueo añadido') }}>Bloquear pasado mañana de 9 a 11 h</Btn></>}
    </div>
    </main>
    <TabBar value={tab} onChange={setTab} tabs={[['dia', 'Mi día', 'sun'], ['disp', 'Disponibilidad', 'clock']]} />
  </>)
}

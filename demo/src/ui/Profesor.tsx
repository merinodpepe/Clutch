import { useState } from 'react'
import { Badge, Btn, Card, Empty, dayKey, dayLbl, hour, iso, useAct, useC, useData } from './kit'

const SK: [string, string][] = [['roundabouts', 'Rotondas'], ['parking_parallel', 'Aparcar en línea'], ['intersections_priority', 'Intersecciones'], ['mirrors_signals', 'Retrovisores/señales'], ['anticipation', 'Anticipación']]

function Evaluar({ l, onDone }: { l: any; onDone: () => void }) {
  const { api, actor } = useC(); const act = useAct()
  const [sc, setSc] = useState<Record<string, number>>({}); const [overall, setOverall] = useState(4); const [ready, setReady] = useState(false); const [txt, setTxt] = useState('')
  return (
    <div className="mt-2 space-y-2 rounded-lg bg-stone-50 p-3 text-sm">
      {SK.map(([k, n]) => <div key={k} className="flex items-center justify-between"><span>{n}</span><span>{[1, 2, 3, 4, 5].map((v) => <button key={v} onClick={() => setSc({ ...sc, [k]: v })} className={`mx-0.5 h-7 w-7 rounded-full text-xs ${sc[k] === v ? 'bg-brand text-white' : 'border border-stone-300 bg-white'}`}>{v}</button>)}</span></div>)}
      <div className="flex items-center justify-between"><b>Nota global</b><span>{[1, 2, 3, 4, 5].map((v) => <button key={v} onClick={() => setOverall(v)} className={`mx-0.5 h-7 w-7 rounded-full text-xs ${overall === v ? 'bg-stone-900 text-white' : 'border border-stone-300 bg-white'}`}>{v}</button>)}</span></div>
      <textarea value={txt} onChange={(e) => setTxt(e.target.value)} placeholder="Comentario para el alumno" className="w-full rounded-md border border-stone-300 p-2 text-xs" />
      <label className="flex items-center gap-2 text-xs"><input type="checkbox" checked={ready} onChange={(e) => setReady(e.target.checked)} />Proponer para examen</label>
      <Btn onClick={() => act(async () => { await api.evaluate(actor, l.id, (actor as any).instructorId, l.student_id, overall, txt, '', ready, sc); onDone() }, 'Evaluación guardada')}>Guardar evaluación</Btn>
    </div>)
}

export function ProfesorApp() {
  const { api, actor } = useC(); const act = useAct(); const iid = (actor as any).instructorId as string
  const [tab, setTab] = useState('dia'); const [open, setOpen] = useState<string | null>(null)
  const les = useData(() => api.instructorLessons(actor, iid)); const ev = useData(() => api.evaluatedLessonIds(actor, iid)); const av = useData(() => api.availability(actor, iid))
  const today = dayKey(new Date())
  const DAYS = ['', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom']
  return (<>
    <header className="bg-stone-900 px-5 pb-4 pt-6 text-white"><div className="text-xs text-stone-400">Clutch · Profesor</div><div className="text-lg font-semibold">{actor.name}</div></header>
    <div className="flex-1 space-y-3 overflow-y-auto p-3">
      {tab === 'dia' && <Card title="Mis prácticas">
        {!les?.length && <Empty t="Sin prácticas próximas." />}
        {les?.map((l) => { const started = new Date(l.starts_at) < new Date(); return (
          <div key={l.id} className="border-b border-stone-100 py-2 text-sm last:border-0">
            <div className="flex items-center justify-between"><div><div className={`font-medium capitalize ${dayKey(l.starts_at) === today ? 'text-brand' : ''}`}>{dayLbl(l.starts_at)} · {hour(l.starts_at)}</div><div className="text-xs text-stone-500">{l.student}</div></div><Badge s={l.status} /></div>
            {l.status === 'scheduled' && started && <div className="mt-2 flex gap-2"><Btn onClick={() => act(() => api.close(actor, l.id, 'completed'), 'Práctica cerrada: completada')}>Completada</Btn><Btn kind="ghost" onClick={() => act(() => api.close(actor, l.id, 'no_show'), 'Práctica cerrada: no presentado')}>No se presentó</Btn></div>}
            {l.status === 'scheduled' && !started && <div className="mt-1 text-xs text-stone-400">Se podrá cerrar cuando empiece.</div>}
            {l.status === 'completed' && !ev?.has(l.id) && <Btn kind="ghost" className="mt-2" onClick={() => setOpen(open === l.id ? null : l.id)}>Evaluar</Btn>}
            {open === l.id && <Evaluar l={l} onDone={() => setOpen(null)} />}
          </div>) })}
      </Card>}
      {tab === 'disp' && <>
        <Card title="Disponibilidad"><p className="mb-2 text-xs text-stone-500">Lo reservable sale de aquí y de las reglas de la escuela.</p>
          {av?.map((a) => <div key={a.id} className="flex justify-between border-b border-stone-100 py-1.5 text-sm last:border-0"><span>{a.kind === 'recurring' ? DAYS[a.weekday] : a.kind === 'block' ? 'Bloqueo' : 'Extra'}</span><span className="text-stone-500">{a.kind === 'recurring' ? `${String(a.start_time).slice(0, 5)}–${String(a.end_time).slice(0, 5)}` : `${dayLbl(a.starts_at)} ${hour(a.starts_at)}–${hour(a.ends_at)}${a.reason ? ' · ' + a.reason : ''}`}</span></div>)}
        </Card>
        <Btn kind="ghost" className="w-full" onClick={() => { const s = new Date(Date.now() + 2 * 864e5); s.setHours(9, 0, 0, 0); const e = new Date(s); e.setHours(11); act(() => api.addBlock(actor, iid, iso(s), iso(e), 'Cita médica'), 'Bloqueo añadido') }}>+ Bloquear pasado mañana 9–11h</Btn></>}
    </div>
    <nav className="grid grid-cols-2 border-t border-stone-200 bg-white text-xs">{[['dia', 'Mi día'], ['disp', 'Disponibilidad']].map(([k, l]) => <button key={k} onClick={() => setTab(k)} className={`py-3 ${tab === k ? 'font-semibold text-brand' : 'text-stone-500'}`}>{l}</button>)}</nav>
  </>)
}

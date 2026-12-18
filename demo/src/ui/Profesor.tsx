import { useState } from 'react'
import { AppHeader, Badge, Btn, Card, Empty, Loading, Row, TabBar, Time, dayLbl, hour, iso, relDay, useAct, useC, useData } from './kit'

const SK: [string, string][] = [['roundabouts', 'Rotondas'], ['parking_parallel', 'Aparcar en línea'], ['intersections_priority', 'Intersecciones'], ['mirrors_signals', 'Retrovisores y señales'], ['anticipation', 'Anticipación']]

/** Puntuación 1–5 como grupo de botones con estado accesible. */
function Score({ label, value, onChange, strong }: { label: string; value?: number; onChange: (v: number) => void; strong?: boolean }) {
  return (
    <div role="group" aria-label={label} className="flex flex-col items-start gap-1">
      <span className={`text-sm ${strong ? 'font-semibold' : ''}`}>{label}</span>
      <span className="flex gap-0.5 sm:gap-1">{[1, 2, 3, 4, 5].map((v) => (
        <button key={v} aria-pressed={value === v} aria-label={`${v} de 5`} onClick={() => onChange(v)}
          className={`tnum grid size-11 place-items-center rounded-lg font-road text-sm font-bold transition-[background-color,border-color,color,transform] duration-150 active:scale-[0.94] ${value === v ? (strong ? 'bg-ink text-white' : 'bg-brand-dark text-white') : 'border border-line bg-white text-muted hover:border-stone-400 hover:text-ink'}`}>{v}</button>))}</span>
    </div>)
}

function Evaluar({ l, onDone }: { l: any; onDone: () => void }) {
  const { api, actor } = useC(); const act = useAct()
  const iid = actor.role === 'profesor' ? actor.instructorId : ''
  const [sc, setSc] = useState<Record<string, number>>({}); const [overall, setOverall] = useState(4); const [ready, setReady] = useState(false); const [txt, setTxt] = useState('')
  return (
    <div className="reveal mt-3 space-y-3 rounded-xl bg-stone-50 p-4">
      {SK.map(([k, n]) => <Score key={k} label={n} value={sc[k]} onChange={(v) => setSc({ ...sc, [k]: v })} />)}
      <div className="border-t border-line pt-3"><Score strong label="Nota global" value={overall} onChange={setOverall} /></div>
      <label className="block text-[13px] font-medium">Comentario para el alumno
        <textarea name="comentario" value={txt} onChange={(e) => setTxt(e.target.value)} rows={2} placeholder="Ej.: buena incorporación, revisar retrovisor al girar…" className="mt-1.5 w-full rounded-lg border border-line bg-white p-2.5 text-sm font-normal placeholder:text-stone-400" /></label>
      <label className="flex min-h-11 cursor-pointer items-center gap-3 rounded-lg text-sm"><input type="checkbox" checked={ready} onChange={(e) => setReady(e.target.checked)} className="size-5 accent-brand-dark" />Proponer para examen</label>
      <div className="flex flex-wrap gap-2"><Btn size="lg" className="flex-1" icon="check" onClick={() => act(async () => { await api.evaluate(actor, l.id, iid, l.student_id, overall, txt, '', ready, sc); onDone() }, 'Evaluación guardada')}>Guardar evaluación</Btn>
        <Btn size="lg" kind="ghost" onClick={onDone}>Ahora no</Btn></div>
    </div>)
}

type InstructorTab = 'dia' | 'disp'

export function ProfesorApp({ initialTab = 'dia', highlightLessonId }: { initialTab?: InstructorTab; highlightLessonId?: string }) {
  const { api, actor } = useC()
  const act = useAct()
  const iid = actor.role === 'profesor' ? actor.instructorId : ''
  const [tab, setTab] = useState<InstructorTab>(initialTab)
  const [open, setOpen] = useState<string>()
  const [absent, setAbsent] = useState<string>()
  const lessons = useData(() => api.instructorLessons(actor, iid), [iid])
  const evaluated = useData(() => api.evaluatedLessonIds(actor, iid), [iid])
  const av = useData(() => api.availability(actor, iid), [iid])
  const now = new Date()
  const relevant = lessons?.filter((l) => !String(l.status).startsWith('cancelled')) ?? []
  const upcoming = relevant.filter((l) => l.status === 'scheduled' && new Date(l.starts_at) > now)
  const toClose = relevant.filter((l) => l.status === 'scheduled' && new Date(l.starts_at) <= now)
  const previous = relevant.filter((l) => l.status !== 'scheduled').reverse()
  const canEvaluate = (l: Record<string, any>) => l.status === 'completed' && evaluated && !evaluated.has(l.id) && +now - +new Date(l.ends_at) <= 48 * 36e5
  const toEvaluate = previous.filter(canEvaluate)
  const closed = evaluated ? previous.filter((l) => !canEvaluate(l)) : []
  const next = upcoming.find((l) => l.id === highlightLessonId) ?? upcoming[0]
  const DAYS = ['', 'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo']

  const practice = (l: Record<string, any>) => {
    const due = l.status === 'scheduled' && new Date(l.starts_at) <= now
    const expired = +now - +new Date(l.starts_at) > 48 * 36e5
    return <article key={l.id} className={`border-b border-line py-3 last:border-0 ${due ? 'bg-brand-wash -mx-2 rounded-xl border-0 px-3' : ''}`}>
      <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
        <Time at={l.starts_at} className={`shrink-0 text-3xl ${due ? 'text-brand-dark' : ''}`} />
        <div className="min-w-[7rem] flex-1"><div className="text-sm font-bold">{l.student}</div>
          <div className="text-xs text-muted first-letter:uppercase">{relDay(l.starts_at)} · Hasta las {hour(l.ends_at)}</div>
          {l.pickup_location && <div className="text-xs text-muted">{l.pickup_location}</div>}
        </div>
        {!due && l.status !== 'scheduled' && <Badge s={l.status} />}
      </div>
      {due && (expired ? <p className="mt-2 text-sm text-muted">El plazo de cierre ha vencido. Avísalo a Secretaría.</p> : absent === l.id
        ? <div className="reveal mt-3">
          <p className="mb-2 text-sm">¿Confirmas que {l.student} no se presentó?</p>
          <div className="flex flex-wrap gap-2">
            <Btn kind="danger" onClick={async () => { if (await act(() => api.close(actor, l.id, 'no_show'), 'Práctica cerrada como ausencia')) setAbsent(undefined) }}>Confirmar ausencia</Btn>
            <Btn kind="ghost" onClick={() => setAbsent(undefined)}>Volver</Btn>
          </div>
        </div>
        : <div className="mt-3 flex flex-wrap gap-2">
          <Btn className="flex-1" icon="check" onClick={() => act(() => api.close(actor, l.id, 'completed'), 'Práctica cerrada: completada')}>Completada</Btn>
          <Btn kind="ghost" className="flex-1" onClick={() => setAbsent(l.id)}>No se presentó</Btn>
        </div>)}
      {canEvaluate(l) && open !== l.id && <Btn kind="ghost" size="sm" icon="star" className="mt-3" onClick={() => setOpen(l.id)}>Evaluar práctica</Btn>}
      {open === l.id && <Evaluar l={l} onDone={() => setOpen(undefined)} />}
    </article>
  }

  return <>
    <main className="min-h-0 flex-1 overflow-y-auto overscroll-contain">
    <AppHeader sub="Profesor · Autoescuela Demo" title={actor.name.split(' ')[0]} />
    <div className="space-y-3 p-3">
      {tab === 'dia' && <>
        {!lessons && <Card><Loading /></Card>}
        {highlightLessonId && next && <Card title="Próxima práctica">{practice(next)}</Card>}
        {toClose.length > 0 && <Card title="Por cerrar" className="office-recovery">{toClose.map(practice)}</Card>}
        {toEvaluate.length > 0 && <Card title="Por evaluar">{toEvaluate.map(practice)}</Card>}
        {!highlightLessonId && next && <Card title="Próxima práctica">{practice(next)}</Card>}
        {lessons && !next && <Card title="Próximas prácticas"><Empty icon="calendar" t="No tienes prácticas programadas." /></Card>}
        {upcoming.length > 1 && <Card title="Resto de la agenda">{upcoming.filter((l) => l !== next).map(practice)}</Card>}
        {closed.length > 0 && <Card title="Prácticas cerradas">{closed.map(practice)}</Card>}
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
  </>
}

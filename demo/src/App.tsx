import { useEffect, useMemo, useRef, useState } from 'react'
import type { PGlite } from '@electric-sql/pglite'
import { ACTORS, type ActorKey } from './data/actors'
import { makeApi } from './data/api'
import { bootDemo } from './data/sources'
import { Btn, C, Icon, Logo, Phone, type Msg } from './ui/kit'
import { SecretariaApp } from './ui/Secretaria'
import { ProfesorApp } from './ui/Profesor'
import { AlumnoApp } from './ui/Alumno'
import { confirmedStep, Guide, guideActor, type GuideStep, type Tour } from './ui/Guide'
import './shell.css'

const roles = { sara: 'Secretaría', pablo: 'Profesor', ana: 'Alumna con bono', carla: 'Alumna' }
const nextStep: Partial<Record<GuideStep, GuideStep>> = { start: 'book', balance: 'cancel', assigned: 'check', check: 'done' }

export function App() {
  const [db, setDb] = useState<PGlite>()
  const [tick, setTick] = useState(0)
  const [generation, setGeneration] = useState(0)
  const [bootError, setBootError] = useState(false)
  const [who, setWho] = useState<ActorKey>('sara')
  const [inbox, setInbox] = useState<Msg[]>([])
  const [notice, setNotice] = useState<{ text: string; error: boolean }>()
  const [tour, setTour] = useState<Tour>({ step: 'start' })
  const [guiding, setGuiding] = useState(false)
  const [checking, setChecking] = useState(false)
  const activeDb = useRef<PGlite | undefined>(undefined)
  const dialog = useRef<HTMLDialogElement>(null)
  const guideButton = useRef<HTMLButtonElement>(null)
  const alive = useRef(0)

  const api = useMemo(() => db && makeApi(db), [db])
  const toast = (text: string, error = false) => setNotice({ text, error })
  const restart = () => {
    dialog.current?.close()
    alive.current++
    setChecking(false)
    activeDb.current = undefined
    setDb(undefined)
    setBootError(false)
    setWho('sara')
    setInbox([])
    setNotice(undefined)
    setTour({ step: 'start' })
    setGuiding(false)
    setGeneration((n) => n + 1)
  }
  useEffect(() => {
    let current = true
    let opened: PGlite | undefined
    // Espera al montaje definitivo también en el modo estricto de desarrollo.
    void Promise.resolve().then(async () => {
      if (!current) return
      try {
        opened = await bootDemo()
        if (current) { activeDb.current = opened; setDb(opened) }
        else await opened.close()
      } catch (error) {
        if (current) { console.error(error); setBootError(true) }
      }
    })
    return () => { current = false; if (opened) void opened.close().catch(console.error) }
  }, [generation])
  useEffect(() => { setNotice(undefined) }, [who])
  useEffect(() => {
    if (!notice) return
    const timer = setTimeout(() => setNotice(undefined), notice.error ? 8000 : 4000)
    return () => clearTimeout(timer)
  }, [notice])
  useEffect(() => {
    if (!api || !guiding) return
    let current = true
    void confirmedStep(api, tour).then((next) => {
      if (current && next !== tour) {
        setTour(next)
        setWho(guideActor(next.step))
      }
    }).catch((error) => {
      if (current) { console.error(error); toast('No se pudo comprobar el paso. Puedes reintentar o salir del recorrido.', true) }
    })
    return () => { current = false }
  }, [api, guiding, tick, tour])

  if (!api) return (
    <main className="grid min-h-dvh place-items-center bg-paper p-6 text-center">
      <div className="grid justify-items-center gap-4">
        <Logo className="size-12" />
        <h1 className="font-road text-3xl font-extrabold">Clutch</h1>
        <p role={bootError ? 'alert' : 'status'}>{bootError ? 'La autoescuela de prueba no pudo arrancar.' : 'Preparando los datos ficticios…'}</p>
        {bootError && <Btn onClick={restart}>Reintentar</Btn>}
      </div>
    </main>)

  const actor = ACTORS[who]
  const exitGuide = () => {
    alive.current++
    setChecking(false)
    setGuiding(false)
    requestAnimationFrame(() => guideButton.current?.focus())
  }
  const advance = async () => {
    if (checking) return
    const next = nextStep[tour.step]
    if (!next) {
      exitGuide()
      setTour({ step: 'start' })
      return
    }
    if (tour.step === 'start') {
      const attempt = ++alive.current
      setChecking(true)
      try {
        const target = await api.demoSlot(ACTORS.ana, ACTORS.ana.studentId)
        if (attempt !== alive.current) return
        if (!target) { toast('La hora del recorrido ya no está disponible. Reinicia la demo para recuperarla.', true); return }
        setTour({ step: next, target })
      } catch (error) {
        if (attempt === alive.current) { console.error(error); toast('No se pudo consultar la agenda. Vuelve a intentarlo.', true) }
        return
      } finally {
        if (attempt === alive.current) setChecking(false)
      }
    } else setTour({ ...tour, step: next })
    setWho(guideActor(next))
  }
  const ctx = {
    api, tick, actor, inbox,
    toast: (text: string, error?: boolean) => { if (activeDb.current === db) toast(text, error) },
    bump: () => { if (activeDb.current === db) setTick((x) => x + 1) },
    send: (msg: Omit<Msg, 'id'>) => { if (activeDb.current === db) setInbox((list) => [...list, { ...msg, id: list.length }]) },
  }
  const stage = guiding && who === guideActor(tour.step) ? tour.step : undefined
  return (
    <C.Provider value={ctx}>
      <div className="demo-frame flex h-dvh flex-col" data-role={actor.role}>
        <header className="demo-bar">
          <div className="demo-brand"><Logo className="size-7" /><strong>Clutch</strong><span>Datos ficticios</span></div>
          <nav aria-label="Ver como" className="demo-roles">
            {(Object.keys(ACTORS) as ActorKey[]).map((key) => (
              <button key={key} aria-pressed={who === key} onClick={() => setWho(key)}>
                <strong>{ACTORS[key].name.split(' ')[0]}</strong><span>{roles[key]}</span>
              </button>
            ))}
          </nav>
          <div className="demo-actions">
            {!guiding && <button ref={guideButton} onClick={() => { setWho(guideActor(tour.step)); setGuiding(true) }}>{tour.step === 'start' ? 'Recorrido guiado' : 'Retomar recorrido'}</button>}
            <button onClick={() => dialog.current?.showModal()}><Icon n="reset" className="size-4" />Reiniciar demo</button>
          </div>
        </header>
        {guiding && <Guide tour={tour} advance={advance} exit={exitGuide} checking={checking} />}
        <div key={`${who}:${stage ?? 'manual'}`} className="demo-workspace min-h-0 flex-1 overflow-auto">
          {actor.role === 'secretaria' ? <SecretariaApp initialTab={stage === 'cancel' ? 'agenda' : stage === 'offer' ? 'espera' : 'panel'} highlightLessonId={guiding ? tour.replacementId ?? tour.lessonId : undefined} />
            : <div className="demo-device"><Phone>{actor.role === 'profesor' ? <ProfesorApp highlightLessonId={guiding ? tour.replacementId : undefined} /> : <AlumnoApp initialTab={stage === 'book' ? 'reservar' : 'inicio'} guided={stage === 'book'} />}</Phone></div>}
        </div>
        <dialog ref={dialog} aria-labelledby="reset-title" className="demo-dialog">
          <form method="dialog" className="grid gap-4">
            <h2 id="reset-title" className="font-road text-2xl font-extrabold">Reiniciar la demo</h2>
            <p className="text-sm text-muted">Se borrarán los cambios de esta sesión y volverás a Hoy con Sara.</p>
            <div className="flex flex-wrap justify-end gap-2">
              <Btn kind="ghost" autoFocus>Seguir en la demo</Btn>
              <Btn kind="danger" type="button" onClick={restart}>Confirmar reinicio</Btn>
            </div>
          </form>
        </dialog>
        <div aria-live="polite" role="status" className="demo-notices">
          {notice && <div className={`toast demo-notice ${notice.error ? 'bg-red-800' : 'bg-ink'}`}>
            <Icon n={notice.error ? 'x' : 'check'} className="size-5 shrink-0" />{notice.text}
            {notice.error && guiding && <button onClick={() => setTick((x) => x + 1)}>Comprobar paso</button>}
          </div>}
        </div>
      </div>
    </C.Provider>)
}

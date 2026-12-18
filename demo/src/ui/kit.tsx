import { createContext, useContext, useEffect, useRef, useState, type ReactNode } from 'react'
import type { Api } from '../data/api'
import type { ACTORS } from '../data/actors'
import { errText } from '../data/errors'

export type Msg = { id: number; to: string; text: string; token?: string; startsAt?: string; instructorId?: string }
export type Ctx = {
  api: Api; tick: number; bump: () => void
  actor: (typeof ACTORS)[keyof typeof ACTORS]
  inbox: Msg[]; send: (m: Omit<Msg, 'id'>) => void
  toast: (t: string, bad?: boolean) => void
}
export const C = createContext<Ctx>(null as never)
export const useC = () => useContext(C)

/** Carga datos y se repite cuando cambia la BD (tick). */
export function useData<T>(fn: () => Promise<T>, deps: unknown[] = []) {
  const { tick } = useC()
  const [d, setD] = useState<T>()
  useEffect(() => { let on = true; fn().then((x) => on && setD(x)).catch((e) => console.error(e)); return () => { on = false } }, [tick, ...deps])
  return d
}
/** Ejecuta una acción de la BD; muestra el error de negocio traducido si lo hay. */
export function useAct() {
  const { bump, toast } = useC()
  const pending = useRef(false)
  return async (fn: () => Promise<unknown>, ok: string): Promise<boolean> => {
    if (pending.current) return false
    pending.current = true
    try {
      await fn()
      toast(ok)
      bump()
      return true
    } catch (e) {
      toast(errText(e), true)
      return false
    } finally {
      pending.current = false
    }
  }
}

export const eur = (c: unknown) => (Number(c) / 100).toLocaleString('es-ES', { style: 'currency', currency: 'EUR' })
const D = (x: unknown) => (x instanceof Date ? x : new Date(x as string))
export const iso = (x: unknown) => D(x).toISOString()
export const dayLbl = (x: unknown) => D(x).toLocaleDateString('es-ES', { weekday: 'short', day: 'numeric', month: 'short', timeZone: 'Europe/Madrid' })
export const dayLong = (x: unknown) => D(x).toLocaleDateString('es-ES', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'Europe/Madrid' })
export const hour = (x: unknown) => D(x).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Madrid' })
export const dayKey = (x: unknown) => D(x).toLocaleDateString('sv-SE', { timeZone: 'Europe/Madrid' })
/** «hoy», «mañana» o la fecha corta: así se lee una agenda. */
export const relDay = (x: unknown) => {
  const k = dayKey(x), t = new Date(); const tom = new Date(+t + 864e5)
  return k === dayKey(t) ? 'Hoy' : k === dayKey(tom) ? 'Mañana' : dayLbl(x)
}

/* ---------- Iconos: SVG en línea, trazo único de 1,75 ---------- */
const P: Record<string, ReactNode> = {
  home: <><path d="M3 10.5 12 3l9 7.5" /><path d="M5 9.5V21h14V9.5" /><path d="M10 21v-6h4v6" /></>,
  calendar: <><rect x="3" y="4.5" width="18" height="16.5" rx="2" /><path d="M3 9.5h18M8 2.5v4M16 2.5v4" /></>,
  clock: <><circle cx="12" cy="12" r="9" /><path d="M12 7v5l3 2" /></>,
  queue: <><path d="M4 6h16M4 12h10M4 18h7" /><circle cx="18" cy="16.5" r="3" /><path d="M18 15v1.6l1 .7" /></>,
  wallet: <><path d="M4 7.5V18a2 2 0 0 0 2 2h14V9.5H6a2 2 0 0 1-2-2Zm0 0A2 2 0 0 1 6 5.5h11" /><circle cx="16" cy="14.75" r="1.1" fill="currentColor" stroke="none" /></>,
  users: <><circle cx="9" cy="8" r="3.5" /><path d="M2.5 20c.6-3.6 3.3-5.5 6.5-5.5s5.9 1.9 6.5 5.5" /><path d="M16 4.7a3.5 3.5 0 0 1 0 6.6M18.5 14.8c1.7.8 2.7 2.5 3 5.2" /></>,
  wheel: <><circle cx="12" cy="12" r="9" /><circle cx="12" cy="12" r="2.2" /><path d="M3.3 10.5c3 .9 5.6 1.4 6.5 1.5M20.7 10.5c-3 .9-5.6 1.4-6.5 1.5M12 14.2V21" /></>,
  check: <path d="m5 12.5 4.5 4.5L19 7.5" />,
  x: <path d="M6 6l12 12M18 6 6 18" />,
  plus: <path d="M12 5v14M5 12h14" />,
  chat: <path d="M4 5.5h16v11H9l-5 4v-15Z" />,
  inbox: <><path d="M3 13.5 5.5 5h13L21 13.5V19H3v-5.5Z" /><path d="M3 13.5h5l1.5 2.5h5l1.5-2.5h5" /></>,
  sun: <><circle cx="12" cy="12" r="4" /><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4" /></>,
  reset: <><path d="M4 12a8 8 0 1 0 2.4-5.7" /><path d="M4 4.5v4h4" /></>,
  arrow: <path d="M5 12h14m-5-5 5 5-5 5" />,
  star: <path d="m12 3.5 2.6 5.4 5.9.8-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8-4.3-4.1 5.9-.8L12 3.5Z" />,
}
export type IconName = keyof typeof P
export const Icon = ({ n, className = 'size-5' }: { n: IconName; className?: string }) => (
  <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.75} strokeLinecap="round" strokeLinejoin="round" className={className} aria-hidden="true">{P[n]}</svg>
)

/* ---------- Estados: el color solo significa algo ---------- */
const TONE = {
  sign: 'bg-sign-wash text-sign', ok: 'bg-emerald-50 text-emerald-800', warn: 'bg-amber-50 text-amber-800',
  bad: 'bg-red-50 text-red-700', brand: 'bg-brand-wash text-brand-deep', mute: 'bg-stone-100 text-stone-600',
}
export const STATUS: Record<string, [string, keyof typeof TONE]> = {
  scheduled: ['Programada', 'sign'], completed: ['Completada', 'ok'], no_show: ['No presentado', 'warn'],
  cancelled_by_student: ['Cancelada por el alumno', 'mute'], cancelled_by_school: ['Cancelada por la escuela', 'mute'],
  paid: ['Pagado', 'ok'], partially_paid: ['Pago parcial', 'warn'], pending: ['Pendiente', 'sign'], overdue: ['Vencido', 'bad'],
  waiting: ['En espera', 'sign'], offered: ['Oferta enviada', 'brand'], booked: ['Plaza reservada', 'ok'],
  notified: ['Esperando respuesta', 'brand'], accepted: ['Aceptada', 'ok'], too_late: ['Llegó tarde', 'mute'], declined: ['Rechazada', 'mute'], expired: ['Caducada', 'mute'],
}
export const Badge = ({ s }: { s: string }) => {
  const [label, tone] = STATUS[s] ?? [s, 'mute']
  return <span className={`inline-flex shrink-0 items-center gap-1.5 rounded-full px-2.5 py-1 text-xs font-medium ${TONE[tone]}`}><span className="size-1.5 rounded-full bg-current" aria-hidden="true" />{label}</span>
}

/* ---------- Superficies ---------- */
export const Card = ({ title, hint, action, children, className = '' }: { title?: string; hint?: ReactNode; action?: ReactNode; children: ReactNode; className?: string }) => (
  <section className={`surface rounded-2xl border border-line bg-white p-4 sm:p-5 ${className}`}>
    {(title || action) && <div className="mb-4 flex items-start justify-between gap-3 [&>button]:-my-1.5">
      <div className="min-w-0">{title && <h2 className="font-road text-[17px] leading-tight font-bold tracking-[-0.01em]">{title}</h2>}{hint && <p className="mt-1 text-[13px] text-muted first-letter:uppercase">{hint}</p>}</div>{action}</div>}
    {children}
  </section>
)
/** Fila de lista: misma separación y altura en todas las pantallas. */
export const Row = ({ children, className = '' }: { children: ReactNode; className?: string }) => (
  <div className={`flex min-h-14 flex-wrap items-center gap-x-4 gap-y-2 border-b border-line py-3 last:border-0 ${className}`}>{children}</div>
)

type BtnKind = 'primary' | 'ghost' | 'danger' | 'quiet'
const KIND: Record<BtnKind, string> = {
  primary: 'bg-brand-dark text-white hover:bg-brand-deep',
  ghost: 'border border-stone-300 bg-white text-ink hover:border-stone-400 hover:bg-stone-50',
  danger: 'border border-red-200 bg-white text-red-700 hover:border-red-300 hover:bg-red-50',
  quiet: 'text-muted hover:bg-stone-100 hover:text-ink',
}
const SIZE = { sm: 'min-h-11 px-3 text-[13px]', md: 'min-h-11 px-4 text-sm', lg: 'min-h-12 px-5 text-[15px]' }
export const Btn = ({ kind = 'primary', size = 'md', icon, children, ...p }: { kind?: BtnKind; size?: keyof typeof SIZE; icon?: IconName } & React.ButtonHTMLAttributes<HTMLButtonElement>) => (
  <button {...p} className={`inline-flex items-center justify-center gap-2 rounded-xl font-semibold transition-[background-color,border-color,color,transform] duration-150 ease-[var(--ease-out)] active:scale-[0.97] disabled:pointer-events-none disabled:opacity-40 ${KIND[kind]} ${SIZE[size]} ${p.className ?? ''}`}>
    {icon && <Icon n={icon} className="size-[18px] shrink-0" />}{children}
  </button>
)

/** Cifra con etiqueta. La cifra usa la voz de carretera. */
export const Stat = ({ label, value, tone = '', sub }: { label: string; value: ReactNode; tone?: string; sub?: ReactNode }) => (
  <div className="min-w-0"><div className="text-[13px] text-muted">{label}</div>
    <div className={`tnum mt-0.5 font-road text-[28px] leading-none font-bold tracking-[-0.02em] ${tone}`}>{value}</div>
    {sub && <div className="mt-1.5 text-xs text-muted">{sub}</div>}</div>
)
/** Hora en grande: el ancla visual de cada práctica. */
export const Time = ({ at, className = '' }: { at: unknown; className?: string }) => <span className={`tnum font-road font-bold tracking-[-0.02em] ${className}`}>{hour(at)}</span>

/** Estado vacío que orienta: qué significa y, si hay, qué hacer. */
export const Empty = ({ t, icon = 'inbox', children }: { t: ReactNode; icon?: IconName; children?: ReactNode }) => (
  <div className="flex flex-col items-center gap-3 px-4 py-7 text-center">
    <span className="grid size-11 place-items-center rounded-full bg-stone-100 text-stone-500"><Icon n={icon} /></span>
    <p className="max-w-[34ch] text-sm text-pretty text-muted">{t}</p>{children}
  </div>
)
/** Mientras llegan los datos: forma de la lista, sin parpadeo de «vacío». */
export const Loading = ({ rows = 3 }: { rows?: number }) => (
  <div aria-busy="true" aria-label="Cargando…" className="space-y-3 py-1">
    {Array.from({ length: rows }, (_, i) => <div key={i} className="h-11 animate-pulse rounded-lg bg-stone-100" />)}
  </div>
)

/** Barra inferior del móvil: icono + texto, 60 px de alto, estado accesible. */
export function TabBar<K extends string>({ tabs, value, onChange }: { tabs: [K, string, IconName][]; value: K; onChange: (k: K) => void }) {
  return (
    <nav aria-label="Secciones" className="grid border-t border-line bg-white/95 px-2 pb-2 backdrop-blur" style={{ gridTemplateColumns: `repeat(${tabs.length}, 1fr)` }}>
      {tabs.map(([k, l, i]) => { const on = value === k; return (
        <button key={k} onClick={() => onChange(k)} aria-current={on ? 'page' : undefined}
          className={`flex min-h-15 flex-col items-center justify-center gap-1 rounded-xl text-[11px] font-semibold transition-colors duration-150 ${on ? 'text-brand-dark' : 'text-muted hover:text-ink'}`}>
          <span className={`grid h-7 w-12 place-items-center rounded-full transition-colors duration-150 ${on ? 'bg-brand-wash' : ''}`}><Icon n={i} className="size-[21px]" /></span>{l}
        </button>) })}
    </nav>)
}
/** Cabecera de la app móvil. */
export const AppHeader = ({ title, sub, badge }: { title: ReactNode; sub: ReactNode; badge?: ReactNode }) => (
  <header className="asphalt px-5 pt-4 pb-4 text-white">
    <div className="flex items-center justify-between gap-3">
      <div className="min-w-0"><div className="flex items-center gap-1.5 text-[13px] text-stone-400"><Logo className="size-4 text-white" />{sub}</div>
        <h1 className="mt-1.5 font-road text-[25px] leading-tight font-extrabold tracking-[-0.02em]">{title}</h1></div>{badge}
    </div>
  </header>
)

/** Marco de móvil para Profesor y Alumno (diseñados mobile-first). */
export const Phone = ({ children }: { children: ReactNode }) => (
  <div className="demo-phone mx-auto flex w-full max-w-[410px] flex-col overflow-hidden rounded-[1.4rem] border border-line bg-paper">{children}</div>
)

export const CONCEPT: Record<string, string> = { enrollment: 'Matrícula', pack: 'Bono de prácticas', single_lesson: 'Práctica suelta', exam_fee: 'Tasa de examen', theory_access: 'Acceso a teoría', late_cancellation_fee: 'Cancelación tardía', other: 'Otros' }

/* ---------- Piezas del mundo de la carretera ---------- */
/** Placa de aprendizaje: «L» blanca sobre azul. Marca a quien está aprendiendo. */
export const PlateL = ({ className = 'size-9 text-sm' }: { className?: string }) => (
  <span className={`grid shrink-0 place-items-center rounded-md bg-sign font-road leading-none font-extrabold text-white ring-2 ring-white ring-inset outline outline-1 outline-sign ${className}`} aria-hidden="true"><span className="translate-y-[0.06em]">L</span></span>
)
/** Panel informativo de carretera: azul con filete blanco interior. */
export const Sign = ({ children, className = '', label }: { children: ReactNode; className?: string; label?: string }) => (
  <section aria-label={label} className={`rounded-2xl bg-sign p-1.5 text-white ${className}`}>
    <div className="rounded-[11px] border border-white/40 px-4 py-3.5">{children}</div>
  </section>
)
/** Marca de Clutch: los tres pedales; el embrague, a la izquierda, en naranja. */
export const Logo = ({ className = 'size-6' }: { className?: string }) => (
  <svg viewBox="0 0 24 24" className={className} aria-hidden="true">
    <path d="M5 1.5v9M12.75 1.5v9M19.75 1.5v5" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" opacity=".55" />
    <rect x="1.5" y="10" width="7" height="8.5" rx="2" fill="var(--color-brand)" />
    <rect x="9.5" y="10" width="6.5" height="7" rx="2" fill="currentColor" />
    <rect x="17.5" y="6" width="4.5" height="16" rx="1.8" fill="currentColor" />
  </svg>
)

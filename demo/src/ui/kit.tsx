import { createContext, useContext, useEffect, useState, type ReactNode } from 'react'
import type { Api } from '../data/api'
import type { ACTORS } from '../data/actors'
import { errText } from '../data/errors'

export type Msg = { id: number; to: string; text: string; token?: string }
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
  return async (fn: () => Promise<unknown>, ok: string) => {
    try { await fn(); toast(ok); bump() } catch (e) { toast(errText(e), true) }
  }
}

export const eur = (c: unknown) => (Number(c) / 100).toLocaleString('es-ES', { style: 'currency', currency: 'EUR' })
const D = (x: unknown) => (x instanceof Date ? x : new Date(x as string))
export const iso = (x: unknown) => D(x).toISOString()
export const dayLbl = (x: unknown) => D(x).toLocaleDateString('es-ES', { weekday: 'short', day: 'numeric', month: 'short', timeZone: 'Europe/Madrid' })
export const hour = (x: unknown) => D(x).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Madrid' })
export const dayKey = (x: unknown) => D(x).toLocaleDateString('sv-SE', { timeZone: 'Europe/Madrid' })

export const STATUS: Record<string, [string, string]> = {
  scheduled: ['Programada', 'bg-sky-100 text-sky-800'], completed: ['Completada', 'bg-emerald-100 text-emerald-800'],
  no_show: ['No presentado', 'bg-amber-100 text-amber-800'], cancelled_by_student: ['Cancelada (alumno)', 'bg-stone-200 text-stone-700'],
  cancelled_by_school: ['Cancelada (escuela)', 'bg-stone-200 text-stone-700'],
  paid: ['Pagado', 'bg-emerald-100 text-emerald-800'], partially_paid: ['Pago parcial', 'bg-amber-100 text-amber-800'],
  pending: ['Pendiente', 'bg-sky-100 text-sky-800'], overdue: ['Vencido', 'bg-red-100 text-red-800'],
  waiting: ['En espera', 'bg-sky-100 text-sky-800'], offered: ['Oferta enviada', 'bg-orange-100 text-orange-800'],
}
export const Badge = ({ s }: { s: string }) => <span className={`rounded-full px-2 py-0.5 text-xs font-medium ${STATUS[s]?.[1] ?? 'bg-stone-100'}`}>{STATUS[s]?.[0] ?? s}</span>

export const Card = ({ title, action, children, className = '' }: { title?: string; action?: ReactNode; children: ReactNode; className?: string }) => (
  <section className={`rounded-xl border border-stone-200 bg-white p-4 shadow-sm ${className}`}>
    {(title || action) && <div className="mb-3 flex items-center justify-between"><h3 className="text-sm font-semibold text-stone-500 uppercase tracking-wide">{title}</h3>{action}</div>}
    {children}
  </section>
)
export const Btn = ({ kind = 'primary', ...p }: { kind?: 'primary' | 'ghost' | 'danger' } & React.ButtonHTMLAttributes<HTMLButtonElement>) => (
  <button {...p} className={`rounded-lg px-3 py-1.5 text-sm font-medium transition disabled:opacity-40 ${
    kind === 'primary' ? 'bg-brand text-white hover:bg-brand-dark' : kind === 'danger' ? 'bg-red-50 text-red-700 hover:bg-red-100' : 'border border-stone-300 bg-white hover:bg-stone-50'} ${p.className ?? ''}`} />
)
export const Stat = ({ label, value, tone = '' }: { label: string; value: ReactNode; tone?: string }) => (
  <div><div className="text-xs text-stone-500">{label}</div><div className={`text-2xl font-semibold ${tone}`}>{value}</div></div>
)
export const Empty = ({ t }: { t: string }) => <p className="py-4 text-center text-sm text-stone-400">{t}</p>

/** Marco de móvil para Profesor y Alumno (diseñados mobile-first). */
export const Phone = ({ children }: { children: ReactNode }) => (
  <div className="mx-auto flex h-[min(760px,calc(100vh-110px))] w-[390px] flex-col overflow-hidden rounded-[2.5rem] border-[10px] border-stone-900 bg-paper shadow-2xl">{children}</div>
)

export const CONCEPT: Record<string, string> = { enrollment: 'Matrícula', pack: 'Bono de prácticas', single_lesson: 'Práctica suelta', exam_fee: 'Tasa de examen', theory_access: 'Acceso a teoría', late_cancellation_fee: 'Cancelación tardía', other: 'Otros' }

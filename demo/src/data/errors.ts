// Clave estable de CL001 → texto para personas. Solo traducción, ninguna regla.
export const ERRORS: Record<string, string> = {
  slot_unavailable: 'Ese hueco ya no está disponible.',
  outside_booking_window: 'Fuera de la ventana de reserva de la autoescuela.',
  max_active_bookings_reached: 'Has alcanzado el máximo de reservas activas.',
  self_booking_disabled: 'La reserva por cuenta propia está desactivada.',
  slot_in_the_past: 'No se puede reservar en el pasado.',
  student_not_bookable: 'El alumno no puede reservar ahora.',
  instructor_license_mismatch: 'El profesor no imparte ese permiso.',
  no_vehicle_available: 'No hay vehículo disponible en ese hueco.',
  lesson_not_scheduled: 'La práctica ya no está programada.',
  close_window_expired: 'Ha pasado el plazo para cerrar esta práctica.',
  lesson_already_started: 'La práctica ya ha empezado.',
  lesson_not_started: 'La práctica aún no ha empezado.',
  lesson_already_closed: 'La práctica ya está cerrada.',
  offer_not_open: 'La oferta ya no está abierta.',
  charge_student_mismatch: 'El cargo no corresponde a ese alumno.',
  last_secretary: 'No se puede quitar a la última secretaria.',
}
export const errText = (e: unknown) =>
  (e as any)?.key ? ERRORS[(e as any).key] ?? `Regla de negocio: ${(e as any).key}` : (e as Error)?.message ?? String(e)

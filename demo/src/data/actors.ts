// Usuarios ficticios del seed (supabase/seed.sql). Ids fijos.
export const ACTORS = {
  sara:  { uid: 'a0000000-0000-4000-8000-000000000002', role: 'secretaria', name: 'Sara Secretaria', sub: 'Secretaría y dirección' },
  pablo: { uid: 'a0000000-0000-4000-8000-000000000011', role: 'profesor',    name: 'Pablo Profesor',  sub: 'Profesor', instructorId: 'b0000000-0000-4000-8000-000000000001' },
  ana:   { uid: 'a0000000-0000-4000-8000-000000000021', role: 'alumno',      name: 'Ana Alumna',      sub: 'Alumna con bono', studentId: 'c0000000-0000-4000-8000-000000000001' },
  carla: { uid: 'a0000000-0000-4000-8000-000000000023', role: 'alumno',      name: 'Carla Alumna',    sub: 'En lista de espera', studentId: 'c0000000-0000-4000-8000-000000000003' },
} as const
export type ActorKey = keyof typeof ACTORS
export const SERVICE = 'service' as const

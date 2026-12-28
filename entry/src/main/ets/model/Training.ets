export interface Exercise {
  name: string
  weight: number
  reps: number
  sets: number
  rpe: number | null
  note: string
}
export interface Session {
  date: string
  exercises: Exercise[]
  note: string
}
export interface History {
  sessions: Session[]
}
export interface PlanItem {
  name: string
  weight: number | null
  reps: number
  sets: number
}
export const PLAN_A: PlanItem[] = [
  {name:'深蹲',weight:47.5,reps:8,sets:3},
  {name:'卧推',weight:42.5,reps:8,sets:3},
  {name:'杠铃划船',weight:30,reps:10,sets:3},
  {name:'山羊挺身',weight:0,reps:12,sets:2}
]
export const PLAN_B: PlanItem[] = [
  {name:'硬拉',weight:null,reps:6,sets:3},
  {name:'实力举',weight:null,reps:8,sets:4},
  {name:'分腿蹲',weight:null,reps:8,sets:3},
  {name:'高位下拉',weight:null,reps:8,sets:3}
]
export function volume(session: Session): number {
  return session.exercises.reduce((sum: number, e: Exercise) => sum + e.weight * e.reps * e.sets, 0)
}

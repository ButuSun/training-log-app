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

export function dayKey(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`
}
export function monthCells(y: number, m: number): number[] {
  const offset = (new Date(y,m,1).getDay()+6)%7
  const count = new Date(y,m+1,0).getDate()
  const result: number[] = []
  for(let i=0;i<offset;i++) result.push(0)
  for(let i=1;i<=count;i++) result.push(i)
  while(result.length%7!==0) result.push(0)
  return result
}
export interface CoachItem {
  name: string
  suggestedWeight: number | null
  reps: number
  sets: number
  technicalNote: string
}
export interface CoachPlan {
  date: string
  headline?: string
  summary: string
  items: CoachItem[]
  version: number
}
export interface CoachFeed { plans: CoachPlan[] }
export function mergeHistory(remote: Session[], local: Session[]): Session[] {
  const all: Session[] = remote.filter((s: Session): boolean => !local.some((l: Session): boolean => l.date === s.date))
  return all.concat(local).sort((a: Session,b: Session): number => a.date.localeCompare(b.date))
}

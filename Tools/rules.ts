// Bundle with esbuild from the web src directory. No DOM, network or remote scripts.
import {buildStudyPlan,studyPreferences,studyFreeWindows} from './adaptive-study-plan'
import {moduleDirectory} from './module-directory'
import {learningTimelineRows} from './study-plan-timeline'
import {scoreTrend} from './score-trend'
import {selectedAssessment,occurrenceAtOrigin,chooseOffering,linkedCandidates,moveOccurrence,setOfferingAttendance,undoSingleChoice} from './model'
import {parseClock} from './time-range'
import {datesForCalendarPage,adjacentCalendarPage,alignCalendarStart} from './calendar-navigation'
export function compute(input:string) {
 const {op,w,date,id,mode,shift,end}=JSON.parse(input)
 if(op==='calendar'){
  const {source,other,kind,scope,both,from,to}=JSON.parse(input)
  const find=x=>occurrenceAtOrigin(w.offerings.find(o=>o.id===x.id),x.origin,true,true)
  const main=find(source)
  if(!main)return null
  switch(kind){
   case 'choose':return chooseOffering(w.offerings,main,find(other),scope,both)
   case 'move':return moveOccurrence(w.offerings,main.offering.id,main.origin,date,from,to,scope)
   case 'selected':return setOfferingAttendance(w.offerings,main,scope,both)
   case 'undo':return undoSingleChoice(w.offerings,main)
   case 'linked':return linkedCandidates(w.offerings,main).map(({occ,kind})=>({id:occ.offering.id,origin:occ.origin,kind}))
  }
 }
 const semester=w.semesters?.find(s=>s.id===w.activeSemesterId)
 switch(op){
 case 'time': return parseClock(date,!!end)||''
 case 'days': {
 const start=alignCalendarStart(date,mode,end)
 return datesForCalendarPage(shift?adjacentCalendarPage(start,mode,shift,end):start,mode,end)
 }
 case 'directory': {
 const data={...w,modules:w.modules.map(m=>({...m,semesterIds:m.semesterIds||[]}))}
 const d=moduleDirectory(data,data.modules.filter(m=>m.degreeId===w.activeDegreeId&&m.semesterIds.includes(w.activeSemesterId)),semester)
 const ids=rows=>rows.map(m=>m.id)
 return {current:ids(d.current),planned:ids(d.planned),past:ids(d.past),all:ids(d.all),groups:d.groups.map(g=>({label:g.label,ids:ids(g.modules)}))}
 }
 case 'trend': return semester?scoreTrend(w,id,semester,date):{}
 case 'preferences': return studyPreferences(w)
 case 'windows':return studyFreeWindows(w,date)
 case 'timeline':return learningTimelineRows(buildStudyPlan(w,date),id,w.assessments.filter(x=>x.type==='exam'&&x.semesterId===w.activeSemesterId&&selectedAssessment(x,w.assessments)),semester?.start||'')
 case 'plan':{
 const {bundles,notices}=buildStudyPlan(w,date)
 return {bundles,notices}
 }
 }
}
export function run(s:string){return JSON.stringify(compute(s))}

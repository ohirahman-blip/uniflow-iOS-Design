var UniRules = (() => {
  var __defProp = Object.defineProperty;
  var __getOwnPropDesc = Object.getOwnPropertyDescriptor;
  var __getOwnPropNames = Object.getOwnPropertyNames;
  var __hasOwnProp = Object.prototype.hasOwnProperty;
  var __export = (target, all) => {
    for (var name in all)
      __defProp(target, name, { get: all[name], enumerable: true });
  };
  var __copyProps = (to, from, except, desc) => {
    if (from && typeof from === "object" || typeof from === "function") {
      for (let key of __getOwnPropNames(from))
        if (!__hasOwnProp.call(to, key) && key !== except)
          __defProp(to, key, { get: () => from[key], enumerable: !(desc = __getOwnPropDesc(from, key)) || desc.enumerable });
    }
    return to;
  };
  var __toCommonJS = (mod) => __copyProps(__defProp({}, "__esModule", { value: true }), mod);

  // <stdin>
  var stdin_exports = {};
  __export(stdin_exports, {
    compute: () => compute,
    run: () => run
  });

  // web/src/time-range.ts
  var clockMinutes = (value) => Number(value.split(":")[0]) * 60 + Number(value.split(":")[1] || 0);
  var clockString = (value) => `${String(Math.floor(value / 60)).padStart(2, "0")}:${String(value % 60).padStart(2, "0")}`;
  function parseClock(value, allowMidnight = false) {
    const text = value.trim().replace(".", ":");
    const match = /^(\d{1,2})(?::(\d{1,2}))?$/.exec(text);
    const compact = /^(\d{1,2})(\d{2})$/.exec(text);
    const parts = match || compact;
    if (!parts) return null;
    const hour = Number(parts[1]), minute = Number(parts[2] || 0);
    if (minute > 59 || hour > 23 && !(allowMidnight && hour === 24 && minute === 0)) return null;
    return `${String(hour).padStart(2, "0")}:${String(minute).padStart(2, "0")}`;
  }
  function calendarEnd(from, to) {
    return to || clockString(Math.min(1440, clockMinutes(from) + 30));
  }

  // web/src/model.ts
  var uid = () => Math.random().toString(36).slice(2, 10) + Date.now().toString(36).slice(-4);
  var dateString = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
  var fromDate = (iso) => /* @__PURE__ */ new Date(`${iso}T12:00:00`);
  function addDays(iso, n) {
    const d = fromDate(iso);
    d.setDate(d.getDate() + n);
    return dateString(d);
  }
  var today = () => dateString(/* @__PURE__ */ new Date());
  var weekStart = (iso) => addDays(iso, -((fromDate(iso).getDay() + 6) % 7));
  var weekday = (iso) => (fromDate(iso).getDay() + 6) % 7;
  var minutes = (time) => Number(time.split(":")[0]) * 60 + Number(time.split(":")[1] || 0);
  function currentSemesterDates(ref = today()) {
    const y = +ref.slice(0, 4), m = +ref.slice(5, 7);
    const start = m >= 4 && m <= 9 ? `${y}-04-01` : m >= 10 ? `${y}-10-01` : `${y - 1}-10-01`;
    return semesterFromStart(start);
  }
  function semesterFromStart(start) {
    const y = +start.slice(0, 4), m = +start.slice(5, 7);
    const summer = m >= 4 && m <= 9;
    const yr = summer ? y : m >= 10 ? y : y - 1;
    return { name: summer ? `Sommersemester ${yr}` : `Wintersemester ${yr}/${String((yr + 1) % 100).padStart(2, "0")}`, start: summer ? `${yr}-04-01` : `${yr}-10-01`, end: summer ? `${yr}-09-30` : `${yr + 1}-03-31`, lectureEnd: summer ? `${yr}-07-20` : `${yr + 1}-02-15` };
  }
  function occursOn(o, d) {
    if (d < o.date || d > o.endDate) return false;
    if (o.recurrence === "once") return d === o.date;
    if (weekday(d) !== weekday(o.date)) return false;
    const weeks = Math.round((fromDate(d).getTime() - fromDate(o.date).getTime()) / (7 * 864e5));
    return o.recurrence === "weekly" || weeks % 2 === 0;
  }
  function scheduleAt(o, origin) {
    const changes = [...o.scheduleChanges || []].filter((x) => x.fromOrigin <= origin).sort((a, b) => a.fromOrigin.localeCompare(b.fromOrigin));
    return changes[changes.length - 1];
  }
  function occurrenceAtOrigin(o, origin, includeUnselected = false, includeCancelled = false) {
    if (!occursOn(o, origin)) return null;
    const override = o.overrides?.[origin];
    if (override?.cancelled && !includeCancelled) return null;
    const schedule = scheduleAt(o, origin);
    if (!includeUnselected && !override?.cancelled && !(override?.selected ?? o.selected)) return null;
    const from = override?.from || schedule?.from || o.from;
    const end = override?.to ?? schedule?.to ?? o.to;
    return {
      key: `${o.id}:${origin}`,
      offering: o,
      origin,
      date: override?.date || addDays(origin, schedule?.shiftDays || 0),
      from,
      to: calendarEnd(from, end),
      endTimeUnknown: !end,
      isOverride: !!override || !!schedule,
      cancelled: !!override?.cancelled
    };
  }
  function occurrenceInWeek(o, week, includeUnselected = false) {
    const origin = addDays(weekStart(week), weekday(o.date));
    return occurrenceAtOrigin(o, origin, includeUnselected);
  }
  function candidateOccurrencesOn(offers, date, includeUnselected = false, includeCancelled = false) {
    const all = [];
    for (const o of offers) {
      const origins = /* @__PURE__ */ new Set([date]);
      for (const change of o.scheduleChanges || []) origins.add(addDays(date, -change.shiftDays));
      for (const [origin, override] of Object.entries(o.overrides || {})) if (override.date === date) origins.add(origin);
      for (const origin of origins) {
        const item = occurrenceAtOrigin(o, origin, includeUnselected, includeCancelled);
        if (item?.date === date) all.push(item);
      }
    }
    return all.sort((a, b) => minutes(a.from) - minutes(b.from) || a.key.localeCompare(b.key));
  }
  var occurrencesOn = (offers, date) => candidateOccurrencesOn(offers, date, false);
  var assessmentAttemptWords = /(?:[-–—,:]?\s*)(?:erst(?:er|e|es)?\s*termin|zweit(?:er|e|es)?\s*termin|[12]\.?\s*termin|[12]\.\s*versuch|versuch\s*[12])\s*$/i;
  var assessmentBaseTitle = (title) => title.replace(assessmentAttemptWords, "").trim().toLocaleLowerCase("de-DE");
  var assessmentComponentKey = (item) => item.type === "exam" ? item.componentId || `${item.semesterId}:${item.moduleId}:${assessmentBaseTitle(item.title)}` : item.componentId || item.id;
  var selectedAssessment = (item, all) => {
    if (item.type !== "exam") return true;
    const group = all.filter((other) => assessmentComponentKey(other) === assessmentComponentKey(item)).sort((a, b) => a.date.localeCompare(b.date) || a.id.localeCompare(b.id));
    return group.some((other) => other.selected === true) ? item.selected === true : group[0]?.id === item.id;
  };
  var sameContent = (a, b) => a.semesterId === b.semesterId && a.moduleId === b.moduleId && (a.contentId || a.familyId || a.id) === (b.contentId || b.familyId || b.id);
  var offeringAlternativeId = (offering) => offering.alternativeId || offering.id;
  var sameAlternative = (a, b) => sameContent(a, b) && offeringAlternativeId(a) === offeringAlternativeId(b);
  var intersects = (a, b) => minutes(a.from) < minutes(calendarEnd(b.from, b.to)) && minutes(calendarEnd(a.from, a.to)) > minutes(b.from);
  function linkedCandidates(offers, occ) {
    const matches = [];
    const seen = /* @__PURE__ */ new Set();
    for (const o of offers) {
      if (sameAlternative(o, occ.offering) || !sameContent(o, occ.offering)) continue;
      const alternate = occurrenceInWeek(o, occ.origin, true);
      if (alternate && alternate.key !== occ.key && !seen.has(alternate.key)) {
        matches.push({ occ: alternate, kind: "group" });
        seen.add(alternate.key);
      }
    }
    for (const other of candidateOccurrencesOn(offers, occ.date, true)) {
      if (other.key === occ.key || seen.has(other.key) || !intersects(other, occ)) continue;
      matches.push({ occ: other, kind: "slot" });
      seen.add(other.key);
    }
    return matches;
  }
  function chooseOffering(offers, main, alternative, scope, keepBoth = false) {
    if (main.key === alternative.key) return offers;
    const choiceId = scope === "single" ? uid() : void 0;
    const updates = /* @__PURE__ */ new Map();
    const mark = (occ, selected) => {
      if (!updates.has(occ.offering.id)) updates.set(occ.offering.id, /* @__PURE__ */ new Map());
      updates.get(occ.offering.id).set(occ.origin, selected);
    };
    const alternativeOfferings = (seed) => offers.filter((item) => sameAlternative(item, seed));
    const weekOccurrences = (seed, week) => alternativeOfferings(seed).map((item) => occurrenceInWeek(item, week, true)).filter((item) => !!item);
    const applyWeek = (source, target) => {
      source.forEach((item) => mark(item, keepBoth));
      target.forEach((item) => mark(item, true));
      if (!keepBoth) {
        for (const selected of target) for (const conflict of occurrencesOn(offers, selected.date)) {
          if (!source.some((item) => item.key === conflict.key) && !target.some((item) => item.key === conflict.key) && conflict.offering.semesterId === selected.offering.semesterId && intersects(conflict, selected)) mark(conflict, false);
        }
      }
    };
    if (scope === "single") applyWeek(weekOccurrences(main.offering, main.origin), weekOccurrences(alternative.offering, alternative.origin));
    else {
      const source = alternativeOfferings(main.offering), target = alternativeOfferings(alternative.offering);
      if (!source.length || !target.length) return offers;
      const ending = [...source, ...target].reduce((latest, item) => item.endDate > latest ? item.endDate : latest, main.origin);
      for (let week = weekStart(main.origin), i = 0; i < 210 && week <= ending; i++, week = addDays(week, 7)) {
        const a = weekOccurrences(main.offering, week), b = weekOccurrences(alternative.offering, week);
        if (a.length && b.length) applyWeek(a, b);
      }
    }
    if (!updates.size) return offers;
    return offers.map((o) => {
      const update = updates.get(o.id);
      if (!update) return o;
      const overrides = { ...o.overrides || {} };
      for (const [origin, selected] of update) {
        const old = overrides[origin];
        overrides[origin] = {
          ...old || {},
          selected,
          scope,
          reason: "selection",
          changeId: choiceId,
          previous: scope === "single" ? old ? { ...old } : null : void 0
        };
      }
      return { ...o, overrides };
    });
  }
  function isAssessment(category) {
    return /klausur|prüfung|exam|hausaufgabe|abgabe|deadline/i.test(category);
  }
  function moveOccurrence(offers, offeringId, origin, targetDate, from, to, scope) {
    return offers.map((o) => {
      if (o.id !== offeringId) return o;
      if (scope === "single" || o.recurrence === "once") return {
        ...o,
        overrides: { ...o.overrides || {}, [origin]: { ...o.overrides?.[origin] || {}, date: targetDate, from, to, scope: "single", reason: "move" } }
      };
      const shiftDays = Math.round((fromDate(targetDate).getTime() - fromDate(origin).getTime()) / 864e5);
      const previous = (o.scheduleChanges || []).filter((x) => x.fromOrigin !== origin);
      return { ...o, scheduleChanges: [...previous, { fromOrigin: origin, shiftDays, from, to }].sort((a, b) => a.fromOrigin.localeCompare(b.fromOrigin)) };
    });
  }
  function setOfferingAttendance(offers, chosen, scope, selected = true) {
    const existing = offers.find((o) => o.id === chosen.offering.id);
    if (scope === "single" && selected && existing?.overrides?.[chosen.origin]?.scope === "single" && existing.overrides[chosen.origin].reason === "pause") {
      return undoSingleChoice(offers, { ...chosen, offering: existing });
    }
    const changeId = scope === "single" ? uid() : void 0;
    return offers.map((o) => {
      if (o.id !== chosen.offering.id) return o;
      const overrides = { ...o.overrides };
      if (scope === "single") {
        overrides[chosen.origin] = { ...overrides[chosen.origin], selected, scope, reason: selected ? "selection" : "pause", changeId, previous: overrides[chosen.origin] ? { ...overrides[chosen.origin] } : null };
      } else {
        for (let origin = chosen.origin, i = 0; i < 220 && origin <= o.endDate; origin = addDays(origin, o.recurrence === "biweekly" ? 14 : 7), i++) {
          if (!occursOn(o, origin)) continue;
          overrides[origin] = { ...overrides[origin], selected, scope, reason: selected ? "selection" : "pause" };
          if (o.recurrence === "once") break;
        }
      }
      return { ...o, overrides };
    });
  }
  function undoSingleChoice(offers, occ) {
    const record = occ.offering.overrides?.[occ.origin];
    if (!record || record.scope !== "single") return offers;
    const choiceId = record.changeId;
    return offers.map((o) => {
      let dirty = false;
      const overrides = { ...o.overrides || {} };
      for (const [origin, value] of Object.entries(overrides)) {
        if (choiceId ? value.changeId === choiceId : o.id === occ.offering.id && origin === occ.origin) {
          if (value.previous) overrides[origin] = value.previous;
          else delete overrides[origin];
          dirty = true;
        }
      }
      return dirty ? { ...o, overrides } : o;
    });
  }

  // web/src/learning.ts
  var lessonKeyForOccurrence = (occ) => {
    const o = occ.offering;
    return o.moduleId + ":" + (o.contentId || o.familyId || o.id) + ":" + weekStart(occ.origin);
  };

  // web/src/score.ts
  function numberedLessons(data, semester, moduleId) {
    if (!semester) return [];
    const raw = [];
    const limit = semester.lectureEnd < semester.end ? semester.lectureEnd : semester.end;
    for (let date = semester.start, i = 0; date <= limit && i < 370; date = addDays(date, 1), i++) {
      for (const occurrence of candidateOccurrencesOn(data.offerings, date, false, false)) {
        const offering = occurrence.offering;
        if (offering.semesterId !== semester.id || !offering.moduleId || isAssessment(offering.category) || offering.category === "Freies Lernen") continue;
        if (moduleId && offering.moduleId !== moduleId) continue;
        raw.push(occurrence);
      }
    }
    const counts = /* @__PURE__ */ new Map();
    return raw.sort((a, b) => a.date.localeCompare(b.date) || a.from.localeCompare(b.from) || a.key.localeCompare(b.key)).map((occurrence) => {
      const category = occurrence.offering.category || "Veranstaltung";
      const countKey = `${occurrence.offering.moduleId}:${category.toLocaleLowerCase("de-DE")}`;
      const number = (counts.get(countKey) || 0) + 1;
      counts.set(countKey, number);
      return {
        key: lessonKeyForOccurrence(occurrence),
        moduleId: occurrence.offering.moduleId,
        contentId: occurrence.offering.contentId || occurrence.offering.familyId || occurrence.offering.id,
        occurrence,
        category,
        number,
        label: `${category} ${number}`
      };
    });
  }

  // web/src/lesson-progress.ts
  function lessonProgressMap(data) {
    const result = /* @__PURE__ */ new Map();
    const sessions = /* @__PURE__ */ new Map();
    const reversed = new Set((data.scoreEvents || []).filter((event) => event.type === "study-minutes" && event.reversedAt).map((event) => event.sourceId));
    const recorded = new Map((data.scoreEvents || []).filter((event) => event.type === "study-minutes" && !event.reversedAt).map((event) => [event.sourceId, event.occurredAt]));
    const ordered = [...new Map((data.learningSessions || []).map((session) => [session.id, session])).values()].sort((a, b) => (a.date || "").localeCompare(b.date || "") || (a.endedAt || recorded.get(a.id) || a.updatedAt).localeCompare(b.endedAt || recorded.get(b.id) || b.updatedAt) || a.id.localeCompare(b.id));
    for (const session of ordered) {
      if (reversed.has(session.id)) continue;
      const keys = [.../* @__PURE__ */ new Set([...session.lessonKeys || [], ...session.lessonKey ? [session.lessonKey] : []])];
      for (const key of keys) {
        const state = sessions.get(key) || { goodRun: 0, rating: "struggling" };
        state.goodRun = session.rating === "understood" ? state.goodRun + 1 : 0;
        state.rating = session.rating;
        sessions.set(key, state);
      }
    }
    const learned = new Set((data.scoreEvents || []).filter((event) => event.type === "content-learned" && !event.reversedAt).map((event) => event.sourceId));
    const checkins = new Map((data.learningCheckins || []).map((item) => [item.key, item]));
    for (const key of /* @__PURE__ */ new Set([...learned, ...sessions.keys(), ...checkins.keys()])) {
      const session = sessions.get(key), checkin = checkins.get(key);
      const attended = !!checkin && (checkin.attended ?? checkin.rating !== "absent");
      let yellow = attended ? 1 : 0, green = learned.has(key) || session ? 1 : 0;
      if (attended && checkin?.understandingSelected !== false) {
        if (checkin?.rating === "partial") yellow = 2;
        if (checkin?.rating === "understood") yellow = 3;
      }
      if (session?.rating === "partial") green = 2;
      if (session?.rating === "understood") green = session.goodRun >= 2 ? 4 : 3;
      const meaning = green === 4 ? "Wiederholt und gefestigt" : green === 3 ? "Gelernt und gut verstanden" : green === 2 ? "Gelernt und teilweise verstanden" : green === 1 ? "Gelernt, Verst\xE4ndnis noch offen" : "Noch nicht gelernt";
      result.set(key, { green, yellow, label: meaning + (yellow === 3 ? " \xB7 Beim Besuch gut verstanden" : yellow === 2 ? " \xB7 Beim Besuch teilweise verstanden" : yellow === 1 ? " \xB7 Besucht" : "") });
    }
    return result;
  }

  // web/src/adaptive-study-plan.ts
  var difficultyMinutes = { easy: 30, medium: 60, hard: 120 };
  var defaultStudySchedule = { enabled: true, weekdays: [0, 1, 2, 3, 4, 5, 6], minutesPerDay: 60, windowStart: 9 * 60, windowEnd: 20 * 60, excludedDates: [], excludedByExam: {}, lessonMinutes: {}, lessonDifficulty: {}, reviewAfter: {} };
  function studyPreferences(data) {
    const raw = data.studySchedule;
    const weekdays = !Array.isArray(raw?.weekdays) ? defaultStudySchedule.weekdays : [...new Set(raw.weekdays)].filter((day) => Number.isInteger(day) && day >= 0 && day < 7).sort();
    const bound = (value, fallback, min, max) => Number.isFinite(value) ? Math.max(min, Math.min(max, Number(value))) : fallback;
    const windowStart = bound(raw?.windowStart, 540, 0, 1410);
    const excludedByExam = raw?.excludedByExam && typeof raw.excludedByExam === "object" ? Object.fromEntries(Object.entries(raw.excludedByExam).filter(([, keys]) => Array.isArray(keys)).map(([id, keys]) => [id, keys.filter((key) => typeof key === "string")])) : {};
    const lessonMinutes = raw?.lessonMinutes && typeof raw.lessonMinutes === "object" ? Object.fromEntries(Object.entries(raw.lessonMinutes).filter(([, value]) => typeof value === "number" && Number.isFinite(value) && value > 0)) : {};
    const lessonDifficulty = raw?.lessonDifficulty && typeof raw.lessonDifficulty === "object" ? Object.fromEntries(Object.entries(raw.lessonDifficulty).filter(([, value]) => ["easy", "medium", "hard"].includes(value))) : {};
    const reviewAfter = raw?.reviewAfter && typeof raw.reviewAfter === "object" ? Object.fromEntries(Object.entries(raw.reviewAfter).filter(([, value]) => typeof value === "string" && Number.isFinite(Date.parse(value)))) : {};
    return {
      enabled: raw?.enabled !== false,
      weekdays,
      minutesPerDay: Math.round(bound(raw?.minutesPerDay, 60, 15, 480) / 15) * 15,
      windowStart,
      windowEnd: raw?.windowEndOpen ? 1440 : bound(raw?.windowEnd, 1200, windowStart + 30, 1440),
      windowEndOpen: raw?.windowEndOpen === true,
      excludedDates: Array.isArray(raw?.excludedDates) ? raw.excludedDates.filter((day) => /^\d{4}-\d{2}-\d{2}$/.test(day)) : [],
      excludedByExam,
      lessonMinutes,
      lessonDifficulty,
      reviewAfter
    };
  }
  function lessonDifficultyFor(preferences, key) {
    const choice = preferences.lessonDifficulty[key];
    if (choice) return choice;
    const legacy = preferences.lessonMinutes[key];
    return legacy ? legacy <= 45 ? "easy" : legacy <= 75 ? "medium" : "hard" : "medium";
  }
  function pendingReviewKeys(data, preferences) {
    const created = new Map((data.scoreEvents || []).filter((event) => event.type === "study-minutes" && !event.reversedAt).map((event) => [event.sourceId, event.occurredAt]));
    const reversed = new Set((data.scoreEvents || []).filter((event) => event.type === "study-minutes" && event.reversedAt).map((event) => event.sourceId));
    const latest = /* @__PURE__ */ new Map();
    for (const session of data.learningSessions || []) {
      if (reversed.has(session.id)) continue;
      const when = created.get(session.id) || session.endedAt || session.updatedAt;
      for (const key of /* @__PURE__ */ new Set([...session.lessonKeys || [], ...session.lessonKey ? [session.lessonKey] : []])) if (when > (latest.get(key) || "")) latest.set(key, when);
    }
    return new Set(Object.entries(preferences.reviewAfter).filter(([key, when]) => when > (latest.get(key) || "")).map(([key]) => key));
  }
  var dayDistance = (a, b) => Math.round((fromDate(b).getTime() - fromDate(a).getTime()) / 864e5);
  var weekdaysOpen = (date, prefs) => prefs.weekdays.includes(weekday(date)) && !prefs.excludedDates.includes(date);
  function studyFreeWindows(data, date, prefs = studyPreferences(data)) {
    if (!weekdaysOpen(date, prefs)) return [];
    const busy = occurrencesOn(data.offerings, date).filter((item) => !item.cancelled).map((item) => ({ from: minutes(item.from) - 10, to: item.endTimeUnknown ? prefs.windowEnd : minutes(item.to) + 10 }));
    for (const exam of data.assessments.filter((item) => item.type === "exam" && !item.completed && item.date === date && selectedAssessment(item, data.assessments))) {
      busy.push({ from: exam.from ? minutes(exam.from) - 15 : prefs.windowStart, to: exam.to ? minutes(exam.to) + 15 : prefs.windowEnd });
    }
    busy.sort((a, b) => a.from - b.from);
    const free = [];
    let cursor = prefs.windowStart;
    for (const block of busy) {
      if (block.to <= cursor || block.from >= prefs.windowEnd) continue;
      if (block.from > cursor) free.push({ from: cursor, to: Math.min(block.from, prefs.windowEnd) });
      cursor = Math.max(cursor, block.to);
    }
    if (cursor < prefs.windowEnd) free.push({ from: cursor, to: prefs.windowEnd });
    return free.filter((window) => window.to - window.from >= 15);
  }
  function buildStudyPlan(data, reference = today()) {
    const preferences = studyPreferences(data), result = { reference, preferences, bundles: [], notices: [], lessons: [] };
    if (!preferences.enabled) return result;
    if (!preferences.weekdays.length) {
      result.notices.push({ severity: "warning", message: "W\xE4hle mindestens einen Lerntag in den Einstellungen." });
      return result;
    }
    const modules = new Set(data.modules.filter((module) => module.degreeId === data.activeDegreeId && !module.hidden && !["planned", "passed", "recognized"].includes(module.status)).map((module) => module.id));
    const exams = data.assessments.filter((exam) => exam.type === "exam" && !exam.completed && modules.has(exam.moduleId) && selectedAssessment(exam, data.assessments) && (!exam.date || exam.date >= reference)).sort((a, b) => (a.date || "9999").localeCompare(b.date || "9999") || a.id.localeCompare(b.id));
    if (!exams.length) {
      result.notices.push({ severity: "info", message: "Mit einer anstehenden Pr\xFCfung entsteht hier dein Lernplan." });
      return result;
    }
    const progress = lessonProgressMap(data), reviews = pendingReviewKeys(data, preferences);
    const reversed = new Set((data.scoreEvents || []).filter((event) => event.type === "study-minutes" && event.reversedAt).map((event) => event.sourceId));
    const sessions = (data.learningSessions || []).filter((session) => !reversed.has(session.id));
    const history = /* @__PURE__ */ new Map();
    for (const session of sessions) {
      const keys = [.../* @__PURE__ */ new Set([...session.lessonKeys || [], ...session.lessonKey ? [session.lessonKey] : []])];
      for (const key of keys) if (session.date > (history.get(key) || "")) history.set(key, session.date);
    }
    const semesterLessons = /* @__PURE__ */ new Map();
    const units = [], seen = /* @__PURE__ */ new Set(), lessonMap = /* @__PURE__ */ new Map();
    for (const exam of exams) {
      const semester = data.semesters.find((item) => item.id === exam.semesterId);
      if (!semester) continue;
      let lessons = semesterLessons.get(semester.id);
      if (!lessons) {
        lessons = numberedLessons(data, semester);
        semesterLessons.set(semester.id, lessons);
      }
      const scope = lessons.filter((lesson) => lesson.moduleId === exam.moduleId && (!exam.date || lesson.occurrence.date < exam.date));
      for (const lesson of scope) lessonMap.set(lesson.key, lesson);
      if (!scope.length) result.notices.push({ moduleId: exam.moduleId, severity: "info", message: "F\xFCr diese Pr\xFCfung ist noch kein Stoff im Stundenplan hinterlegt." });
      if (!exam.date) result.notices.push({ moduleId: exam.moduleId, severity: "info", message: "Ohne Pr\xFCfungstermin: lockere Wochenplanung statt festem Abschlussdatum." });
      const excluded = new Set(preferences.excludedByExam[exam.id] || []);
      for (const lesson of scope) {
        if (seen.has(lesson.key) || excluded.has(lesson.key)) continue;
        seen.add(lesson.key);
        const actualLevel = progress.get(lesson.key)?.green || 0;
        const level = actualLevel >= 4 && reviews.has(lesson.key) ? 3 : actualLevel;
        if (level >= 4) continue;
        const historic = history.get(lesson.key);
        const importance = lesson.occurrence.offering.importance || "normal";
        const priority = importance === "high" ? 2 : importance === "low" ? 0 : 1;
        const rawBase = difficultyMinutes[lessonDifficultyFor(preferences, lesson.key)] * (importance === "high" ? 1.25 : importance === "low" ? 0.75 : 1);
        const base = Math.max(30, Math.min(180, Math.round(rawBase / 15) * 15));
        units.push({ lesson, examId: exam.id, deadline: exam.date ? addDays(exam.date, -1) : addDays(reference, 13), loose: !exam.date, release: lesson.occurrence.date > reference ? lesson.occurrence.date : reference, level, base, priority, last: reviews.has(lesson.key) ? "" : historic || "", moduleId: lesson.moduleId });
      }
    }
    result.lessons = [...lessonMap.values()];
    const dated = exams.filter((exam) => exam.date).map((exam) => addDays(exam.date, -1));
    const end = [...dated, addDays(reference, exams.some((exam) => !exam.date) ? 13 : 0)].sort().pop() || reference;
    const horizon = end < addDays(reference, 365) ? end : addDays(reference, 365);
    const dates = [], windowsByDate = /* @__PURE__ */ new Map(), loads = /* @__PURE__ */ new Map();
    for (let date = reference; date <= horizon; date = addDays(date, 1)) {
      dates.push(date);
      const windows = studyFreeWindows(data, date, preferences).map((window) => ({ ...window }));
      let done = sessions.filter((session) => session.date === date).reduce((sum, session) => sum + Math.max(0, session.duration), 0);
      loads.set(date, done);
      for (const window of windows) {
        const spent = Math.min(done, window.to - window.from);
        window.from += spent;
        done -= spent;
      }
      windowsByDate.set(date, windows);
    }
    const balancingLoads = /* @__PURE__ */ new Map();
    for (const deadline of new Set(units.map((unit) => unit.deadline))) {
      const availableDays = dates.filter((date) => date <= deadline && windowsByDate.get(date)?.some((window) => window.to - window.from >= 30)).length;
      const firstWork = units.filter((unit) => unit.level < 3 && unit.deadline <= deadline).reduce((sum, unit) => sum + unit.base, 0);
      balancingLoads.set(deadline, Math.max(60, firstWork / Math.max(1, availableDays * 0.45)));
    }
    const bundles = /* @__PURE__ */ new Map(), firstDates = /* @__PURE__ */ new Map();
    const ordered = units.sort((a, b) => a.deadline.localeCompare(b.deadline) || b.priority - a.priority || a.lesson.occurrence.date.localeCompare(b.lesson.occurrence.date) || a.lesson.occurrence.from.localeCompare(b.lesson.occurrence.from) || a.lesson.key.localeCompare(b.lesson.key));
    const allocated = /* @__PURE__ */ new Map(), plannedLevels = /* @__PURE__ */ new Map(), missing = /* @__PURE__ */ new Map();
    const schedule = (unit, target, earliest, optional = false) => {
      let chosen, best = Infinity, chosenWindow;
      for (const date of dates) {
        if (date < earliest || date < unit.release || date > unit.deadline) continue;
        if (unit.loose) {
          const hash = [...unit.moduleId].reduce((sum, char) => sum + char.charCodeAt(0), 0);
          const index = preferences.weekdays.indexOf(weekday(date)), offset = hash % preferences.weekdays.length;
          if (index !== offset && index !== (offset + Math.ceil(preferences.weekdays.length / 2)) % preferences.weekdays.length) continue;
        }
        const releaseMinute = unit.lesson.occurrence.date === date ? minutes(unit.lesson.occurrence.to) + 10 : preferences.windowStart;
        const window = windowsByDate.get(date)?.find((window2) => window2.to - Math.max(window2.from, releaseMinute) >= unit.base);
        if (!window) continue;
        const score = dayDistance(earliest, date) * 20 + (loads.get(date) || 0) / balancingLoads.get(unit.deadline) * 24;
        if (score < best) {
          chosen = date;
          best = score;
          chosenWindow = window;
        }
      }
      if (!chosen || !chosenWindow) {
        if (!optional) missing.set(unit.moduleId, (missing.get(unit.moduleId) || 0) + 1);
        return void 0;
      }
      const from = Math.max(chosenWindow.from, unit.lesson.occurrence.date === chosen ? minutes(unit.lesson.occurrence.to) + 10 : preferences.windowStart);
      if (from > chosenWindow.from) windowsByDate.get(chosen).push({ from: chosenWindow.from, to: from });
      chosenWindow.from = from + unit.base;
      windowsByDate.get(chosen).sort((a, b) => a.from - b.from);
      loads.set(chosen, (loads.get(chosen) || 0) + unit.base);
      const id = chosen + ":" + unit.moduleId;
      const bundle = bundles.get(id) || { id, date: chosen, moduleId: unit.moduleId, examId: unit.examId, minutes: 0, items: [] };
      bundle.items.push({ key: unit.lesson.key, label: unit.lesson.label, minutes: unit.base, target });
      bundle.minutes += unit.base;
      bundles.set(id, bundle);
      allocated.set(unit.lesson.key, chosen);
      plannedLevels.set(unit.lesson.key, target);
      return chosen;
    };
    for (const unit of ordered.filter((unit2) => unit2.level < 3)) {
      const last = unit.last ? addDays(unit.last, 1) : reference;
      const previous = firstDates.get(unit.moduleId) || reference;
      const earliest = [reference, last, previous, unit.release].sort().pop();
      const date = schedule(unit, unit.level < 2 ? 2 : 3, earliest);
      if (date) firstDates.set(unit.moduleId, date);
    }
    for (const unit of ordered.filter((unit2) => unit2.level < 2)) {
      const first = allocated.get(unit.lesson.key);
      if (first && !schedule(unit, 3, addDays(first, 3), true)) schedule(unit, 3, addDays(first, 1));
    }
    for (const unit of ordered) {
      const last = allocated.get(unit.lesson.key) || unit.last;
      if ((plannedLevels.get(unit.lesson.key) || unit.level) < 3) continue;
      const earliest = last ? addDays(last, unit.level === 3 ? 3 : 7) : reference;
      schedule(unit, 4, earliest, true);
    }
    result.bundles = [...bundles.values()].sort((a, b) => a.date.localeCompare(b.date) || a.moduleId.localeCompare(b.moduleId));
    for (const [moduleId, count] of missing) result.notices.push({ moduleId, severity: "warning", message: `${count} vollst\xE4ndige Lernbl\xF6cke passen vor der Pr\xFCfung nicht mehr auf die verf\xFCgbaren Lerntage. Gib weitere Lerntage frei oder pr\xFCfe den Stoffumfang.` });
    const completed = /* @__PURE__ */ new Map();
    for (const session of sessions.filter((session2) => modules.has(session2.moduleId) && session2.date >= addDays(reference, -14) && session2.date <= reference)) {
      const keys = [.../* @__PURE__ */ new Set([...session.lessonKeys || [], ...session.lessonKey ? [session.lessonKey] : []])].filter((key) => lessonMap.has(key));
      if (!keys.length) continue;
      const id = "done:" + session.date + ":" + session.moduleId;
      const bundle = completed.get(id) || { id, date: session.date, moduleId: session.moduleId, examId: "", minutes: 0, items: [], completed: true };
      bundle.minutes += session.duration;
      for (const key of keys) if (!bundle.items.some((item) => item.key === key)) bundle.items.push({ key, label: lessonMap.get(key).label, minutes: 0, target: progress.get(key)?.green || 1 });
      completed.set(id, bundle);
    }
    result.bundles.push(...completed.values());
    return result;
  }

  // web/src/module-directory.ts
  function moduleDirectory(data, selectedModules, selectedSemester) {
    const all = data.modules.filter((module) => module.degreeId === data.activeDegreeId && !module.hidden);
    const semesters = data.semesters.filter((semester) => semester.degreeId === data.activeDegreeId).sort((a, b) => a.start.localeCompare(b.start));
    const studyStart = data.degrees.find((degree) => degree.id === data.activeDegreeId)?.studyStartSemester || semesters[0]?.start;
    const assigned = (module) => semesters.filter((semester) => module.semesterIds.includes(semester.id));
    const completed = (module) => module.status === "passed" || module.status === "recognized";
    const isPlanned = (module) => !completed(module) && (module.status === "planned" || assigned(module).length > 0 && assigned(module).every((semester) => semester.start > currentSemesterDates().start));
    const current = selectedModules.filter((module) => !module.hidden && !completed(module) && !isPlanned(module));
    const currentIds = new Set(current.map((module) => module.id));
    const planned = all.filter(isPlanned);
    const past = all.filter((module) => !currentIds.has(module.id) && !isPlanned(module) && (completed(module) || assigned(module).some((semester) => semester.start < (selectedSemester?.start || today()))));
    const groups = [];
    for (const semester of semesters) {
      const modules = all.filter((module) => assigned(module)[0]?.id === semester.id);
      if (!modules.length) continue;
      const number = studyStart ? (Number(semester.start.slice(0, 4)) - Number(studyStart.slice(0, 4))) * 2 + (Number(semester.start.slice(5, 7)) - Number(studyStart.slice(5, 7))) / 6 + 1 : 0;
      groups.push({ key: semester.id, label: number > 0 ? `${number}. Fachsemester \xB7 ${semester.name}` : semester.name, modules });
    }
    const unassigned = all.filter((module) => !assigned(module).length);
    if (unassigned.some(completed)) groups.push({ key: "completed", label: "Abgeschlossen \xB7 ohne Semesterzuordnung", modules: unassigned.filter(completed) });
    if (unassigned.some((module) => !completed(module))) groups.push({ key: "other", label: "Sonstige", modules: unassigned.filter((module) => !completed(module)) });
    return { all: groups.flatMap((group) => group.modules), current, past, planned, groups, isPlanned };
  }

  // web/src/study-plan-timeline.ts
  var stamp = (value) => fromDate(value).getTime();
  function learningTimelineRows(plan, moduleId, exams, semesterStart) {
    const bundles = plan.bundles.filter((bundle) => bundle.moduleId === moduleId);
    const own = exams.filter((exam) => exam.moduleId === moduleId && exam.date);
    const start = semesterStart && semesterStart < plan.reference ? semesterStart : plan.reference;
    const dates = [.../* @__PURE__ */ new Set([start, plan.reference, ...bundles.map((bundle) => bundle.date), ...own.map((exam) => exam.date)])].filter((date) => date >= start).sort();
    const rows = [];
    const intensity = (date) => {
      const targets = own.filter((exam) => !exam.completed && exam.date >= date).sort((a, b) => a.date.localeCompare(b.date));
      const target = targets[0]?.date;
      if (!target) return 0;
      const ratio = (stamp(date) - stamp(start)) / Math.max(864e5, stamp(target) - stamp(start));
      return ratio >= 2 / 3 ? 2 : ratio >= 1 / 3 ? 1 : 0;
    };
    for (const [index, date] of dates.entries()) {
      const previous = dates[index - 1];
      if (previous && Math.round((stamp(date) - stamp(previous)) / 864e5) > 2) {
        const from = addDays(previous, 1);
        rows.push({ date: from, to: addDays(date, -1), gap: true, today: false, start: false, intensity: intensity(from), bundles: [], exams: [] });
      }
      rows.push({ date, gap: false, today: date === plan.reference, start: date === semesterStart, intensity: intensity(date), bundles: bundles.filter((bundle) => bundle.date === date).sort((a, b) => Number(!!b.completed) - Number(!!a.completed)), exams: own.filter((exam) => exam.date === date) });
    }
    return rows;
  }

  // web/src/score-trend.ts
  function scoreTrend(data, moduleId, semester, reference = today()) {
    const start = semester.start;
    const exams = data.assessments.filter((exam) => exam.semesterId === semester.id && exam.type === "exam" && exam.date && selectedAssessment(exam, data.assessments)).map((exam) => exam.date).sort();
    const lastExam = exams[exams.length - 1];
    const end = (lastExam || semester.end) > start ? lastExam || semester.end : addDays(start, 1);
    const through = reference < end ? reference : end;
    const totals = /* @__PURE__ */ new Map();
    let baseline = 0;
    for (const event of new Map((data.scoreEvents || []).map((event2) => [event2.id, event2])).values()) {
      if (event.moduleId !== moduleId || event.reversedAt || !Number.isFinite(event.points)) continue;
      const timestamp = new Date(event.occurredAt);
      if (!Number.isFinite(timestamp.getTime())) continue;
      const date = dateString(timestamp);
      if (date > through) continue;
      if (date < start) baseline += event.points;
      else totals.set(date, (totals.get(date) || 0) + event.points);
    }
    const points = [];
    let total = baseline;
    if (through >= start) {
      points.push({ date: start, value: baseline });
      for (const [date, amount] of [...totals].sort(([a], [b]) => a.localeCompare(b))) {
        total += amount;
        points.push({ date, value: total });
      }
      if (points[points.length - 1]?.date !== through) points.push({ date: through, value: total });
    }
    const span = Math.max(1, fromDate(end).getTime() - fromDate(start).getTime());
    const x = (date) => (fromDate(date).getTime() - fromDate(start).getTime()) / span;
    return { start, end, lastExam, through, points, total, x };
  }

  // web/src/calendar-navigation.ts
  var lastVisibleWeekday = (weekEndDay) => Math.max(4, Math.min(6, weekEndDay ?? 4));
  var weekdayIndex = (date) => (fromDate(date).getDay() + 6) % 7;
  function weekHeaderDates(date, weekEndDay) {
    const monday = weekStart(date);
    return Array.from({ length: lastVisibleWeekday(weekEndDay) + 1 }, (_, i) => addDays(monday, i));
  }
  function shiftVisibleDay(date, amount, weekEndDay) {
    const direction = amount < 0 ? -1 : 1;
    let current = date;
    let remaining = Math.abs(amount);
    const end = lastVisibleWeekday(weekEndDay);
    while (remaining > 0) {
      current = addDays(current, direction);
      if (weekdayIndex(current) <= end) remaining--;
    }
    return current;
  }
  var twoDayStarts = (weekEndDay) => Array.from({ length: lastVisibleWeekday(weekEndDay) }, (_, i) => i);
  function alignCalendarStart(date, mode, weekEndDay) {
    if (mode === "week") return weekStart(date);
    const end = lastVisibleWeekday(weekEndDay);
    const safeDate = weekdayIndex(date) <= end ? date : shiftVisibleDay(date, 1, end);
    if (mode === "day") return safeDate;
    const dayIndex = weekdayIndex(safeDate);
    const windows = twoDayStarts(end);
    const firstMatchingWindow = windows.includes(dayIndex) ? dayIndex : windows.find((start) => dayIndex <= start + 1) ?? end - 1;
    return addDays(weekStart(safeDate), firstMatchingWindow);
  }
  function datesForCalendarPage(start, mode, weekEndDay) {
    const anchor = alignCalendarStart(start, mode, weekEndDay);
    if (mode === "day") return [anchor];
    if (mode === "two") return [anchor, addDays(anchor, 1)];
    return weekHeaderDates(anchor, weekEndDay);
  }
  function adjacentCalendarPage(start, mode, direction, weekEndDay) {
    const anchor = alignCalendarStart(start, mode, weekEndDay);
    if (mode === "week") return addDays(anchor, direction * 7);
    if (mode === "day") return shiftVisibleDay(anchor, direction, weekEndDay);
    const windows = twoDayStarts(weekEndDay);
    const index = windows.indexOf(weekdayIndex(anchor));
    const nextIndex = index + direction;
    if (nextIndex < 0) return addDays(weekStart(anchor), windows[windows.length - 1] - 7);
    if (nextIndex >= windows.length) return addDays(weekStart(anchor), 7 + windows[0]);
    return addDays(weekStart(anchor), windows[nextIndex]);
  }

  // <stdin>
  function compute(input) {
    const { op, w, date, id, mode, shift, end } = JSON.parse(input);
    if (op === "calendar") {
      const { source, other, kind, scope, both, from, to } = JSON.parse(input);
      const find = (x) => occurrenceAtOrigin(w.offerings.find((o) => o.id === x.id), x.origin, true, true);
      const main = find(source);
      if (!main) return null;
      switch (kind) {
        case "choose":
          return chooseOffering(w.offerings, main, find(other), scope, both);
        case "move":
          return moveOccurrence(w.offerings, main.offering.id, main.origin, date, from, to, scope);
        case "selected":
          return setOfferingAttendance(w.offerings, main, scope, both);
        case "undo":
          return undoSingleChoice(w.offerings, main);
        case "linked":
          return linkedCandidates(w.offerings, main).map(({ occ, kind: kind2 }) => ({ id: occ.offering.id, origin: occ.origin, kind: kind2 }));
      }
    }
    const semester = w.semesters?.find((s) => s.id === w.activeSemesterId);
    switch (op) {
      case "time":
        return parseClock(date, !!end) || "";
      case "days": {
        const start = alignCalendarStart(date, mode, end);
        return datesForCalendarPage(shift ? adjacentCalendarPage(start, mode, shift, end) : start, mode, end);
      }
      case "directory": {
        const data = { ...w, modules: w.modules.map((m) => ({ ...m, semesterIds: m.semesterIds || [] })) };
        const d = moduleDirectory(data, data.modules.filter((m) => m.degreeId === w.activeDegreeId && m.semesterIds.includes(w.activeSemesterId)), semester);
        const ids = (rows) => rows.map((m) => m.id);
        return { current: ids(d.current), planned: ids(d.planned), past: ids(d.past), all: ids(d.all), groups: d.groups.map((g) => ({ label: g.label, ids: ids(g.modules) })) };
      }
      case "trend":
        return semester ? scoreTrend(w, id, semester, date) : {};
      case "preferences":
        return studyPreferences(w);
      case "windows":
        return studyFreeWindows(w, date);
      case "timeline":
        return learningTimelineRows(buildStudyPlan(w, date), id, w.assessments.filter((x) => x.type === "exam" && x.semesterId === w.activeSemesterId && selectedAssessment(x, w.assessments)), semester?.start || "");
      case "plan": {
        const { bundles, notices } = buildStudyPlan(w, date);
        return { bundles, notices };
      }
    }
  }
  function run(s) {
    return JSON.stringify(compute(s));
  }
  return __toCommonJS(stdin_exports);
})();

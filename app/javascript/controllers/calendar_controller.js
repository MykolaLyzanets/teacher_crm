import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import {
  checkTeacherAvailability,
  findStudentConflicts,
  generateOccurrenceDates,
  initials,
  studentName,
  teacherAbsenceOnDate,
  teacherName
} from "../lib/calendar_create"
import { closeModal } from "../lib/modal"
import { formatMoney, lessonMoney } from "../lib/money"

const MONTH_KEYS = [
  "january", "february", "march", "april", "may", "june",
  "july", "august", "september", "october", "november", "december"
]
const MONTH_SHORT_KEYS = [
  "jan", "feb", "mar", "apr", "may", "jun",
  "jul", "aug", "sep", "oct", "nov", "dec"
]
const WEEKDAY_KEYS = [
  "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"
]
const DAY_START_HOUR = 7
const DAY_END_HOUR = 21
const HOUR_HEIGHT = 64
const HOURS = Array.from({ length: DAY_END_HOUR - DAY_START_HOUR }, (_, i) => DAY_START_HOUR + i)
const BOOKABLE_STUDENT_STATUSES = ["active", "trial"]
const DEFAULT_TIMEZONE = "Europe/Kyiv"

let pendingCreateDraft = null

export default class extends Controller {
  static targets = [
    "title",
    "toast",
    "viewTab",
    "viewSelect",
    "filters",
    "filtersToggle",
    "filterCount",
    "filterTeacher",
    "filterStudent",
    "filterType",
    "filterStatus",
    "filterLocation",
    "filterLessonType",
    "monthView",
    "grid",
    "weekView",
    "weekGrid",
    "dayView",
    "dayGrid",
    "agendaView",
    "agendaList",
    "selectedDay",
    "selectedTitle",
    "selectedList",
    "emptyBanner",
    "drawer",
    "drawerTitle",
    "drawerSubmit",
    "draftTeacher",
    "draftDate",
    "draftStart",
    "draftEnd",
    "timeError",
    "pastWarning",
    "draftType",
    "draftLessonType",
    "lessonTypeHint",
    "lessonTypeEmpty",
    "lessonTypeHelp",
    "lessonTypeChanged",
    "draftLocation",
    "draftMeeting",
    "meetingError",
    "draftPlace",
    "draftRepeat",
    "draftRepeatEnd",
    "draftNotes",
    "onlineField",
    "placeField",
    "repeatExtra",
    "repeatSummary",
    "formatBtn",
    "studentWrap",
    "groupWrap",
    "groupChips",
    "groupCount",
    "groupNeedTeacher",
    "groupPicker",
    "groupTrigger",
    "groupMenu",
    "groupQuery",
    "groupList",
    "draftSubject",
    "subjectHint",
    "subjectEmpty",
    "manageLessonsLink",
    "draftPrice",
    "draftCurrency",
    "priceValue",
    "customDays",
    "weekdayBtn",
    "summary",
    "teacherLocked",
    "teacherLockedName",
    "teacherField",
    "teacherPicker",
    "teacherTrigger",
    "teacherLabel",
    "teacherBrowse",
    "teacherMenu",
    "teacherQuery",
    "teacherList",
    "teacherClear",
    "teacherAutoHint",
    "teacherUnassignedHint",
    "teacherMismatch",
    "teacherMismatchText",
    "studentNeedTeacher",
    "studentPicker",
    "studentTrigger",
    "studentLabel",
    "studentBrowse",
    "studentMenu",
    "studentQuery",
    "studentList",
    "assignPermanentWrap",
    "assignPermanent",
    "timezoneLabel",
    "availability",
    "teacherAbsence",
    "studentConflicts",
    "conflictOptions",
    "repeatConflictHint",
    "skipConflictWrap",
    "skipConflict",
    "overrideWrap",
    "overrideConflict",
    "overrideReasonWrap",
    "overrideReason",
    "formError",
    "overflow",
    "overflowTitle",
    "overflowList",
    "createLink",
    "repeatField"
  ]

  static values = {
    lessons: Array,
    absences: { type: Array, default: [] },
    teachers: Array,
    students: Array,
    teacherId: String,
    studentId: String,
    i18n: Object,
    showPrice: { type: Boolean, default: false },
    canOverride: { type: Boolean, default: false },
    canManageTeachers: { type: Boolean, default: false },
    lockTeacher: { type: Boolean, default: false },
    currentTeacherId: String,
    timezone: String,
    createUrl: String,
    dismissUrl: String,
    lessonsUrl: String,
    subjectsUrl: String,
    lessonTypesUrl: String,
    teacherUrl: String,
    lessonSetupUrl: String,
    actor: String,
    inPopup: { type: Boolean, default: false },
    editId: String
  }

  monthName(index) {
    return this.i18nValue?.calendar?.months?.[MONTH_KEYS[index]] || MONTH_KEYS[index]
  }

  monthGenitiveName(index) {
    return this.i18nValue?.calendar?.months_genitive?.[MONTH_KEYS[index]] || this.monthName(index)
  }

  formatUntilDate(value) {
    const match = String(value || "").match(/^(\d{4})-(\d{2})-(\d{2})$/)
    if (!match) return value
    const month = this.monthGenitiveName(Number(match[2]) - 1)
    return `${Number(match[3])} ${month} ${match[1]}`
  }

  lessonCountWord(count) {
    const forms = this.i18nValue?.calendar?.repeat_lesson_word
    if (!forms || typeof forms !== "object") return ""
    const key = pluralKey(count)
    return forms[key] || forms.other || forms.many || forms.one || ""
  }

  monthShortName(index) {
    return this.i18nValue?.calendar?.months_short?.[MONTH_SHORT_KEYS[index]] || MONTH_SHORT_KEYS[index]
  }

  formatLessonDayShort(dateKey) {
    if (!dateKey) return ""
    const date = parseDateKey(dateKey)
    return `${date.getDate()} ${this.monthShortName(date.getMonth())}`
  }

  weekdayName(index) {
    return this.i18nValue?.calendar?.weekdays?.[WEEKDAY_KEYS[index]] || WEEKDAY_KEYS[index]
  }

  t(group, key) {
    const value = this.i18nValue?.[group]?.[key]
    return typeof value === "string" ? value : key
  }

  connect() {
    const today = startOfDay(new Date())
    this.today = today
    this.cursor = new Date(today)
    this.selectedDate = new Date(today)
    this.view = "month"
    this.filtersOpen = false
    this.appliedFilters = emptyFilters()
    this.lessons = this.parseLessonsList(this.lessonsValue)
    if (this.inPopupValue) this.adoptParentLessons()
    this.editingId = null
    this.drawerMode = "create"
    this.overflowDate = null
    this.studentIds = []
    this.customWeekdays = []
    this.teacherChoice = null
    this.openPicker = null
    this.originalLesson = null
    this.pendingDraft = null
    this.lessonType = "individual"
    this.selectedLessonTypeId = ""
    this.currentLessonTypes = []
    this.saving = false
    this._subjectsCache = new Map()
    this._typesCache = new Map()
    this.boundPointer = this.onPointerDown.bind(this)
    document.addEventListener("mousedown", this.boundPointer)

    if (!this.inPopupValue) {
      this.boundLessonSaved = this.onLessonSaved.bind(this)
      window.addEventListener("calendar:lesson-saved", this.boundLessonSaved)
    }

    if (this.inPopupValue) return

    this.populateLessonTypeFilter()
    this.render()
    this.boundKeydown = this.onKeydown.bind(this)
    this.boundResize = this.render.bind(this)
    this.outcomeClock = window.setInterval(() => this.render(), 30_000)
    document.addEventListener("keydown", this.boundKeydown)
    window.addEventListener("resize", this.boundResize)
    this.openCreateFromQuery()
  }

  disconnect() {
    document.removeEventListener("mousedown", this.boundPointer)
    if (this.boundLessonSaved) window.removeEventListener("calendar:lesson-saved", this.boundLessonSaved)
    if (this.boundKeydown) document.removeEventListener("keydown", this.boundKeydown)
    if (this.boundResize) window.removeEventListener("resize", this.boundResize)
    if (this.outcomeClock) window.clearInterval(this.outcomeClock)
    if (this.hasDrawerTarget) closeModal(this.drawerTarget)
  }

  onKeydown(event) {
    if (event.key !== "Escape") return
    if (this.openPicker) {
      event.preventDefault()
      event.stopImmediatePropagation()
      this.closePickers()
      return
    }
    this.closeFilters()
    this.closeOverflow()
  }

  onPointerDown(event) {
    if (!this.openPicker) return
    const root = this.pickerRoot(this.openPicker)
    if (root && !root.contains(event.target)) this.closePickers()
  }

  pickerRoot(name) {
    if (name === "teacher") return this.hasTeacherPickerTarget ? this.teacherPickerTarget : null
    if (name === "student") return this.hasStudentPickerTarget ? this.studentPickerTarget : null
    if (name === "group") return this.hasGroupPickerTarget ? this.groupPickerTarget : null
    return null
  }

  toggleTeacherPicker(event) {
    event?.stopPropagation?.()
    this.togglePicker("teacher")
  }

  toggleStudentPicker(event) {
    event?.preventDefault?.()
    event?.stopPropagation?.()
    this.togglePicker("student")
  }

  toggleGroupPicker(event) {
    event?.stopPropagation?.()
    this.togglePicker("group")
  }

  togglePicker(name) {
    const opening = this.openPicker !== name
    this.closePickers()
    if (!opening) return
    const menuName = `${name}Menu`
    if (!this[`has${capitalize(menuName)}Target`]) return
    this.openPicker = name
    this[`${menuName}Target`].hidden = false
    this.syncPickerExpanded()
    if (name === "teacher") this.filterTeachers()
    if (name === "student") this.filterStudents()
    if (name === "group") this.filterGroupStudents()
    const query = this[`has${capitalize(name)}QueryTarget`] ? this[`${name}QueryTarget`] : null
    window.requestAnimationFrame(() => query?.focus?.())
  }

  closePickers() {
    this.openPicker = null
    ;["teacherMenu", "studentMenu", "groupMenu"].forEach((name) => {
      if (this[`has${capitalize(name)}Target`]) this[`${name}Target`].hidden = true
    })
    this.syncPickerExpanded()
  }

  syncPickerExpanded() {
    if (this.hasTeacherTriggerTarget) this.teacherTriggerTarget.setAttribute("aria-expanded", this.openPicker === "teacher" ? "true" : "false")
    if (this.hasStudentTriggerTarget) this.studentTriggerTarget.setAttribute("aria-expanded", this.openPicker === "student" ? "true" : "false")
    if (this.hasGroupTriggerTarget) this.groupTriggerTarget.setAttribute("aria-expanded", this.openPicker === "group" ? "true" : "false")
    if (this.hasTeacherBrowseTarget) this.teacherBrowseTarget.textContent = this.t("calendar", this.openPicker === "teacher" ? "hide" : "browse")
    if (this.hasStudentBrowseTarget) this.studentBrowseTarget.textContent = this.t("calendar", this.openPicker === "student" ? "hide" : "browse")
  }

  filterTeachers() {
    if (!this.hasTeacherListTarget) return
    const needle = (this.hasTeacherQueryTarget ? this.teacherQueryTarget.value : "").trim().toLowerCase()
    const selected = this.currentTeacherIdValue && this.lockTeacherValue ? this.currentTeacherIdValue : this.draftTeacherId()
    const teachers = (this.teachersValue || []).filter((teacher) => {
      if (teacher.status === "archived") return false
      if (!needle) return true
      return [teacherName(teacher), teacher.jobTitle, ...(teacher.subjects || [])].join(" ").toLowerCase().includes(needle)
    })
    this.teacherListTarget.innerHTML = teachers.length
      ? teachers.map((teacher) => this.teacherOptionHtml(teacher, String(teacher.id) === String(selected))).join("")
      : `<p class="calendar-page__picker-empty">${escapeHtml(this.t("calendar", "no_teachers_match"))}</p>`
  }

  teacherOptionHtml(teacher, selected) {
    const name = teacherName(teacher)
    const meta = teacher.jobTitle || (teacher.subjects || []).slice(0, 2).join(", ") || this.t("common", "teacher")
    const assigned = this.assignedCountFor(teacher)
    const count = ` · ${this.t("calendar", "assigned_n").replace("%{count}", String(assigned))}`
    const photo = teacher.photo || teacher.photoUrl
    return `<button type="button" class="calendar-page__option${selected ? " is-selected" : ""}" role="option" aria-selected="${selected}" data-id="${escapeHtml(teacher.id)}" data-action="calendar#pickTeacher">
      <span class="calendar-page__avatar">${photo ? `<img src="${escapeHtml(photo)}" alt="">` : escapeHtml(initials(name))}</span>
      <span class="calendar-page__option-copy"><strong>${escapeHtml(name)}</strong><span>${escapeHtml(meta)}${escapeHtml(count)}</span></span>
    </button>`
  }

  assignedCountFor(teacher) {
    if (teacher?.assignedCount != null) return Number(teacher.assignedCount)
    return (this.studentsValue || []).filter((student) => {
      if (student.status === "archived") return false
      return String(student.teacherId || "") === String(teacher.id)
    }).length
  }

  clearTeacher() {
    this.selectTeacher("", null)
    this.closePickers()
  }

  filterStudents() {
    this.renderStudentList(this.hasStudentListTarget ? this.studentListTarget : null, this.hasStudentQueryTarget ? this.studentQueryTarget.value : "", false)
  }

  filterGroupStudents() {
    this.renderStudentList(this.hasGroupListTarget ? this.groupListTarget : null, this.hasGroupQueryTarget ? this.groupQueryTarget.value : "", true)
  }

  assignedStudents() {
    const active = (this.studentsValue || []).filter(bookableStudent)
    const teacherId = this.draftTeacherId()
    const solo = this.lockTeacherValue || (this.teachersValue || []).filter((teacher) => teacher.status !== "archived").length <= 1
    if (solo || !teacherId) return active
    const matched = active.filter((student) => {
      const assignedId = String(student.teacherId || "")
      return assignedId === String(teacherId) || assignedId === ""
    })
    return matched.length ? matched : active
  }

  renderStudentList(container, query, multiple) {
    if (!container) return
    const needle = String(query || "").trim().toLowerCase()
    const students = this.assignedStudents().filter((student) => {
      if (multiple && this.studentIds.map(String).includes(String(student.id))) return false
      if (!needle) return true
      return [studentName(student), ...(student.subjects || []), student.grade].join(" ").toLowerCase().includes(needle)
    })
    if (!students.length) {
      container.innerHTML = `<p class="calendar-page__picker-empty">${escapeHtml(this.t("calendar", "no_assigned_students"))}</p>`
      return
    }
    const action = multiple ? "calendar#pickGroupStudent" : "calendar#pickStudent"
    container.innerHTML = students.map((student) => {
      const name = studentName(student)
      const selected = this.studentIds.map(String).includes(String(student.id))
      const status = this.i18nValue?.statuses?.[student.status] || student.status || ""
      const meta = (student.subjects || []).slice(0, 2).join(", ") || student.grade || this.t("common", "student")
      const photo = student.photo || student.photoUrl
      return `<button type="button" class="calendar-page__option${selected ? " is-selected" : ""}" role="option" aria-selected="${selected}" data-id="${escapeHtml(student.id)}" data-action="${action}">
        <span class="calendar-page__avatar">${photo ? `<img src="${escapeHtml(photo)}" alt="">` : escapeHtml(initials(name))}</span>
        <span class="calendar-page__option-copy"><strong>${escapeHtml(name)}</strong><span>${escapeHtml(status)} · ${escapeHtml(meta)}</span></span>
      </button>`
    }).join("")
  }

  pickTeacher(event) {
    const id = event.currentTarget.dataset.id || ""
    this.selectTeacher(id, "selected")
    this.closePickers()
  }

  pickStudent(event) {
    this.setStudentIds(event.currentTarget.dataset.id ? [event.currentTarget.dataset.id] : [])
    this.closePickers()
  }

  pickGroupStudent(event) {
    const id = event.currentTarget.dataset.id
    if (id && !this.studentIds.map(String).includes(String(id))) this.setStudentIds([...this.studentIds, id])
    this.closePickers()
  }

  async selectTeacher(id, choice = "selected") {
    if (this.hasDraftTeacherTarget) this.draftTeacherTarget.value = id || ""
    this.teacherChoice = id ? choice : null
    this.studentIds = []
    this.selectedLessonTypeId = ""
    if (this.hasDraftSubjectTarget) this.draftSubjectTarget.value = ""
    if (this.hasDraftLessonTypeTarget) this.draftLessonTypeTarget.value = ""
    this.setDraftMoney(null)
    if (this.hasAssignPermanentTarget) this.assignPermanentTarget.checked = false
    const teacher = this.teacherRecord(id)
    if (this.hasDraftStartTarget && this.hasDraftEndTarget) {
      this.draftEndTarget.value = minutesToTime(timeToMinutes(this.draftStartTarget.value) + this.teacherDuration(teacher))
    }
    if (teacher?.defaultMeetingLink && this.hasDraftMeetingTarget) {
      const location = this.hasDraftLocationTarget ? this.draftLocationTarget.value : "online"
      if (location === "online" && !this.draftMeetingTarget.value) this.draftMeetingTarget.value = teacher.defaultMeetingLink
    }
    this.syncTeacherUi()
    await this.rebuildSubjects(teacher)
    await this.rebuildLessonTypeSelect("")
    this.syncLessonTypeUi()
    this.syncDrawerFields()
  }

  setStudentIds(ids) {
    this.studentIds = uniqueIds(ids)
    if (this.lessonType !== "group") this.studentIds = this.studentIds.slice(-1)
    this.syncLessonTypeUi()
    this.refreshLessonPrice()
    this.syncDrawerFields()
  }

  currentTeacherIdOrDraft() {
    if (this.lockTeacherValue && this.currentTeacherIdValue) return this.currentTeacherIdValue
    return this.draftTeacherId()
  }

  draftTeacherId() {
    return this.hasDraftTeacherTarget ? this.draftTeacherTarget.value : ""
  }


  previous() {
    this.cursor = shiftPeriod(this.cursor, this.view, -1)
    if (this.view === "day") this.selectedDate = new Date(this.cursor)
    this.render()
  }

  next() {
    this.cursor = shiftPeriod(this.cursor, this.view, 1)
    if (this.view === "day") this.selectedDate = new Date(this.cursor)
    this.render()
  }

  today() {
    this.cursor = new Date(this.today)
    this.selectedDate = new Date(this.today)
    this.render()
  }

  setView(event) {
    const view = event.currentTarget.dataset.view
    if (!view) return
    this.view = view
    if (view === "day") this.cursor = new Date(this.selectedDate)
    if (this.hasViewSelectTarget) this.viewSelectTarget.value = view
    this.render()
  }

  setViewFromSelect() {
    this.view = this.viewSelectTarget.value
    if (this.view === "day") this.cursor = new Date(this.selectedDate)
    this.render()
  }

  toggleFilters() {
    this.filtersOpen = !this.filtersOpen
    this.syncFiltersPanel()
  }

  closeFilters() {
    this.filtersOpen = false
    this.syncFiltersPanel()
  }

  applyFilters() {
    this.appliedFilters = {
      teacher: this.hasFilterTeacherTarget ? this.filterTeacherTarget.value : "",
      student: this.hasFilterStudentTarget ? this.filterStudentTarget.value : "",
      type: this.hasFilterTypeTarget ? this.filterTypeTarget.value : "",
      lessonTypeName: this.hasFilterLessonTypeTarget ? this.filterLessonTypeTarget.value : "",
      status: this.hasFilterStatusTarget ? this.filterStatusTarget.value : "",
      location: this.hasFilterLocationTarget ? this.filterLocationTarget.value : ""
    }
    this.filtersOpen = false
    this.syncFiltersPanel()
    this.render()
  }

  clearFilters() {
    this.appliedFilters = emptyFilters()
    ;["filterTeacher", "filterStudent", "filterType", "filterLessonType", "filterStatus", "filterLocation"].forEach((name) => {
      if (this[`has${capitalize(name)}Target`]) this[`${name}Target`].value = ""
    })
    this.filtersOpen = false
    this.syncFiltersPanel()
    this.render()
  }

  openCreate(event) {
    event?.preventDefault?.()
    event?.stopPropagation?.()
    this.editingId = null
    this.pendingDraft = null
    const dateKey = event?.currentTarget?.dataset?.date || toDateKey(this.selectedDate)
    const start = event?.currentTarget?.dataset?.start || "10:00"
    this.selectedDate = parseDateKey(dateKey)
    if (this.view === "day") this.cursor = new Date(this.selectedDate)
    this.loadCreateFrame({
      date: dateKey,
      start,
      teacher_id: this.resolvedTeacherId(),
      student_id: this.studentIdValue || ""
    })
  }

  closeCreate() {
    this.closePickers()
    this.editingId = null
    this.pendingDraft = null
    if (!this.hasDrawerTarget) return
    this.loadCreateFrame({ dismiss: 1 })
  }

  createDialogUrl(params = {}) {
    const dismissing = params.dismiss
    const base = dismissing ? (this.dismissUrlValue || this.createUrlValue) : this.createUrlValue
    const url = new URL(base || "/calendar/new", window.location.origin)
    if (dismissing) return `${url.pathname}${url.search}`

    let teacherId = params.teacher_id
    if (teacherId == null || teacherId === "") teacherId = this.resolvedTeacherId()
    const studentId = params.student_id != null ? params.student_id : this.studentIdValue
    const payload = {
      date: params.date || toDateKey(this.selectedDate || this.today),
      start: params.start || "10:00"
    }
    if (params.end) payload.end = params.end
    if (teacherId) payload.teacher_id = teacherId
    if (studentId) payload.student_id = studentId
    if (params.lesson_id) payload.lesson_id = params.lesson_id
    Object.entries(payload).forEach(([key, value]) => {
      if (value == null || value === "") url.searchParams.delete(key)
      else url.searchParams.set(key, value)
    })
    if (!dismissing) url.searchParams.set("_", String(Date.now()))
    return `${url.pathname}${url.search}`
  }

  lessonShowUrl(id) {
    const base = String(this.lessonsUrlValue || "/lessons").replace(/\/$/, "")
    return `${base}/${encodeURIComponent(id)}`
  }

  loadCreateFrame(params = {}) {
    const url = this.createDialogUrl(params)
    const frame = document.getElementById("create_lesson")
    if (frame) {
      frame.src = url
      return
    }
    Turbo.visit(url, { frame: "create_lesson" })
  }

  openCreateFromQuery() {
    const params = new URLSearchParams(window.location.search)
    if (params.get("create") !== "1") return
    this.loadCreateFrame({
      date: params.get("date") || undefined,
      start: params.get("start") || undefined,
      teacher_id: params.get("teacherId") || params.get("teacher_id") || "",
      student_id: params.get("studentId") || params.get("student_id") || ""
    })
  }

  drawerTargetConnected() {
    window.requestAnimationFrame(() => this.hydrateDrawer())
  }

  async hydrateDrawer() {
    if (!this.hasDrawerTarget) return
    this.syncTimezoneLabel()
    if (await this.hydratePendingDraft()) return
    this.editingId = null
    const rawStudentId = this.drawerTarget.dataset.studentId || this.studentIdValue || ""
    const studentId = bookableStudent(this.studentRecord(rawStudentId)) ? rawStudentId : ""
    const teacherId = this.resolvedTeacherId()
    if (this.hasDraftTeacherTarget) this.draftTeacherTarget.value = teacherId
    this.studentIds = studentId ? [studentId] : []
    this.lessonType = "individual"
    this.customWeekdays = []
    this.originalLesson = null
    this.teacherChoice = null
    if (studentId && teacherId && String(this.studentRecord(studentId)?.teacherId || "") === String(teacherId)) {
      this.teacherChoice = "auto"
    }
    await this.rebuildSubjects(this.teacherRecord(teacherId))
    this.syncTeacherUi()
    this.autoSelectSingleSubject()
    await this.rebuildLessonTypeSelect()
    this.autoSelectSingleLessonType()
    this.autoSelectSingleStudent()
    this.refreshLessonPrice()
    this.setDrawerMode("create")
  }

  async hydratePendingDraft() {
    const pending = this.pendingDraft || pendingCreateDraft
    this.pendingDraft = null
    pendingCreateDraft = null
    if (pending?.lesson) {
      this.editingId = pending.editingId || null
      await this.fillDraft(pending.lesson)
      this.setDrawerMode(pending.mode || (this.editingId ? "edit" : "create"))
      return true
    }

    const editId = this.editIdValue
    if (!editId) return false
    const lesson = this.lessons.find((item) => String(item.id) === String(editId))
    if (!lesson) return false
    this.editingId = editId
    await this.fillDraft(lesson)
    this.setDrawerMode("edit")
    return true
  }

  resolvedTeacherId() {
    if (this.lockTeacherValue) {
      return this.currentTeacherIdValue || this.soloTeacherId() || ""
    }
    if (this.teacherIdValue) return String(this.teacherIdValue)
    const draft = this.draftTeacherId()
    if (draft) return String(draft)
    return this.soloTeacherId()
  }

  soloTeacherId() {
    const teachers = (this.teachersValue || []).filter((teacher) => teacher.status !== "archived")
    return teachers.length === 1 ? String(teachers[0].id) : ""
  }

  autoSelectSingleSubject() {
    if (!this.hasDraftSubjectTarget || this.draftSubjectTarget.value) return
    const options = Array.from(this.draftSubjectTarget.options).map((option) => option.value).filter(Boolean)
    if (options.length !== 1) return
    this.draftSubjectTarget.value = options[0]
  }

  autoSelectSingleLessonType() {
    if (!this.hasDraftLessonTypeTarget || this.draftLessonTypeTarget.value) return
    const options = Array.from(this.draftLessonTypeTarget.options).map((option) => option.value).filter(Boolean)
    if (options.length !== 1) return
    this.draftLessonTypeTarget.value = options[0]
    this.onLessonTypeChange()
  }

  autoSelectSingleStudent() {
    if (this.studentIds.length) return
    const students = this.assignedStudents()
    if (students.length !== 1) return
    this.setStudentIds([String(students[0].id)])
  }

  teacherRecord(id) {
    return (this.teachersValue || []).find((item) => String(item.id) === String(id))
  }

  studentRecord(id) {
    return (this.studentsValue || []).find((item) => String(item.id) === String(id))
  }

  studentLabel(id) {
    return studentName(this.studentRecord(id))
  }

  teacherDuration(teacher) {
    return Number(teacher?.defaultLessonDurationMinutes) || 60
  }

  effectiveTimezone() {
    const teacher = this.teacherRecord(this.draftTeacherId())
    const fromTeacher = teacher?.timezone?.toString().trim()
    if (fromTeacher) return fromTeacher.replaceAll(" ", "_")
    const fromPage = this.timezoneValue?.toString().trim()
    if (fromPage) return fromPage.replaceAll(" ", "_")
    return DEFAULT_TIMEZONE
  }

  syncTimezoneLabel() {
    if (!this.hasTimezoneLabelTarget) return
    const zone = this.effectiveTimezone().replaceAll("_", " ")
    this.timezoneLabelTarget.textContent = `${this.t("calendar", "workspace_timezone")}: ${zone}`
  }

  async onSubjectChange() {
    this.selectedLessonTypeId = ""
    this.setDraftMoney(null)
    const teacher = this.teacherRecord(this.draftTeacherId())
    if (this.hasDraftStartTarget && this.hasDraftEndTarget) {
      this.draftEndTarget.value = minutesToTime(timeToMinutes(this.draftStartTarget.value) + this.teacherDuration(teacher))
    }
    await this.rebuildLessonTypeSelect("")
    this.autoSelectSingleLessonType()
    this.syncDrawerFields()
  }

  onLessonTypeChange() {
    const id = this.hasDraftLessonTypeTarget ? this.draftLessonTypeTarget.value : ""
    this.selectedLessonTypeId = id
    const selected = this.currentLessonType()
    if (selected) {
      this.applyLessonTypeMode(selected.mode)
      this.applyLessonTypeDefaults(selected)
    } else {
      this.setDraftMoney(null)
    }
    this.syncDrawerFields()
  }

  applyLessonTypeMode(mode) {
    this.lessonType = mode === "group" ? "group" : "individual"
    if (this.hasDraftTypeTarget) this.draftTypeTarget.value = this.lessonType
    if (this.lessonType === "individual") this.studentIds = this.studentIds.slice(0, 1)
    this.syncLessonTypeUi()
  }

  resolveLessonPrice(type) {
    if (!type) return { cents: null, currency: "UAH" }
    const shared = this.sharedStudentLessonPrice(type)
    if (shared != null) return { cents: shared.cents, currency: shared.currency }
    return lessonMoney(type)
  }

  sharedStudentLessonPrice(type) {
    if (!this.studentIds.length) return null
    const rows = this.studentIds.map((id) => this.studentLessonPriceRow(this.studentRecord(id), type))
    if (rows.some((row) => !row || row.priceCents == null || row.priceCents === "")) return null
    const prices = rows.map((row) => Number(row.priceCents))
    if (prices.some((cents) => !Number.isFinite(cents))) return null
    if (new Set(prices).size !== 1) return null
    return { cents: prices[0], currency: rows[0].currency || "UAH" }
  }

  studentLessonPriceRow(student, type) {
    const rows = Array.isArray(student?.lessonPricing) ? student.lessonPricing : []
    if (rows.length === 0) return null
    const typeId = String(type.id)
    const byId = rows.find((row) => String(row.lessonTypeId) === typeId)
    if (byId) return byId
    const subjectName = normalizeLessonLabel(this.selectedSubjectName())
    const typeName = normalizeLessonLabel(type.name)
    if (!subjectName || !typeName) return null
    return rows.find((row) =>
      normalizeLessonLabel(row.subjectName) === subjectName &&
      normalizeLessonLabel(row.lessonTypeName) === typeName
    ) || null
  }

  applyLessonTypeDefaults(type) {
    const duration = Number(type?.defaultDurationMinutes || type?.default_duration_minutes) || 60
    if (this.hasDraftStartTarget && this.hasDraftEndTarget) {
      this.draftEndTarget.value = minutesToTime(timeToMinutes(this.draftStartTarget.value) + duration)
    }
    const { cents, currency } = this.resolveLessonPrice(type)
    this.setDraftMoney(cents, currency)
  }

  refreshLessonPrice() {
    const type = this.currentLessonType()
    if (!type) return
    const { cents, currency } = this.resolveLessonPrice(type)
    this.setDraftMoney(cents, currency)
  }

  setDraftMoney(cents, currency) {
    if (this.hasDraftPriceTarget) this.draftPriceTarget.value = cents == null || cents === "" ? "" : String(cents)
    if (this.hasDraftCurrencyTarget && currency) this.draftCurrencyTarget.value = currency
    this.syncPriceDisplay()
  }

  draftPriceCents() {
    if (!this.hasDraftPriceTarget || this.draftPriceTarget.value === "") return null
    const cents = Number(this.draftPriceTarget.value)
    return Number.isFinite(cents) ? cents : null
  }

  syncPriceDisplay() {
    if (!this.hasPriceValueTarget) return
    const currency = this.hasDraftCurrencyTarget ? this.draftCurrencyTarget.value : "UAH"
    const group = this.lessonType === "group" || this.studentIds.length > 1

    if (group && this.studentIds.length > 0) {
      const type = this.currentLessonType()
      let hasAny = false
      this.priceValueTarget.replaceChildren()
      this.priceValueTarget.classList.add("is-list")
      this.studentIds.forEach((id) => {
        const name = this.studentLabel(id) || this.t("common", "student")
        const row = type ? this.studentLessonPriceRow(this.studentRecord(id), type) : null
        const cents = row && row.priceCents != null && row.priceCents !== "" ? Number(row.priceCents) : null
        if (cents != null && Number.isFinite(cents)) hasAny = true
        const price = cents == null || !Number.isFinite(cents)
          ? "—"
          : (cents === 0 ? this.t("calendar", "free") : formatMoney(cents, row.currency || currency || "UAH"))
        const line = document.createElement("div")
        line.className = "calendar-page__price-row"
        const nameEl = document.createElement("span")
        nameEl.className = "calendar-page__price-name"
        nameEl.textContent = name
        const priceEl = document.createElement("span")
        priceEl.className = "calendar-page__price-amount"
        priceEl.textContent = price
        line.append(nameEl, priceEl)
        this.priceValueTarget.appendChild(line)
      })
      this.priceValueTarget.classList.toggle("is-empty", !hasAny)
      return
    }

    this.priceValueTarget.classList.remove("is-list")
    const cents = this.draftPriceCents()
    if (cents == null) {
      this.priceValueTarget.textContent = "—"
      this.priceValueTarget.classList.add("is-empty")
      return
    }
    this.priceValueTarget.classList.remove("is-empty")
    this.priceValueTarget.textContent = cents === 0
      ? this.t("calendar", "free")
      : formatMoney(cents, currency || "UAH")
  }

  currentLessonType() {
    const fromList = this.currentLessonTypes.find((item) => String(item.id) === String(this.selectedLessonTypeId))
    if (fromList) return fromList
    if (!this.hasDraftLessonTypeTarget) return null
    const option = this.draftLessonTypeTarget.selectedOptions[0]
    if (!option?.value) return null
    const cents = option.dataset.priceCents
    return {
      id: option.value,
      name: option.textContent.trim(),
      priceCents: cents === "" || cents == null ? null : Number(cents),
      currency: option.dataset.currency || "UAH"
    }
  }

  lessonTypeOptionLabel(item) {
    const duration = Number(item.defaultDurationMinutes || item.default_duration_minutes) || 60
    const base = `${item.name} · ${duration} ${this.t("calendar", "min")}`
    if (!this.showPriceValue) return base
    const { cents, currency } = lessonMoney(item)
    if (cents == null) return base
    const price = cents === 0 ? this.t("calendar", "free") : formatMoney(cents, currency)
    return `${base} · ${price}`
  }

  selectedSubjectName() {
    if (!this.hasDraftSubjectTarget) return ""
    const option = this.draftSubjectTarget.selectedOptions[0]
    return option && option.value ? option.textContent.trim() : ""
  }

  populateLessonTypeFilter() {
    if (!this.hasFilterLessonTypeTarget) return
    const current = this.filterLessonTypeTarget.value
    const names = [...new Set(this.lessons.map((lesson) => lessonTypeNameForLesson(lesson)).filter(Boolean))].sort((a, b) => a.localeCompare(b))
    this.filterLessonTypeTarget.innerHTML = `<option value="">${escapeHtml(this.t("calendar", "all_types"))}</option>` +
      names.map((name) => `<option value="${escapeHtml(name)}">${escapeHtml(name)}</option>`).join("")
    this.filterLessonTypeTarget.value = names.includes(current) ? current : ""
  }

  async rebuildLessonTypeSelect(preferredId, fallback = null, applyDefaults = true) {
    if (!this.hasDraftLessonTypeTarget) return
    const teacher = this.teacherRecord(this.draftTeacherId())
    const subjectId = this.hasDraftSubjectTarget ? this.draftSubjectTarget.value : ""
    const types = teacher && subjectId ? [...await this.typesForSubject(subjectId)] : []
    if (preferredId && fallback && !types.some((item) => String(item.id) === String(preferredId))) {
      types.push({
        id: fallback.lessonTypeId || preferredId,
        name: fallback.lessonTypeName || this.t("calendar", "custom"),
        mode: fallback.type,
        defaultDurationMinutes: Math.max(0, timeToMinutes(fallback.endTime) - timeToMinutes(fallback.startTime)) || 60,
        priceCents: fallback.priceCents ?? fallback.price_cents,
        currency: fallback.currency
      })
    }
    this.currentLessonTypes = types
    if (this.hasLessonTypeHintTarget) this.lessonTypeHintTarget.hidden = Boolean(teacher && subjectId)
    if (this.hasLessonTypeEmptyTarget) {
      this.lessonTypeEmptyTarget.hidden = !teacher || !subjectId || types.length > 0
      this.lessonTypeEmptyTarget.textContent = String(this.t("calendar", "lesson_type_empty_subject")).replace("%{subject}", this.selectedSubjectName())
    }
    this.draftLessonTypeTarget.hidden = types.length === 0
    if (this.hasLessonTypeHelpTarget) {
      this.lessonTypeHelpTarget.hidden = types.length === 0
      this.lessonTypeHelpTarget.textContent = this.t("calendar", "lesson_type_help")
    }
    this.draftLessonTypeTarget.innerHTML = `<option value="">${escapeHtml(this.t("calendar", "select_lesson_type"))}</option>` +
      types.map((item) => {
        const cents = item.priceCents ?? item.price_cents
        const currency = item.currency || "UAH"
        const centsAttr = cents == null || cents === "" ? "" : String(cents)
        return `<option value="${escapeHtml(item.id)}" data-price-cents="${escapeHtml(centsAttr)}" data-currency="${escapeHtml(currency)}">${escapeHtml(this.lessonTypeOptionLabel(item))}</option>`
      }).join("")
    const nextId = preferredId && types.some((item) => String(item.id) === String(preferredId)) ? String(preferredId) : ""
    this.draftLessonTypeTarget.value = nextId
    this.selectedLessonTypeId = nextId
    const selected = types.find((item) => String(item.id) === nextId)
    if (selected) {
      this.applyLessonTypeMode(selected.mode)
      if (applyDefaults) this.applyLessonTypeDefaults(selected)
    }
    return selected
  }

  syncTeacherUi() {
    const teacher = this.teacherRecord(this.draftTeacherId())
    this.syncTimezoneLabel()
    const locked = this.lockTeacherValue
    if (this.hasTeacherLockedTarget) this.teacherLockedTarget.hidden = true
    if (this.hasTeacherFieldTarget) this.teacherFieldTarget.hidden = locked
    if (this.hasTeacherLockedNameTarget) this.teacherLockedNameTarget.textContent = teacherName(teacher) || this.t("calendar", "you")
    if (this.hasTeacherLabelTarget) {
      this.teacherLabelTarget.textContent = teacher ? teacherName(teacher) : this.t("calendar", "select_teacher")
      this.teacherLabelTarget.classList.toggle("is-placeholder", !teacher)
    }
    if (this.hasTeacherClearTarget) this.teacherClearTarget.hidden = !teacher
    if (this.hasManageLessonsLinkTarget) {
      const href = this.lessonSetupHref(teacher)
      this.manageLessonsLinkTarget.hidden = !href
      if (href) this.manageLessonsLinkTarget.href = href
    }
  }

  lessonSetupHref(teacher) {
    if (!teacher?.id) return ""
    return this.lessonSetupUrlValue || ""
  }

  syncLessonTypeUi() {
    const group = this.lessonType === "group"
    const hasTeacher = Boolean(this.draftTeacherId())
    if (this.hasStudentWrapTarget) this.studentWrapTarget.hidden = group
    if (this.hasGroupWrapTarget) this.groupWrapTarget.hidden = !group
    if (this.hasStudentNeedTeacherTarget) this.studentNeedTeacherTarget.hidden = hasTeacher
    if (this.hasStudentPickerTarget) this.studentPickerTarget.hidden = !hasTeacher || group
    if (this.hasGroupNeedTeacherTarget) this.groupNeedTeacherTarget.hidden = hasTeacher
    if (this.hasGroupPickerTarget) this.groupPickerTarget.hidden = !hasTeacher
    if (this.hasStudentLabelTarget) {
      const name = this.studentLabel(this.studentIds[0])
      this.studentLabelTarget.textContent = name || this.t("calendar", "select_student")
      this.studentLabelTarget.classList.toggle("is-placeholder", !name)
    }
    this.renderGroupChips()
    this.syncAssignPermanent()
    this.syncTeacherHints()
  }

  syncTeacherHints() {
    const student = this.studentIds.length === 1 ? this.studentRecord(this.studentIds[0]) : null
    const assignedId = student?.teacherId
    const draftId = this.draftTeacherId()
    if (this.hasTeacherAutoHintTarget) this.teacherAutoHintTarget.hidden = !(this.teacherChoice === "auto" && assignedId)
    if (this.hasTeacherUnassignedHintTarget) this.teacherUnassignedHintTarget.hidden = !(student && !assignedId && !draftId)
    const mismatch = Boolean(student && assignedId && draftId && String(assignedId) !== String(draftId))
    if (this.hasTeacherMismatchTarget) this.teacherMismatchTarget.hidden = !mismatch
    if (mismatch && this.hasTeacherMismatchTextTarget) {
      const assigned = this.teacherRecord(assignedId)
      this.teacherMismatchTextTarget.textContent = this.t("calendar", "teacher_mismatch").replace("%{name}", teacherName(assigned))
    }
  }

  syncAssignPermanent() {
    const student = this.studentIds.length === 1 ? this.studentRecord(this.studentIds[0]) : null
    const show = this.lessonType === "group" && Boolean(student && !student.teacherId && this.draftTeacherId()) && !this.lockTeacherValue
    if (this.hasAssignPermanentWrapTarget) this.assignPermanentWrapTarget.hidden = !show
  }

  keepSelectedTeacher() {
    this.teacherChoice = "selected"
    this.syncTeacherHints()
  }

  useAssignedTeacher() {
    const student = this.studentIds.length === 1 ? this.studentRecord(this.studentIds[0]) : null
    if (!student?.teacherId) return
    this.selectTeacher(student.teacherId, "auto")
    this.setStudentIds([student.id])
  }

  removeParticipant(event) {
    const button = event.target.closest("button[data-id]")
    if (!button || !this.hasGroupChipsTarget || !this.groupChipsTarget.contains(button)) return
    this.setStudentIds(this.studentIds.filter((item) => item !== button.dataset.id))
  }

  renderGroupChips() {
    if (!this.hasGroupChipsTarget) return
    this.groupChipsTarget.innerHTML = this.studentIds.map((id) => {
      const name = escapeHtml(this.studentLabel(id) || id)
      return `<span class="calendar-page__chip">${name}<button type="button" data-id="${escapeHtml(id)}" aria-label="${escapeHtml(this.t("calendar", "remove_participant"))}">×</button></span>`
    }).join("")
    if (this.hasGroupCountTarget) this.groupCountTarget.textContent = this.studentIds.length ? ` · ${this.studentIds.length}` : ""
  }

  async rebuildSubjects(teacher, preferredId = "", preferredName = "") {
    if (!this.hasDraftSubjectTarget) return
    const subjects = teacher ? [...await this.fetchSubjects(teacher.id)] : []
    if (preferredId && !subjects.some((item) => String(item.id) === String(preferredId))) {
      subjects.push({ id: preferredId, name: preferredName || String(preferredId) })
    }
    const current = this.draftSubjectTarget.value
    this.draftSubjectTarget.innerHTML = `<option value="">${escapeHtml(this.t("calendar", "select_lesson"))}</option>` +
      subjects.map((subject) => `<option value="${escapeHtml(subject.id)}">${escapeHtml(subject.name)}</option>`).join("")
    const nextId = preferredId && subjects.some((item) => String(item.id) === String(preferredId))
      ? String(preferredId)
      : (subjects.some((item) => String(item.id) === String(current)) ? current : "")
    this.draftSubjectTarget.value = nextId
    this.draftSubjectTarget.hidden = subjects.length === 0
    if (this.hasSubjectHintTarget) {
      this.subjectHintTarget.hidden = Boolean(teacher)
      this.subjectHintTarget.textContent = this.t("calendar", "select_teacher_first")
    }
    if (this.hasSubjectEmptyTarget) this.subjectEmptyTarget.hidden = !teacher || subjects.length > 0
  }

  onStartChange() {
    const teacher = this.teacherRecord(this.draftTeacherId())
    const selected = this.currentLessonType()
    const duration = Number(selected?.defaultDurationMinutes) || this.teacherDuration(teacher)
    if (this.hasDraftStartTarget && this.hasDraftEndTarget) {
      this.draftEndTarget.value = minutesToTime(timeToMinutes(this.draftStartTarget.value) + duration)
    }
    this.syncDrawerFields()
  }

  setFormat(event) {
    const location = event.currentTarget.dataset.location === "in_person" ? "in_person" : "online"
    if (this.hasDraftLocationTarget) this.draftLocationTarget.value = location
    this.syncFormatUi()
    const teacher = this.teacherRecord(this.draftTeacherId())
    if (location === "online" && this.hasDraftMeetingTarget && !this.draftMeetingTarget.value && teacher?.defaultMeetingLink) {
      this.draftMeetingTarget.value = teacher.defaultMeetingLink
    }
    this.syncDrawerFields()
  }

  syncFormatUi() {
    const location = this.hasDraftLocationTarget ? this.draftLocationTarget.value : "online"
    if (this.hasFormatBtnTarget) {
      this.formatBtnTargets.forEach((button) => {
        button.setAttribute("aria-checked", button.dataset.location === location ? "true" : "false")
      })
    }
    if (this.hasOnlineFieldTarget) this.onlineFieldTarget.hidden = location !== "online"
    if (this.hasPlaceFieldTarget) this.placeFieldTarget.hidden = location === "online"
  }

  toggleWeekday(event) {
    const day = event.currentTarget.dataset.day
    this.customWeekdays = this.customWeekdays.includes(day)
      ? this.customWeekdays.filter((item) => item !== day)
      : [...this.customWeekdays, day]
    this.syncWeekdayUi()
    this.syncDrawerFields()
  }

  syncWeekdayUi() {
    if (!this.hasWeekdayBtnTarget) return
    this.weekdayBtnTargets.forEach((button) => {
      button.setAttribute("aria-pressed", this.customWeekdays.includes(button.dataset.day) ? "true" : "false")
    })
  }

  onSkipConflict() {
    if (this.hasSkipConflictTarget && this.skipConflictTarget.checked && this.hasOverrideConflictTarget) {
      this.overrideConflictTarget.checked = false
    }
    this.syncDrawerFields()
  }

  onOverrideConflict() {
    if (this.hasOverrideConflictTarget && this.overrideConflictTarget.checked && this.hasSkipConflictTarget) {
      this.skipConflictTarget.checked = false
    }
    this.syncDrawerFields()
  }

  syncDrawerFields() {
    this.syncFormatUi()
    this.syncTeacherUi()
    this.syncLessonTypeUi()
    const editing = Boolean(this.editingId)
    const repeat = this.hasDraftRepeatTarget ? this.draftRepeatTarget.value : "none"
    if (this.hasRepeatFieldTarget) this.repeatFieldTarget.hidden = editing
    if (this.hasRepeatExtraTarget) this.repeatExtraTarget.hidden = editing || repeat === "none"
    if (this.hasCustomDaysTarget) this.customDaysTarget.hidden = repeat !== "custom"
    if (this.hasRepeatSummaryTarget && repeat !== "none") {
      const dates = generateOccurrenceDates(this.draftDateTarget?.value, repeat, this.draftRepeatEndTarget?.value, this.customWeekdays)
      const until = this.formatUntilDate(this.draftRepeatEndTarget?.value || "")
      const lessons = this.lessonCountWord(dates.length)
      if (repeat === "custom") {
        const dayLabels = this.customWeekdays.map((day) => {
          const button = this.hasWeekdayBtnTarget
            ? this.weekdayBtnTargets.find((item) => item.dataset.day === day)
            : null
          return button ? button.textContent.trim() : day.slice(0, 3)
        })
        const days = dayLabels.join(", ") || this.t("calendar", "repeat_custom_days_fallback")
        this.repeatSummaryTarget.textContent = this.t("calendar", "repeat_custom_summary")
          .replace("%{days}", days)
          .replace("%{count}", String(dates.length))
          .replace("%{lessons}", lessons)
          .replace("%{until}", until)
      } else {
        const key = repeat === "weekly" ? "repeat_weekly_summary" : "repeat_biweekly_summary"
        this.repeatSummaryTarget.textContent = this.t("calendar", key)
          .replace("%{count}", String(dates.length))
          .replace("%{lessons}", lessons)
          .replace("%{until}", until)
      }
    }
    this.syncAvailability()
    this.syncTimeRangeError()
    this.syncPastWarning()
    this.syncMeetingLinkError()
    this.syncLessonTypeChangeNotice()
    this.updateSummary()
    this.syncSubmit()
  }

  syncTimeRangeError() {
    if (!this.hasTimeErrorTarget) return
    const start = this.hasDraftStartTarget ? this.draftStartTarget.value : ""
    const end = this.hasDraftEndTarget ? this.draftEndTarget.value : ""
    const invalid = Boolean(start && end && timeToMinutes(end) <= timeToMinutes(start))
    this.timeErrorTarget.hidden = !invalid
    this.timeErrorTarget.textContent = invalid ? this.t("calendar", "end_before_start") : ""
    if (this.hasDraftEndTarget) this.draftEndTarget.setAttribute("aria-invalid", invalid ? "true" : "false")
  }

  syncPastWarning() {
    if (!this.hasPastWarningTarget) return
    const date = this.hasDraftDateTarget ? this.draftDateTarget.value : ""
    const end = this.hasDraftEndTarget ? this.draftEndTarget.value : ""
    const past = slotIsPast(date, end, this.effectiveTimezone())
    this.pastWarningTarget.hidden = !past
    this.pastWarningTarget.textContent = past ? this.t("calendar", "past_time") : ""
  }

  meetingLinkInvalid() {
    const location = this.hasDraftLocationTarget ? this.draftLocationTarget.value : "online"
    if (location !== "online") return false
    const value = this.hasDraftMeetingTarget ? this.draftMeetingTarget.value.trim() : ""
    if (!value) return false
    try {
      const url = new URL(value)
      return url.protocol !== "http:" && url.protocol !== "https:"
    } catch {
      return true
    }
  }

  syncMeetingLinkError() {
    if (!this.hasMeetingErrorTarget) return
    const invalid = this.meetingLinkInvalid()
    this.meetingErrorTarget.hidden = !invalid
    this.meetingErrorTarget.textContent = invalid ? this.t("calendar", "meeting_link_invalid") : ""
    if (this.hasDraftMeetingTarget) this.draftMeetingTarget.setAttribute("aria-invalid", invalid ? "true" : "false")
  }

  syncAvailability() {
    const teacherId = this.draftTeacherId()
    const teacher = this.teacherRecord(teacherId)
    const date = this.hasDraftDateTarget ? this.draftDateTarget.value : ""
    const start = this.hasDraftStartTarget ? this.draftStartTarget.value : ""
    const end = this.hasDraftEndTarget ? this.draftEndTarget.value : ""
    const absence = teacherId && date ? teacherAbsenceOnDate(teacherId, date, this.absencesValue) : null
    this._teacherAbsent = Boolean(absence)
    if (this.hasTeacherAbsenceTarget) {
      this.teacherAbsenceTarget.hidden = !absence
      if (absence) {
        const reason = absence.reasonLabel || absence.absenceType || ""
        const range = `${absence.startsOn || absence.starts_on} – ${absence.endsOn || absence.ends_on}`
        const detail = this.t("calendar", "teacher_absent_detail")
          .replace("%{reason}", reason)
          .replace("%{range}", range)
        this.teacherAbsenceTarget.textContent = detail || this.t("calendar", "teacher_absent")
      }
    }
    const scheduled = this.scheduleLessons()
    const ignoreId = this.drawerMode === "edit" ? this.editingId : null
    const availability = !absence && teacher && date && start && end
      ? checkTeacherAvailability(teacher, date, start, end, scheduled, ignoreId)
      : null
    if (this.hasAvailabilityTarget) {
      this.availabilityTarget.hidden = !availability
      this.availabilityTarget.classList.toggle("is-ok", availability?.kind === "available")
      if (availability?.kind === "available") this.availabilityTarget.textContent = this.t("calendar", "teacher_available")
      else if (availability?.kind === "outside_hours" && availability.hours) {
        this.availabilityTarget.textContent = this.t("calendar", "outside_hours").replace("%{range}", `${availability.hours.startTime}–${availability.hours.endTime}`)
      } else if (availability?.kind === "outside_hours") this.availabilityTarget.textContent = this.t("calendar", "outside_day")
      else if (availability?.kind === "booked") {
        this.availabilityTarget.textContent = this.t("calendar", "already_booked").replace("%{when}", `${availability.conflict.startTime}–${availability.conflict.endTime} · ${availability.conflict.title}`)
      }
    }
    const conflicts = date && start && end ? findStudentConflicts(this.studentIds, date, start, end, scheduled, ignoreId) : []
    if (this.hasStudentConflictsTarget) {
      this.studentConflictsTarget.hidden = conflicts.length === 0
      this.studentConflictsTarget.innerHTML = conflicts.length
        ? `<p class="calendar-page__notice-title">${escapeHtml(this.t("calendar", "student_conflicts"))}</p><ul>${conflicts.map((item) => `<li>${escapeHtml(this.studentLabel(item.studentId))}: ${escapeHtml(item.lesson.startTime)}–${escapeHtml(item.lesson.endTime)} · ${escapeHtml(item.lesson.title)}</li>`).join("")}</ul>`
        : ""
    }
    const hasConflict = availability?.kind === "booked" || conflicts.length > 0
    const repeat = this.hasDraftRepeatTarget ? this.draftRepeatTarget.value : "none"
    if (this.hasConflictOptionsTarget) this.conflictOptionsTarget.hidden = !hasConflict
    if (this.hasSkipConflictWrapTarget) this.skipConflictWrapTarget.hidden = !(hasConflict && repeat !== "none" && !this.editingId)
    if (this.hasOverrideWrapTarget) this.overrideWrapTarget.hidden = !(hasConflict && this.canOverrideValue)
    if (this.hasOverrideReasonWrapTarget) this.overrideReasonWrapTarget.hidden = !(hasConflict && this.canOverrideValue && this.hasOverrideConflictTarget && this.overrideConflictTarget.checked)
    if (this.hasRepeatConflictHintTarget && hasConflict && repeat !== "none") {
      const dates = generateOccurrenceDates(date, repeat, this.draftRepeatEndTarget?.value, this.customWeekdays)
      this.repeatConflictHintTarget.hidden = false
      this.repeatConflictHintTarget.textContent = this.t("calendar", "repeat_conflict_hint").replace("%{count}", String(dates.length))
    } else if (this.hasRepeatConflictHintTarget) {
      this.repeatConflictHintTarget.hidden = true
    }
    this._hasScheduleConflict = hasConflict
  }

  syncLessonTypeChangeNotice() {
    if (!this.hasLessonTypeChangedTarget) return
    const original = this.originalLesson
    const selectedId = String(this.selectedLessonTypeId || "")
    const originalId = String(original?.lessonTypeId || "")
    const idChanged = Boolean(this.editingId && original && selectedId && selectedId !== originalId)
    if (!idChanged) {
      this.lessonTypeChangedTarget.hidden = true
      return
    }
    const min = this.t("calendar", "min")
    const bookable = this.currentLessonType()
    const previousDuration = Math.max(0, timeToMinutes(original.endTime) - timeToMinutes(original.startTime))
    const previousPrice = this.showPriceValue && original.priceCents != null
      ? ` · ${original.priceCents === 0 ? this.t("calendar", "free") : formatMoney(original.priceCents, original.currency || "UAH")}`
      : ""
    const nextDuration = Number(bookable?.defaultDurationMinutes) || previousDuration
    const nextCents = this.draftPriceCents()
    const nextCurrency = this.hasDraftCurrencyTarget ? this.draftCurrencyTarget.value : original.currency
    const nextPrice = this.showPriceValue && nextCents != null
      ? ` · ${nextCents === 0 ? this.t("calendar", "free") : formatMoney(nextCents, nextCurrency || "UAH")}`
      : ""
    const previousLabel = `${original.lessonTypeName || this.t("calendar", "custom")} · ${previousDuration} ${min}${previousPrice}`
    const nextLabel = `${bookable?.name || this.t("calendar", "custom")} · ${nextDuration} ${min}${nextPrice}`
    if (previousLabel === nextLabel) {
      this.lessonTypeChangedTarget.hidden = true
      return
    }
    this.lessonTypeChangedTarget.hidden = false
    this.lessonTypeChangedTarget.innerHTML = `<p class="calendar-page__notice-title">${escapeHtml(this.t("calendar", "lesson_type_change"))}</p>
      <p>${escapeHtml(this.t("calendar", "lesson_type_previous").replace("%{label}", previousLabel))}</p>
      <p>${escapeHtml(this.t("calendar", "lesson_type_new").replace("%{label}", nextLabel))}</p>
      <p class="calendar-page__notice-hint">${escapeHtml(this.t("calendar", "lesson_type_change_hint"))}</p>`
  }

  requiredFieldsOk() {
    const teacherId = this.draftTeacherId()
    const date = this.hasDraftDateTarget ? this.draftDateTarget.value : ""
    const start = this.hasDraftStartTarget ? this.draftStartTarget.value : ""
    const end = this.hasDraftEndTarget ? this.draftEndTarget.value : ""
    const subject = this.hasDraftSubjectTarget ? this.draftSubjectTarget.value : ""
    if (!teacherId || !date || !start || !end || !subject) return false
    if (this._teacherAbsent) return false
    if (!this.selectedLessonTypeId) return false
    if (timeToMinutes(end) <= timeToMinutes(start)) return false
    if (this.meetingLinkInvalid()) return false
    if (this.lessonType === "group") {
      if (this.studentIds.length < 1) return false
    } else if (this.studentIds.length !== 1) return false
    const repeat = this.hasDraftRepeatTarget ? this.draftRepeatTarget.value : "none"
    if (repeat !== "none" && !this.editingId) {
      const until = this.hasDraftRepeatEndTarget ? this.draftRepeatEndTarget.value : ""
      if (!until) return false
    }
    if (this._hasScheduleConflict) {
      const skip = this.hasSkipConflictTarget && this.skipConflictTarget.checked
      const override = this.hasOverrideConflictTarget && this.overrideConflictTarget.checked
      if (override && this.hasOverrideReasonTarget && !this.overrideReasonTarget.value.trim()) return false
      if (!skip && !override) return false
    }
    return true
  }

  syncSubmit() {
    if (this.hasDrawerSubmitTarget) this.drawerSubmitTarget.disabled = !this.requiredFieldsOk()
  }

  updateSummary() {
    if (!this.hasSummaryTarget) return
    if (!this.requiredFieldsOk()) {
      this.summaryTarget.hidden = true
      return
    }
    const selectedTeacher = teacherName(this.teacherRecord(this.draftTeacherId()))
    const subject = this.selectedSubjectName()
    const when = `${this.formatLessonDayShort(this.draftDateTarget.value)} · ${formatTimeRange(this.draftStartTarget.value, this.draftEndTarget.value)}`
    const cents = this.draftPriceCents()
    const currency = this.hasDraftCurrencyTarget ? this.draftCurrencyTarget.value : "UAH"
    const price = this.showPriceValue && cents != null
      ? (cents === 0 ? this.t("calendar", "free") : formatMoney(cents, currency || "UAH"))
      : ""
    const selected = this.currentLessonType()
    const group = this.lessonType === "group" || this.studentIds.length > 1
    const headline = group
      ? `${this.t("calendar", "group_lesson")} · ${this.studentIds.length}`
      : this.t("calendar", "individual_lesson")
    const typeLine = selected ? `${selected.name} · ${selected.defaultDurationMinutes} ${this.t("calendar", "min")}` : ""
    const people = group ? selectedTeacher : `${this.studentLabel(this.studentIds[0])} · ${selectedTeacher}`
    this.summaryTarget.hidden = false
    this.summaryTarget.innerHTML = `<p>${escapeHtml(headline)}</p>${typeLine ? `<p>${escapeHtml(typeLine)}</p>` : ""}${subject ? `<p>${escapeHtml(subject)}</p>` : ""}<p>${escapeHtml(people)}</p><p>${escapeHtml(when)}</p>${price ? `<p class="calendar-page__summary-price">${escapeHtml(price)}</p>` : ""}`
  }

  buildTitle() {
    const subject = this.selectedSubjectName()
    const group = this.lessonType === "group" || this.studentIds.length > 1
    if (group) return subject ? `${subject} · ${this.t("calendar", "group_lesson")}` : this.t("calendar", "group_lesson")
    const name = this.studentLabel(this.studentIds[0])
    if (subject && name) return `${subject} · ${name}`
    return subject || name || this.t("calendar", "individual_lesson")
  }

  partyLabel() {
    if (this.lessonType === "group" || this.studentIds.length > 1) {
      return this.t("calendar", "group_count").replace("%{count}", String(this.studentIds.length))
    }
    return this.studentLabel(this.studentIds[0]) || this.t("common", "student")
  }

  async submitCreate() {
    if (!this.requiredFieldsOk() || this.saving) return
    this.saving = true
    if (this.hasDrawerSubmitTarget) this.drawerSubmitTarget.disabled = true
    this.showFormError("")
    try {
      const lesson = await this.persistLesson()
      this.applySavedLesson(lesson)
      if (!this.hostReloadsAfterSave()) this.closeCreate()
    } catch (error) {
      this.showFormError(error.message || this.t("calendar", "save_failed"))
    } finally {
      this.saving = false
      this.syncSubmit()
    }
  }

  lessonPayload() {
    const payload = {
      teacherId: this.draftTeacherId(),
      subjectId: this.hasDraftSubjectTarget ? this.draftSubjectTarget.value : "",
      lessonTypeId: this.selectedLessonTypeId,
      studentIds: this.studentIds,
      date: this.hasDraftDateTarget ? this.draftDateTarget.value : "",
      startTime: this.hasDraftStartTarget ? this.draftStartTarget.value : "",
      endTime: this.hasDraftEndTarget ? this.draftEndTarget.value : "",
      timezone: this.effectiveTimezone(),
      location: this.hasDraftLocationTarget ? this.draftLocationTarget.value : "online",
      meetingLink: this.hasDraftMeetingTarget ? this.draftMeetingTarget.value : "",
      locationText: this.hasDraftPlaceTarget ? this.draftPlaceTarget.value : "",
      notes: this.hasDraftNotesTarget ? this.draftNotesTarget.value : ""
    }
    if (this.hasDraftPriceTarget) payload.priceCents = this.draftPriceCents()
    if (this.hasDraftCurrencyTarget) payload.currency = this.draftCurrencyTarget.value
    if (!this.editingId) this.assignRepeatPayload(payload)
    this.assignOverridePayload(payload)
    return payload
  }

  assignRepeatPayload(payload) {
    const repeat = this.hasDraftRepeatTarget ? this.draftRepeatTarget.value : "none"
    if (!repeat || repeat === "none") return
    payload.repeat = repeat
    payload.repeatEnd = this.hasDraftRepeatEndTarget ? this.draftRepeatEndTarget.value : ""
    if (repeat === "custom") payload.weekdays = [...this.customWeekdays]
    if (this.hasSkipConflictTarget && this.skipConflictTarget.checked) payload.skipConflicts = true
  }

  assignOverridePayload(payload) {
    if (!this.hasOverrideConflictTarget || !this.overrideConflictTarget.checked) return
    payload.overrideConflict = true
    payload.overrideReason = this.hasOverrideReasonTarget ? this.overrideReasonTarget.value.trim() : ""
  }

  async persistLesson() {
    const editing = Boolean(this.editingId)
    const base = String(this.lessonsUrlValue || "/lessons").replace(/\/$/, "")
    const url = editing ? `${base}/${encodeURIComponent(this.editingId)}` : base
    const response = await fetch(url, {
      method: editing ? "PATCH" : "POST",
      credentials: "same-origin",
      headers: this.apiHeaders(true),
      body: JSON.stringify(this.lessonPayload())
    })
    const data = await response.json().catch(() => ({}))
    if (!response.ok) {
      const message = Array.isArray(data.errors) ? data.errors.filter(Boolean).join(" ") : (data.error || this.t("calendar", "save_failed"))
      throw new Error(message || this.t("calendar", "save_failed"))
    }
    return data
  }

  applySavedLesson(result) {
    const lessons = this.unpackLessons(result)
    if (!lessons.length) return
    if (this.inPopupValue) {
      window.dispatchEvent(new CustomEvent("calendar:lesson-saved", {
        detail: {
          lesson: lessons[0],
          lessons,
          skippedDates: result.skippedDates || [],
          editing: Boolean(this.editingId)
        }
      }))
      return
    }
    lessons.forEach((item) => this.replaceLesson(item))
    this.populateLessonTypeFilter()
    this.render()
    this.showToast(this.saveToast(lessons, result.skippedDates, this.editingId))
  }

  unpackLessons(result) {
    if (Array.isArray(result?.lessons) && result.lessons.length) return result.lessons
    return result?.id ? [result] : []
  }

  saveToast(lessons, skippedDates, editing) {
    if (editing) return this.t("calendar", "updated")
    const skipped = Array.isArray(skippedDates) ? skippedDates.length : 0
    if (skipped) {
      return this.t("calendar", "created_skipped")
        .replace("%{count}", String(lessons.length))
        .replace("%{skipped}", String(skipped))
    }
    if (lessons.length > 1) return this.t("calendar", "created_many").replace("%{count}", String(lessons.length))
    return this.t("calendar", "created")
  }

  hostReloadsAfterSave() {
    return this.inPopupValue && Boolean(document.querySelector("[data-controller~='lessons']"))
  }

  onLessonSaved(event) {
    const lessons = this.unpackLessons(event.detail || {})
    if (!lessons.length) return
    lessons.forEach((item) => this.replaceLesson(item))
    this.populateLessonTypeFilter()
    this.render()
    this.showToast(this.saveToast(lessons, event.detail?.skippedDates, event.detail?.editing))
  }

  replaceLesson(lesson) {
    if (!lesson?.id) return
    const index = this.lessons.findIndex((item) => String(item.id) === String(lesson.id))
    if (index >= 0) this.lessons.splice(index, 1, lesson)
    else this.lessons.push(lesson)
  }

  upsertLesson(lesson) {
    this.replaceLesson(lesson)
    this.populateLessonTypeFilter()
    this.render()
  }

  apiHeaders(jsonBody = false) {
    const headers = { Accept: "application/json" }
    if (jsonBody) headers["Content-Type"] = "application/json"
    const token = document.querySelector('meta[name="csrf-token"]')?.getAttribute("content")
    if (token) headers["X-CSRF-Token"] = token
    return headers
  }

  async fetchSubjects(teacherId) {
    if (!teacherId) return []
    const key = String(teacherId)
    if (this._subjectsCache.has(key)) return this._subjectsCache.get(key)
    const list = await this.fetchList(this.expandUrl(this.subjectsUrlValue, key))
    this._subjectsCache.set(key, list)
    return list
  }

  async typesForSubject(subjectId) {
    const teacher = this.teacherRecord(this.draftTeacherId())
    if (!teacher || !subjectId) return []
    const subjects = await this.fetchSubjects(teacher.id)
    const subject = subjects.find((item) => String(item.id) === String(subjectId))
    if (Array.isArray(subject?.lessonTypes)) return subject.lessonTypes
    return this.fetchLessonTypes(subjectId)
  }

  async fetchLessonTypes(subjectId) {
    if (!subjectId) return []
    const key = String(subjectId)
    if (this._typesCache.has(key)) return this._typesCache.get(key)
    const list = await this.fetchList(this.expandUrl(this.lessonTypesUrlValue, key))
    this._typesCache.set(key, list)
    return list
  }

  expandUrl(template, id) {
    return String(template || "").replace("__ID__", encodeURIComponent(id))
  }

  async fetchList(url) {
    if (!url) return []
    try {
      const response = await fetch(url, { credentials: "same-origin", headers: this.apiHeaders() })
      if (!response.ok) return []
      const data = await response.json().catch(() => [])
      return Array.isArray(data) ? data : []
    } catch {
      return []
    }
  }

  showFormError(message) {
    if (!this.hasFormErrorTarget) return
    this.formErrorTarget.hidden = !message
    this.formErrorTarget.textContent = message || ""
  }

  selectDay(event) {
    if (event.target.closest("[data-lesson-id], .calendar-page__more, .calendar-page__event")) return
    const key = event.currentTarget.dataset.date
    if (!key) return
    this.selectedDate = parseDateKey(key)
    const mobile = window.matchMedia("(max-width: 767px)").matches
    if (this.view === "month" && !mobile) this.openCreate()
    this.render()
  }

  showOverflow(event) {
    event.preventDefault()
    event.stopPropagation()
    event.stopImmediatePropagation()
    const key = event.currentTarget.dataset.date
    if (!key) return
    this.selectedDate = parseDateKey(key)
    this.overflowDate = key
    this.renderOverflow()
  }

  closeOverflow() {
    this.overflowDate = null
    if (this.hasOverflowTarget) this.overflowTarget.hidden = true
  }

  filteredLessons() {
    return this.lessons.filter((lesson) => {
      if (this.appliedFilters.teacher && lesson.teacher !== this.appliedFilters.teacher) return false
      if (this.appliedFilters.student && lesson.student !== this.appliedFilters.student) return false
      if (this.appliedFilters.type) {
        const mode = lesson.type === "group" ? "group" : "individual"
        if (mode !== this.appliedFilters.type) return false
      }
      if (this.appliedFilters.lessonTypeName && lessonTypeNameForLesson(lesson) !== this.appliedFilters.lessonTypeName) return false
      if (this.appliedFilters.status && lesson.status !== this.appliedFilters.status) return false
      if (this.appliedFilters.location && lesson.location !== this.appliedFilters.location) return false
      return true
    })
  }

  lessonsByDate(lessons) {
    const map = {}
    lessons.forEach((lesson) => {
      if (!map[lesson.date]) map[lesson.date] = []
      map[lesson.date].push(lesson)
    })
    Object.keys(map).forEach((key) => {
      map[key].sort((a, b) => String(a.startTime).localeCompare(String(b.startTime)))
    })
    return map
  }

  render() {
    const lessons = this.filteredLessons()
    const byDate = this.lessonsByDate(lessons)
    this.months = MONTH_KEYS.map((_, index) => this.monthName(index))
    this.monthsGenitive = MONTH_KEYS.map((_, index) => this.monthGenitiveName(index))
    this.weekdays = WEEKDAY_KEYS.map((_, index) => this.weekdayName(index))
    if (this.hasTitleTarget) this.titleTarget.textContent = periodTitle(this.cursor, this.view, this.months, this.monthsGenitive, this.weekdays)
    this.syncViewTabs()
    this.syncFilterCount()
    this.renderMonth(byDate)
    this.renderTimeGrid(this.hasWeekGridTarget ? this.weekGridTarget : null, getWeekDays(this.cursor), byDate)
    this.renderTimeGrid(this.hasDayGridTarget ? this.dayGridTarget : null, [this.cursor], byDate)
    this.renderAgenda(lessons)
    this.renderSelectedDay(byDate)
    this.syncViewVisibility()
    this.syncEmptyBanner(lessons)
    this.syncCreateLinks()
  }

  syncCreateLinks() {
    if (!this.hasCreateLinkTarget) return
    const href = this.createDialogUrl({ date: toDateKey(this.selectedDate) })
    this.createLinkTargets.forEach((link) => {
      link.href = href
    })
  }

  renderMonth(byDate) {
    if (!this.hasGridTarget) return
    const mobile = window.matchMedia("(max-width: 767px)").matches
    const days = getMonthGrid(this.cursor)
    this.gridTarget.innerHTML = days.map((day) => {
      const key = toDateKey(day)
      const list = byDate[key] || []
      const inMonth = isSameMonth(day, this.cursor)
      const isToday = isSameDay(day, this.today)
      const isSelected = isSameDay(day, this.selectedDate)
      const weekend = day.getDay() === 0 || day.getDay() === 6
      const classes = [
        "calendar-page__day-cell",
        inMonth ? "" : "calendar-page__day-cell--outside",
        weekend ? "calendar-page__day-cell--weekend" : "",
        isSelected ? "calendar-page__day-cell--selected" : ""
      ].filter(Boolean).join(" ")

      const numberClass = [
        "calendar-page__day-number",
        isToday ? "calendar-page__day-number--today" : "",
        !inMonth && !isToday ? "calendar-page__day-number--outside" : ""
      ].filter(Boolean).join(" ")

      let body = ""
      if (mobile) {
        body = `<span class="calendar-page__dots">${list.slice(0, 3).map((lesson) =>
          lessonDotHtml(lesson, this)
        ).join("")}</span>`
      } else {
        const visible = list.slice(0, 3)
        const overflow = Math.max(0, list.length - 3)
        body = `<div class="calendar-page__day-events">${visible.map((lesson) => eventHtml(lesson, list.length > 2 ? "compact" : "month", this)).join("")}${
          overflow > 0 ? `<button type="button" class="calendar-page__more" data-date="${key}" data-action="calendar#showOverflow">+${overflow} ${this.t("calendar", "more")}</button>` : ""
        }</div>`
      }

      return `<div class="${classes}" data-date="${key}" data-action="click->calendar#selectDay" role="button" tabindex="0" aria-label="${this.weekdays[(day.getDay() + 6) % 7]}, ${day.getDate()} ${this.monthsGenitive[day.getMonth()]} ${day.getFullYear()}">
        <span class="${numberClass}">${day.getDate()}</span>
        ${body}
      </div>`
    }).join("")
  }

  renderTimeGrid(container, days, byDate) {
    if (!container) return
    const nowTop = currentTimeTop(this.today)
    const showNow = days.some((day) => isSameDay(day, this.today))
    const columns = `64px repeat(${days.length}, minmax(0, 1fr))`

    const headers = days.map((day, index) => {
      const isToday = isSameDay(day, this.today)
      return `<div class="calendar-page__time-head">
        <p>${this.weekdays[index % 7]?.slice(0, 3) || ""}</p>
        <span class="${isToday ? "is-today" : ""}">${day.getDate()}</span>
      </div>`
    }).join("")

    const hourLabels = HOURS.map((hour) =>
      `<div class="calendar-page__time-hour"><span>${escapeHtml(formatTimeLabel(`${String(hour).padStart(2, "0")}:00`))}</span></div>`
    ).join("")

    const columnsHtml = days.map((day) => {
      const key = toDateKey(day)
      const list = byDate[key] || []
      const dayIsToday = isSameDay(day, this.today)
      const slots = HOURS.map((hour) => {
        const start = `${String(hour).padStart(2, "0")}:00`
        return `<a class="calendar-page__time-slot" style="top: ${(hour - DAY_START_HOUR) * HOUR_HEIGHT}px" href="${escapeHtml(this.createDialogUrl({ date: key, start }))}" data-turbo="true" data-turbo-frame="create_lesson" aria-label="${this.t("calendar", "create_lesson")}"></a>`
      }).join("")
      const now = showNow && dayIsToday && nowTop !== null
        ? `<div class="calendar-page__time-now" style="top: ${nowTop}px"><span></span><i></i></div>`
        : ""
      const events = list.map((lesson) => {
        const start = timeToMinutes(lesson.startTime)
        const end = timeToMinutes(lesson.endTime)
        const top = ((start - DAY_START_HOUR * 60) / 60) * HOUR_HEIGHT
        const height = Math.max(((end - start) / 60) * HOUR_HEIGHT, 28)
        return `<div class="calendar-page__time-event" style="top: ${top}px; height: ${height}px">${eventHtml(lesson, "block", this)}</div>`
      }).join("")

      return `<div class="calendar-page__time-day" style="height: ${HOURS.length * HOUR_HEIGHT}px">${slots}${now}${events}</div>`
    }).join("")

    container.innerHTML = `<div class="calendar-page__time-inner" style="grid-template-columns: ${columns}">
      <div class="calendar-page__time-corner"></div>
      ${headers}
      <div class="calendar-page__time-hours">${hourLabels}</div>
      ${columnsHtml}
    </div>`
  }

  renderAgenda(lessons) {
    if (!this.hasAgendaListTarget) return
    const monthKey = `${this.cursor.getFullYear()}-${this.cursor.getMonth()}`
    const monthLessons = lessons
      .filter((lesson) => {
        const date = parseDateKey(lesson.date)
        return `${date.getFullYear()}-${date.getMonth()}` === monthKey
      })
      .sort((a, b) => `${a.date}${a.startTime}`.localeCompare(`${b.date}${b.startTime}`))

    if (!monthLessons.length) {
      this.agendaListTarget.innerHTML = `<div class="calendar-page__agenda-empty"><p>${this.t("calendar", "no_lessons_scheduled")}</p><a class="calendar-page__primary-btn" href="${escapeHtml(this.createDialogUrl())}" data-turbo="true" data-turbo-frame="create_lesson">${this.t("calendar", "create_lesson")}</a></div>`
      return
    }

    const groups = {}
    monthLessons.forEach((lesson) => {
      if (!groups[lesson.date]) groups[lesson.date] = []
      groups[lesson.date].push(lesson)
    })

    this.agendaListTarget.innerHTML = Object.keys(groups).map((key) => {
      const date = parseDateKey(key)
      return `<section class="calendar-page__agenda-group">
        <h3>${isSameDay(date, this.today) ? `<span class="calendar-page__today-pill">${this.t("calendar", "today")}</span>` : ""}${formatAgendaDate(date, this.monthsGenitive, this.weekdays)}</h3>
        <div class="calendar-page__agenda-list">${groups[key].map((lesson) => eventHtml(lesson, "agenda", this)).join("")}</div>
      </section>`
    }).join("")
  }

  renderSelectedDay(byDate) {
    if (!this.hasSelectedTitleTarget || !this.hasSelectedListTarget) return
    const key = toDateKey(this.selectedDate)
    const list = byDate[key] || []
    this.selectedTitleTarget.textContent = formatAgendaDate(this.selectedDate, this.monthsGenitive, this.weekdays)
    this.selectedListTarget.innerHTML = list.length
      ? list.map((lesson) => eventHtml(lesson, "agenda", this)).join("")
      : `<p class="calendar-page__event-meta">${this.t("calendar", "no_lessons_day")}</p>`
  }

  renderOverflow() {
    if (!this.hasOverflowTarget || !this.overflowDate) return
    const date = parseDateKey(this.overflowDate)
    const list = this.lessonsByDate(this.filteredLessons())[this.overflowDate] || []
    this.overflowTitleTarget.textContent = formatAgendaDate(date, this.monthsGenitive, this.weekdays)
    this.overflowListTarget.innerHTML = list.map((lesson) =>
      `<a class="calendar-page__overflow-item" ${lessonEventAttrs(lesson, this)} data-action="click->calendar#closeOverflow">
        <p>${escapeHtml(lesson.title)}</p>
        <span>${escapeHtml(formatTimeRange(lesson.startTime, lesson.endTime))} · ${escapeHtml(lesson.student)}</span>
      </a>`
    ).join("")
    this.overflowTarget.hidden = false
  }

  statusLabel(status) {
    return this.i18nValue?.statuses?.[status] || status
  }

  typeLabel(type) {
    return this.i18nValue?.calendar?.[type] || type
  }

  async fillDraft(lesson) {
    this.originalLesson = this.editingId ? {
      lessonTypeId: lesson.lessonTypeId || "",
      lessonTypeName: lesson.lessonTypeName || "",
      startTime: lesson.startTime,
      endTime: lesson.endTime,
      priceCents: lesson.priceCents,
      currency: lesson.currency
    } : null
    this.lessonType = lesson.type === "group" ? "group" : "individual"
    this.customWeekdays = Array.isArray(lesson.customWeekdays) ? [...lesson.customWeekdays] : []
    this.studentIds = uniqueIds(lesson.studentIds || [lesson.studentId].filter(Boolean))
    this.teacherChoice = null
    if (this.hasDraftDateTarget) this.draftDateTarget.value = lesson.date || toDateKey(this.selectedDate)
    if (this.hasDraftStartTarget) this.draftStartTarget.value = lesson.startTime || "10:00"
    if (this.hasDraftEndTarget) this.draftEndTarget.value = lesson.endTime || "11:00"
    if (this.hasDraftTypeTarget) this.draftTypeTarget.value = this.lessonType
    if (this.hasDraftLocationTarget) this.draftLocationTarget.value = lesson.location || "online"
    if (this.hasDraftMeetingTarget) this.draftMeetingTarget.value = lesson.meetingLink || ""
    if (this.hasDraftPlaceTarget) this.draftPlaceTarget.value = lesson.locationText || ""
    if (this.hasDraftRepeatTarget) this.draftRepeatTarget.value = "none"
    if (this.hasDraftNotesTarget) this.draftNotesTarget.value = lesson.notes || ""
    if (this.hasAssignPermanentTarget) this.assignPermanentTarget.checked = false
    if (this.hasOverrideConflictTarget) this.overrideConflictTarget.checked = false
    if (this.hasSkipConflictTarget) this.skipConflictTarget.checked = false
    let teacherId = lesson.teacherId || ""
    if (this.lockTeacherValue && this.currentTeacherIdValue) teacherId = this.currentTeacherIdValue
    if (this.hasDraftTeacherTarget) this.draftTeacherTarget.value = teacherId
    await this.rebuildSubjects(this.teacherRecord(teacherId), lesson.subjectId, lesson.subject)
    await this.rebuildLessonTypeSelect(lesson.lessonTypeId, lesson, false)
    this.setDraftMoney(lesson.priceCents, lesson.currency)
    this.syncLessonTypeUi()
    this.syncWeekdayUi()
    this.syncDrawerFields()
  }

  setDrawerMode(mode) {
    this.drawerMode = mode === "edit" ? "edit" : "create"
    if (this.hasDrawerTitleTarget) {
      this.drawerTitleTarget.textContent = this.drawerMode === "edit" ? this.t("calendar", "edit_lesson") : this.t("calendar", "drawer_title")
    }
    if (this.hasDrawerSubmitTarget) {
      this.drawerSubmitTarget.textContent = this.drawerMode === "edit" ? this.t("calendar", "save_changes") : this.t("calendar", "create_lesson")
    }
    if (this.hasDraftLessonTypeTarget) this.draftLessonTypeTarget.disabled = this.drawerMode === "edit" && !this.showPriceValue
    this.syncDrawerFields()
  }

  parseLessonsList(value) {
    if (Array.isArray(value)) return [...value]
    if (typeof value === "string" && value.trim()) {
      try {
        const parsed = JSON.parse(value)
        if (Array.isArray(parsed)) return parsed
      } catch {
        return []
      }
    }
    return []
  }

  adoptParentLessons() {
    const parent = document.querySelector(".calendar-page[data-controller~='calendar']:not(.calendar-create-host)")
    if (!parent || parent === this.element) return
    const controller = this.application.getControllerForElementAndIdentifier(parent, "calendar")
    const parentLessons = controller?.lessons
    if (!Array.isArray(parentLessons) || !parentLessons.length) return
    this.lessons = [...parentLessons]
  }

  scheduleLessons() {
    if (this.inPopupValue) this.adoptParentLessons()
    return Array.isArray(this.lessons) ? this.lessons : []
  }

  showDrawer() {
    this.loadCreateFrame()
  }

  hideDrawer() {
    this.closeCreate()
  }

  showToast(message) {
    if (!this.hasToastTarget) return
    this.toastTarget.textContent = message
    this.toastTarget.hidden = false
    window.clearTimeout(this.toastTimer)
    this.toastTimer = window.setTimeout(() => {
      this.toastTarget.hidden = true
    }, 3200)
  }

  syncViewTabs() {
    if (this.hasViewTabTarget) {
      this.viewTabTargets.forEach((tab) => {
        tab.setAttribute("aria-selected", tab.dataset.view === this.view ? "true" : "false")
      })
    }
  }

  syncViewVisibility() {
    const map = {
      month: this.hasMonthViewTarget ? this.monthViewTarget : null,
      week: this.hasWeekViewTarget ? this.weekViewTarget : null,
      day: this.hasDayViewTarget ? this.dayViewTarget : null,
      agenda: this.hasAgendaViewTarget ? this.agendaViewTarget : null
    }
    Object.entries(map).forEach(([name, el]) => {
      if (!el) return
      el.classList.toggle(`calendar-page__${name}--hidden`, name !== this.view)
    })
    if (this.hasSelectedDayTarget) {
      const mobile = window.matchMedia("(max-width: 767px)").matches
      this.selectedDayTarget.hidden = this.view !== "month" || !mobile
    }
  }

  syncFiltersPanel() {
    if (this.hasFiltersTarget) {
      this.filtersTarget.classList.toggle("calendar-page__filters--hidden", !this.filtersOpen)
    }
    if (this.hasFiltersToggleTarget) {
      this.filtersToggleTarget.setAttribute("aria-expanded", this.filtersOpen ? "true" : "false")
    }
  }

  syncFilterCount() {
    if (!this.hasFilterCountTarget) return
    const count = Object.values(this.appliedFilters).filter(Boolean).length
    this.filterCountTarget.textContent = String(count)
    this.filterCountTarget.classList.toggle("calendar-page__filter-count--hidden", count === 0)
  }

  syncEmptyBanner(lessons) {
    if (!this.hasEmptyBannerTarget) return
    const show = lessons.length === 0 && this.view !== "agenda"
    this.emptyBannerTarget.classList.toggle("calendar-page__empty-banner--hidden", !show)
  }
}

function emptyFilters() {
  return { teacher: "", student: "", type: "", lessonTypeName: "", status: "", location: "" }
}

function capitalize(value) {
  return value.charAt(0).toUpperCase() + value.slice(1)
}

function toDateKey(date) {
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, "0")
  const day = String(date.getDate()).padStart(2, "0")
  return `${year}-${month}-${day}`
}

function parseDateKey(key) {
  const [year, month, day] = key.split("-").map(Number)
  return new Date(year, month - 1, day)
}

function startOfDay(date) {
  return new Date(date.getFullYear(), date.getMonth(), date.getDate())
}

function addDays(date, amount) {
  const next = new Date(date)
  next.setDate(next.getDate() + amount)
  return next
}

function addMonths(date, amount) {
  const next = new Date(date)
  next.setMonth(next.getMonth() + amount)
  return next
}

function mondayIndex(date) {
  return (date.getDay() + 6) % 7
}

function startOfWeek(date) {
  return addDays(startOfDay(date), -mondayIndex(date))
}

function startOfMonth(date) {
  return new Date(date.getFullYear(), date.getMonth(), 1)
}

function isSameDay(a, b) {
  return toDateKey(a) === toDateKey(b)
}

function isSameMonth(a, b) {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth()
}

function getMonthGrid(date) {
  const first = startOfMonth(date)
  const gridStart = startOfWeek(first)
  return Array.from({ length: 42 }, (_, index) => addDays(gridStart, index))
}

function getWeekDays(date) {
  const start = startOfWeek(date)
  return Array.from({ length: 7 }, (_, index) => addDays(start, index))
}

function shiftPeriod(date, view, direction) {
  if (view === "day") return addDays(date, direction)
  if (view === "week") return addDays(date, direction * 7)
  return addMonths(date, direction)
}

function periodTitle(date, view, months, monthsGenitive, weekdays) {
  if (view === "day") {
    return `${weekdays[mondayIndex(date)]}, ${date.getDate()} ${monthsGenitive[date.getMonth()]} ${date.getFullYear()}`
  }
  if (view === "week") {
    const start = startOfWeek(date)
    const end = addDays(start, 6)
    if (start.getMonth() === end.getMonth()) {
      return `${start.getDate()}–${end.getDate()} ${monthsGenitive[start.getMonth()]} ${start.getFullYear()}`
    }
    return `${start.getDate()} ${monthsGenitive[start.getMonth()]} – ${end.getDate()} ${monthsGenitive[end.getMonth()]} ${end.getFullYear()}`
  }
  return `${months[date.getMonth()]} ${date.getFullYear()}`
}

function formatAgendaDate(date, monthsGenitive, weekdays) {
  return `${weekdays[mondayIndex(date)]}, ${date.getDate()} ${monthsGenitive[date.getMonth()]}`
}

function formatTimeLabel(value) {
  const [h, m] = String(value || "00:00").split(":").map(Number)
  return `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`
}

function pluralKey(count) {
  const n = Math.abs(Number(count)) || 0
  const mod10 = n % 10
  const mod100 = n % 100
  if (mod10 === 1 && mod100 !== 11) return "one"
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return "few"
  return "many"
}

function formatTimeRange(start, end) {
  return `${formatTimeLabel(start)} – ${formatTimeLabel(end)}`
}

function timeToMinutes(value) {
  const [h, m] = String(value || "00:00").split(":").map(Number)
  return h * 60 + m
}

function slotIsPast(dateKey, time, timeZone) {
  if (!dateKey || !time) return false
  const now = zonedClock(timeZone)
  if (!now) return false
  if (dateKey < now.date) return true
  if (dateKey > now.date) return false
  return timeToMinutes(time) < timeToMinutes(now.time)
}

function zonedClock(timeZone) {
  try {
    const parts = new Intl.DateTimeFormat("en-US", {
      timeZone: timeZone || "Europe/Kyiv",
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23"
    }).formatToParts(new Date())
    const value = (type) => parts.find((part) => part.type === type)?.value || ""
    let hour = value("hour")
    if (hour === "24") hour = "00"
    const minute = value("minute")
    if (!value("year") || !hour || !minute) return null
    return {
      date: `${value("year")}-${value("month")}-${value("day")}`,
      time: `${hour.padStart(2, "0")}:${minute.padStart(2, "0")}`
    }
  } catch {
    return null
  }
}

function minutesToTime(total) {
  const safe = Math.max(0, Math.min(total, 24 * 60 - 1))
  const h = Math.floor(safe / 60)
  const m = safe % 60
  return `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`
}

function uniqueIds(ids) {
  return [...new Set((ids || []).filter(Boolean).map(String))]
}

function normalizeLessonLabel(value) {
  return String(value ?? "").trim().toLowerCase().replace(/\s+/g, " ")
}

function bookableStudent(student) {
  return BOOKABLE_STUDENT_STATUSES.includes(student?.status)
}

function lessonTypeNameForLesson(lesson) {
  return lesson?.lessonTypeName || ""
}

function addHour(value) {
  return minutesToTime(Math.min(timeToMinutes(value) + 60, DAY_END_HOUR * 60))
}

function currentTimeTop(now) {
  const minutes = now.getHours() * 60 + now.getMinutes()
  const start = DAY_START_HOUR * 60
  const end = DAY_END_HOUR * 60
  if (minutes < start || minutes > end) return null
  return ((minutes - start) / 60) * HOUR_HEIGHT
}

function lessonEventAttrs(lesson, controller) {
  return `href="${escapeHtml(controller.lessonShowUrl(lesson.id))}" data-turbo="true" data-turbo-frame="lesson_details" data-lesson-id="${escapeHtml(lesson.id)}"`
}

function lessonNeedsOutcomeMark(lesson) {
  if (lesson.status === "cancelled" || lesson.status === "completed" || lesson.status === "no_show") {
    return false
  }
  if (lesson.status && lesson.status !== "confirmed" && lesson.status !== "pending") {
    return false
  }
  if (lesson.endsAt) {
    const endMs = Date.parse(lesson.endsAt)
    if (!Number.isNaN(endMs)) return endMs <= Date.now()
  }
  if (!lesson.date || !lesson.endTime) return false
  const [hours, minutes] = String(lesson.endTime).split(":").map(Number)
  if (Number.isNaN(hours) || Number.isNaN(minutes)) return false
  const end = new Date(`${lesson.date}T00:00:00`)
  if (Number.isNaN(end.getTime())) return false
  end.setHours(hours, minutes, 0, 0)
  return end.getTime() <= Date.now()
}

function lessonEventPresentation(lesson) {
  if (lesson.status === "cancelled") {
    return { className: "calendar-page__event--cancelled", style: "" }
  }
  if (lesson.status === "completed" || lesson.status === "no_show") {
    return { className: "calendar-page__event--completed", style: "" }
  }
  if (lesson.status === "pending") {
    return { className: "calendar-page__event--trial", style: "" }
  }
  return { className: `calendar-page__event--${lesson.type || "individual"}`, style: "" }
}

function lessonDotHtml(lesson) {
  if (lesson.status === "cancelled") {
    return `<span class="calendar-page__dot calendar-page__dot--cancelled"></span>`
  }
  return `<span class="calendar-page__dot calendar-page__dot--${lesson.type || "individual"}"></span>`
}

function notMarkedBadgeHtml(controller, { compact = false } = {}) {
  const hint = escapeHtml(controller.t("calendar", "not_marked_hint") || "Lesson ended — mark attendance")
  const label = escapeHtml(controller.t("calendar", "not_marked") || "Not marked")
  if (compact) {
    return `<span class="calendar-page__event-not-marked-dot" title="${hint}" aria-hidden="true"></span>`
  }
  return `<span class="calendar-page__event-not-marked-dot calendar-page__event-not-marked-dot--solo" title="${hint}" aria-hidden="true"></span>
    <span class="calendar-page__event-not-marked" title="${hint}" aria-hidden="true">
      <span class="calendar-page__event-not-marked-dot"></span>
      ${label}
    </span>`
}

function eventHtml(lesson, density, controller) {
  const { className: tone, style } = lessonEventPresentation(lesson)
  const online = lesson.location === "online" ? controller.t("common", "online") : controller.t("common", "in_person")
  const action = lessonEventAttrs(lesson, controller)
  const notMarked = lessonNeedsOutcomeMark(lesson)
  const notMarkedTitle = notMarked
    ? ` title="${escapeHtml(controller.t("calendar", "not_marked_hint") || "Lesson ended — mark attendance")}"`
    : ""
  if (density === "compact") {
    return `<a class="calendar-page__event calendar-page__event--compact ${tone}" ${style} ${action}${notMarkedTitle}>
      <span class="calendar-page__event-time">${escapeHtml(formatTimeLabel(lesson.startTime))}</span>
      <span class="calendar-page__event-title">${escapeHtml(lesson.title)}</span>
      ${notMarked ? notMarkedBadgeHtml(controller, { compact: true }) : ""}
    </a>`
  }
  if (density === "agenda") {
    return `<a class="calendar-page__event calendar-page__event--agenda ${tone}" ${style} ${action}${notMarkedTitle}>
      <div class="calendar-page__event-time">${escapeHtml(formatTimeRange(lesson.startTime, lesson.endTime))}</div>
      <div>
        <div class="calendar-page__event-head">
          <div class="calendar-page__event-title">${escapeHtml(lesson.title)}</div>
          ${notMarked ? notMarkedBadgeHtml(controller) : ""}
        </div>
        <div class="calendar-page__event-meta">${escapeHtml(lesson.student)} · ${escapeHtml(lesson.teacher)}</div>
        <div class="calendar-page__event-meta">${escapeHtml(controller.statusLabel(lesson.status))} · ${escapeHtml(controller.typeLabel(lesson.type))} · ${escapeHtml(online)}</div>
      </div>
    </a>`
  }
  if (density === "block") {
    return `<a class="calendar-page__event calendar-page__event--block ${tone}" ${style} ${action}${notMarkedTitle}>
      <div class="calendar-page__event-head">
        <p class="calendar-page__event-time">${escapeHtml(formatTimeRange(lesson.startTime, lesson.endTime))}</p>
        ${notMarked ? notMarkedBadgeHtml(controller) : ""}
      </div>
      <p class="calendar-page__event-title">${escapeHtml(lesson.title)}</p>
      <p class="calendar-page__event-meta">${escapeHtml(lesson.student)}</p>
    </a>`
  }
  return `<a class="calendar-page__event ${tone}" ${style} ${action}${notMarkedTitle}>
    <span class="calendar-page__event-head">
      <span class="calendar-page__event-time">${escapeHtml(formatTimeLabel(lesson.startTime))}</span>
      ${notMarked ? notMarkedBadgeHtml(controller) : ""}
    </span>
    <span class="calendar-page__event-title">${escapeHtml(lesson.title)}</span>
    <span class="calendar-page__event-meta">${escapeHtml(lesson.student)}</span>
  </a>`
}

function escapeHtml(value) {
  return String(value ?? "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
}

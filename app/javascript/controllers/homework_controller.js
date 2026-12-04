import { Controller } from "@hotwired/stimulus"
import { closeModal, openModal } from "../lib/modal"

const STATUS_TONE = {
  reviewed: "olive",
  submitted: "amber",
  needs_revision: "amber",
  overdue: "rose",
  assigned: "neutral"
}

const STATUS_TAB = {
  submitted: "to_review",
  assigned: "active",
  needs_revision: "active",
  overdue: "overdue",
  reviewed: "reviewed"
}

export default class extends Controller {
  static targets = [
    "toast",
    "tab",
    "search",
    "student",
    "subject",
    "status",
    "catalogEmpty",
    "filterEmpty",
    "table",
    "list",
    "row",
    "stat",
    "statValue",
    "rowTemplate",
    "selectModal",
    "lessonSearch",
    "lessonList",
    "lessonEmpty",
    "lessonNone",
    "lessonOption",
    "formModal",
    "formTitle",
    "formDesc",
    "formSummary",
    "formName",
    "formTitleHint",
    "formStudent",
    "formStudentLabel",
    "formStudentsWrap",
    "formStudents",
    "formStudentsCount",
    "formSubject",
    "formDueDate",
    "formDueTime",
    "formDueHint",
    "formDueError",
    "formInstructions",
    "formSubmittedNote",
    "formNote",
    "formError",
    "formSubmit",
    "videoInput",
    "fileInput",
    "linkForm",
    "linkUrl",
    "linkTitle",
    "linkError",
    "dropzone",
    "materialsError",
    "attachmentList",
    "library",
    "libraryList",
    "detailsModal",
    "detailsTitle",
    "detailsDesc",
    "detailsInstructionsWrap",
    "detailsInstructions",
    "detailsMaterials",
    "detailsMaterialsEmpty",
    "detailsNoSubmission",
    "detailsWrittenWrap",
    "detailsSubmission",
    "detailsSubmissionList",
    "detailsSubmissionEmpty",
    "detailsGroupWrap",
    "detailsSubmissionSummary",
    "detailsStudentList",
    "detailsSingleWrap",
    "reviewModal",
    "reviewDesc",
    "reviewTitle",
    "reviewMeta",
    "reviewInstructions",
    "reviewOriginalWrap",
    "reviewOriginalList",
    "reviewSubmittedAt",
    "reviewLate",
    "reviewWrittenWrap",
    "reviewResponse",
    "reviewSubmissionList",
    "reviewSubmissionEmpty",
    "reviewGroupWrap",
    "reviewSubmissionSummary",
    "reviewStudentList",
    "reviewSingleWrap",
    "reviewFeedback",
    "reviewError",
    "reviewVideoInput",
    "reviewFileInput",
    "reviewLinkForm",
    "reviewLinkUrl",
    "reviewLinkTitle",
    "reviewLinkError",
    "reviewDropzone",
    "reviewMaterialsError",
    "reviewAttachmentList",
    "reviewLibrary",
    "reviewLibraryList"
  ]

  static values = {
    i18n: Object,
    tab: { type: String, default: "all" },
    locale: { type: String, default: "en" },
    library: { type: Object, default: {} },
    homeworksUrl: { type: String, default: "/homeworks" },
    materialsUrl: { type: String, default: "/materials" },
    modalsUrl: String
  }

  connect() {
    this.activeRow = null
    this.editing = false
    this.pickedLesson = null
    this.fromCompleteDialog = false
    this.modalsLoading = null
    this.titleTouched = false
    this.materialsKind = "form"
    this.formAttachments = []
    this.reviewAttachments = []
    this.openFromLessonHandler = async (event) => {
      const lesson = event.detail?.lesson
      if (!lesson) return
      await this.openHomeworkForLesson(lesson, {
        completeBeforeAssign: Boolean(event.detail?.completeBeforeAssign),
        fromCompleteDialog: Boolean(event.detail?.fromCompleteDialog)
      })
    }
    window.addEventListener("homework:open-from-lesson", this.openFromLessonHandler)
    if (this.hasTabTarget) this.filter()
  }

  disconnect() {
    window.removeEventListener("homework:open-from-lesson", this.openFromLessonHandler)
    this.closeAllModals()
    window.clearTimeout(this.toastTimer)
  }

  get strings() {
    return this.i18nValue?.homework || {}
  }

  selectTab(event) {
    this.tabValue = event.currentTarget.dataset.tab
    this.tabTargets.forEach((button) => {
      button.setAttribute("aria-selected", button.dataset.tab === this.tabValue ? "true" : "false")
    })
    this.filter()
  }

  filter() {
    const query = (this.hasSearchTarget ? this.searchTarget.value : "").trim().toLowerCase()
    const student = this.hasStudentTarget ? this.studentTarget.value : "all"
    const subject = this.hasSubjectTarget ? this.subjectTarget.value : "all"
    const status = this.hasStatusTarget ? this.statusTarget.value : "all"
    const rows = this.rowTargets.filter((row) => !row.closest("template"))
    const hasRows = rows.length > 0
    let visible = 0

    rows.forEach((row) => {
      const ids = (row.dataset.studentIds || "").split(",").filter(Boolean)
      const matchTab = this.tabValue === "all" || row.dataset.tab === this.tabValue
      const matchStatus = status === "all" || row.dataset.status === status
      const matchStudent = student === "all" || ids.includes(student)
      const matchSubject = subject === "all" || row.dataset.subject === subject
      const matchQuery = !query || (row.dataset.search || "").includes(query)
      const show = matchTab && matchStatus && matchStudent && matchSubject && matchQuery
      row.hidden = !show
      if (show) visible += 1
    })

    if (this.hasCatalogEmptyTarget) this.catalogEmptyTarget.hidden = hasRows
    if (this.hasTableTarget) this.tableTarget.hidden = !hasRows || visible === 0
    if (this.hasFilterEmptyTarget) this.filterEmptyTarget.hidden = !hasRows || visible > 0
  }

  clearFilters() {
    if (this.hasSearchTarget) this.searchTarget.value = ""
    if (this.hasStudentTarget) this.studentTarget.value = "all"
    if (this.hasSubjectTarget) this.subjectTarget.value = "all"
    if (this.hasStatusTarget) this.statusTarget.value = "all"
    this.filter()
  }

  async openAdd() {
    this.editing = false
    this.activeRow = null
    this.pickedLesson = null
    if (this.hasLessonSearchTarget) this.lessonSearchTarget.value = ""
    this.filterLessons()
    await this.openTarget("selectModal")
  }

  closeSelect() {
    this.closeTarget("selectModal")
  }

  filterLessons() {
    const options = this.hasLessonOptionTarget ? this.lessonOptionTargets : []
    if (!options.length) {
      if (this.hasLessonEmptyTarget) this.lessonEmptyTarget.hidden = false
      if (this.hasLessonListTarget) this.lessonListTarget.hidden = true
      if (this.hasLessonNoneTarget) this.lessonNoneTarget.hidden = true
      return
    }

    const query = (this.hasLessonSearchTarget ? this.lessonSearchTarget.value : "").trim().toLowerCase()
    let visible = 0
    options.forEach((option) => {
      const show = !query || (option.dataset.search || "").includes(query)
      option.hidden = !show
      if (show) visible += 1
    })
    if (this.hasLessonEmptyTarget) this.lessonEmptyTarget.hidden = true
    if (this.hasLessonListTarget) this.lessonListTarget.hidden = visible === 0
    if (this.hasLessonNoneTarget) this.lessonNoneTarget.hidden = visible !== 0
  }

  async pickLesson(event) {
    const lesson = this.parseJson(event.currentTarget.dataset.lesson)
    if (!lesson) return
    this.closeSelect()
    this.editing = false
    this.activeRow = null
    this.pickedLesson = lesson
    this.useFormMaterials()
    if (!(await this.ensureModalsLoaded())) return
    this.fillFormFromLesson(lesson)
    await this.openTarget("formModal")
  }

  async openEdit(event) {
    const row = event.currentTarget.closest("[data-homework-target='row']")
    if (!row) return
    this.editing = true
    this.activeRow = row
    this.pickedLesson = null
    this.useFormMaterials()
    if (!(await this.ensureModalsLoaded())) return
    this.fillFormFromRow(row)
    await this.openTarget("formModal")
  }

  closeForm() {
    this.closeTarget("formModal")
    this.editing = false
    this.activeRow = null
    this.pickedLesson = null
    this.completeBeforeAssign = false
    this.fromCompleteDialog = false
  }

  async saveForm() {
    const title = this.hasFormNameTarget ? this.formNameTarget.value.trim() : ""
    const instructions = this.hasFormInstructionsTarget ? this.formInstructionsTarget.value.trim() : ""
    const dueDate = this.hasFormDueDateTarget ? this.formDueDateTarget.value : ""
    this.clearFormFieldErrors()
    if (!dueDate) {
      this.setDueError(this.strings.due_required)
      return
    }
    if (!instructions) {
      this.setInstructionsError(this.strings.instructions_required)
      return
    }

    try {
      await this.ensurePersistedAttachments("form")
      if (this.editing && this.activeRow) {
        const data = await this.requestHomework(this.activeRow.dataset.id, "PATCH", this.editPayload({ title, instructions, dueDate }))
        this.applyRowPayload(this.activeRow, data.row)
        this.refreshSummary(data.summary)
        this.showToast(this.strings.updated_toast)
        this.closeForm()
        this.filter()
        return
      }

      const fromCompleteDialog = this.fromCompleteDialog
      await this.ensureLessonCompletedForHomework()
      const data = await this.requestHomework(null, "POST", this.createPayload({ title, instructions, dueDate }))
      this.insertRow(data.row)
      this.refreshSummary(data.summary)
      this.maybeAddStudentOptionFromRow(data.row)
      this.maybeAddSubjectOptionFromRow(data.row)
      this.refreshLessonHomeworkOutcomes(data.row)
      this.activateTabForRow(data.row)
      this.showToast(this.strings.assigned_toast)
      this.closeForm()
      this.filter()
      window.dispatchEvent(new CustomEvent("homework:assigned", { detail: { row: data.row, fromCompleteDialog } }))
      if (fromCompleteDialog) return
    } catch (error) {
      this.showSaveFormError(error.message)
    }
  }

  onInstructionsInput() {
    this.setInstructionsError("")
  }

  onDueDateChange() {
    this.setDueError("")
    this.refreshDueHint()
  }

  async openHomeworkForLesson(lesson, { completeBeforeAssign = false, fromCompleteDialog = false } = {}) {
    if (!lesson) return
    if (!(await this.ensureModalsLoaded())) return
    this.editing = false
    this.activeRow = null
    this.completeBeforeAssign = completeBeforeAssign
    this.fromCompleteDialog = fromCompleteDialog
    this.pickedLesson = lesson
    this.useFormMaterials()
    this.fillFormFromLesson(lesson)
    await this.openTarget("formModal")
  }

  async openFromLessonOutcome(event) {
    const button = event.currentTarget
    const mode = button.dataset.homeworkMode
    if (mode === "create") {
      const lesson = this.parseJson(button.dataset.lesson)
      if (!lesson) return
      await this.openHomeworkForLesson(lesson)
      return
    }

    const homeworkId = button.dataset.homeworkId
    if (!homeworkId) return
    const row = await this.fetchHomeworkRow(homeworkId)
    if (!row) return

    if (mode === "edit") {
      this.editing = true
      this.activeRow = row
      this.pickedLesson = null
      this.useFormMaterials()
      this.fillFormFromRow(row)
      this.openTarget("formModal")
      return
    }

    this.activeRow = row
    if (!(await this.ensureModalsLoaded())) return
    this.fillDetails(row)
    await this.openTarget("detailsModal")
  }

  async fetchHomeworkRow(homeworkId) {
    try {
      const data = await this.requestHomework(homeworkId, "GET")
      if (!data.row) return null
      return this.buildRowFromPayload(data.row)
    } catch (_) {
      return null
    }
  }

  async openView(event) {
    const row = event.currentTarget.closest("[data-homework-target='row']")
    if (!row) return
    try {
      const data = await this.requestHomework(row.dataset.id, "GET")
      if (data.row) this.applyRowPayload(row, data.row)
    } catch (_) {
      /* use current row data */
    }
    if (!(await this.ensureModalsLoaded())) return
    this.fillDetails(row)
    await this.openTarget("detailsModal")
  }

  closeDetails() {
    this.closeTarget("detailsModal")
  }

  async openReview(event) {
    const row = event.currentTarget.closest("[data-homework-target='row']")
    if (!row) return
    this.activeRow = row
    this.useReviewMaterials()
    if (!(await this.ensureModalsLoaded())) return
    this.fillReview(row)
    await this.openTarget("reviewModal")
  }

  closeReview() {
    this.closeTarget("reviewModal")
    this.activeRow = null
  }

  clearReviewError() {
    if (this.hasReviewErrorTarget) this.reviewErrorTarget.hidden = true
  }

  requestRevision() {
    this.postReview("resubmission_requested")
  }

  markReviewed() {
    this.postReview("reviewed")
  }

  fillFormFromLesson(lesson) {
    const students = Array.isArray(lesson.students) ? lesson.students : []
    const names = students.map((item) => item.name).filter(Boolean)
    const primary = names[0] || lesson.student || this.strings.student_fallback
    const partyLabel = names.length > 1 ? names.join(", ") : primary
    const subject = lesson.subject || lesson.title || ""
    const suggested = this.suggestTitle(subject)
    const dateLabel = this.formatDate(lesson.date)
    const timeLabel = lesson.startTime && lesson.endTime
      ? `${lesson.startTime}–${lesson.endTime}`
      : (lesson.startTime || "")
    const typeLabel = lesson.lessonTypeName || lesson.typeLabel || lesson.type || ""
    const attendanceKey = lesson.attendance === "present" ? "attended" : lesson.attendance
    const attendanceLabel = attendanceKey && attendanceKey !== "pending"
      ? (this.i18nValue?.lessons?.[`attendance_${attendanceKey}`] || attendanceKey)
      : ""

    this.titleTouched = false
    if (this.hasFormTitleTarget) this.formTitleTarget.textContent = this.strings.add
    if (this.hasFormDescTarget) {
      const descKey = names.length > 1 ? "add_desc_group" : "add_desc"
      this.formDescTarget.textContent = this.interpolate(this.strings[descKey] || this.strings.add_desc, { name: partyLabel })
    }
    if (this.hasFormSummaryTarget) {
      this.formSummaryTarget.innerHTML = `<p class="homework-page__summary-title">${this.escape(partyLabel)}</p><p class="homework-page__muted">${this.escape([subject, dateLabel, timeLabel, typeLabel, attendanceLabel, lesson.teacher].filter(Boolean).join(" · "))}</p>`
    }

    if (this.hasFormNameTarget) this.formNameTarget.value = suggested
    if (this.hasFormTitleHintTarget) this.formTitleHintTarget.hidden = false
    if (this.hasFormStudentTarget) {
      this.formStudentTarget.value = names.join(", ") || primary
      this.formStudentTarget.closest("label").hidden = names.length > 1
    }
    if (this.hasFormStudentsWrapTarget) this.formStudentsWrapTarget.hidden = names.length <= 1
    if (this.hasFormStudentsTarget && names.length > 1) {
      this.formStudentsTarget.innerHTML = students.map((item) => (
        `<li><label class="homework-page__check"><input type="checkbox" checked value="${this.escape(String(item.id || ""))}">${this.escape(item.name)}</label></li>`
      )).join("")
      this.updateSelectedCount()
    }
    if (this.hasFormSubjectTarget) this.formSubjectTarget.value = subject || "—"
    if (this.hasFormDueDateTarget) {
      const due = this.plusDays(7)
      this.formDueDateTarget.value = due
      this.formDueDateTarget.min = this.todayKey()
    }
    if (this.hasFormDueTimeTarget) this.formDueTimeTarget.value = ""
    if (this.hasFormInstructionsTarget) this.formInstructionsTarget.value = ""
    if (this.hasFormNoteTarget) this.formNoteTarget.value = ""
    if (this.hasFormSubmittedNoteTarget) this.formSubmittedNoteTarget.hidden = true
    if (this.hasFormSubmitTarget) this.formSubmitTarget.textContent = this.strings.assign
    this.clearFormFieldErrors()
    this.refreshDueHint()
    this.resetAttachments([])
    this.pickedLesson = { ...lesson, studentName: primary, studentIds: students.map((item) => String(item.id || "")), subject }
  }

  fillFormFromRow(row) {
    const name = row.dataset.studentName || this.strings.student_fallback
    this.titleTouched = true
    if (this.hasFormTitleTarget) this.formTitleTarget.textContent = this.strings.edit_title
    if (this.hasFormDescTarget) {
      this.formDescTarget.textContent = this.interpolate(this.strings.edit_desc, { name })
    }
    if (this.hasFormSummaryTarget) {
      this.formSummaryTarget.innerHTML = `<p class="homework-page__summary-title">${this.escape(row.dataset.studentLabel || name)}</p><p class="homework-page__muted">${this.escape([row.dataset.subject, row.dataset.lessonTitle, row.dataset.teacher].filter(Boolean).join(" · "))}</p>`
    }
    if (this.hasFormNameTarget) this.formNameTarget.value = row.dataset.title || ""
    if (this.hasFormTitleHintTarget) this.formTitleHintTarget.hidden = true
    if (this.hasFormStudentTarget) {
      this.formStudentTarget.value = row.dataset.studentLabel || name
      this.formStudentTarget.closest("label").hidden = false
    }
    if (this.hasFormStudentsWrapTarget) this.formStudentsWrapTarget.hidden = true
    if (this.hasFormSubjectTarget) this.formSubjectTarget.value = row.dataset.subject || "—"
    if (this.hasFormDueDateTarget) this.formDueDateTarget.value = row.dataset.dueDate || ""
    if (this.hasFormDueTimeTarget) this.formDueTimeTarget.value = row.dataset.dueTime || ""
    if (this.hasFormInstructionsTarget) this.formInstructionsTarget.value = row.dataset.instructions || ""
    if (this.hasFormNoteTarget) this.formNoteTarget.value = row.dataset.privateNote || ""
    if (this.hasFormSubmittedNoteTarget) this.formSubmittedNoteTarget.hidden = !row.dataset.submittedAt
    if (this.hasFormSubmitTarget) this.formSubmitTarget.textContent = this.strings.save
    this.clearFormFieldErrors()
    this.refreshDueHint()
    this.resetAttachments(this.attachmentsFromRow(row))
  }

  homeworkEligibleStatuses() {
    return ["completed", "no_show", "confirmed"]
  }

  lessonNeedsCompletion(lesson) {
    const status = String(lesson?.status || "")
    return !this.homeworkEligibleStatuses().includes(status)
  }

  async ensureLessonCompletedForHomework() {
    const lesson = this.pickedLesson
    if (!lesson || !this.lessonNeedsCompletion(lesson)) return
    if (!this.completeBeforeAssign) {
      throw new Error(this.strings.lesson_not_eligible || "Homework can only be linked to a completed lesson.")
    }
    const event = new CustomEvent("homework:request-lesson-completion", { detail: {} })
    window.dispatchEvent(event)
    const completer = event.detail?.completer
    if (!completer) {
      throw new Error(this.strings.lesson_complete_dialog_required || this.strings.lesson_not_eligible)
    }
    const catalog = await completer()
    this.pickedLesson = { ...lesson, ...catalog, status: catalog.status || "completed" }
  }

  persistedMaterialIds() {
    return this.persistedMaterialIdsFrom(this.formAttachments)
  }

  persistedMaterialIdsFrom(items) {
    return (Array.isArray(items) ? items : [])
      .map((item) => String(item.id || ""))
      .filter((id) => /^\d+$/.test(id))
  }

  async ensurePersistedAttachments(scope) {
    const review = scope === "review"
    const items = review ? this.reviewAttachments : this.formAttachments
    const next = []
    for (const item of items) {
      if (/^\d+$/.test(String(item.id || ""))) {
        next.push(item)
        continue
      }
      const uploaded = await this.uploadMaterialItem(item)
      if (uploaded) next.push(uploaded)
    }
    if (review) this.reviewAttachments = next
    else this.formAttachments = next
    this.renderAttachments()
  }

  async uploadMaterialItem(item) {
    const form = new FormData()
    const token = document.querySelector('meta[name="csrf-token"]')?.getAttribute("content")
    if (item._file) {
      form.append("file", item._file)
      form.append("title", item.name || item._file.name)
    } else if (item.url) {
      form.append("external_url", item.url)
      form.append("title", item.name || item.url)
    } else {
      return null
    }
    const response = await fetch(this.materialsUrlValue || "/materials", {
      method: "POST",
      credentials: "same-origin",
      headers: { Accept: "application/json", ...(token ? { "X-CSRF-Token": token } : {}) },
      body: form
    })
    const data = await response.json().catch(() => ({}))
    if (!response.ok) {
      const message = Array.isArray(data.errors) ? data.errors.join(" ") : this.strings.save_failed
      throw new Error(message || this.strings.save_failed)
    }
    const material = data.material || {}
    this.mergeLibraryEntry(material)
    const kind = material.type === "video" ? "video" : material.type === "link" ? "link" : "file"
    return {
      id: material.id,
      kind,
      name: material.title || material.id,
      meta: material.domain || material.type || "",
      url: material.accessUrl || ""
    }
  }

  mergeLibraryEntry(material) {
    if (!material?.id) return
    this.libraryValue = { ...(this.libraryValue || {}), [material.id]: material }
  }

  createPayload({ title, instructions, dueDate }) {
    const lesson = this.pickedLesson || {}
    return {
      lessonId: lesson.id,
      studentIds: this.selectedStudentIds(lesson),
      title: title || undefined,
      subject: lesson.subject,
      instructions,
      dueDate,
      dueTime: this.hasFormDueTimeTarget ? this.formDueTimeTarget.value : "",
      privateNote: this.hasFormNoteTarget ? this.formNoteTarget.value : "",
      materialIds: this.persistedMaterialIds()
    }
  }

  editPayload({ title, instructions, dueDate }) {
    return {
      title: title || undefined,
      instructions,
      dueDate,
      dueTime: this.hasFormDueTimeTarget ? this.formDueTimeTarget.value : "",
      privateNote: this.hasFormNoteTarget ? this.formNoteTarget.value : "",
      materialIds: this.persistedMaterialIds()
    }
  }

  insertRow(payload) {
    const row = this.buildRowFromPayload(payload)
    if (row && this.hasListTarget) {
      this.listTarget.prepend(row)
      this.syncEmptyState(true)
    }
  }

  activateTabForRow(payload) {
    if (!this.hasTabTarget || !payload) return
    const rowTab = payload.tab || STATUS_TAB[payload.status] || "active"
    if (this.tabValue === "all" || this.tabValue === rowTab) return
    this.tabValue = rowTab
    this.tabTargets.forEach((button) => {
      button.setAttribute("aria-selected", button.dataset.tab === rowTab ? "true" : "false")
    })
  }

  refreshLessonHomeworkOutcomes(payload) {
    const lessonId = String(payload?.lessonId || this.pickedLesson?.id || "")
    const homeworkId = String(payload?.id || "")
    if (!lessonId || !homeworkId) return

    const status = payload.status || "assigned"
    const statusLabel =
      this.strings.statuses?.[status] ||
      this.i18nValue?.homework?.statuses?.[status] ||
      this.i18nValue?.lessons?.homework_assigned ||
      this.strings.assigned_toast ||
      status
    const tone = STATUS_TONE[status] || "neutral"

    this.refreshLessonDrawer(payload, lessonId, statusLabel)

    document.querySelectorAll(`[data-outcome-homework][data-lesson-id="${lessonId}"]`).forEach((section) => {
      section.hidden = false
      const badge = section.querySelector("[data-homework-badge]")
      if (badge) {
        badge.className = `status-badge status-badge--${tone}`
        badge.textContent = statusLabel
      }
      section.querySelectorAll("[data-homework-missing]").forEach((button) => {
        button.hidden = true
      })
      section.querySelectorAll("[data-homework-assigned]").forEach((button) => {
        button.hidden = false
        button.dataset.homeworkId = homeworkId
      })
      const progress = section.querySelector(".lessons-page__outcome-homework-progress")
      if (progress) {
        if (payload.submissionSummary) {
          progress.textContent = payload.submissionSummary
          progress.hidden = false
        } else {
          progress.textContent = ""
          progress.hidden = true
        }
      }
    })
  }

  refreshLessonDrawer(payload, lessonId, assignedLabel) {
    const empty = document.querySelector(`[data-lesson-homework="${lessonId}"] [data-lesson-homework-empty]`)
    if (!empty) return

    const card = document.createElement("div")
    card.className = "lessons-page__note-card"
    const title = document.createElement("p")
    title.className = "lessons-page__note-card-title"
    title.textContent = payload.title || assignedLabel
    card.appendChild(title)
    const meta = document.createElement("p")
    meta.className = "lessons-page__muted"
    meta.textContent = assignedLabel
    card.appendChild(meta)
    const link = document.createElement("a")
    link.className = "lessons-page__text-link"
    link.href = "/homework"
    link.dataset.turboFrame = "_top"
    const label = document.createElement("span")
    label.textContent = this.i18nValue?.lessons?.view_homework || "View homework"
    link.appendChild(label)
    card.appendChild(link)
    empty.replaceWith(card)
  }

  buildRowFromPayload(payload) {
    if (!this.hasRowTemplateTarget) return null
    const row = this.rowTemplateTarget.cloneNode(true)
    row.hidden = false
    row.setAttribute("data-homework-target", "row")
    this.applyRowPayload(row, payload)
    return row
  }

  applyRowPayload(row, payload) {
    const data = payload || {}
    row.dataset.id = data.id || ""
    row.dataset.tab = data.tab || "all"
    row.dataset.status = data.status || "assigned"
    row.dataset.subject = data.subject || ""
    row.dataset.studentIds = Array.isArray(data.studentIds) ? data.studentIds.join(",") : ""
    row.dataset.title = data.title || ""
    row.dataset.teacher = data.teacher || ""
    row.dataset.studentName = data.studentName || ""
    row.dataset.studentLabel = data.studentLabel || ""
    row.dataset.studentInitials = data.studentInitials || this.initials(data.studentName)
    row.dataset.assignedDate = data.assignedDate || ""
    row.dataset.dueDate = data.dueDate || ""
    row.dataset.dueTime = data.dueTime || ""
    row.dataset.submittedAt = data.submittedAt || ""
    row.dataset.instructions = data.instructions || ""
    row.dataset.feedback = data.feedback || ""
    row.dataset.response = data.response || ""
    row.dataset.privateNote = data.privateNote || ""
    row.dataset.lessonTitle = data.lessonTitle || ""
    row.dataset.submissionIds = Array.isArray(data.submissionIds) ? data.submissionIds.join(",") : ""
    row.dataset.reviewIds = Array.isArray(data.reviewIds) ? data.reviewIds.join(",") : ""
    row.dataset.hasSubmission = data.hasSubmission ? "true" : "false"
    row.dataset.materialIds = Array.isArray(data.materialIds) ? data.materialIds.join(",") : ""
    delete row.dataset.attachmentItems
    row.dataset.late = data.late ? "true" : "false"
    row.dataset.canReview = data.canReview ? "true" : "false"
    row.dataset.homeworkResponseId = data.homeworkResponseId || ""
    row.dataset.studentSubmissions = JSON.stringify(data.studentSubmissions || [])
    row.dataset.submissionSummary = data.submissionSummary || ""
    row.dataset.search = data.search || `${data.title || ""} ${data.studentLabel || ""}`.toLowerCase()

    row.querySelectorAll(".homework-page__card-title").forEach((node) => { node.textContent = data.title || "" })
    row.querySelectorAll(".homework-page__person .homework-page__muted, .homework-page__person p.homework-page__muted").forEach((node) => {
      if (node.classList.contains("homework-page__submission-progress")) return
      node.textContent = data.studentLabel || data.studentName || ""
    })
    row.querySelectorAll(".homework-page__submission-progress").forEach((node) => {
      if (data.submissionSummary) {
        node.textContent = data.submissionSummary
        node.hidden = false
      } else {
        node.textContent = ""
        node.hidden = true
      }
    })
    row.querySelectorAll(".homework-page__avatar").forEach((node) => {
      node.textContent = data.studentInitials || this.initials(data.studentName)
    })
    const lessonCells = row.querySelectorAll(".homework-page__desktop p.homework-page__cell")
    if (lessonCells[0]) lessonCells[0].textContent = data.lessonTitle || "—"
    if (lessonCells[1]) lessonCells[1].textContent = data.subject || "—"
    this.updateRowStatus(row, data.status || "assigned")
    this.refreshDueLabels(row, data.dueDate)
    this.refreshAttachmentsLabel(row, data.attachments || 0)
    this.setReviewAction(row, data.canReview)
  }

  async requestHomework(id, method, body) {
    const base = String(this.homeworksUrlValue || "/homeworks").replace(/\/$/, "")
    const url = id ? `${base}/${encodeURIComponent(id)}` : base
    const options = {
      method,
      credentials: "same-origin",
      headers: this.apiHeaders(method !== "GET")
    }
    if (body && method !== "GET") options.body = JSON.stringify(body)
    const response = await fetch(url, options)
    const data = await response.json().catch(() => ({}))
    if (!response.ok) {
      const message = Array.isArray(data.errors) ? data.errors.filter(Boolean).join(" ") : (data.error || this.strings.save_failed)
      throw new Error(message || this.strings.save_failed)
    }
    return data
  }

  async postReview(decision) {
    if (!this.activeRow) return
    const feedback = this.hasReviewFeedbackTarget ? this.reviewFeedbackTarget.value.trim() : ""
    if (decision === "resubmission_requested" && !feedback) {
      this.setReviewError(this.strings.feedback_required_error)
      return
    }
    this.setReviewError("")
    try {
      await this.ensurePersistedAttachments("review")
      const base = String(this.homeworksUrlValue || "/homeworks").replace(/\/$/, "")
      const response = await fetch(`${base}/${encodeURIComponent(this.activeRow.dataset.id)}/review`, {
        method: "POST",
        credentials: "same-origin",
        headers: this.apiHeaders(true),
        body: JSON.stringify({ decision, feedback, materialIds: this.persistedMaterialIdsFrom(this.reviewAttachments) })
      })
      const data = await response.json().catch(() => ({}))
      if (!response.ok) {
        const message = Array.isArray(data.errors) ? data.errors.join(" ") : (data.error || this.strings.save_failed)
        throw new Error(message)
      }
      this.applyRowPayload(this.activeRow, data.row)
      this.refreshSummary(data.summary)
      this.showToast(decision === "reviewed" ? this.strings.reviewed_toast : this.strings.revision_toast)
      this.closeReview()
      this.filter()
    } catch (error) {
      this.setReviewError(error.message)
    }
  }

  apiHeaders(jsonBody = false) {
    const headers = { Accept: "application/json" }
    if (jsonBody) headers["Content-Type"] = "application/json"
    const token = document.querySelector('meta[name="csrf-token"]')?.getAttribute("content")
    if (token) headers["X-CSRF-Token"] = token
    return headers
  }

  refreshSummary(summary) {
    if (!summary) return
    const map = {
      toReview: summary.toReview,
      active: summary.active,
      overdue: summary.overdue,
      reviewedThisMonth: summary.reviewedThisMonth
    }
    Object.entries(map).forEach(([key, value]) => {
      this.statValueTargets.forEach((node) => {
        if (node.dataset.stat === key) node.textContent = String(value ?? 0)
      })
      this.statTargets.forEach((node) => {
        if (node.dataset.stat !== key) return
        if (key === "toReview" || key === "overdue") {
          node.classList.toggle("is-warn", Number(value || 0) > 0)
        }
      })
    })
  }

  syncEmptyState(hasRows) {
    if (this.hasCatalogEmptyTarget) this.catalogEmptyTarget.hidden = hasRows
    if (this.hasTableTarget && hasRows) this.tableTarget.hidden = false
  }

  maybeAddStudentOptionFromRow(payload) {
    if (!this.hasStudentTarget || !payload?.studentIds?.length) return
    payload.studentIds.forEach((id, index) => {
      const exists = Array.from(this.studentTarget.options).some((option) => option.value === String(id))
      if (exists) return
      const option = document.createElement("option")
      option.value = String(id)
      option.textContent = index === 0 ? (payload.studentName || id) : String(id)
      this.studentTarget.append(option)
    })
  }

  maybeAddSubjectOptionFromRow(payload) {
    if (!this.hasSubjectTarget || !payload?.subject) return
    const exists = Array.from(this.subjectTarget.options).some((option) => option.value === payload.subject)
    if (exists) return
    const option = document.createElement("option")
    option.value = payload.subject
    option.textContent = payload.subject
    this.subjectTarget.append(option)
  }

  fillDetails(row) {
    const due = this.formatDate(row.dataset.dueDate)
    const teacher = row.dataset.teacher || ""
    if (this.hasDetailsTitleTarget) this.detailsTitleTarget.textContent = row.dataset.title || ""
    if (this.hasDetailsDescTarget) {
      this.detailsDescTarget.textContent = [this.interpolate(this.strings.due_on, { date: due }), teacher].filter(Boolean).join(" · ")
    }
    const instructions = row.dataset.instructions || ""
    if (this.hasDetailsInstructionsWrapTarget) this.detailsInstructionsWrapTarget.hidden = !instructions
    if (this.hasDetailsInstructionsTarget) this.detailsInstructionsTarget.textContent = instructions
    this.renderReadOnlyList(
      this.hasDetailsMaterialsTarget ? this.detailsMaterialsTarget : null,
      this.attachmentsFromRow(row),
      this.hasDetailsMaterialsEmptyTarget ? this.detailsMaterialsEmptyTarget : null
    )
    this.renderSubmissionSections(row, {
      groupWrap: this.hasDetailsGroupWrapTarget ? this.detailsGroupWrapTarget : null,
      summary: this.hasDetailsSubmissionSummaryTarget ? this.detailsSubmissionSummaryTarget : null,
      studentList: this.hasDetailsStudentListTarget ? this.detailsStudentListTarget : null,
      singleWrap: this.hasDetailsSingleWrapTarget ? this.detailsSingleWrapTarget : null,
      panel: {
        empty: this.hasDetailsNoSubmissionTarget ? this.detailsNoSubmissionTarget : null,
        wrap: this.hasDetailsWrittenWrapTarget ? this.detailsWrittenWrapTarget : null,
        response: this.hasDetailsSubmissionTarget ? this.detailsSubmissionTarget : null,
        list: this.hasDetailsSubmissionListTarget ? this.detailsSubmissionListTarget : null,
        listEmpty: this.hasDetailsSubmissionEmptyTarget ? this.detailsSubmissionEmptyTarget : null
      }
    })
  }

  fillReview(row) {
    const due = this.formatDate(row.dataset.dueDate)
    if (this.hasReviewDescTarget) {
      this.reviewDescTarget.textContent = [row.dataset.title, row.dataset.teacher].filter(Boolean).join(" · ")
    }
    if (this.hasReviewTitleTarget) this.reviewTitleTarget.textContent = row.dataset.title || ""
    if (this.hasReviewMetaTarget) {
      this.reviewMetaTarget.textContent = [this.interpolate(this.strings.due_on, { date: due }), row.dataset.subject].filter(Boolean).join(" · ")
    }
    if (this.hasReviewInstructionsTarget) this.reviewInstructionsTarget.textContent = row.dataset.instructions || ""
    const original = this.attachmentsFromRow(row)
    if (this.hasReviewOriginalWrapTarget) this.reviewOriginalWrapTarget.hidden = original.length === 0
    this.renderReadOnlyList(this.hasReviewOriginalListTarget ? this.reviewOriginalListTarget : null, original)
    if (this.hasReviewSubmittedAtTarget) {
      this.reviewSubmittedAtTarget.textContent = row.dataset.submittedAt
        ? this.formatDate(row.dataset.submittedAt.slice(0, 10))
        : ""
    }
    if (this.hasReviewLateTarget) this.reviewLateTarget.hidden = row.dataset.late !== "true"
    this.renderSubmissionSections(row, {
      groupWrap: this.hasReviewGroupWrapTarget ? this.reviewGroupWrapTarget : null,
      summary: this.hasReviewSubmissionSummaryTarget ? this.reviewSubmissionSummaryTarget : null,
      studentList: this.hasReviewStudentListTarget ? this.reviewStudentListTarget : null,
      singleWrap: this.hasReviewSingleWrapTarget ? this.reviewSingleWrapTarget : null,
      panel: {
        wrap: this.hasReviewWrittenWrapTarget ? this.reviewWrittenWrapTarget : null,
        response: this.hasReviewResponseTarget ? this.reviewResponseTarget : null,
        list: this.hasReviewSubmissionListTarget ? this.reviewSubmissionListTarget : null,
        listEmpty: this.hasReviewSubmissionEmptyTarget ? this.reviewSubmissionEmptyTarget : null
      }
    })
    if (this.hasReviewFeedbackTarget) this.reviewFeedbackTarget.value = row.dataset.feedback || ""
    this.resetAttachments(this.reviewAttachmentsFromRow(row))
    this.setReviewError("")
  }

  parseStudentSubmissions(row) {
    const raw = row?.dataset?.studentSubmissions
    if (!raw) return []
    try {
      const parsed = JSON.parse(raw)
      return Array.isArray(parsed) ? parsed : []
    } catch (_) {
      return []
    }
  }

  renderSubmissionSections(row, { groupWrap, summary, studentList, singleWrap, panel }) {
    const submissions = this.parseStudentSubmissions(row)
    const isGroup = submissions.length > 1
    if (groupWrap) groupWrap.hidden = !isGroup
    if (singleWrap) singleWrap.hidden = isGroup
    if (isGroup) {
      if (summary) summary.textContent = row.dataset.submissionSummary || ""
      this.renderStudentSubmissionsList(studentList, submissions)
      return
    }
    this.fillSubmissionPanel(row, panel || {})
  }

  renderStudentSubmissionsList(listTarget, submissions) {
    if (!listTarget) return
    listTarget.replaceChildren()
    const writtenLabel = this.strings.written_answer || "Written answer"
    const noSubmission = this.strings.no_submission || "No submission received."
    submissions.forEach((student) => {
      const card = document.createElement("article")
      card.className = "homework-page__student-submission"
      const head = document.createElement("div")
      head.className = "homework-page__student-submission-head"
      const person = document.createElement("div")
      person.className = "homework-page__student-submission-person"
      const avatar = document.createElement("span")
      avatar.className = "homework-page__avatar homework-page__avatar--sm"
      avatar.textContent = student.initials || this.initials(student.name)
      const name = document.createElement("p")
      name.className = "homework-page__student-submission-name"
      name.textContent = student.name || ""
      person.append(avatar, name)
      const badge = document.createElement("span")
      const tone = student.statusTone || STATUS_TONE[student.status] || "neutral"
      badge.className = `status-badge status-badge--${tone}`
      badge.textContent = student.statusLabel || this.strings.statuses?.[student.status] || student.status || ""
      head.append(person, badge)
      card.append(head)
      if (student.hasSubmission) {
        const written = document.createElement("div")
        written.className = "homework-page__written"
        const label = document.createElement("p")
        label.className = "homework-page__written-label"
        label.textContent = writtenLabel
        const copy = document.createElement("p")
        copy.className = "homework-page__details-copy"
        copy.textContent = student.response || "—"
        written.append(label, copy)
        card.append(written)
        if (student.late) {
          const late = document.createElement("p")
          late.className = "homework-page__late"
          late.textContent = this.strings.late || "Late"
          card.append(late)
        }
      } else {
        const empty = document.createElement("p")
        empty.className = "homework-page__muted"
        empty.textContent = noSubmission
        card.append(empty)
      }
      listTarget.append(card)
    })
  }

  fillSubmissionPanel(row, targets = {}) {
    const response = row.dataset.response || ""
    const submitted = row.dataset.hasSubmission === "true" || Boolean(response) || Boolean(row.dataset.submittedAt)
    if (targets.empty) targets.empty.hidden = submitted
    if (targets.wrap) targets.wrap.hidden = !response
    if (targets.response) targets.response.textContent = response
    this.renderReadOnlyList(targets.list, this.submissionAttachmentsFromRow(row), targets.listEmpty)
  }

  updateRowStatus(row, status) {
    if (!row) return
    row.dataset.status = status
    row.dataset.tab = STATUS_TAB[status] || "all"
    row.dataset.canReview = status === "submitted" ? "true" : "false"
    this.updateStatusBadge(row, status)
    this.setReviewAction(row, status === "submitted")
  }

  updateStatusBadge(row, status) {
    const label = this.strings.statuses?.[status] || status
    const tone = STATUS_TONE[status] || "neutral"
    row.querySelectorAll("[data-homework-badge]").forEach((badge) => {
      badge.className = `status-badge status-badge--${tone}`
      badge.textContent = label
    })
  }

  setReviewAction(row, canReview) {
    row.querySelectorAll("[data-review-action]").forEach((button) => {
      button.hidden = !canReview
    })
    row.querySelectorAll("[data-action='homework#openView']").forEach((button) => {
      button.classList.toggle("homework-page__action--muted", canReview)
    })
  }

  refreshDueLabels(row, dueDate) {
    const assigned = this.formatDate(row.dataset.assignedDate)
    const due = this.formatDate(dueDate)
    const meta = row.querySelector(".homework-page__card-meta")
    if (meta) {
      const spans = meta.querySelectorAll("span")
      if (spans[0]) spans[0].textContent = this.interpolate(this.strings.assigned_on, { date: assigned })
      if (spans[1]) spans[1].textContent = this.interpolate(this.strings.due_on, { date: due })
    }
    const desktopDates = row.querySelectorAll(".homework-page__desktop > p.homework-page__muted")
    if (desktopDates[0]) desktopDates[0].textContent = assigned
    if (desktopDates[1]) desktopDates[1].textContent = due
  }

  adjustStat(key, delta) {
    this.statValueTargets.forEach((node) => {
      if (node.dataset.stat !== key) return
      const next = Math.max(0, Number(node.textContent || "0") + delta)
      node.textContent = String(next)
    })
    this.statTargets.forEach((node) => {
      if (node.dataset.stat !== key) return
      if (key === "toReview" || key === "overdue") {
        node.classList.toggle("is-warn", Number(node.querySelector("[data-homework-target='statValue']")?.textContent || "0") > 0)
      }
    })
  }

  maybeAddStudentOption() {
    if (!this.hasStudentTarget || !this.pickedLesson) return
    const students = Array.isArray(this.pickedLesson.students) ? this.pickedLesson.students : []
    students.forEach((student) => {
      if (!student?.id) return
      const exists = Array.from(this.studentTarget.options).some((option) => option.value === String(student.id))
      if (exists) return
      const option = document.createElement("option")
      option.value = String(student.id)
      option.textContent = student.name
      this.studentTarget.append(option)
    })
  }

  maybeAddSubjectOption() {
    if (!this.hasSubjectTarget || !this.pickedLesson?.subject) return
    const exists = Array.from(this.subjectTarget.options).some((option) => option.value === this.pickedLesson.subject)
    if (exists) return
    const option = document.createElement("option")
    option.value = this.pickedLesson.subject
    option.textContent = this.pickedLesson.subject
    this.subjectTarget.append(option)
  }

  selectedStudentIds(lesson) {
    if (this.hasFormStudentsTarget && !this.formStudentsWrapTarget.hidden) {
      return Array.from(this.formStudentsTarget.querySelectorAll("input:checked")).map((input) => input.value).filter(Boolean)
    }
    const fromList = Array.isArray(lesson.studentIds) ? lesson.studentIds.map((id) => String(id)).filter(Boolean) : []
    if (fromList.length > 0) return fromList
    if (lesson.studentId != null && lesson.studentId !== "") return [String(lesson.studentId)]
    if (Array.isArray(lesson.students)) {
      return lesson.students.map((student) => String(student.id || "")).filter(Boolean)
    }
    return []
  }

  updateSelectedCount() {
    if (!this.hasFormStudentsCountTarget) return
    const count = this.formStudentsTarget.querySelectorAll("input:checked").length
    this.formStudentsCountTarget.textContent = this.interpolate(this.strings.students_selected_label, { count })
  }

  suggestTitle(subject) {
    const topic = (subject || "").trim()
    if (!topic) return this.strings.practice_fallback
    const lower = topic.toLowerCase()
    if (lower.endsWith("practice") || lower.endsWith("практика")) return topic
    return this.interpolate(this.strings.title_from_topic, { topic })
  }

  showToast(message) {
    if (!this.hasToastTarget || !message) return
    this.toastTarget.textContent = message
    this.toastTarget.hidden = false
    window.clearTimeout(this.toastTimer)
    this.toastTimer = window.setTimeout(() => {
      this.toastTarget.hidden = true
    }, 3200)
  }

  setFormError(message) {
    this.setInstructionsError(message)
  }

  setInstructionsError(message) {
    if (!this.hasFormErrorTarget) return
    this.formErrorTarget.textContent = message || ""
    this.formErrorTarget.hidden = !message
  }

  setDueError(message) {
    if (!this.hasFormDueErrorTarget) return
    this.formDueErrorTarget.textContent = message || ""
    this.formDueErrorTarget.hidden = !message
  }

  clearFormFieldErrors() {
    this.setInstructionsError("")
    this.setDueError("")
  }

  showSaveFormError(message) {
    const text = String(message || "")
    const dueMessages = [
      this.strings.due_required,
      this.strings.invalid_due_date
    ].filter(Boolean)
    if (dueMessages.some((item) => text.includes(item))) {
      this.setDueError(text)
      return
    }
    this.setInstructionsError(text)
  }

  refreshDueHint() {
    if (!this.hasFormDueHintTarget) return
    const value = this.hasFormDueDateTarget ? this.formDueDateTarget.value : ""
    if (!value) {
      this.formDueHintTarget.textContent = this.strings.due_default || ""
      return
    }

    const today = this.todayKey()
    const diff = this.dayDiff(today, value)
    if (Number.isNaN(diff)) {
      this.formDueHintTarget.textContent = this.strings.due_default || ""
      return
    }
    if (diff < 0) {
      this.formDueHintTarget.textContent = this.strings.due_past || this.strings.due_default || ""
      return
    }
    if (diff === 0) {
      this.formDueHintTarget.textContent = this.strings.due_today || this.strings.due_default || ""
      return
    }
    if (diff === 1) {
      this.formDueHintTarget.textContent = this.strings.due_tomorrow || this.strings.due_default || ""
      return
    }
    if (diff === 7) {
      this.formDueHintTarget.textContent = this.strings.due_default || ""
      return
    }
    this.formDueHintTarget.textContent = this.interpolate(this.strings.due_in_days, { count: diff }) || this.strings.due_default || ""
  }

  dayDiff(fromKey, toKey) {
    const from = new Date(`${fromKey}T00:00:00`)
    const to = new Date(`${toKey}T00:00:00`)
    if (Number.isNaN(from.getTime()) || Number.isNaN(to.getTime())) return NaN
    return Math.round((to - from) / 86400000)
  }

  setReviewError(message) {
    if (!this.hasReviewErrorTarget) return
    this.reviewErrorTarget.textContent = message || ""
    this.reviewErrorTarget.hidden = !message
  }

  async ensureModalsLoaded() {
    if (this.hasDetailsModalTarget || this.hasFormModalTarget || this.hasSelectModalTarget) return true
    if (!this.hasModalsUrlValue) return false
    const frame = document.getElementById("homework_modals")
    if (!frame) return false
    if (this.modalsLoading) return this.modalsLoading
    this.modalsLoading = new Promise((resolve) => {
      const done = () => {
        this.modalsLoading = null
        resolve(this.hasDetailsModalTarget || this.hasFormModalTarget || this.hasSelectModalTarget)
      }
      const waitForTargets = () => {
        window.requestAnimationFrame(() => window.requestAnimationFrame(done))
      }
      if (frame.dataset.loaded === "1") {
        waitForTargets()
        return
      }
      const onLoad = (event) => {
        if (event.target !== frame) return
        frame.dataset.loaded = "1"
        waitForTargets()
      }
      frame.addEventListener("turbo:frame-load", onLoad, { once: true })
      frame.src = this.modalsUrlValue
    })
    return this.modalsLoading
  }

  async openTarget(name) {
    if (!(await this.ensureModalsLoaded())) return
    const el = this[`has${this.capitalize(name)}Target`] ? this[`${name}Target`] : null
    if (!el) return
    const body = el.querySelector(".danlio-modal__body")
    if (body) body.scrollTop = 0
    const focus = el.querySelector("[data-modal-focus]")
    openModal(el, { onClose: () => closeModal(el), focus })
    window.requestAnimationFrame(() => {
      if (body) body.scrollTop = 0
    })
  }

  closeTarget(name) {
    const el = this[`has${this.capitalize(name)}Target`] ? this[`${name}Target`] : null
    if (el) closeModal(el)
  }

  closeAllModals() {
    ;["selectModal", "formModal", "detailsModal", "reviewModal"].forEach((name) => this.closeTarget(name))
  }

  pickVideo() {
    this.materialsBag().video?.click()
  }

  pickFiles() {
    this.materialsBag().file?.click()
  }

  addVideoFiles(event) {
    this.queueFiles(Array.from(event.target.files || []), "video")
    event.target.value = ""
  }

  addFiles(event) {
    this.queueFiles(Array.from(event.target.files || []), "file")
    event.target.value = ""
  }

  dragOver(event) {
    event.preventDefault()
  }

  dragEnter(event) {
    event.preventDefault()
    event.currentTarget.classList.add("is-dragging")
  }

  dragLeave(event) {
    event.preventDefault()
    event.currentTarget.classList.remove("is-dragging")
  }

  dropFiles(event) {
    event.preventDefault()
    event.currentTarget.classList.remove("is-dragging")
    this.queueFiles(Array.from(event.dataTransfer?.files || []))
  }

  toggleLink() {
    const form = this.materialsBag().linkForm
    if (!form) return
    const open = form.hidden
    form.hidden = !open
    if (open) this.materialsBag().linkUrl?.focus()
    if (!open) this.setLinkError("")
  }

  saveLink() {
    const bag = this.materialsBag()
    const url = bag.linkUrl ? bag.linkUrl.value.trim() : ""
    const title = bag.linkTitle ? bag.linkTitle.value.trim() : ""
    if (!this.validUrl(url)) {
      this.setLinkError(this.strings.link_required)
      return
    }
    if (!this.canAdd(1)) return
    bag.setItems([...bag.items, {
      id: `link-${Date.now()}`,
      kind: "link",
      name: title || url,
      meta: this.linkHost(url),
      url
    }])
    if (bag.linkUrl) bag.linkUrl.value = ""
    if (bag.linkTitle) bag.linkTitle.value = ""
    if (bag.linkForm) bag.linkForm.hidden = true
    this.setLinkError("")
    this.renderAttachments()
  }

  toggleLibrary() {
    const library = this.materialsBag().library
    if (!library) return
    const open = library.hidden
    library.hidden = !open
    if (open) this.renderLibrary()
  }

  queueFiles(files, kind) {
    if (!files.length) return
    const bag = this.materialsBag()
    const errors = []
    const next = [...bag.items]
    files.forEach((file) => {
      const isVideo = kind === "video" || /^video\//.test(file.type)
      const limit = isVideo ? 500 * 1024 * 1024 : 25 * 1024 * 1024
      if (next.length + 1 > 10) {
        errors.push(this.strings.too_many_files)
        return
      }
      if (file.size > limit) {
        errors.push(this.strings.file_too_large)
        return
      }
      next.push({
        id: `file-${Date.now()}-${next.length}`,
        kind: isVideo ? "video" : "file",
        name: file.name,
        meta: `${isVideo ? "Video" : this.fileLabel(file)} · ${this.fileSize(file.size)}`,
        size: file.size,
        _file: file
      })
    })
    bag.setItems(next)
    this.setMaterialsError(errors[0] || "")
    this.renderAttachments()
  }

  removeAttachment(event) {
    const id = event.currentTarget.dataset.id
    const bag = this.materialsBag()
    bag.setItems(bag.items.filter((item) => item.id !== id))
    this.renderAttachments()
  }

  attachLibraryItem(event) {
    const id = event.currentTarget.dataset.id
    const item = (this.libraryValue || {})[id]
    const bag = this.materialsBag()
    if (!item || bag.items.some((entry) => entry.id === id)) return
    if (!this.canAdd(1)) return
    bag.setItems([...bag.items, {
      id,
      kind: item.type === "video" ? "video" : item.type === "link" ? "link" : "file",
      name: item.title || id,
      meta: item.type || "file",
      url: item.accessUrl || ""
    }])
    this.renderAttachments()
  }

  resetAttachments(items) {
    const bag = this.materialsBag()
    bag.setItems(Array.isArray(items) ? items : [])
    if (bag.linkForm) bag.linkForm.hidden = true
    if (bag.library) bag.library.hidden = true
    this.setLinkError("")
    this.setMaterialsError("")
    this.renderAttachments()
  }

  renderAttachments() {
    const bag = this.materialsBag()
    if (!bag.list) return
    bag.list.innerHTML = bag.items.map((item) => this.attachmentItemHtml(item, false)).join("")
  }

  renderReadOnlyList(list, items, empty) {
    if (!list) return
    const records = Array.isArray(items) ? items : []
    list.innerHTML = records.map((item) => this.attachmentItemHtml(item, true)).join("")
    list.hidden = records.length === 0
    if (empty) empty.hidden = records.length > 0
  }

  attachmentItemHtml(item, readOnly) {
    const icon = item.kind === "video" ? "▶" : item.kind === "link" ? "↗" : "📎"
    const url = this.attachmentAccessUrl(item)
    const trailing = readOnly
      ? this.attachmentActionsHtml(item, url)
      : `<button class="homework-page__attachment-remove" type="button" data-id="${this.escape(item.id)}" data-action="homework#removeAttachment">${this.escape(this.strings.remove_attachment || "Remove")}</button>`
    const preview = readOnly && url && item.kind === "video"
      ? `<video class="homework-page__attachment-preview" controls preload="metadata" src="${this.escape(url)}"></video>`
      : ""
    return `<li class="homework-page__attachment">
      <span class="homework-page__attachment-icon">${icon}</span>
      <div class="homework-page__attachment-copy">
        <p class="homework-page__attachment-name">${this.escape(item.name)}</p>
        <p class="homework-page__attachment-meta">${this.escape(item.meta || "")}</p>
        ${preview}
      </div>
      ${trailing}
    </li>`
  }

  attachmentAccessUrl(item) {
    return String(item?.url || item?.accessUrl || "")
  }

  attachmentActionsHtml(item, url) {
    if (!url) return ""
    const kind = item.kind || item.type || "file"
    const watch = this.strings.watch_material || "Watch"
    const download = this.strings.download_material || "Download"
    const open = this.strings.open_material || "Open"
    const links = []
    if (kind === "link") {
      links.push(this.attachmentActionLink(open, url, false))
    } else if (kind === "video") {
      links.push(this.attachmentActionLink(watch, url, false))
      links.push(this.attachmentActionLink(download, url, true))
    } else {
      links.push(this.attachmentActionLink(open, url, false))
      links.push(this.attachmentActionLink(download, url, true))
    }
    return `<div class="homework-page__attachment-actions">${links.join("")}</div>`
  }

  attachmentActionLink(label, url, asDownload) {
    const download = asDownload ? ' download' : ""
    return `<a class="homework-page__attachment-action" href="${this.escape(url)}" target="_blank" rel="noreferrer"${download}>${this.escape(label)}</a>`
  }

  renderLibrary() {
    const list = this.materialsBag().libraryList
    if (!list) return
    const items = Object.values(this.libraryValue || {})
    list.innerHTML = items.map((item) => (
      `<li class="homework-page__library-item">
        <div class="homework-page__attachment-copy">
          <p class="homework-page__attachment-name">${this.escape(item.title || item.id)}</p>
          <p class="homework-page__attachment-meta">${this.escape(item.type || "")}</p>
        </div>
        <button class="homework-page__library-pick" type="button" data-id="${this.escape(item.id)}" data-action="homework#attachLibraryItem">${this.escape(this.strings.attach_item || "Add")}</button>
      </li>`
    )).join("")
  }

  persistAttachments(row) {
    if (!row) return
    row.dataset.attachmentItems = JSON.stringify(this.formAttachments)
    row.dataset.materialIds = this.formAttachments.map((item) => item.id).join(",")
    this.refreshAttachmentsLabel(row, this.formAttachments.length)
  }

  refreshAttachmentsLabel(row, count) {
    if (!row) return
    const total = Number(count) || 0
    row.dataset.attachments = String(total)
    row.querySelectorAll("[data-homework-files]").forEach((node) => {
      if (total > 0) {
        node.innerHTML = `<span class="homework-page__files">${this.paperclipIconSvg(14)}${total}</span>`
        return
      }
      if (node.closest(".homework-page__desktop")) {
        node.textContent = "—"
        return
      }
      node.innerHTML = ""
    })
  }

  paperclipIconSvg(size = 14) {
    return `<svg class="icon" aria-hidden="true" focusable="false" width="${size}" height="${size}" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m16 6-8.414 8.586a2 2 0 0 0 2.829 2.829l8.414-8.586a4 4 0 1 0-5.657-5.657l-8.379 8.551a6 6 0 1 0 8.485 8.485l8.379-8.551"/></svg>`
  }

  persistReview(row) {
    if (!row) return
    if (this.hasReviewFeedbackTarget) row.dataset.feedback = this.reviewFeedbackTarget.value
    row.dataset.reviewAttachmentItems = JSON.stringify(this.reviewAttachments)
    row.dataset.reviewIds = this.reviewAttachments.map((item) => item.id).join(",")
  }

  attachmentsFromRow(row) {
    const stored = this.parseJson(row.dataset.attachmentItems || "[]")
    if (Array.isArray(stored) && stored.length) return stored
    return this.attachmentsFromIds(row.dataset.materialIds)
  }

  submissionAttachmentsFromRow(row) {
    return this.attachmentsFromIds(row.dataset.submissionIds)
  }

  reviewAttachmentsFromRow(row) {
    const stored = this.parseJson(row.dataset.reviewAttachmentItems || "[]")
    if (Array.isArray(stored) && stored.length) return stored
    return this.attachmentsFromIds(row.dataset.reviewIds)
  }

  attachmentsFromIds(raw) {
    const ids = String(raw || "").split(",").filter(Boolean)
    const library = this.libraryValue || {}
    return ids.map((id) => {
      const item = library[id] || {}
      const kind = item.type === "video" ? "video" : item.type === "link" ? "link" : "file"
      return {
        id,
        kind,
        name: item.title || id,
        meta: item.domain || item.type || "",
        url: item.accessUrl || ""
      }
    })
  }

  useFormMaterials() {
    this.materialsKind = "form"
  }

  useReviewMaterials() {
    this.materialsKind = "review"
  }

  materialsBag() {
    const review = this.materialsKind === "review"
    return {
      items: review ? this.reviewAttachments : this.formAttachments,
      setItems: (items) => {
        if (review) this.reviewAttachments = items
        else this.formAttachments = items
      },
      video: this.optionalTarget(review ? "reviewVideoInput" : "videoInput"),
      file: this.optionalTarget(review ? "reviewFileInput" : "fileInput"),
      linkForm: this.optionalTarget(review ? "reviewLinkForm" : "linkForm"),
      linkUrl: this.optionalTarget(review ? "reviewLinkUrl" : "linkUrl"),
      linkTitle: this.optionalTarget(review ? "reviewLinkTitle" : "linkTitle"),
      linkError: this.optionalTarget(review ? "reviewLinkError" : "linkError"),
      error: this.optionalTarget(review ? "reviewMaterialsError" : "materialsError"),
      list: this.optionalTarget(review ? "reviewAttachmentList" : "attachmentList"),
      library: this.optionalTarget(review ? "reviewLibrary" : "library"),
      libraryList: this.optionalTarget(review ? "reviewLibraryList" : "libraryList")
    }
  }

  optionalTarget(name) {
    const flag = `has${name[0].toUpperCase()}${name.slice(1)}Target`
    if (!this[flag]) return null
    return this[`${name}Target`]
  }

  canAdd(count) {
    if (this.materialsBag().items.length + count <= 10) return true
    this.setMaterialsError(this.strings.too_many_files)
    return false
  }

  setMaterialsError(message) {
    const node = this.materialsBag().error
    if (!node) return
    node.textContent = message || ""
    node.hidden = !message
  }

  setLinkError(message) {
    const node = this.materialsBag().linkError
    if (!node) return
    node.textContent = message || ""
    node.hidden = !message
  }

  validUrl(value) {
    try {
      const url = new URL(value)
      return url.protocol === "http:" || url.protocol === "https:"
    } catch {
      return false
    }
  }

  linkHost(value) {
    try {
      return new URL(value).host
    } catch {
      return value
    }
  }

  fileLabel(file) {
    if (file.type?.includes("pdf")) return "PDF"
    if (file.type?.startsWith("image/")) return "Image"
    if (file.type?.startsWith("audio/")) return "Audio"
    return "File"
  }

  fileSize(bytes) {
    if (bytes < 1024) return `${bytes} B`
    if (bytes < 1048576) return `${Math.round(bytes / 1024)} KB`
    return `${(bytes / 1048576).toFixed(1)} MB`
  }

  formatDate(value) {
    const key = String(value || "").slice(0, 10)
    if (!key) return "—"
    const date = new Date(`${key}T00:00:00`)
    if (Number.isNaN(date.getTime())) return key
    const locale = String(this.localeValue).startsWith("ua") ? "uk-UA" : "en-US"
    return date.toLocaleDateString(locale, { month: "long", day: "numeric" })
  }

  todayKey() {
    return this.dateKey(new Date())
  }

  plusDays(days) {
    const date = new Date()
    date.setDate(date.getDate() + days)
    return this.dateKey(date)
  }

  dateKey(date) {
    const year = date.getFullYear()
    const month = String(date.getMonth() + 1).padStart(2, "0")
    const day = String(date.getDate()).padStart(2, "0")
    return `${year}-${month}-${day}`
  }

  initials(name) {
    const parts = String(name || "").split(/\s+/).filter(Boolean)
    if (!parts.length) return "ST"
    if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase()
    return `${parts[0][0]}${parts[1][0]}`.toUpperCase()
  }

  interpolate(template, vars = {}) {
    return String(template || "").replace(/%\{(\w+)\}/g, (_, key) => vars[key] ?? "")
  }

  escape(value) {
    return String(value ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
  }

  parseJson(raw) {
    try {
      return JSON.parse(raw)
    } catch {
      return null
    }
  }

  capitalize(value) {
    return value.charAt(0).toUpperCase() + value.slice(1)
  }
}

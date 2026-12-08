import { Controller } from "@hotwired/stimulus"
import { formatLessonMoney, formatMoney } from "../lib/money"

const CHARGE_DEFAULTS = {
  student_advance: "no_charge",
  student_late: "charge",
  student_no_show: "charge",
  teacher_cancelled: "no_charge",
  technical: "no_charge",
  emergency: "no_charge",
  other: "no_charge"
}

export default class extends Controller {
  static targets = [
    "attendance",
    "attendancePills",
    "groupAttendance",
    "duration",
    "teacherNote",
    "progressNote",
    "homeworkBtn",
    "financeBox",
    "financeAttendance",
    "financeCharge",
    "financeChargeNote",
    "financeBalanceWrap",
    "financeCurrent",
    "financeAfter",
    "financeGroupBalances",
    "financeEarns",
    "financeNegative",
    "negativeCheckWrap",
    "confirmNegative",
    "cancelReason",
    "cancelOtherWrap",
    "cancelOther",
    "cancelNote",
    "chargeCard",
    "chargeYesHint",
    "chargeSummaryText",
    "cancelStudentsWrap",
    "cancelStudents",
    "formError",
    "submit"
  ]

  static values = {
    lesson: Object,
    url: String,
    homeworkUrl: String,
    i18n: Object,
    showFinance: { type: Boolean, default: false },
    canManagePayments: { type: Boolean, default: false },
    charge: { type: String, default: "no_charge" }
  }

  connect() {
    this.homeworkIntent = "skip"
    this.chargeDecision = this.chargeValue || "no_charge"
    this.groupAttendance = {}
    this.cancelStudentCharge = {}
    this.saving = false
    this.onHomeworkCompleteRequest = (event) => {
      if (!this.hasDurationTarget || !this.urlValue) return
      event.detail.completer = () => this.persistCompletedForHomework()
    }
    window.addEventListener("homework:request-lesson-completion", this.onHomeworkCompleteRequest)
    this.onHomeworkAssigned = (event) => {
      const row = event.detail?.row
      const lessonId = String(this.lesson?.id || "")
      if (!row || String(row.lessonId || "") !== lessonId) return
      this.markHomeworkAssigned()
    }
    window.addEventListener("homework:assigned", this.onHomeworkAssigned)
    const students = Array.isArray(this.lesson.students) ? this.lesson.students : []
    const current = this.hasAttendanceTarget ? this.attendanceTarget.value : "attended"
    students.forEach((student) => {
      if (!student?.id) return
      this.groupAttendance[String(student.id)] = current
      this.cancelStudentCharge[String(student.id)] = this.chargeDecision === "charge" ? "charge" : "no_charge"
    })
    this.syncCancelReasonFields()
    this.syncCompleteFinance()
  }

  disconnect() {
    window.removeEventListener("homework:request-lesson-completion", this.onHomeworkCompleteRequest)
    window.removeEventListener("homework:assigned", this.onHomeworkAssigned)
  }

  t(key, vars = {}) {
    let text = this.i18nValue?.lessons?.[key] || this.i18nValue?.common?.[key] || key
    Object.entries(vars).forEach(([name, value]) => {
      text = text.replaceAll(`%{${name}}`, String(value))
    })
    return text
  }

  get lesson() {
    return this.lessonValue || {}
  }

  chooseAttendance(event) {
    const status = event.currentTarget.dataset.attendance || "attended"
    const studentId = event.currentTarget.dataset.studentId
    if (studentId) {
      this.groupAttendance[String(studentId)] = status
      event.currentTarget.parentElement?.querySelectorAll(".lessons-page__attendance-pill").forEach((button) => {
        button.classList.toggle("is-selected", button.dataset.attendance === status)
      })
      if (this.hasAttendanceTarget) this.attendanceTarget.value = this.resolvedAttendance()
    } else {
      if (this.hasAttendanceTarget) this.attendanceTarget.value = status
      Object.keys(this.groupAttendance).forEach((id) => {
        this.groupAttendance[id] = status
      })
      if (this.hasAttendancePillsTarget) {
        this.attendancePillsTarget.querySelectorAll("[data-attendance]").forEach((button) => {
          button.classList.toggle("is-selected", button.dataset.attendance === status)
        })
      }
    }
    this.syncCompleteFinance()
  }

  chooseHomework(event) {
    const choice = event.currentTarget.dataset.homework || "skip"
    if (choice === "create" && event.currentTarget.disabled) return
    this.homeworkIntent = choice
    this.homeworkBtnTargets.forEach((button) => {
      button.classList.toggle("is-selected", button.dataset.homework === this.homeworkIntent)
    })
    if (this.homeworkIntent === "create") {
      window.dispatchEvent(new CustomEvent("homework:open-from-lesson", {
        detail: { lesson: this.lesson, fromCompleteDialog: true },
        bubbles: true
      }))
    }
  }

  markHomeworkAssigned() {
    this.homeworkIntent = "skip"
    this.homeworkBtnTargets.forEach((button) => {
      button.hidden = true
    })
    const status = this.element.querySelector("[data-homework-status]")
    if (status) status.textContent = this.t("homework_assigned")
    const hint = this.element.querySelector(".lessons-page__homework-hint")
    if (hint) hint.hidden = true
  }

  resolvedAttendance() {
    const values = Object.values(this.groupAttendance)
    if (!values.length) return this.hasAttendanceTarget ? this.attendanceTarget.value : "attended"
    if (values.every((item) => item === values[0])) return values[0]
    if (values.includes("absent")) return "absent"
    if (values.includes("late")) return "late"
    if (values.includes("attended")) return "attended"
    return "excused"
  }

  studentChargeCents(student, attendance) {
    const status = this.groupAttendance[String(student.id)] || attendance || "attended"
    if (status === "excused") return 0
    const personal = Number(student.priceCents)
    if (Number.isFinite(personal)) return personal
    return Number(this.lesson.priceCents) || 0
  }

  previewCharge(attendance) {
    const rate = Number(this.lesson.priceCents) || 0
    const currency = this.lesson.currency || "UAH"
    const students = Array.isArray(this.lesson.students) ? this.lesson.students : []
    const group = students.length > 1 || Object.keys(this.groupAttendance).length > 1

    if (group) {
      let cents = 0
      let chargedCount = 0
      const lines = []
      students.forEach((student) => {
        const chargeCents = this.studentChargeCents(student, attendance)
        const name = student.name || this.t("student")
        if (chargeCents <= 0) {
          lines.push(`${name}: ${this.t("no_charge")}`)
          return
        }
        cents += chargeCents
        chargedCount += 1
        lines.push(`${name} ${formatMoney(chargeCents, currency)}`)
      })
      if (chargedCount === 0) {
        return { shouldCharge: false, cents: 0, currency, note: this.t("excused_no_charge"), label: this.t("no_charge") }
      }
      return { shouldCharge: true, cents, currency, note: lines.join("\n"), label: formatMoney(cents, currency) }
    }

    if (attendance === "excused") {
      return { shouldCharge: false, cents: 0, currency, note: this.t("excused_no_charge"), label: this.t("no_charge") }
    }
    const label = formatMoney(rate, currency)
    if (attendance === "absent") {
      return { shouldCharge: true, cents: rate, currency, note: this.t("absent_charge_policy"), label }
    }
    return { shouldCharge: true, cents: rate, currency, note: this.t("full_lesson_price"), label }
  }

  formatBalance(cents, currency) {
    const amount = formatMoney(Math.abs(cents), currency)
    if (cents > 0) return this.t("balance_credit", { amount })
    if (cents < 0) return this.t("balance_due", { amount })
    return amount
  }

  appendBalanceRow(dl, label, value) {
    const row = document.createElement("div")
    const dt = document.createElement("dt")
    dt.textContent = label
    const dd = document.createElement("dd")
    dd.textContent = value
    row.append(dt, dd)
    dl.appendChild(row)
  }

  renderGroupBalances(students, attendance, billing) {
    if (!this.hasFinanceGroupBalancesTarget) return { hasBalance: false, goesNegative: false }
    this.financeGroupBalancesTarget.replaceChildren()
    let hasBalance = false
    let goesNegative = false

    students.forEach((student) => {
      const raw = student?.balanceCents
      if (raw == null || raw === "") return
      hasBalance = true
      const chargeCents = billing.shouldCharge ? this.studentChargeCents(student, attendance) : 0
      const current = Number(raw)
      const after = current - chargeCents
      if (chargeCents > 0 && after < 0) goesNegative = true

      const block = document.createElement("div")
      block.className = "lessons-page__finance-student"
      const name = document.createElement("p")
      name.className = "lessons-page__finance-student-name"
      name.textContent = student.name || this.t("student")
      const dl = document.createElement("dl")
      dl.className = "lessons-page__complete-dl lessons-page__complete-dl--finance"
      this.appendBalanceRow(dl, this.t("lesson_charge_label").replace(/:\s*$/, ""), formatMoney(chargeCents, billing.currency))
      this.appendBalanceRow(dl, this.t("current_balance"), this.formatBalance(current, billing.currency))
      this.appendBalanceRow(dl, this.t("balance_after"), this.formatBalance(after, billing.currency))
      block.append(name, dl)
      this.financeGroupBalancesTarget.appendChild(block)
    })

    this.financeGroupBalancesTarget.hidden = !hasBalance
    return { hasBalance, goesNegative }
  }

  syncCompleteFinance() {
    if (!this.hasFinanceBoxTarget) return
    const attendance = this.resolvedAttendance()
    const billing = this.previewCharge(attendance)
    const students = Array.isArray(this.lesson.students) ? this.lesson.students : []
    const group = students.length > 1 || Object.keys(this.groupAttendance).length > 1
    const percent = Number(this.lesson.compensationPercent)
    const earnCents = Number.isFinite(percent) ? Math.round(billing.cents * (percent / 100)) : 0
    if (this.hasFinanceAttendanceTarget) {
      if (group) {
        this.financeAttendanceTarget.hidden = true
        this.financeAttendanceTarget.textContent = ""
      } else {
        const statusLabel = this.t(`attendance_${attendance}`)
        this.financeAttendanceTarget.hidden = false
        this.financeAttendanceTarget.textContent = this.t("attendance_status", { status: statusLabel })
      }
    }
    if (this.hasFinanceChargeTarget) this.financeChargeTarget.textContent = billing.label
    if (this.hasFinanceChargeNoteTarget) this.financeChargeNoteTarget.textContent = billing.note
    if (this.hasFinanceEarnsTarget) this.financeEarnsTarget.textContent = this.t("teacher_earns", { amount: formatMoney(earnCents, billing.currency) })

    let goesNegative = false
    if (group) {
      if (this.hasFinanceBalanceWrapTarget) this.financeBalanceWrapTarget.hidden = true
      const groupBalances = this.renderGroupBalances(students, attendance, billing)
      goesNegative = groupBalances.goesNegative
    } else {
      if (this.hasFinanceGroupBalancesTarget) {
        this.financeGroupBalancesTarget.hidden = true
        this.financeGroupBalancesTarget.replaceChildren()
      }
      const currentBalance = students[0]?.balanceCents
      const hasBalance = currentBalance != null && currentBalance !== ""
      const balanceAfter = hasBalance ? Number(currentBalance) - (billing.shouldCharge ? billing.cents : 0) : null
      if (this.hasFinanceBalanceWrapTarget) this.financeBalanceWrapTarget.hidden = !hasBalance
      if (hasBalance) {
        if (this.hasFinanceCurrentTarget) this.financeCurrentTarget.textContent = this.formatBalance(Number(currentBalance), billing.currency)
        if (this.hasFinanceAfterTarget) this.financeAfterTarget.textContent = this.formatBalance(balanceAfter, billing.currency)
      }
      goesNegative = billing.shouldCharge && hasBalance && balanceAfter < 0
    }

    if (this.hasFinanceNegativeTarget) this.financeNegativeTarget.hidden = !goesNegative
    if (this.hasNegativeCheckWrapTarget) this.negativeCheckWrapTarget.hidden = !goesNegative || !this.canManagePaymentsValue
    this.financeBoxTarget.hidden = !this.showFinanceValue
    if (this.hasSubmitTarget && this.hasDurationTarget) {
      const blocked = goesNegative && this.showFinanceValue && this.canManagePaymentsValue && !(this.hasConfirmNegativeTarget && this.confirmNegativeTarget.checked)
      this.submitTarget.disabled = blocked
      this.submitTarget.textContent = billing.shouldCharge
        ? this.t("complete_and_charge", { amount: billing.label })
        : this.t("complete_lesson")
    }
  }

  isGroupLesson() {
    const students = Array.isArray(this.lesson.students) ? this.lesson.students : []
    return this.lesson.type === "group" || students.length > 1
  }

  resetCancelStudentCharges(decision) {
    Object.keys(this.cancelStudentCharge).forEach((id) => {
      this.cancelStudentCharge[id] = decision
    })
  }

  syncCancelStudentPills() {
    if (!this.hasCancelStudentsTarget) return
    this.cancelStudentsTarget.querySelectorAll("[data-student-id][data-charge]").forEach((button) => {
      const id = String(button.dataset.studentId)
      button.classList.toggle("is-selected", this.cancelStudentCharge[id] === button.dataset.charge)
    })
  }

  cancelChargePreview() {
    const currency = this.lesson.currency || "UAH"
    const students = Array.isArray(this.lesson.students) ? this.lesson.students : []
    const rate = Number(this.lesson.priceCents) || 0
    const group = this.isGroupLesson()
    const lines = []
    let cents = 0

    if (!group || students.length === 0) {
      cents = rate
      return { cents, currency, label: formatMoney(cents, currency), note: "" }
    }

    students.forEach((student) => {
      const id = String(student.id)
      const name = student.name || this.t("student")
      if (this.cancelStudentCharge[id] !== "charge") {
        lines.push(`${name}: ${this.t("no_charge")}`)
        return
      }
      const personal = Number(student.priceCents)
      const amount = Number.isFinite(personal) ? personal : rate
      cents += amount
      lines.push(`${name} ${formatMoney(amount, currency)}`)
    })

    return { cents, currency, label: formatMoney(cents, currency), note: lines.join("\n") }
  }

  syncCancelReasonFields() {
    if (!this.hasCancelReasonTarget) return
    const other = this.cancelReasonTarget.value === "other"
    if (this.hasCancelOtherWrapTarget) this.cancelOtherWrapTarget.hidden = !other
    if (!other && this.hasCancelOtherTarget) this.cancelOtherTarget.value = ""
    this.chargeDecision = CHARGE_DEFAULTS[this.cancelReasonTarget.value] || "no_charge"
    this.resetCancelStudentCharges(this.chargeDecision)
    this.syncChargeFields()
  }

  chooseCharge(event) {
    this.chargeDecision = event.currentTarget.dataset.charge || "no_charge"
    this.resetCancelStudentCharges(this.chargeDecision)
    this.syncChargeFields()
  }

  chooseCancelStudentCharge(event) {
    const studentId = event.currentTarget.dataset.studentId
    if (!studentId) return
    this.cancelStudentCharge[String(studentId)] = event.currentTarget.dataset.charge || "no_charge"
    this.syncChargeFields()
  }

  syncChargeFields() {
    if (!this.hasChargeCardTarget) return
    const charging = this.chargeDecision === "charge"
    const preview = this.cancelChargePreview()
    const amount = charging ? preview.label : formatLessonMoney({ currency: this.lesson.currency }, 0)
    const zero = formatLessonMoney({ currency: this.lesson.currency }, 0)
    const group = this.isGroupLesson()
    this.chargeCardTargets.forEach((card) => {
      card.classList.toggle("is-selected", card.dataset.charge === (this.chargeDecision || "no_charge"))
    })
    if (this.hasCancelStudentsWrapTarget) this.cancelStudentsWrapTarget.hidden = !group || !charging
    this.syncCancelStudentPills()
    if (this.hasChargeYesHintTarget) {
      this.chargeYesHintTarget.textContent = group
        ? preview.label
        : formatLessonMoney(this.lesson)
    }
    if (this.hasChargeSummaryTextTarget) {
      if (!charging) {
        this.chargeSummaryTextTarget.textContent = `${this.t("balance_unchanged")}\n${this.t("amount_charged", { amount: zero })}`
      } else if (group && preview.note) {
        this.chargeSummaryTextTarget.textContent = `${preview.note}\n${this.t("amount_charged", { amount })}`
      } else {
        this.chargeSummaryTextTarget.textContent = this.t("amount_charged", { amount })
      }
    }
    if (this.hasSubmitTarget) {
      this.submitTarget.textContent = charging
        ? this.t("cancel_and_charge", { amount })
        : this.t("cancel_without_charge")
    }
  }

  submitComplete() {
    const duration = this.hasDurationTarget ? Number(this.durationTarget.value) : 0
    if (!Number.isInteger(duration) || duration <= 0) {
      this.showError(this.t("duration_blank"))
      this.durationTarget?.focus()
      return
    }
    this.persist("completed")
  }

  async persistCompletedForHomework() {
    const duration = this.hasDurationTarget ? Number(this.durationTarget.value) : 0
    if (!Number.isInteger(duration) || duration <= 0) {
      throw new Error(this.t("duration_blank"))
    }
    if (!this.urlValue || this.saving) {
      throw new Error(this.t("save_failed"))
    }
    this.saving = true
    this.showError("")
    try {
      const response = await fetch(this.urlValue, {
        method: "PATCH",
        credentials: "same-origin",
        headers: this.apiHeaders(),
        body: JSON.stringify(this.outcomePayload("completed"))
      })
      const data = await response.json().catch(() => ({}))
      if (!response.ok) {
        const message = Array.isArray(data.errors) ? data.errors.filter(Boolean).join(" ") : (data.error || this.t("save_failed"))
        throw new Error(message || this.t("save_failed"))
      }
      this.homeworkIntent = "skip"
      return data
    } finally {
      this.saving = false
      if (this.hasSubmitTarget) this.syncCompleteFinance()
    }
  }

  submitCancel() {
    const reason = this.cancelReasonLabel()
    if (!reason) {
      const other = this.hasCancelReasonTarget && this.cancelReasonTarget.value === "other"
      this.showError(this.t(other ? "describe_reason_blank" : "cancel_reason_blank"))
      if (other) this.cancelOtherTarget?.focus()
      else this.cancelReasonTarget?.focus()
      return
    }
    this.persist("cancelled")
  }

  cancelReasonLabel() {
    if (!this.hasCancelReasonTarget) return ""
    if (this.cancelReasonTarget.value === "other") return this.hasCancelOtherTarget ? this.cancelOtherTarget.value.trim() : ""
    return (this.cancelReasonTarget.selectedOptions?.[0]?.text || "").trim()
  }

  outcomePayload(outcome) {
    const payload = { outcome }
    if (outcome === "cancelled") {
      const notes = [this.cancelReasonLabel(), this.hasCancelNoteTarget ? this.cancelNoteTarget.value.trim() : ""].filter(Boolean).join("\n\n")
      if (notes) payload.notes = notes
      if (this.hasCancelReasonTarget) payload.reasonCode = this.cancelReasonTarget.value
      if (this.hasCancelOtherTarget) payload.otherReasonText = this.cancelOtherTarget.value.trim()
      if (this.hasCancelNoteTarget) payload.cancellationNote = this.cancelNoteTarget.value.trim()
      payload.chargeDecision = this.chargeDecision || "no_charge"
      if (this.chargeDecision === "charge" && this.isGroupLesson()) {
        const map = {}
        Object.entries(this.cancelStudentCharge || {}).forEach(([id, decision]) => {
          map[String(id)] = decision === "charge" ? "absent" : "excused"
        })
        if (this.hasCancelStudentsTarget) {
          this.cancelStudentsTarget.querySelectorAll(".is-selected[data-student-id]").forEach((button) => {
            map[String(button.dataset.studentId)] = button.dataset.charge === "charge" ? "absent" : "excused"
          })
        }
        if (Object.keys(map).length) payload.studentAttendances = map
      }
      return payload
    }
    if (outcome !== "completed") return payload
    if (this.hasAttendanceTarget) payload.attendance = this.attendanceTarget.value
    if (Object.keys(this.groupAttendance).length) payload.studentAttendances = { ...this.groupAttendance }
    if (this.hasDurationTarget) payload.actualDurationMinutes = Number(this.durationTarget.value)
    if (this.hasTeacherNoteTarget) payload.teacherNote = this.teacherNoteTarget.value
    if (this.hasProgressNoteTarget) payload.studentProgressNote = this.progressNoteTarget.value
    return payload
  }

  async persist(outcome) {
    if (!this.urlValue || this.saving) return
    this.saving = true
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = true
      if (outcome === "completed") this.submitTarget.textContent = this.t("complete_saving")
    }
    this.showError("")
    try {
      const response = await fetch(this.urlValue, {
        method: "PATCH",
        credentials: "same-origin",
        headers: this.apiHeaders(),
        body: JSON.stringify(this.outcomePayload(outcome))
      })
      const data = await response.json().catch(() => ({}))
      if (!response.ok) {
        const message = Array.isArray(data.errors) ? data.errors.filter(Boolean).join(" ") : (data.error || this.t("save_failed"))
        throw new Error(message || this.t("save_failed"))
      }
      window.location.reload()
    } catch (error) {
      this.showError(error.message || this.t("save_failed"))
      this.saving = false
      if (outcome === "completed") this.syncCompleteFinance()
      else this.syncChargeFields()
      if (this.hasSubmitTarget) this.submitTarget.disabled = false
    }
  }

  showError(message) {
    if (!this.hasFormErrorTarget) return
    this.formErrorTarget.hidden = !message
    this.formErrorTarget.textContent = message || ""
  }

  apiHeaders() {
    const headers = { Accept: "application/json", "Content-Type": "application/json" }
    const token = document.querySelector('meta[name="csrf-token"]')?.getAttribute("content")
    if (token) headers["X-CSRF-Token"] = token
    return headers
  }
}

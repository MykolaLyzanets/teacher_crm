import { Controller } from "@hotwired/stimulus"

const COLLAPSE_KEY = "danlio.sidebar.collapsed"

export default class extends Controller {
  static targets = ["drawer", "sidebar", "collapseIcon"]

  connect() {
    this.applyCollapsed(this.readCollapsed())
  }

  open() {
    this.drawerTarget.hidden = false
    document.body.classList.add("nav-open")
  }

  close() {
    this.drawerTarget.hidden = true
    document.body.classList.remove("nav-open")
  }

  toggleCollapse() {
    const next = !this.element.classList.contains("is-sidebar-collapsed")
    this.persistCollapsed(next)
    this.applyCollapsed(next)
  }

  readCollapsed() {
    try {
      return window.localStorage.getItem(COLLAPSE_KEY) === "1"
    } catch {
      return false
    }
  }

  persistCollapsed(collapsed) {
    try {
      window.localStorage.setItem(COLLAPSE_KEY, collapsed ? "1" : "0")
    } catch {
      // ignore quota / private mode
    }
  }

  applyCollapsed(collapsed) {
    this.element.classList.toggle("is-sidebar-collapsed", collapsed)
    document.documentElement.classList.toggle("sidebar-collapsed-boot", collapsed)

    if (this.hasCollapseIconTarget) {
      this.collapseIconTargets.forEach((el) => {
        const expand = el.dataset.collapseIcon === "expand"
        el.hidden = collapsed ? !expand : expand
      })
    }

    const btn = this.element.querySelector("[data-app-shell-collapse-btn]")
    if (btn) {
      btn.setAttribute(
        "aria-label",
        collapsed ? btn.dataset.labelExpand : btn.dataset.labelCollapse
      )
    }
  }
}

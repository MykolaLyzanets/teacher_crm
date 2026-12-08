import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["ask", "confirm"]

  ask(event) {
    event.preventDefault()
    if (this.hasAskTarget) this.askTarget.hidden = true
    if (this.hasConfirmTarget) this.confirmTarget.hidden = false
  }

  cancel(event) {
    event.preventDefault()
    if (this.hasConfirmTarget) this.confirmTarget.hidden = true
    if (this.hasAskTarget) this.askTarget.hidden = false
  }
}

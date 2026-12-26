import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "button", "label"]

  connect() {
    this.buttonTarget.hidden = false
  }

  toggle() {
    this.setVisible(this.inputTarget.type === "password")
  }

  clear() {
    this.setVisible(false)
    this.inputTarget.value = ""
    this.buttonTarget.hidden = true
  }

  setVisible(visible) {
    this.inputTarget.type = visible ? "text" : "password"
    this.labelTarget.textContent = visible ? "Hide" : "Show"
  }
}

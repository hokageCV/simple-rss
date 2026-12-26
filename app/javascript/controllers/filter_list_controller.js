import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["query", "row", "empty"]

  connect() {
    this.filter()
  }

  filter() {
    const query = this.queryTarget.value.trim().toLowerCase()
    for (const row of this.rowTargets) {
      row.hidden = !row.textContent.toLowerCase().includes(query)
    }
    this.emptyTarget.hidden = this.rowTargets.some(row => !row.hidden)
    this.dispatch("filtered")
  }
}

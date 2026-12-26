import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["link"]

  connect() {
    this.syncCurrent()
  }

  syncCurrent() {
    const hash = window.location.hash
    const location = hash === "#import-opml" ? "#data" : hash || "#account"

    for (const link of this.linkTargets) {
      if (link.hash === location) {
        link.setAttribute("aria-current", "location")
      } else {
        link.removeAttribute("aria-current")
      }
    }
  }
}

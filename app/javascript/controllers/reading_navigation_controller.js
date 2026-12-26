import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  move(event) {
    if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return

    const direction = ["ArrowUp", "ArrowDown"].indexOf(event.key)
    if (direction < 0) return

    const selector = "[data-reading-link]"
    if (!event.target.matches(selector)) return

    const links = [...this.element.querySelectorAll(selector)]
    const next = links[links.indexOf(event.target) + (direction === 0 ? -1 : 1)]
    if (!next) return

    event.preventDefault()
    next.focus()
  }
}

import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sentinel"]
  static values = { url: String }

  connect() {
    if (this.element.dataset.status !== "unread") return

    this.observer = new IntersectionObserver(entries => {
      if (entries.some(entry => entry.isIntersecting)) this.markAsRead()
    }, { threshold: 1 })
    this.observer.observe(this.sentinelTarget)
  }

  disconnect() {
    this.stopWatching()
  }

  stopWatching() {
    this.observer?.disconnect()
  }

  async markAsRead() {
    if (this.pending) return

    const status = this.element.querySelector("[id^='status_text_article_']")
    if (status?.textContent.trim() === "Read") {
      this.stopWatching()
      return
    }

    this.pending = true
    try {
      const response = await fetch(this.urlValue, {
        method: "PATCH",
        headers: {
          Accept: "text/vnd.turbo-stream.html",
          "X-CSRF-Token": document.querySelector("meta[name='csrf-token']").content
        },
        body: new URLSearchParams({ status: "read", automatic: "true" })
      })
      if (response.ok) {
        this.stopWatching()
        this.element.dataset.status = "read"
        if (this.element.isConnected) Turbo.renderStreamMessage(await response.text())
      }
    } catch (error) {
      console.error("Error marking article as read:", error)
    } finally {
      this.pending = false
    }
  }
}

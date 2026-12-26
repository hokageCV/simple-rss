import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["checkbox", "selectAll", "count", "generateBtn", "result", "output", "copyBtn", "copyStatus"]

  connect() {
    this.updateSelection()
  }

  get visibleCheckboxes() {
    return this.checkboxTargets.filter(checkbox => !checkbox.closest("[hidden]"))
  }

  toggleAll(event) {
    for (const checkbox of this.visibleCheckboxes) {
      checkbox.checked = event.target.checked
    }
    this.updateSelection()
  }

  syncSelectAll() {
    const visible = this.visibleCheckboxes
    const checked = visible.filter(checkbox => checkbox.checked).length
    this.selectAllTarget.disabled = visible.length === 0
    this.selectAllTarget.checked = checked > 0 && checked === visible.length
    this.selectAllTarget.indeterminate = checked > 0 && checked < visible.length
  }

  updateSelection() {
    const selected = this.checkboxTargets.filter(checkbox => checkbox.checked).length
    this.countTarget.textContent = `${selected} selected`
    this.generateBtnTarget.disabled = selected === 0
    this.resultTarget.hidden = true
    this.syncSelectAll()
  }

  generate() {
    const urls = this.checkboxTargets.filter(checkbox => checkbox.checked).map(checkbox => checkbox.value)
    if (urls.length === 0) return

    this.outputTarget.value = urls.join("\n")
    this.copyBtnTarget.textContent = "Copy"
    this.copyStatusTarget.textContent = ""
    this.resultTarget.hidden = false
    this.outputTarget.focus()
    this.outputTarget.select()
  }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.outputTarget.value)
      this.copyBtnTarget.textContent = "Copied!"
      this.copyStatusTarget.textContent = "Links copied to the clipboard."
    } catch {
      this.outputTarget.focus()
      this.outputTarget.select()
      this.copyStatusTarget.textContent = "Could not copy automatically. Copy the selected links manually."
    }
  }
}

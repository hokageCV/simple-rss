import { Controller } from '@hotwired/stimulus'

export default class extends Controller {
  static targets = ['drawer', 'openButton', 'desktop', 'collapseButton']

  openDrawer() {
    this.drawerTarget.showModal()
    this.openButtonTarget.setAttribute('aria-expanded', 'true')
  }

  closeDrawer() {
    if (!this.drawerTarget.open) return

    this.drawerTarget.close()
    this.drawerClosed()
  }

  drawerClosed() {
    this.openButtonTarget.setAttribute('aria-expanded', this.drawerTarget.open)
  }

  dismissBackdrop(event) {
    if (event.target === this.drawerTarget) this.closeDrawer()
  }

  resize() {
    if (!this.openButtonTarget.getClientRects().length) this.closeDrawer()
  }

  toggleDesktop() {
    const collapsed = this.desktopTarget.dataset.collapsed !== 'true'
    this.desktopTarget.dataset.collapsed = collapsed
    this.collapseButtonTarget.setAttribute('aria-pressed', collapsed)
    document.cookie = `sidebar_expanded=${collapsed}; path=/; SameSite=Lax`
  }

  toggleShortcut(event) {
    if (!this.collapseButtonTarget.getClientRects().length) return

    event.preventDefault()
    this.toggleDesktop()
  }
}

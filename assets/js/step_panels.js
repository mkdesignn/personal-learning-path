// The study plan and the debate of a step open from buttons side by side, and
// show below them one at a time. Each button is a link the server understands
// (?plan=3, ?debate=3), so without JavaScript it still opens its panel. Here
// the click opens it in place instead, closes the other one on that step, and
// a second click closes it again.

const toggle = tab => {
  const panel = document.getElementById(tab.getAttribute("aria-controls"))
  if (!panel) return
  const opening = panel.hidden

  tab.parentElement.querySelectorAll("[data-panel-tab]").forEach(other => {
    other.setAttribute("aria-expanded", "false")
    const otherPanel = document.getElementById(other.getAttribute("aria-controls"))
    if (otherPanel) otherPanel.hidden = true
  })

  panel.hidden = !opening
  tab.setAttribute("aria-expanded", String(opening))
}

export const initStepPanels = () => {
  document.querySelectorAll("[data-panel-tab]").forEach(tab => {
    tab.addEventListener("click", event => {
      // Let a new tab or window open as a link would.
      if (event.metaKey || event.ctrlKey || event.shiftKey || event.button !== 0) return
      event.preventDefault()
      toggle(tab)
    })
  })
}

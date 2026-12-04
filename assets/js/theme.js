// The light, dark and system buttons in Layouts.theme_toggle/1. The script in
// root.html.heex listens for "phx:set-theme" and switches the theme. The
// generated toggle sends that event through LiveView, which this app does not
// use, so the clicks are wired here.
export const initThemeToggle = () => {
  document.querySelectorAll("[data-phx-theme]").forEach(button =>
    button.addEventListener("click", () =>
      button.dispatchEvent(new Event("phx:set-theme", {bubbles: true})),
    ),
  )
}

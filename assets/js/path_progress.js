// Keeps the path page steady when a step is marked as done or undone, and the
// profile page steady when a gap is added or removed.
// The form posts and the page reloads, which would put you back at the top.
// Instead the scroll position is saved before the post, put back at once after
// the reload, and then the page glides to the step to work on next, or to the
// study plan that was just written.
//
// Asking Gemini for a plan can take a few seconds, so those buttons show a
// spinner and can't be pressed twice.

const KEY = "learning-path:scroll"

export const initPathProgress = () => {
  document.querySelectorAll("form[data-keep-scroll]").forEach(form => {
    form.addEventListener("submit", () => sessionStorage.setItem(KEY, String(window.scrollY)))
  })

  document.querySelectorAll("form[data-busy]").forEach(form => {
    form.addEventListener("submit", event => {
      const button = form.querySelector("button")
      if (button.disabled) return event.preventDefault()
      button.disabled = true
      button.setAttribute("aria-busy", "true")
      form.querySelector("[data-busy-icon]")?.classList.add("hidden")
      form.querySelector("[data-busy-spinner]")?.classList.remove("hidden")
      form.querySelector("[data-busy-label]").textContent = form.dataset.busy
    })
  })

  const saved = sessionStorage.getItem(KEY)
  if (saved === null) return
  sessionStorage.removeItem(KEY)

  window.scrollTo({top: Number(saved), behavior: "instant"})
  // On the profile page, staying in place is enough.
  if (!document.getElementById("path-line")) return

  const plan = new URLSearchParams(location.search).get("plan")
  const next = plan
    ? document.getElementById(`plan-${plan}`)
    : document.querySelector('#path-line [data-status="next"]')
  if (!next) return

  const box = next.getBoundingClientRect()
  const inView = box.top >= 80 && box.bottom <= window.innerHeight - 40
  // A plan taller than the screen is in view once its top is.
  const planTopInView = plan && box.top >= 80 && box.top <= window.innerHeight / 2
  if (inView || planTopInView) return

  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches
  // Wait a moment so the change on the step just ticked is seen first.
  setTimeout(() => {
    next.scrollIntoView({behavior: reduced ? "instant" : "smooth", block: plan ? "start" : "center"})
  }, reduced ? 0 : 450)
}

// Keeps the path page steady when a step is marked as done or undone.
// The form posts and the page reloads, which would put you back at the top.
// Instead the scroll position is saved before the post, put back at once after
// the reload, and then the page glides to the step to work on next.

const KEY = "learning-path:scroll"

export const initPathProgress = () => {
  document.querySelectorAll("form[data-keep-scroll]").forEach(form => {
    form.addEventListener("submit", () => sessionStorage.setItem(KEY, String(window.scrollY)))
  })

  const saved = sessionStorage.getItem(KEY)
  if (saved === null || !document.getElementById("path-line")) return
  sessionStorage.removeItem(KEY)

  window.scrollTo({top: Number(saved), behavior: "instant"})

  const next = document.querySelector('#path-line [data-status="next"]')
  if (!next) return

  const box = next.getBoundingClientRect()
  const inView = box.top >= 80 && box.bottom <= window.innerHeight - 40
  if (inView) return

  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches
  // Wait a moment so the change on the step just ticked is seen first.
  setTimeout(() => {
    next.scrollIntoView({behavior: reduced ? "instant" : "smooth", block: "center"})
  }, reduced ? 0 : 450)
}

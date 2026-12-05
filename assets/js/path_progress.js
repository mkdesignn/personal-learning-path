// Keeps the path page steady when a step is marked as done or undone, and the
// profile page steady when a gap is added or removed.
// The form posts and the page reloads, which would put you back at the top.
// Keeping the same scroll number is not enough either: adding a gap puts new
// stops on the line above the form, which pushes everything down. So before
// the post we note where the form you used sits on screen, and where the other
// elements with an id on screen sit. After the reload the first of them that
// still exists is put back at the same spot, so nothing moves under you.
// Folded sections marked data-reopen that were open are opened again first. Then
// the path page glides to the step to work on next, or to the study plan or
// answer to your case that was just written.
//
// Asking the AI for a plan can take a few seconds, so those buttons show a
// spinner and can't be pressed twice.

const KEY = "learning-path:scroll"

// The form first, then every element with an id that is on screen, each with
// its distance from the top of the window.
const placesOnScreen = form => {
  const onScreen = Array.from(document.querySelectorAll("main [id]")).filter(el => {
    const {top, height} = el.getBoundingClientRect()
    return height > 0 && top >= 0 && top <= window.innerHeight
  })
  // The form's own parents with an id come next: if the form is folded away
  // after the reload, its box still marks the place.
  const parents = []
  for (let el = form.parentElement; el && el !== document.body; el = el.parentElement) parents.push(el)
  const anchors = [form, ...parents, ...onScreen].filter(el => el.id)
  return {
    y: window.scrollY,
    // Only sections that ask for it (data-reopen), like the list of skills to
    // add. A study plan open on a step just marked done should fold away.
    open: Array.from(document.querySelectorAll("main details[data-reopen][open][id]"), el => el.id),
    anchors: anchors.slice(0, 40).map(el => [el.id, el.getBoundingClientRect().top]),
  }
}

const putBack = saved => {
  let place
  try {
    place = JSON.parse(saved)
  } catch {
    return
  }
  // Open again what was open, like the list of skills to add, so the page has
  // the same shape and you can go on where you were.
  for (const id of place.open || []) {
    const el = document.getElementById(id)
    if (el) el.open = true
  }
  for (const [id, top] of place.anchors || []) {
    const el = document.getElementById(id)
    // Folded away (inside a closed <details>): it has no place on screen.
    if (!el || el.getClientRects().length === 0) continue
    window.scrollTo({top: window.scrollY + el.getBoundingClientRect().top - top, behavior: "instant"})
    return
  }
  window.scrollTo({top: Number(place.y) || 0, behavior: "instant"})
}

export const initPathProgress = () => {
  document.querySelectorAll("form[data-keep-scroll]").forEach(form => {
    form.addEventListener("submit", () => sessionStorage.setItem(KEY, JSON.stringify(placesOnScreen(form))))
  })

  document.querySelectorAll("form[data-busy]").forEach(form => {
    form.addEventListener("submit", event => {
      const button = form.querySelector("button")
      // Not `disabled`: that would fade the button just as it shows it is
      // working. aria-busy marks it, and a second press is ignored.
      if (button.getAttribute("aria-busy") === "true") return event.preventDefault()
      button.setAttribute("aria-busy", "true")
      form.querySelector("[data-busy-icon]")?.classList.add("hidden")
      form.querySelector("[data-busy-spinner]")?.classList.remove("hidden")
      form.querySelector("[data-busy-label]").textContent = form.dataset.busy
    })
  })

  const saved = sessionStorage.getItem(KEY)
  if (saved === null) return
  sessionStorage.removeItem(KEY)

  putBack(saved)
  // On the profile page, staying in place is enough.
  if (!document.getElementById("path-line")) return

  // After a study plan or an answer to your case, stay with that step. Only
  // after ticking a step does the page move on to the next one.
  const params = new URLSearchParams(location.search)
  const plan = params.get("plan")
  const debate = params.get("debate")
  const answer = plan
    ? document.getElementById(`plan-${plan}`)
    : debate && document.getElementById(`debate-${debate}`)
  const next = answer || document.querySelector('#path-line [data-status="next"]')
  if (!next) return

  const box = next.getBoundingClientRect()
  const inView = box.top >= 80 && box.bottom <= window.innerHeight - 40
  // A plan or answer taller than the screen is in view once its top is.
  const topInView = answer && box.top >= 80 && box.top <= window.innerHeight / 2
  if (inView || topInView) return

  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches
  // Wait a moment so the change on the step just ticked is seen first.
  setTimeout(() => {
    next.scrollIntoView({behavior: reduced ? "instant" : "smooth", block: answer ? "start" : "center"})
  }, reduced ? 0 : 450)
}

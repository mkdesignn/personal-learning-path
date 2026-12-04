// Closes notifications from Layouts.flash_group/1 on their own.
// The timer bar's CSS animation sets the delay (4s for info, 7s for errors), so
// hovering pauses both the bar and the countdown. Clicking the x closes at once.

const close = flash => {
  if (flash.dataset.closing) return
  flash.dataset.closing = "true"
  flash.classList.add("opacity-0", "translate-x-4")
  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches
  setTimeout(() => flash.remove(), reduced ? 0 : 300)
}

export const initFlashes = () => {
  document.querySelectorAll("[data-flash]").forEach(flash => {
    flash.querySelector("[data-flash-timer]")?.addEventListener("animationend", () => close(flash))
    flash.querySelector("[data-flash-close]")?.addEventListener("click", () => close(flash))
  })
}

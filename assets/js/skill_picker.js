// Search and selected count for the skill cards in ProfileHTML.skill_picker/1.
// The cards are plain checkboxes, so the form still works without this file.

const filterCards = (picker, query) => {
  const words = query.trim().toLowerCase().split(/\s+/).filter(Boolean)
  let shown = 0

  picker.querySelectorAll("[data-skill-card]").forEach(card => {
    const text = card.dataset.search
    const match = words.every(word => text.includes(word))
    card.hidden = !match
    if (match) shown++
  })

  picker.querySelector("[data-skill-empty]").hidden = shown > 0
}

const updateCount = picker => {
  const count = picker.querySelectorAll("input[type=checkbox]:checked").length
  picker.querySelector("[data-selected-count]").textContent = `${count} selected`
}

export const initSkillPickers = () => {
  document.querySelectorAll("[data-skill-picker]").forEach(picker => {
    const search = picker.querySelector("[data-skill-search]")

    search.addEventListener("input", () => filterCards(picker, search.value))
    // Enter in the search box should not submit the whole form.
    search.addEventListener("keydown", e => { if (e.key === "Enter") e.preventDefault() })
    picker.addEventListener("change", () => updateCount(picker))
  })
}

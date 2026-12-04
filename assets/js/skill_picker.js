// Search and selected count for the skill cards in ProfileHTML.skill_picker/1.
// The cards are plain checkboxes, so the form still works without this file.
//
// Each card has `data-terms` (its name and aliases, split by "|") and
// `data-parent` (the skill it builds on). Search ignores case, punctuation and
// spaces ("Vue JS", "vue.js" and "vuejs" are the same), drops a version number
// at the end ("vue3", "html5"), and allows small typos ("kubernets").
// Better matches are shown first.

// "C#" and "C++" must stay apart from "C" once punctuation is gone.
const normalize = text =>
  text
    .toLowerCase()
    .normalize("NFKD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/#/g, "sharp")
    .replace(/\+/g, "plus")
    .replace(/[^a-z0-9]/g, "")

// "vue3" -> "vue". "s3" stays as it is, since "s" alone means nothing.
const withoutVersion = word => {
  const stripped = word.replace(/\d+$/, "")
  return stripped.length >= 2 && stripped !== word ? stripped : null
}

const editDistance = (a, b) => {
  let previous = Array.from({length: b.length + 1}, (_, i) => i)

  for (let i = 1; i <= a.length; i++) {
    const current = [i]
    for (let j = 1; j <= b.length; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1
      current[j] = Math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
    }
    previous = current
  }

  return previous[b.length]
}

// Short words would match almost anything with a typo allowed.
const closeEnough = (word, term) => {
  if (word.length < 4) return false
  const allowed = word.length >= 7 ? 2 : 1
  return (
    editDistance(word, term) <= allowed ||
    (word.length < term.length && editDistance(word, term.slice(0, word.length)) <= allowed)
  )
}

// Lower is better: 0 exact, 1 start of a term, 2 inside a term, 4 typo. null is no match.
// One or two letters only match the start of a term: "s3" should not find "MS 365".
const scoreWord = (word, terms) => {
  const variants = [[word, 0]]
  const stripped = withoutVersion(word)
  if (stripped) variants.push([stripped, 0.5])

  let best = null
  for (const [variant, extra] of variants) {
    for (const term of terms) {
      let score = null
      if (term === variant) score = 0
      else if (term.startsWith(variant)) score = 1
      else if (variant.length >= 3 && term.includes(variant)) score = 2
      else if (closeEnough(variant, term)) score = 4

      if (score !== null && (best === null || score + extra < best)) best = score + extra
    }
  }
  return best
}

// A match on the skill itself ranks above a match on the skill it builds on,
// so "python" shows Python before Django and Flask.
const PARENT_PENALTY = 3

const scoreTerms = (word, own, parent) => {
  const ownScore = scoreWord(word, own)
  const parentScore = parent ? scoreWord(word, [parent]) : null
  const scores = [ownScore, parentScore === null ? null : parentScore + PARENT_PENALTY]
  const found = scores.filter(score => score !== null)
  return found.length ? Math.min(...found) : null
}

// The whole query first, so "react native" can match "React Native".
// Otherwise every word has to match something.
const scoreCard = (card, query) => {
  const own = card.dataset.terms.split("|").map(normalize)
  const parent = card.dataset.parent ? normalize(card.dataset.parent) : null

  const whole = scoreTerms(normalize(query), own, parent)
  if (whole !== null) return whole

  const words = query.split(/\s+/).map(normalize).filter(Boolean)
  let worst = 0
  for (const word of words) {
    const score = scoreTerms(word, own, parent)
    if (score === null) return null
    worst = Math.max(worst, score)
  }
  return worst
}

// Shows the cards that match the search and are not left out (see `excludeKnown`).
const filterCards = picker => {
  const query = picker.querySelector("[data-skill-search]").value
  const searching = normalize(query) !== ""
  let shown = 0

  picker.querySelectorAll("[data-skill-card]").forEach(card => {
    const score = card.dataset.excluded ? null : searching ? scoreCard(card, query) : 0
    card.hidden = score === null
    card.style.order = searching && score !== null ? Math.round(score * 2) : ""
    if (score !== null) shown++
  })

  picker.querySelector("[data-skill-empty]").hidden = shown > 0
}

const updateCount = picker => {
  const counter = picker.querySelector("[data-selected-count]")
  if (!counter) return
  const count = picker.querySelectorAll("input[type=checkbox]:checked").length
  counter.textContent = `${count} selected`
}

// The card shown first: the lowest search order, then the first on the page.
const bestCard = picker => {
  const shown = Array.from(picker.querySelectorAll("[data-skill-card]")).filter(card => !card.hidden)
  return shown.reduce(
    (best, card) => (!best || Number(card.style.order || 0) < Number(best.style.order || 0) ? card : best),
    null,
  )
}

// A goal can't be a skill you already know: skills ticked in `source` are
// unticked and hidden in `picker`. The server checks this too.
const excludeKnown = (picker, source) => {
  const known = new Set(
    Array.from(source.querySelectorAll("input[type=checkbox]:checked"), input => input.value),
  )

  picker.querySelectorAll("[data-skill-card]").forEach(card => {
    const input = card.querySelector("input[type=checkbox]")
    const excluded = known.has(input.value)
    if (excluded) input.checked = false
    if (excluded) card.dataset.excluded = "true"
    else delete card.dataset.excluded
  })

  filterCards(picker)
  updateCount(picker)
}

export const initSkillPickers = () => {
  document.querySelectorAll("[data-skill-picker]").forEach(picker => {
    const search = picker.querySelector("[data-skill-search]")
    const scroll = picker.querySelector("[data-skill-scroll]")

    search.addEventListener("input", () => {
      filterCards(picker)
      scroll.scrollTop = 0
    })
    // Enter in the search box should not submit the whole form. In a picker
    // where each card is a button (data-pick-one), it picks the best match.
    search.addEventListener("keydown", e => {
      if (e.key !== "Enter") return
      e.preventDefault()
      const best = "pickOne" in picker.dataset && normalize(search.value) !== "" && bestCard(picker)
      if (best) best.click()
    })
    picker.addEventListener("change", () => updateCount(picker))

    // Folded behind a button: put the cursor in the search box on opening.
    const folder = picker.closest("details")
    folder?.addEventListener("toggle", () => {
      if (folder.open) search.focus({preventScroll: true})
    })

    const source = picker.dataset.excludes && document.getElementById(picker.dataset.excludes)
    if (source) {
      source.addEventListener("change", () => excludeKnown(picker, source))
      excludeKnown(picker, source)
    }
  })
}

// A level row for a skill ticked on the page, copied from the <template> in
// ProfileHTML.skill_levels/1, with the skill's id, name and logo filled in.
const newLevelRow = (levels, card) => {
  const id = card.querySelector("input[type=checkbox]").value
  const name = card.querySelector("[data-card-name]").textContent.trim()
  const template = levels.querySelector("template[data-level-template]")
  const row = template.content.firstElementChild.cloneNode(true)

  row.id = `level-row-${id}`
  row.dataset.levelRow = id
  row.querySelectorAll("[name]").forEach(input => (input.name = input.name.replace("__ID__", id)))
  row.querySelectorAll("[aria-label]").forEach(el =>
    el.setAttribute("aria-label", el.getAttribute("aria-label").replace("__NAME__", name)),
  )
  row.querySelector("[data-level-name]").textContent = name
  row.querySelector("[data-level-icon]").replaceChildren(card.querySelector("[data-skill-icon]").cloneNode(true))
  return row
}

// One row for each skill ticked in the picker, in the order they were ticked.
// Unticking drops the row, so its level is not sent with the form.
const syncLevels = (levels, source) => {
  const list = levels.querySelector("[data-levels-list]")
  const ticked = new Set()

  source.querySelectorAll("input[type=checkbox]:checked").forEach(box => {
    ticked.add(box.value)
    if (!list.querySelector(`[data-level-row="${box.value}"]`)) {
      list.append(newLevelRow(levels, box.closest("[data-skill-card]")))
    }
  })
  list.querySelectorAll("[data-level-row]").forEach(row => {
    if (!ticked.has(row.dataset.levelRow)) row.remove()
  })

  levels.querySelector("[data-levels-empty]").hidden = ticked.size > 0
  list.hidden = ticked.size === 0
}

export const initSkillLevels = () => {
  document.querySelectorAll("[data-skill-levels]").forEach(levels => {
    const source = document.getElementById(levels.dataset.skillLevels)
    if (!source) return
    source.addEventListener("change", () => syncLevels(levels, source))
    syncLevels(levels, source)
  })
}

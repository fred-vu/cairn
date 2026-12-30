export function showSaveError(form, message) {
  if (!form.isConnected) return

  // A menu can close as soon as its button is pressed. Keep the message
  // outside it, and inside the drawer when it covers the page header.
  const drawer = form.closest("#card_drawer")
  const menu = drawer && form.closest("details")
  let container = form
  if (!drawer) container = document.querySelector(".site-header")
  if (menu) container = drawer.querySelector(".card-page")

  container.querySelector(":scope > [data-save-error]")?.remove()
  const alert = document.createElement("div")
  alert.dataset.saveError = ""
  alert.className = "form-errors"
  alert.setAttribute("role", "alert")
  alert.setAttribute("data-turbo-temporary", "")
  alert.textContent = message
  form.addEventListener("turbo:submit-start", () => alert.remove(), { once: true })

  if (menu) container.prepend(alert)
  else container.append(alert)
  if (drawer) alert.scrollIntoView({ block: menu ? "center" : "nearest" })
}

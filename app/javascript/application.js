// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import { Turbo } from "@hotwired/turbo-rails"
import "confirm"
import "controllers"
import { showSaveError } from "controllers/save_error"

// A failed fetch has no server response to render. Listen on the document
// so this also covers forms inside frames that submit to the whole page.
document.addEventListener("turbo:fetch-request-error", (event) => {
  const form = event.target
  if (!form.matches?.("form") || form.method === "get") return

  showSaveError(form, "Could not save. Check your connection and try again.")
})

// The live refresh this page's own save caused. Turbo skips it, but only
// after its debounce, which keeps the last refresh of several close together:
// one asked for just before (by the card drawer, or by what someone else
// changed) was dropped with it. So it is taken out before it gets there.
document.addEventListener("turbo:before-stream-render", (event) => {
  const stream = event.detail.newStream
  if (stream.action === "refresh" && Turbo.session.recentRequests.has(stream.requestId)) event.preventDefault()
})

// The formatted-text editor. Mentions are application/vnd.cairn.mention
// attachments, and an image is only ever a stored file, never a remote URL.
import { configure } from "lexxy"
configure({
  global: { attachmentContentTypeNamespace: "cairn" },
  default: { remoteImages: false }
})

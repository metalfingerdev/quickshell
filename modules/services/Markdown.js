.pragma library

// What the model writes is shown as Markdown, but never what fetches or runs: Qt's rich text loads an image from a
// URL (a tracking pixel, or a page's secrets in the query), so an answer shaped by a web page could send data out
// by a picture alone. Images become their link text, and raw HTML is shown as text.
function safe(text) {
    return String(text)
        .replace(/!\[([^\]]*)\]\([^)]*\)/g, "$1")          // ![alt](url)
        .replace(/!\[([^\]]*)\]\[[^\]]*\]/g, "$1")         // ![alt][ref]
        .replace(/</g, "\\<")                              // <img src=...>, <a href=...>, <script>
}

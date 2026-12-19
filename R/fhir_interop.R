# FHIR client interop helpers for the OMOPHub FHIR Terminology Service.
#
# These helpers make it easy to configure an external FHIR client (like
# `httr2`, `fhircrackr`, or a custom Spring Security OAuth2 client) to
# talk directly to OMOPHub's FHIR endpoint. They are intentionally thin
# and have no client dependency so users can use them even without an
# `OMOPHubClient` instance.


#' OMOPHub FHIR Terminology Service URL
#'
#' Convenience helper for constructing the OMOPHub FHIR Terminology
#' Service base URL for a given FHIR version. Use it when configuring
#' an external FHIR client library (`httr2`, `fhircrackr`, etc.) to
#' talk to OMOPHub's FHIR endpoint directly.
#'
#' @param version FHIR version prefix. One of `"r4"` (default),
#'   `"r4b"`, `"r5"`, or `"r6"`.
#' @returns A character scalar with the full FHIR base URL, e.g.
#'   `"https://fhir.omophub.com/fhir/r4"`.
#' @examples
#' omophub_fhir_url()
#' omophub_fhir_url("r5")
#'
#' \dontrun{
#' # Use with httr2 to call the $lookup operation directly
#' library(httr2)
#' req <- request(omophub_fhir_lookup_url("http://snomed.info/sct", "44054006")) |>
#'   req_headers(Authorization = paste("Bearer", Sys.getenv("OMOPHUB_API_KEY")))
#' resp <- req_perform(req)
#' }
#' @export
omophub_fhir_url <- function(version = c("r4", "r4b", "r5", "r6")) {
  version <- match.arg(version)
  paste0("https://fhir.omophub.com/fhir/", version)
}

#' Build a FHIR CodeSystem lookup URL
#'
#' Pass the complete URL to `httr2::request()`. Adding the path or query
#' with httr2 can escape the dollar sign in `$lookup` as `%24lookup`.
#' Set `X-Vocab-Release` as a request header for historical releases.
#'
#' @param system FHIR code system URI.
#' @param code A single code as a string. Supply the original, unescaped value.
#' @inheritParams omophub_fhir_url
#' @returns A URL for a GET request to `CodeSystem/$lookup`.
#' @examples
#' omophub_fhir_lookup_url("http://snomed.info/sct", "44054006")
#' @export
omophub_fhir_lookup_url <- function(system, code, version = "r4") {
  checkmate::assert_string(system, min.chars = 1)
  checkmate::assert_string(code, min.chars = 1)
  paste0(
    omophub_fhir_url(version), "/CodeSystem/$lookup?system=",
    utils::URLencode(system, reserved = TRUE, repeated = TRUE),
    "&code=", utils::URLencode(code, reserved = TRUE, repeated = TRUE)
  )
}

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
#' @param property Optional property names. Use `"*"` for all details.
#' @inheritParams omophub_fhir_url
#' @returns A URL for a GET request to `CodeSystem/$lookup`.
#' @examples
#' omophub_fhir_lookup_url("http://snomed.info/sct", "44054006")
#' @export
omophub_fhir_lookup_url <- function(system, code, version = "r4", property = NULL) {
  checkmate::assert_string(system, min.chars = 1)
  checkmate::assert_string(code, min.chars = 1)
  query <- ""
  if (!is.null(property)) {
    checkmate::assert_character(property, min.len = 1, min.chars = 1, any.missing = FALSE)
    query <- paste0("&property=", utils::URLencode(property, reserved = TRUE, repeated = TRUE),
                    collapse = "")
  }
  paste0(
    omophub_fhir_url(version), "/CodeSystem/$lookup?system=",
    utils::URLencode(system, reserved = TRUE, repeated = TRUE),
    "&code=", utils::URLencode(code, reserved = TRUE, repeated = TRUE), query
  )
}

#' Read properties of a FHIR expansion entry
#'
#' @param entry One `ValueSet.expansion.contains` entry decoded as a list
#'   without vector simplification, as returned by `httr2::resp_body_json()`.
#' @returns A list of native properties or their R4/R4B extension equivalents.
#'   Repeated properties and typed values are retained.
#' @export
omophub_fhir_expansion_properties <- function(entry) {
  native <- entry[["property"]]
  if (length(native)) return(native)
  url <- "http://hl7.org/fhir/5.0/StructureDefinition/extension-ValueSet.expansion.contains.property"
  properties <- list()
  for (ext in entry[["extension"]]) {
    if (!is.list(ext) || !identical(ext[["url"]], url)) next
    parts <- Filter(is.list, ext[["extension"]])
    code <- Find(function(p) identical(p[["url"]], "code"), parts)[["valueCode"]]
    value <- Find(function(p) isTRUE(p[["url"]] %in% c("value", "value[x]")), parts)
    keys <- grep("^value[A-Z]", names(value), value = TRUE)
    if (checkmate::test_string(code, min.chars = 1) && length(keys) &&
        !is.null(value[[keys[1L]]])) {
      properties[[length(properties) + 1L]] <- c(list(code = code), value[keys[1L]])
    }
  }
  properties
}

#' Read the source ConceptMap of a FHIR translation
#'
#' @param match One `match` parameter from `ConceptMap/$translate` decoded
#'   as a list without vector simplification.
#' @returns A list with `url` and optional map `version`, or `NULL` for a
#'   missing, malformed or ambiguous reference. The target coding version
#'   identifies a separate vocabulary release.
#' @export
omophub_fhir_concept_map_reference <- function(match) {
  refs <- Filter(function(p) {
    is.list(p) && isTRUE(p[["name"]] %in% c("source", "originMap"))
  }, match[["part"]])
  if (length(refs) != 1L) return(NULL)
  ref <- refs[[1L]][["valueUri"]] %||% refs[[1L]][["valueCanonical"]]
  if (!checkmate::test_string(ref)) return(NULL)
  if (grepl("^#[^|#[:space:]]+$", ref)) return(list(url = ref))
  pattern <- "^([^|#[:space:]]+)([|]([^|#[:space:]]+))?(#[^|#[:space:]]+)?$"
  fields <- regmatches(ref, regexec(pattern, ref))[[1L]]
  if (!length(fields)) return(NULL)
  result <- list(url = paste0(fields[2L], fields[5L]))
  if (nzchar(fields[4L])) result$version <- fields[4L]
  result
}

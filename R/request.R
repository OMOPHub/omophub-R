#' Build Base OMOPHub Request
#'
#' @description
#' Creates an httr2 request object with authentication, rate limiting,
#' and retry logic configured.
#'
#' @param base_url API base URL.
#' @param api_key API key for authentication.
#' @param timeout Request timeout in seconds.
#' @param max_retries Maximum retry attempts.
#' @param vocab_version Optional vocabulary version.
#'
#' @returns An httr2 request object.
#' @keywords internal
build_request <- function(base_url, api_key, timeout = 30, max_retries = 3,
                          vocab_version = NULL) {
  req <- httr2::request(base_url) |>
    httr2::req_headers(
      "Authorization" = paste("Bearer", api_key),
      "Content-Type" = "application/json",
      "Accept" = "application/json"
    ) |>
    httr2::req_user_agent(paste0("OMOPHub-SDK-R/", utils::packageVersion("omophub"))) |>
    httr2::req_timeout(timeout) |>
    httr2::req_throttle(
      rate = .omophub_env$rate_limit_capacity / .omophub_env$rate_limit_fill_time
    ) |>
    httr2::req_retry(
      max_tries = max_retries,
      is_transient = is_transient_error
    ) |>
    httr2::req_error(body = extract_error_message)

  # Add vocabulary version header if specified
  if (!is.null(vocab_version)) {
    req <- httr2::req_headers(req, "X-Vocab-Release" = vocab_version)
  }

  req
}

#' Perform a Request, Raising OMOPHub Conditions on Failure
#'
#' `req_error()` makes httr2 raise `httr2_http_*` for 4xx/5xx and
#' `httr2_failure` for transport errors (after `req_retry()` has given up).
#' Those are translated here into the documented `omophub_*` condition
#' hierarchy; see [abort_http_error()].
#'
#' @param req The request to perform.
#' @param endpoint API endpoint path, for the error message.
#' @param call The calling environment reported on the condition.
#'
#' @returns The httr2 response.
#' @keywords internal
perform_request <- function(req, endpoint, call = rlang::caller_env()) {
  tryCatch(
    httr2::req_perform(req),
    httr2_http = function(cnd) abort_http_error(cnd$resp, endpoint, call = call),
    httr2_failure = function(cnd) abort_connection_error(cnd, endpoint, call = call)
  )
}

#' Perform GET Request
#'
#' @param base_req Base request object.
#' @param endpoint API endpoint path.
#' @param query Named list of query parameters.
#' @param endpoint_encoded Whether `endpoint` is already percent-encoded.
#'
#' @returns Parsed JSON response. For paginated endpoints, returns a list with
#'   `data` (the results) and `meta` (pagination info). For single-item endpoints,
#'   returns the unwrapped data directly.
#' @keywords internal
perform_get <- function(base_req, endpoint, query = NULL,
                        endpoint_encoded = FALSE) {
  req <- base_req
  if (!is.null(query[["vocab_release"]])) {
    req <- httr2::req_headers(req, "X-Vocab-Release" = NULL)
  }
  if (!isTRUE(endpoint_encoded)) {
    req <- httr2::req_url_path_append(req, endpoint)
  }

  # Add query parameters, removing NULLs
  if (!is.null(query)) {
    query <- Filter(Negate(is.null), query)
    if (length(query) > 0) {
      req <- httr2::req_url_query(req, !!!query)
    }
  }

  if (isTRUE(endpoint_encoded)) {
    # Query updates parse and rebuild the URL, decoding escaped path separators.
    # Append the already-encoded endpoint only after all query updates are done.
    url <- httr2::url_parse(req$url)
    url$path <- I(paste0(sub("/$", "", url$path), "/", endpoint))
    req <- httr2::req_url(req, httr2::url_build(url))
  }

  resp <- perform_request(req, endpoint, call = rlang::caller_env())
  body <- httr2::resp_body_json(resp)

  # Check if response has pagination info - if so, preserve structure for pagination
  if (is.list(body) && "meta" %in% names(body) && "data" %in% names(body)) {
    meta <- body$meta
    has_pagination <- !is.null(meta$pagination) ||
                      !is.null(meta$page) ||
                      !is.null(meta$total_pages) ||
                      !is.null(meta$has_next)

    if (has_pagination) {
      # Return with pagination structure preserved
      return(list(
        data = body$data,
        meta = meta$pagination %||% meta
      ))
    }
    # No pagination - unwrap to just data
    return(body$data)
  }

  body
}

#' Perform POST Request
#'
#' @param base_req Base request object.
#' @param endpoint API endpoint path.
#' @param body Named list for JSON body.
#' @param query Named list of query parameters.
#' @param include_meta Keep response metadata in the returned list.
#' @param preserve_pagination If `TRUE`, copy `meta$pagination` from the
#'   response envelope onto the returned list as a `pagination` element.
#'   Paginated POST endpoints carry their pagination in `meta` while the results
#'   sit in `data`, so unwrapping to `data` alone leaves the caller with a
#'   `page` argument and no way to know whether another page exists. Added as an
#'   element rather than changing the return shape, so existing accessors keep
#'   working.
#'
#' @returns Parsed JSON response (unwrapped from `data` field if present).
#' @keywords internal
perform_post <- function(base_req, endpoint, body = NULL, query = NULL,
                         preserve_pagination = FALSE, include_meta = FALSE) {
  req <- base_req |>
    httr2::req_url_path_append(endpoint) |>
    httr2::req_method("POST")

  # Do not let the client default shadow an explicit request selector.
  if (!is.null(query[["vocab_release"]]) ||
      (startsWith(endpoint, "fhir/resolve") && !is.null(body[["vocab_release"]]))) {
    req <- httr2::req_headers(req, "X-Vocab-Release" = NULL)
  }

  # Add query parameters, removing NULLs
  if (!is.null(query)) {
    query <- Filter(Negate(is.null), query)
    if (length(query) > 0) {
      req <- httr2::req_url_query(req, !!!query)
    }
  }

  # Add JSON body
  if (!is.null(body)) {
    body <- Filter(Negate(is.null), body)
    req <- httr2::req_body_json(req, body)
  }

  resp <- perform_request(req, endpoint, call = rlang::caller_env())
  resp_body <- httr2::resp_body_json(resp)

  # Unwrap data field if present (matching Python SDK behavior)
  if (is.list(resp_body) && "data" %in% names(resp_body)) {
    if (isTRUE(include_meta) && is.list(resp_body$data)) {
      resp_body$data$meta <- resp_body$meta
    }
    if (isTRUE(preserve_pagination)) {
      pagination <- resp_body$meta$pagination
      if (!is.null(pagination)) {
        data <- resp_body$data
        if (is.list(data)) {
          data$pagination <- pagination
          return(data)
        }
      }
    }
    return(resp_body$data)
  }
  resp_body
}

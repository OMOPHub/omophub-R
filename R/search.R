#' Search Resource
#'
#' @description
#' R6 class providing access to search operations.
#'
#' @keywords internal
SearchResource <- R6::R6Class(
  "SearchResource",
  public = list(
    #' @description
    #' Create a new SearchResource.
    #' @param base_req Base httr2 request object.
    initialize = function(base_req) {
      private$.base_req <- base_req
    },

    #' @description
    #' Basic concept search.
    #'
    #' @param query Search query string (3-500 characters).
    #' @param vocabulary_ids Filter by vocabulary IDs.
    #' @param domain_ids Filter by domain IDs.
    #' @param concept_class_ids Filter by concept class IDs.
    #' @param standard_concept Filter by standard concept ("S", "C", or NULL).
    #' @param include_synonyms Search in synonyms. Default `FALSE`.
    #' @param include_invalid Include invalid concepts. Default `FALSE`.
    #' @param min_score Minimum relevance score.
    #' @param exact_match Require exact match. Default `FALSE`.
    #' @param page Page number (1-based). Default 1.
    #' @param page_size Results per page. Default 20.
    #' @param sort_by Sort field.
    #' @param sort_order Sort order ("asc" or "desc").
    #'
    #' @returns Search results with pagination.
    basic = function(query,
                     vocabulary_ids = NULL,
                     domain_ids = NULL,
                     concept_class_ids = NULL,
                     standard_concept = NULL,
                     include_synonyms = FALSE,
                     include_invalid = FALSE,
                     min_score = NULL,
                     exact_match = FALSE,
                     page = 1,
                     page_size = 20,
                     sort_by = NULL,
                     sort_order = NULL) {
      checkmate::assert_string(query, min.chars = 3, max.chars = 500)
      pag <- validate_pagination(page, page_size)

      params <- list(
        query = query,
        page = pag$page,
        page_size = pag$page_size
      )

      if (!is.null(vocabulary_ids)) {
        params$vocabulary_ids <- join_params(vocabulary_ids)
      }
      if (!is.null(domain_ids)) {
        params$domain_ids <- join_params(domain_ids)
      }
      if (!is.null(concept_class_ids)) {
        params$concept_class_ids <- join_params(concept_class_ids)
      }
      if (!is.null(standard_concept)) {
        params$standard_concept <- standard_concept
      }
      if (checkmate::assert_flag(include_synonyms)) {
        params$include_synonyms <- "true"
      }
      if (checkmate::assert_flag(include_invalid)) {
        params$include_invalid <- "true"
      }
      if (!is.null(min_score)) {
        params$min_score <- min_score
      }
      if (checkmate::assert_flag(exact_match)) {
        params$exact_match <- "true"
      }
      if (!is.null(sort_by)) {
        params$sort_by <- sort_by
      }
      if (!is.null(sort_order)) {
        params$sort_order <- sort_order
      }

      perform_get(private$.base_req, "search/concepts", query = params)
    },

    #' @description
    #' Fetch all search results with automatic pagination.
    #'
    #' @param query Search query string.
    #' @param vocabulary_ids Filter by vocabulary IDs.
    #' @param domain_ids Filter by domain IDs.
    #' @param page_size Results per page. Default 100.
    #' @param max_pages Maximum pages to fetch. Default Inf.
    #' @param progress Show progress bar. Default `TRUE`.
    #' @param ... Additional search parameters.
    #'
    #' @returns A tibble of all matching concepts.
    basic_all = function(query,
                         vocabulary_ids = NULL,
                         domain_ids = NULL,
                         page_size = 100,
                         max_pages = Inf,
                         progress = TRUE,
                         ...) {
      fetch_fn <- function(page, size) {
        result <- self$basic(
          query,
          vocabulary_ids = vocabulary_ids,
          domain_ids = domain_ids,
          page = page,
          page_size = size,
          ...
        )
        # Result has pagination structure: list(data=concepts, meta=pagination)
        # or it's directly the concepts array (for non-paginated responses)
        if (is.list(result) && "data" %in% names(result) && "meta" %in% names(result)) {
          # Paginated response - return data and meta
          list(data = result$data, meta = result$meta)
        } else if (is.list(result) && !is.null(result$concepts)) {
          # Wrapped in concepts key
          data <- result$concepts
          meta <- result$meta$pagination %||% result$meta %||% list()
          list(data = data, meta = meta)
        } else if (is.list(result) && (is.null(names(result)) || !("data" %in% names(result)))) {
          # Unnamed list = array of concepts directly
          list(data = result, meta = list())
        } else {
          list(data = result %||% list(), meta = list())
        }
      }

      paginate_all(fetch_fn, page_size = page_size, max_pages = max_pages, progress = progress)
    },

    #' @description
    #' Advanced concept search with facets.
    #'
    #' @param query Search query string.
    #' @param vocabulary_ids Filter by vocabulary IDs.
    #' @param domain_ids Filter by domain IDs.
    #' @param concept_class_ids Filter by concept class IDs.
    #' @param standard_concepts_only Only return standard concepts. Default `FALSE`.
    #' @param include_invalid Include invalid concepts. Default `FALSE`.
    #' @param relationship_filters Relationship-based filters.
    #' @param page Page number (1-based). Default 1.
    #' @param page_size Results per page. Default 20.
    #'
    #' @returns Search results with facets and metadata.
    advanced = function(query,
                        vocabulary_ids = NULL,
                        domain_ids = NULL,
                        concept_class_ids = NULL,
                        standard_concepts_only = FALSE,
                        include_invalid = FALSE,
                        relationship_filters = NULL,
                        page = 1,
                        page_size = 20) {
      checkmate::assert_string(query, min.chars = 1)
      checkmate::assert_integerish(page, lower = 1, len = 1, any.missing = FALSE)
      checkmate::assert_integerish(page_size, lower = 1, upper = 1000, len = 1, any.missing = FALSE)

      body <- list(query = query)

      if (!is.null(vocabulary_ids)) {
        body$vocabulary_ids <- as.character(vocabulary_ids)
      }
      if (!is.null(domain_ids)) {
        body$domain_ids <- as.character(domain_ids)
      }
      if (!is.null(concept_class_ids)) {
        body$concept_class_ids <- as.character(concept_class_ids)
      }
      if (checkmate::assert_flag(standard_concepts_only)) {
        body$standard_concepts_only <- TRUE
      }
      if (checkmate::assert_flag(include_invalid)) {
        body$include_invalid <- TRUE
      }
      if (!is.null(relationship_filters)) {
        body$relationship_filters <- relationship_filters
      }
      if (page != 1) {
        body$page <- as.integer(page)
      }
      if (page_size != 20) {
        body$page_size <- as.integer(page_size)
      }

      perform_post(private$.base_req, "search/advanced", body = body)
    },

    #' @description
    #' Get autocomplete suggestions.
    #'
    #' @param query Partial query string.
    #' @param vocabulary_ids Filter by vocabulary IDs.
    #' @param domain_ids Filter by domain IDs.
    #' @param page_size Maximum suggestions (1-20). Default 10.
    #' @param domains Deprecated alias for `domain_ids`.
    #' @param max_suggestions Deprecated alias for `page_size`. Ignored, with a
    #'   warning, when `page_size` is also supplied.
    #'
    #' @returns A list containing `query`, `suggestions`, and `page_size`. Each
    #'   compact suggestion contains `suggestion`, `type`, and `count`.
    autocomplete = function(query,
                            vocabulary_ids = NULL,
                            domain_ids = NULL,
                            page_size = 10,
                            domains = NULL,
                            max_suggestions = NULL) {
      checkmate::assert_string(query, min.chars = 1)
      # The canonical argument wins, matching how `domain_ids` beats `domains`
      # below and how the Python SDK resolves the same pair. This used to
      # overwrite page_size unconditionally, so a caller passing both got the
      # deprecated value and no indication that the one they named was ignored.
      if (!is.null(max_suggestions)) {
        if (missing(page_size)) {
          page_size <- max_suggestions
        } else {
          warning(
            "Both `page_size` and the deprecated `max_suggestions` were given; ",
            "using `page_size`.",
            call. = FALSE
          )
        }
      }
      checkmate::assert_integerish(page_size, lower = 1, upper = 20, len = 1, any.missing = FALSE)

      params <- list(
        query = query,
        page_size = as.integer(page_size)
      )

      if (!is.null(vocabulary_ids)) {
        params$vocabulary_ids <- join_params(vocabulary_ids)
      }
      selected_domains <- domain_ids %||% domains
      if (!is.null(selected_domains)) {
        params$domain_ids <- join_params(selected_domains)
      }

      perform_get(private$.base_req, "search/autocomplete", query = params)
    },

    #' @description
    #' Semantic concept search using neural embeddings.
    #'
    #' @param query Natural language search query (required).
    #' @param vocabulary_ids Filter by vocabulary IDs.
    #' @param domain_ids Filter by domain IDs.
    #' @param standard_concept Filter by standard concept ('S', 'C', or 'N').
    #' @param concept_class_id Filter by concept class ID.
    #' @param threshold Minimum similarity threshold (0.0-1.0, default 0.5).
    #' @param page Page number (1-based). Default 1.
    #' @param page_size Results per page (max 100). Default 20.
    #'
    #' @returns List with results and pagination metadata.
    semantic = function(query,
                        vocabulary_ids = NULL,
                        domain_ids = NULL,
                        standard_concept = NULL,
                        concept_class_id = NULL,
                        threshold = NULL,
                        page = 1,
                        page_size = 20) {
      checkmate::assert_string(query, min.chars = 1)
      pag <- validate_pagination(page, page_size, max_page_size = 100)

      params <- list(
        query = query,
        page = pag$page,
        page_size = pag$page_size
      )

      if (!is.null(vocabulary_ids)) {
        params$vocabulary_ids <- join_params(vocabulary_ids)
      }
      if (!is.null(domain_ids)) {
        params$domain_ids <- join_params(domain_ids)
      }
      if (!is.null(standard_concept)) {
        checkmate::assert_choice(standard_concept, c("S", "C", "N"))
        params$standard_concept <- standard_concept
      }
      if (!is.null(concept_class_id)) {
        params$concept_class_id <- concept_class_id
      }
      if (!is.null(threshold)) {
        checkmate::assert_number(threshold, lower = 0, upper = 1)
        params$threshold <- threshold
      }

      perform_get(private$.base_req, "search/semantic", query = params)
    },

    #' @description
    #' Fetch all semantic search results with automatic pagination.
    #'
    #' @param query Natural language search query (required).
    #' @param vocabulary_ids Filter by vocabulary IDs.
    #' @param domain_ids Filter by domain IDs.
    #' @param standard_concept Filter by standard concept ('S', 'C', or 'N').
    #' @param concept_class_id Filter by concept class ID.
    #' @param threshold Minimum similarity threshold (0.0-1.0).
    #' @param page_size Results per page. Default 100.
    #' @param max_pages Maximum pages to fetch. Default Inf.
    #' @param progress Show progress bar. Default `TRUE`.
    #'
    #' @returns A tibble of all matching concepts with similarity scores.
    semantic_all = function(query,
                            vocabulary_ids = NULL,
                            domain_ids = NULL,
                            standard_concept = NULL,
                            concept_class_id = NULL,
                            threshold = NULL,
                            page_size = 100,
                            max_pages = Inf,
                            progress = TRUE) {
      fetch_fn <- function(page, size) {
        result <- self$semantic(
          query = query,
          vocabulary_ids = vocabulary_ids,
          domain_ids = domain_ids,
          standard_concept = standard_concept,
          concept_class_id = concept_class_id,
          threshold = threshold,
          page = page,
          page_size = size
        )
        # Handle different response structures
        if (is.list(result) && "data" %in% names(result) && "meta" %in% names(result)) {
          data <- result$data
          if (is.list(data) && "results" %in% names(data)) {
            data <- data$results
          }
          list(data = data, meta = result$meta)
        } else if (is.list(result) && "results" %in% names(result)) {
          list(data = result$results, meta = result$meta %||% list())
        } else {
          list(data = result %||% list(), meta = list())
        }
      }

      paginate_all(fetch_fn, page_size = page_size, max_pages = max_pages, progress = progress)
    },

    #' @description
    #' Execute multiple lexical searches in a single request (max 50).
    #'
    #' @param searches List of search inputs. Each element is a named list with:
    #'   - `search_id` (required): Unique ID to match results.
    #'   - `query` (required): Search query string.
    #'   - `vocabulary_ids`, `domain_ids`, `concept_class_ids`: Optional filters.
    #'   - `standard_concept`, `include_invalid`, `page_size`: Optional params.
    #' @param defaults Named list of default filters applied to all searches.
    #'   Individual search-level values override defaults.
    #'
    #' @returns List with `results` (per-search), `total_searches`,
    #'   `completed_searches`, `failed_searches`.
    bulk_basic = function(searches, defaults = NULL) {
      checkmate::assert_list(searches, min.len = 1, max.len = 50)
      for (s in searches) {
        checkmate::assert_list(s)
        checkmate::assert_string(s$search_id, min.chars = 1)
        checkmate::assert_string(s$query, min.chars = 1)
      }

      body <- list(searches = searches)
      if (!is.null(defaults)) {
        checkmate::assert_list(defaults)
        body$defaults <- defaults
      }

      perform_post(private$.base_req, "search/bulk", body = body)
    },

    #' @description
    #' Execute multiple semantic searches in a single request (max 25).
    #'
    #' @param searches List of search inputs. Each element is a named list with:
    #'   - `search_id` (required): Unique ID to match results.
    #'   - `query` (required): Natural language query (1-500 chars).
    #'   - `threshold`: Per-search similarity threshold (0-1).
    #'   - `page_size`: Per-search result limit (1-50).
    #'   - `vocabulary_ids`, `domain_ids`, `standard_concept`: Optional filters.
    #' @param defaults Named list of default filters applied to all searches.
    #'
    #' @returns List with `results` (per-search), `total_searches`,
    #'   `completed_count`, `failed_count`, `total_duration`.
    bulk_semantic = function(searches, defaults = NULL) {
      checkmate::assert_list(searches, min.len = 1, max.len = 25)
      for (s in searches) {
        checkmate::assert_list(s)
        checkmate::assert_string(s$search_id, min.chars = 1)
        checkmate::assert_string(s$query, min.chars = 1, max.chars = 500)
      }

      body <- list(searches = searches)
      if (!is.null(defaults)) {
        checkmate::assert_list(defaults)
        body$defaults <- defaults
      }

      perform_post(private$.base_req, "search/semantic-bulk", body = body)
    },

    #' @description
    #' Find concepts similar to a reference concept or query.
    #'
    #' Must provide exactly one of: concept_id, concept_name, or query.
    #'
    #' @param concept_id Concept ID to find similar concepts for.
    #' @param concept_name Concept name to find similar concepts for.
    #' @param query Natural language query for semantic similarity.
    #' @param algorithm One of 'semantic' (default), 'lexical', or 'hybrid'.
    #' @param similarity_threshold Minimum similarity (0.0-1.0). Default 0.7.
    #'   `0` is a valid value and is honoured.
    #' @param page_size Results per page (max 1000). Default 20.
    #' @param vocabulary_ids Filter by vocabulary IDs.
    #' @param domain_ids Filter by domain IDs.
    #' @param standard_concept Filter by standard concept flag ('S', 'C', or 'N').
    #'   'N' selects non-standard concepts, which OMOP stores as a null column.
    #' @param include_invalid Include invalid/deprecated concepts. Defaults to
    #'   FALSE, and supported only with algorithm='lexical' - the embedding
    #'   index holds valid concepts only, so the API returns 400 for the other
    #'   two rather than ignoring the filter.
    #' @param include_scores Include `similarity_score` on each concept
    #'   (default TRUE). When FALSE the field is absent.
    #' @param include_explanations Include an `explanation` on each concept.
    #' @param page Page of the ranked candidate pool (1-based). Default 1.
    #' @param concept_class_ids Filter by concept class IDs.
    #' @param exclude_self Exclude the reference concept from its own results
    #'   (default TRUE).
    #'
    #' @returns List with similar_concepts, search_metadata, a `pagination`
    #'   element carrying the response envelope's pagination, and, when the
    #'   search started from a concept_id, source_concept.
    #'
    #' @note Every algorithm ranks a bounded candidate pool, so the totals can
    #'   be lower bounds - `search_metadata$totals_are_lower_bound` says when.
    #'   Page while `has_next` is TRUE rather than comparing page to
    #'   total_pages.
    similar = function(concept_id = NULL,
                       concept_name = NULL,
                       query = NULL,
                       algorithm = "semantic",
                       similarity_threshold = 0.7,
                       page_size = 20,
                       vocabulary_ids = NULL,
                       domain_ids = NULL,
                       standard_concept = NULL,
                       include_invalid = NULL,
                       include_scores = NULL,
                       include_explanations = NULL,
                       page = 1,
                       concept_class_ids = NULL,
                       exclude_self = NULL) {
      # Validate exactly one of concept_id, concept_name, or query provided
      provided <- sum(!is.null(concept_id), !is.null(concept_name), !is.null(query))
      if (provided != 1) {
        cli::cli_abort(
          "Exactly one of {.arg concept_id}, {.arg concept_name}, or {.arg query} must be provided"
        )
      }

      checkmate::assert_choice(algorithm, c("semantic", "lexical", "hybrid"))
      checkmate::assert_number(similarity_threshold, lower = 0, upper = 1)
      checkmate::assert_integerish(page, lower = 1, len = 1, any.missing = FALSE)
      checkmate::assert_integerish(page_size, lower = 1, upper = 1000)
      if (!is.null(concept_id)) {
        checkmate::assert_integerish(concept_id, len = 1, any.missing = FALSE)
      }

      body <- list(
        algorithm = algorithm,
        similarity_threshold = similarity_threshold
      )

      if (!is.null(concept_id)) {
        body$concept_id <- as.integer(concept_id)
      }
      if (!is.null(concept_name)) {
        body$concept_name <- concept_name
      }
      if (!is.null(query)) {
        body$query <- query
      }
      if (page != 1) {
        body$page <- as.integer(page)
      }
      if (page_size != 20) {
        body$page_size <- as.integer(page_size)
      }
      if (!is.null(vocabulary_ids)) {
        body$vocabulary_ids <- as.list(vocabulary_ids)
      }
      if (!is.null(domain_ids)) {
        body$domain_ids <- as.list(domain_ids)
      }
      if (!is.null(concept_class_ids)) {
        body$concept_class_ids <- as.list(concept_class_ids)
      }
      if (!is.null(standard_concept)) {
        checkmate::assert_choice(standard_concept, c("S", "C", "N"))
        body$standard_concept <- standard_concept
      }
      if (!is.null(include_invalid)) {
        body$include_invalid <- checkmate::assert_flag(include_invalid)
      }
      if (!is.null(include_scores)) {
        body$include_scores <- checkmate::assert_flag(include_scores)
      }
      if (!is.null(include_explanations)) {
        body$include_explanations <- checkmate::assert_flag(include_explanations)
      }
      if (!is.null(exclude_self)) {
        body$exclude_self <- checkmate::assert_flag(exclude_self)
      }

      perform_post(
        private$.base_req, "search/similar",
        body = body, preserve_pagination = TRUE
      )
    },

    #' @description
    #' Print resource information.
    print = function() {
      cat("<OMOPHub SearchResource>\n")
      cat("  Methods: basic, basic_all, advanced, autocomplete, semantic, semantic_all, bulk_basic, bulk_semantic, similar\n")
      invisible(self)
    }
  ),
  private = list(
    .base_req = NULL
  )
)

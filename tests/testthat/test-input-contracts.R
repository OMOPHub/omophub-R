test_that("invalid options fail before dispatch", {
  fhir <- FhirResource$new(NULL)
  search <- SearchResource$new(NULL)
  coding <- list(list(system = "http://loinc.org", code = "001"))
  expect_error(fhir$resolve(display = "test", include_quality = "true"), "include_quality")
  expect_error(fhir$resolve_batch(coding, include_recommendations = "false"), "include_recommendations")
  for (limit in list(0, 2.9, 21, NA)) {
    expect_error(fhir$resolve(display = "test", include_recommendations = TRUE,
                              recommendations_limit = limit), "recommendations_limit")
    expect_error(fhir$resolve_batch(coding, include_recommendations = TRUE,
                                    recommendations_limit = limit), "recommendations_limit")
    expect_error(fhir$resolve_codeable_concept(coding, include_recommendations = TRUE,
                                              recommendations_limit = limit), "recommendations_limit")
  }
  expect_error(search$basic("test", include_invalid = "true"), "include_invalid")
  expect_error(search$similar(query = "test", include_scores = "false"), "include_scores")
  expect_error(ConceptsResource$new(NULL)$get(123, include_synonyms = "false"), "include_synonyms")
})

test_that("native FHIR selections are normalized without dropping FALSE", {
  fhir <- FhirResource$new(NULL)
  local_mocked_bindings(perform_post = function(req, path, body, ...) body)
  coding <- list(system = "http://loinc.org", code = "001")
  for (flag in c(TRUE, FALSE)) {
    item <- c(coding, list(userSelected = flag))
    result <- fhir$resolve_codeable_concept(list(item), include_recommendations = TRUE,
                                            recommendations_limit = 20L)
    expect_identical(result$coding[[1]], c(coding, list(user_selected = flag)))
    expect_identical(result$recommendations_limit, 20L)
  }
  conflict <- c(coding, list(userSelected = TRUE, user_selected = FALSE))
  expect_error(fhir$resolve_codeable_concept(list(conflict)), "Conflicting")
  expect_error(fhir$resolve_codeable_concept(list(c(coding, list(userSelected = "true")))), "user_selected")
})

test_that("semantic search forwards non-standard and zero filters", {
  local_mocked_bindings(perform_get = function(req, path, query, ...) query)
  result <- SearchResource$new(NULL)$semantic("test", standard_concept = "N", threshold = 0)
  expect_identical(result$standard_concept, "N")
  expect_identical(result$threshold, 0)
})

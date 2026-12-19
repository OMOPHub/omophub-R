# Unit tests for omophub_fhir_url() (R/fhir_interop.R)

test_that("omophub_fhir_url() defaults to r4", {
  expect_equal(omophub_fhir_url(), "https://fhir.omophub.com/fhir/r4")
})

test_that("omophub_fhir_url() supports all four FHIR versions", {
  expect_equal(omophub_fhir_url("r4"), "https://fhir.omophub.com/fhir/r4")
  expect_equal(omophub_fhir_url("r4b"), "https://fhir.omophub.com/fhir/r4b")
  expect_equal(omophub_fhir_url("r5"), "https://fhir.omophub.com/fhir/r5")
  expect_equal(omophub_fhir_url("r6"), "https://fhir.omophub.com/fhir/r6")
})

test_that("omophub_fhir_url() rejects invalid versions", {
  expect_error(omophub_fhir_url("stu3"))
  expect_error(omophub_fhir_url("invalid"))
})

test_that("raw lookup keeps the operation literal and encodes only input values", {
  for (version in c("r4", "r4b", "r5", "r6")) {
    url <- omophub_fhir_lookup_url("http://example.org/a?b=c", "8032/3 %2F &+$=", version)
    req <- httr2::request(url) |>
      httr2::req_headers("X-Vocab-Release" = "2024.2")
    expect_identical(req$url, paste0(
      omophub_fhir_url(version), "/CodeSystem/$lookup?",
      "system=http%3A%2F%2Fexample.org%2Fa%3Fb%3Dc&code=8032%2F3%20%252F%20%26%2B%24%3D"
    ))
  }
  expect_identical(
    omophub_fhir_lookup_url("urn:test", "001"),
    "https://fhir.omophub.com/fhir/r4/CodeSystem/$lookup?system=urn%3Atest&code=001"
  )
  expect_error(omophub_fhir_lookup_url("", "001"), "system")
  expect_error(omophub_fhir_lookup_url("urn:test", c("a", "b")), "code")
  expect_error(omophub_fhir_lookup_url("urn:test", "a", "invalid"))
})

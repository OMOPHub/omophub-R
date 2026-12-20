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

test_that("lookup can request details without escaping the operation or adding query fields", {
  url <- omophub_fhir_lookup_url("urn:test", "001", property = c("*", "a&b"))
  expect_identical(url, paste0(
    omophub_fhir_lookup_url("urn:test", "001"), "&property=%2A&property=a%26b"
  ))
  expect_error(omophub_fhir_lookup_url("urn:test", "001", property = ""), "property")
})

test_that("expansion properties preserve repeated typed values on both wires", {
  prop <- function(...) list(
    url = "http://hl7.org/fhir/5.0/StructureDefinition/extension-ValueSet.expansion.contains.property",
    extension = list(list(url = "value", ...), list(url = "code", valueCode = "example"))
  )
  ext <- list(list(url = "other"), prop(valueBoolean = FALSE), prop(valueInteger = 0L),
              prop(valueCoding = list(code = "001")), prop())
  expected <- list(list(code = "example", valueBoolean = FALSE),
                   list(code = "example", valueInteger = 0L),
                   list(code = "example", valueCoding = list(code = "001")))
  expect_identical(omophub_fhir_expansion_properties(list(extension = ext)), expected)
  expect_identical(omophub_fhir_expansion_properties(list(property = expected, extension = ext)), expected)
  expect_identical(omophub_fhir_expansion_properties(list()), list())
})

test_that("match references keep map versions separate from target editions", {
  url <- "http://hl7.org/fhir/uv/omop/ConceptMap/EncounterAdmitSource"
  coding <- list(name = "concept", valueCoding = list(version = "20240830"))
  read_ref <- function(...) omophub_fhir_concept_map_reference(list(part = list(...)))
  for (name in c("source", "originMap")) {
    bare <- list(name = name, valueUri = url)
    versioned <- list(name = name, valueUri = paste0(url, "|2.0.0"))
    expect_identical(read_ref(coding, versioned), list(url = url, version = "2.0.0"))
    fragment <- list(name = name, valueCanonical = paste0(url, "|2.0.0#group"))
    expect_identical(read_ref(fragment), list(url = paste0(url, "#group"), version = "2.0.0"))
    expect_identical(read_ref(list(name = name, valueCanonical = "#map")), list(url = "#map"))
    expect_null(read_ref(list(name = name, valueCanonical = "#")))
    expect_identical(read_ref(bare), list(url = url))
    expect_identical(read_ref(list(name = name, valueCanonical = paste0(url, "|20240830"))),
                     list(url = url, version = "20240830"))
    expect_null(read_ref(bare, versioned))
    expect_null(read_ref(list(name = name, valueUri = paste0(url, "|a|b"))))
  }
  expect_null(read_ref(coding))
})

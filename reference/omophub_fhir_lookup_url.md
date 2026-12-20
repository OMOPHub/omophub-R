# Build a FHIR CodeSystem lookup URL

Pass the complete URL to
[`httr2::request()`](https://httr2.r-lib.org/reference/request.html).
Adding the path or query with httr2 can escape the dollar sign in
`$lookup` as `%24lookup`. Set `X-Vocab-Release` as a request header for
historical releases.

## Usage

``` r
omophub_fhir_lookup_url(system, code, version = "r4", property = NULL)
```

## Arguments

- system:

  FHIR code system URI.

- code:

  A single code as a string. Supply the original, unescaped value.

- version:

  FHIR version prefix. One of `"r4"` (default), `"r4b"`, `"r5"`, or
  `"r6"`.

- property:

  Optional property names. Use `"*"` for all details.

## Value

A URL for a GET request to `CodeSystem/$lookup`.

## Examples

``` r
omophub_fhir_lookup_url("http://snomed.info/sct", "44054006")
#> [1] "https://fhir.omophub.com/fhir/r4/CodeSystem/$lookup?system=http%3A%2F%2Fsnomed.info%2Fsct&code=44054006"
```

# Read properties of a FHIR expansion entry

Read properties of a FHIR expansion entry

## Usage

``` r
omophub_fhir_expansion_properties(entry)
```

## Arguments

- entry:

  One `ValueSet.expansion.contains` entry decoded as a list without
  vector simplification, as returned by
  [`httr2::resp_body_json()`](https://httr2.r-lib.org/reference/resp_body_raw.html).

## Value

A list of native properties or their R4/R4B extension equivalents.
Repeated properties and typed values are retained.

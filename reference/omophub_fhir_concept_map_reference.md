# Read the source ConceptMap of a FHIR translation

Read the source ConceptMap of a FHIR translation

## Usage

``` r
omophub_fhir_concept_map_reference(match)
```

## Arguments

- match:

  One `match` parameter from `ConceptMap/$translate` decoded as a list
  without vector simplification.

## Value

A list with `url` and optional map `version`, or `NULL` for a missing,
malformed or ambiguous reference. The target coding version identifies a
separate vocabulary release.

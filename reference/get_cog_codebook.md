# Get the Census finance codebook

Names in the harmonized layer follow Willamette; raw names follow
Census. Revenue includes taxes and service charges. The codebook
documents fields, not whether every field is reported by every
government in every year.

## Usage

``` r
get_cog_codebook(
  layer = c("harmonized", "raw"),
  family = NULL,
  data_dir = NULL,
  vintage = "latest",
  section = c("variables", "methodology", "functions", "all")
)
```

## Arguments

- layer:

  `"harmonized"` or `"raw"`.

- family:

  Optional financial family filter.

- data_dir:

  Optional local data root. Supply this to use a vintage's dictionary.

- vintage:

  Release name or `"latest"`.

- section:

  Which part of the codebook to return: `"variables"` (the default),
  `"methodology"`, `"functions"`, or `"all"`.

## Value

For `"variables"`, a data frame with variable, family, description,
units, source formula and source functions. For `"methodology"`, a data
frame with `topic` and `description`. For `"functions"`, a data frame
with `function`, `category` and `description`, covering every exported
function. For `"all"`, a list containing those three data frames.

## Details

Layer, family and vintage filters apply to the variable table.
Methodology and function descriptions document the installed package and
are available without downloading data. The methodology summarizes the
package's source, harmonization, missing-value and aggregation rules;
consult variable definitions and vintage coverage before comparing
years.

## See also

[`get_attribution()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_attribution.md),
[`get_cog_coverage()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_coverage.md),
[`read_cog()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog.md)

## Examples

``` r
get_cog_codebook(family = "taxes")
#>                       variable family                 description
#> 1                  Total_Taxes  taxes                 Total Taxes
#> 2                 Property_Tax  taxes                Property Tax
#> 3       Tot_Sales___Gr_Rec_Tax  taxes      Tot Sales   Gr Rec Tax
#> 4          Total_Gen_Sales_Tax  taxes         Total Gen Sales Tax
#> 5       Total_Select_Sales_Tax  taxes      Total Select Sales Tax
#> 6       Alcoholic_Beverage_Tax  taxes      Alcoholic Beverage Tax
#> 7                Amusement_Tax  taxes               Amusement Tax
#> 8        Insurance_Premium_Tax  taxes       Insurance Premium Tax
#> 9              Motor_Fuels_Tax  taxes             Motor Fuels Tax
#> 10            Pari_mutuels_Tax  taxes            Pari mutuels Tax
#> 11          Public_Utility_Tax  taxes          Public Utility Tax
#> 12                 Tobacco_Tax  taxes                 Tobacco Tax
#> 13      Other_Select_Sales_Tax  taxes      Other Select Sales Tax
#> 14         Total_License_Taxes  taxes         Total License Taxes
#> 15      Alcoholic_Beverage_Lic  taxes      Alcoholic Beverage Lic
#> 16           Amusement_License  taxes           Amusement License
#> 17         Corporation_License  taxes         Corporation License
#> 18   Hunting___Fishing_License  taxes   Hunting   Fishing License
#> 19       Motor_Vehicle_License  taxes       Motor Vehicle License
#> 20      Motor_Veh_Oper_License  taxes      Motor Veh Oper License
#> 21 Motor_Vehicle_License_Total  taxes Motor Vehicle License Total
#> 22      Public_Utility_License  taxes      Public Utility License
#> 23       Occup_and_Bus_Lic_NEC  taxes       Occup and Bus Lic NEC
#> 24         Other_License_Taxes  taxes         Other License Taxes
#> 25          Total_Income_Taxes  taxes          Total Income Taxes
#> 26       Individual_Income_Tax  taxes       Individual Income Tax
#> 27         Corp_Net_Income_Tax  taxes         Corp Net Income Tax
#> 28          Death_and_Gift_Tax  taxes          Death and Gift Tax
#> 29      Docum_and_Stock_Tr_Tax  taxes      Docum and Stock Tr Tax
#> 30               Severance_Tax  taxes               Severance Tax
#> 31                   Taxes_NEC  taxes                   Taxes NEC
#>                            unit
#> 1  thousands of nominal dollars
#> 2  thousands of nominal dollars
#> 3  thousands of nominal dollars
#> 4  thousands of nominal dollars
#> 5  thousands of nominal dollars
#> 6  thousands of nominal dollars
#> 7  thousands of nominal dollars
#> 8  thousands of nominal dollars
#> 9  thousands of nominal dollars
#> 10 thousands of nominal dollars
#> 11 thousands of nominal dollars
#> 12 thousands of nominal dollars
#> 13 thousands of nominal dollars
#> 14 thousands of nominal dollars
#> 15 thousands of nominal dollars
#> 16 thousands of nominal dollars
#> 17 thousands of nominal dollars
#> 18 thousands of nominal dollars
#> 19 thousands of nominal dollars
#> 20 thousands of nominal dollars
#> 21 thousands of nominal dollars
#> 22 thousands of nominal dollars
#> 23 thousands of nominal dollars
#> 24 thousands of nominal dollars
#> 25 thousands of nominal dollars
#> 26 thousands of nominal dollars
#> 27 thousands of nominal dollars
#> 28 thousands of nominal dollars
#> 29 thousands of nominal dollars
#> 30 thousands of nominal dollars
#> 31 thousands of nominal dollars
#>                                                                                                             census_codes_or_formula
#> 1  sum(T01, T09, T10, T11, T12, T13, T14, T15, T16, T19, T20, T21, T22, T23, T24, T25, T27, T28, T29, T40, T41, T50, T51, T53, T99)
#> 2                                                                                                                               T01
#> 3                                                                                  sum(T09, T10, T11, T12, T13, T14, T15, T16, T19)
#> 4                                                                                                                               T09
#> 5                                                                                       sum(T10, T11, T12, T13, T14, T15, T16, T19)
#> 6                                                                                                                               T10
#> 7                                                                                                                               T11
#> 8                                                                                                                               T12
#> 9                                                                                                                               T13
#> 10                                                                                                                              T14
#> 11                                                                                                                              T15
#> 12                                                                                                                              T16
#> 13                                                                                                                              T19
#> 14                                                                         sum(T20 , T21 , T22 , T23 , T24 , T25 , T27 , T28 , T29)
#> 15                                                                                                                              T20
#> 16                                                                                                                              T21
#> 17                                                                                                                              T22
#> 18                                                                                                                              T23
#> 19                                                                                                                              T24
#> 20                                                                                                                              T25
#> 21                                                                               sum(Motor_Vehicle_License, Motor_Veh_Oper_License)
#> 22                                                                                                                              T27
#> 23                                                                                                                              T28
#> 24                                                                                                                              T29
#> 25                                                                                                                    sum(T40, T41)
#> 26                                                                                                                              T40
#> 27                                                                                                                              T41
#> 28                                                                                                                              T50
#> 29                                                                                                                              T51
#> 30                                                                                                                              T53
#> 31                                                                                                                              T99
#>    source                                        source_url
#> 1  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 2  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 3  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 4  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 5  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 6  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 7  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 8  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 9  census https://doi.org/10.1371/journal.pone.0130119.s001
#> 10 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 11 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 12 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 13 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 14 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 15 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 16 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 17 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 18 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 19 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 20 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 21 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 22 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 23 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 24 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 25 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 26 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 27 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 28 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 29 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 30 census https://doi.org/10.1371/journal.pone.0130119.s001
#> 31 census https://doi.org/10.1371/journal.pone.0130119.s001
#>                                  source_function
#> 1  get_government_taxes | get_government_revenue
#> 2  get_government_taxes | get_government_revenue
#> 3  get_government_taxes | get_government_revenue
#> 4  get_government_taxes | get_government_revenue
#> 5  get_government_taxes | get_government_revenue
#> 6  get_government_taxes | get_government_revenue
#> 7  get_government_taxes | get_government_revenue
#> 8  get_government_taxes | get_government_revenue
#> 9  get_government_taxes | get_government_revenue
#> 10 get_government_taxes | get_government_revenue
#> 11 get_government_taxes | get_government_revenue
#> 12 get_government_taxes | get_government_revenue
#> 13 get_government_taxes | get_government_revenue
#> 14 get_government_taxes | get_government_revenue
#> 15 get_government_taxes | get_government_revenue
#> 16 get_government_taxes | get_government_revenue
#> 17 get_government_taxes | get_government_revenue
#> 18 get_government_taxes | get_government_revenue
#> 19 get_government_taxes | get_government_revenue
#> 20 get_government_taxes | get_government_revenue
#> 21 get_government_taxes | get_government_revenue
#> 22 get_government_taxes | get_government_revenue
#> 23 get_government_taxes | get_government_revenue
#> 24 get_government_taxes | get_government_revenue
#> 25 get_government_taxes | get_government_revenue
#> 26 get_government_taxes | get_government_revenue
#> 27 get_government_taxes | get_government_revenue
#> 28 get_government_taxes | get_government_revenue
#> 29 get_government_taxes | get_government_revenue
#> 30 get_government_taxes | get_government_revenue
#> 31 get_government_taxes | get_government_revenue
#>                                                                                                                                                                         definition_notes
#> 1                                                                                                                                                                                   <NA>
#> 2                                                                                                                                                                                   <NA>
#> 3                                                                                                                                                                                   <NA>
#> 4                                                                                                                                                                                   <NA>
#> 5                                                                                                                                                                                   <NA>
#> 6                                                                                                                                                                                   <NA>
#> 7                                                                                                                                                                                   <NA>
#> 8                                                                                                                                                                                   <NA>
#> 9                                                                                                                                                                                   <NA>
#> 10                                                                                                                                                                                  <NA>
#> 11                                                                                                                                                                                  <NA>
#> 12                                                                                                                                                                                  <NA>
#> 13                                                                                                                                                                                  <NA>
#> 14                                                                                                                                                                                  <NA>
#> 15                                                                                                                                                                                  <NA>
#> 16                                                                                                                                                                                  <NA>
#> 17                                                                                                                                                                                  <NA>
#> 18                                                                                                                                                                                  <NA>
#> 19                                                                                                                                                                                  <NA>
#> 20                                                                                                                                                                                  <NA>
#> 21                                                                                                                                                                                  <NA>
#> 22                                                                                                                                                                                  <NA>
#> 23                                                                                                                                                                                  <NA>
#> 24                                                                                                                                                                                  <NA>
#> 25 Income taxes are individual T40 plus corporation net-income T41. T50, T51, T53 and T99 are other taxes. Historical published income totals are retained, including original rounding.
#> 26                                                                                                                                                                                  <NA>
#> 27                                                                                                                                                                                  <NA>
#> 28                                                                                                                                                                                  <NA>
#> 29                                                                                                                                                                                  <NA>
#> 30                                                                                                                                                                                  <NA>
#> 31                                                                                                                                                                                  <NA>
get_cog_codebook(section = "methodology")
#>                         topic
#> 1            Source and scope
#> 2               Harmonization
#> 3                       Units
#> 4              Missing values
#> 5          County aggregation
#> 6   Geography and identifiers
#> 7 Coverage and interpretation
#> 8             Reproducibility
#>                                                                                                                                                                                                                                                                                                                                              description
#> 1                                                                           The package provides raw Census government finance records and harmonized indicators. Historical Individual Unit Finance tables supply years through 2011; annual item files and directories supply years from 2012. Each vintage records its source archives and checksums.
#> 2                                        Indicators use consistent definitions and documented historical mappings, with adjustments for changes in Census reporting. Formulas follow Census classification manuals and source guides. Read each indicator's formula and definition notes: a shared name does not guarantee identical scope across years.
#> 3                                                                                                                                                                                                     Financial amounts are thousands of nominal dollars. The package applies no inflation adjustment, population normalization or rural classification.
#> 4                                                                                          Source missingness is retained. Within a harmonized sum, missing components are skipped unless all components are missing. Across governments, any missing included value makes the total missing. An absent item alone does not establish a structural zero.
#> 5                                                                      County and county-by-government-type results sum released local-government records with an assigned county FIPS. State, federal and unassigned local records remain in entity data but are excluded from county totals. n_records and n_reported describe reporting completeness.
#> 6           Historical county assignments use unambiguous matches to later Census directories. geoid_reference_year identifies that reference; it does not establish historical boundaries. Unmatched or conflicting records retain missing county assignments. Source identifiers require additional linkage work for longitudinal government analysis.
#> 7 Annual samples and reporting coverage vary; the historical archive excludes imputed records for 2002-2006. Aggregates are unweighted sums, not population estimates or consolidated accounts. Transfers can appear in several governments' finances, service areas can cross county boundaries, and overlapping indicators must not be added together.
#> 8                                                                                                     Select an explicit vintage to reproduce an extract. Inspect its codebooks, source manifest, formulas and coverage. The methodology and function sections describe the installed package; a vintage-specific variable table describes that release.
get_cog_codebook(section = "functions")
#>                          function      category
#> 1                 get_attribution Documentation
#> 2                get_cog_codebook Documentation
#> 3                get_cog_coverage Documentation
#> 4              latest_cog_vintage Documentation
#> 5               get_cog_directory       Readers
#> 6           get_government_assets       Readers
#> 7             get_government_debt       Readers
#> 8     get_government_expenditures       Readers
#> 9          get_government_revenue       Readers
#> 10 get_government_service_charges       Readers
#> 11           get_government_taxes       Readers
#> 12                       read_cog       Readers
#> 13                read_cog_source       Readers
#> 14          download_cog_snapshot     Downloads
#> 15                   download_cog Source builds
#> 16                build_cog_local Source builds
#> 17          validate_cog_snapshot    Validation
#> 18               audit_cog_census    Validation
#> 19         compare_cog_willamette    Validation
#> 20                write_cog_to_s3    Publishing
#>                                                                                                                   description
#> 1                                 Describe the Census source and CORI Rural Dataverse project, with source and project links.
#> 2                                 Read indicator definitions, a short methodology and the complete public function reference.
#> 3                                            Inspect annual source counts and county assignment coverage for a local vintage.
#> 4                                                            Identify the latest completed vintage in a local data directory.
#> 5                                                              Read government identifiers, names and geographic information.
#> 6                                        Read cash and security holdings by government, county or county and government type.
#> 7                                                   Read debt indicators by government, county or county and government type.
#> 8                                                      Read expenditures by government, county or county and government type.
#> 9                     Read revenue, including taxes and service charges, by government, county or county and government type.
#> 10                                                  Read service charges by government, county or county and government type.
#> 11                                                            Read taxes by government, county or county and government type.
#> 12                   Read raw or harmonized indicators across financial families with shared filters and aggregation choices.
#> 13                                                  Read native Census source tables and retained source fields for one year.
#> 14                                     Download and validate a prepared release from S3, with progress, retries and recovery.
#> 15                           Download, verify and extract the official Census archives pinned by the package source manifest.
#> 16                                              Build a local raw and harmonized vintage from downloaded Census source files.
#> 17                                    Check a local vintage for schema, entity-key, record-count and source-code consistency.
#> 18                                Check source retention, historical mappings and financial definitions against Census files.
#> 19                          Compare a local harmonized vintage with a supplied comparison dataset and write diagnostic files.
#> 20 Upload a new validated vintage to S3 and verify it before updating the release pointer; requires authenticated AWS access.
book <- get_cog_codebook(family = "taxes", section = "all")
names(book)
#> [1] "variables"   "methodology" "functions"  
```

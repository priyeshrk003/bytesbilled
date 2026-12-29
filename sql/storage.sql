-- BytesBilled storage export (standalone copy of the query embedded in index.html).
-- Before running, replace the placeholders:
--   {{REGION}}  your BigQuery region or multi-region, for example us or eu
-- The page at https://priyeshrk003.github.io/bytesbilled/ fills these in for you when you copy the query from it.
-- This query has not yet been tested against a live BigQuery project.

-- BytesBilled storage export. Read-only: table sizes, never the rows in your tables.
-- Role needed: BigQuery Metadata Viewer (roles/bigquery.metadataViewer) on the project.
SELECT
  s.table_schema AS dataset_name,
  COUNT(*) AS table_count,
  SUM(IF(s.deleted = FALSE, s.active_logical_bytes, 0)) AS active_logical_bytes,
  SUM(IF(s.deleted = FALSE, s.long_term_logical_bytes, 0)) AS long_term_logical_bytes,
  SUM(s.active_physical_bytes) AS active_physical_bytes,
  SUM(s.long_term_physical_bytes) AS long_term_physical_bytes,
  SUM(s.time_travel_physical_bytes) AS time_travel_physical_bytes,
  SUM(s.fail_safe_physical_bytes) AS fail_safe_physical_bytes,
  ANY_VALUE(o.option_value) AS billing_model
FROM `region-{{REGION}}`.INFORMATION_SCHEMA.TABLE_STORAGE AS s
LEFT JOIN (
  SELECT schema_name, option_value
  FROM `region-{{REGION}}`.INFORMATION_SCHEMA.SCHEMATA_OPTIONS
  WHERE option_name = 'storage_billing_model'
) AS o
  ON o.schema_name = s.table_schema
WHERE s.total_physical_bytes + s.fail_safe_physical_bytes > 0
  AND s.table_type = 'BASE TABLE'
GROUP BY s.table_schema
ORDER BY 3 DESC

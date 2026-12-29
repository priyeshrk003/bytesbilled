-- BytesBilled compute export (standalone copy of the query embedded in index.html).
-- Before running, replace the placeholders:
--   {{REGION}}  your BigQuery region or multi-region, for example us or eu
--   {{DAYS}}    how many days of job history to look back, for example 30
-- The page at https://priyeshrk003.github.io/bytesbilled/ fills these in for you when you copy the query from it.
-- This query has not yet been tested against a live BigQuery project.

-- BytesBilled compute export. Read-only: job metadata, never the rows in your tables.
-- Role needed: BigQuery Resource Viewer (roles/bigquery.resourceViewer) on the project.
WITH j AS (
  SELECT
    COALESCE(query_info.query_hashes.normalized_literals, TO_HEX(MD5(query)), 'unknown') AS pattern_id,
    CASE
      WHEN EXISTS (SELECT 1 FROM UNNEST(labels) AS l WHERE l.key = 'dbt_invocation_id') THEN 'dbt'
      WHEN EXISTS (SELECT 1 FROM UNNEST(labels) AS l WHERE l.key LIKE 'looker_studio%' OR (l.key = 'requestor' AND l.value = 'looker_studio')) THEN 'Looker Studio'
      WHEN job_id LIKE 'scheduled_query_%' OR EXISTS (SELECT 1 FROM UNNEST(labels) AS l WHERE l.key = 'data_source_id' AND l.value = 'scheduled_query') THEN 'Scheduled query'
      WHEN job_id LIKE 'bquxjob_%' THEN 'Console'
      WHEN job_id LIKE 'airflow_%' THEN 'Airflow'
      WHEN user_email LIKE '%gserviceaccount.com' THEN 'Service account'
      ELSE 'User / API'
    END AS j_source,
    IFNULL(user_email, 'unknown') AS j_user,
    statement_type AS j_stmt,
    creation_time AS j_time,
    reservation_id IS NOT NULL AS j_res,
    IFNULL(total_bytes_billed, 0) AS j_bytes,
    IFNULL(total_slot_ms, 0) AS j_slot_ms,
    IFNULL(cache_hit, FALSE) AS j_cache,
    error_result IS NOT NULL AS j_failed,
    TIMESTAMP_DIFF(end_time, start_time, MILLISECOND) AS j_ms,
    ARRAY_TO_STRING(ARRAY(
      SELECT DISTINCT CONCAT(t.dataset_id, '.', REGEXP_REPLACE(t.table_id, r'[0-9]{8}$', '*'))
      FROM UNNEST(referenced_tables) AS t LIMIT 6), ' | ') AS j_tables,
    SUBSTR(REGEXP_REPLACE(query, r'\s+', ' '), 1, 500) AS j_query
  FROM `region-{{REGION}}`.INFORMATION_SCHEMA.JOBS
  WHERE creation_time >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL {{DAYS}} DAY)
    AND job_type = 'QUERY'
    AND state = 'DONE'
    AND (statement_type IS NULL OR statement_type != 'SCRIPT')
)
SELECT * FROM (
  SELECT
    'pattern' AS row_type,
    pattern_id AS item,
    COUNT(*) AS runs,
    COUNT(DISTINCT j_user) AS users,
    SUM(IF(j_res, 0, j_bytes)) AS od_bytes,
    SUM(j_slot_ms) AS slot_ms,
    SUM(IF(j_res, j_slot_ms, 0)) AS res_slot_ms,
    COUNTIF(j_cache) AS cache_hits,
    COUNTIF(j_failed) AS failed_runs,
    SUM(IF(j_failed, j_slot_ms, 0)) AS failed_slot_ms,
    COUNT(DISTINCT DATE(j_time)) AS active_days,
    FORMAT_TIMESTAMP('%Y-%m-%d', MIN(j_time)) AS first_day,
    FORMAT_TIMESTAMP('%Y-%m-%d', MAX(j_time)) AS last_day,
    APPROX_QUANTILES(j_ms, 2)[OFFSET(1)] AS median_ms,
    MAX(j_bytes) AS max_bytes,
    ANY_VALUE(j_stmt) AS statement_type,
    ANY_VALUE(j_source) AS src,
    APPROX_TOP_COUNT(j_user, 1)[OFFSET(0)].value AS top_user,
    ANY_VALUE(j_tables) AS tables,
    ANY_VALUE(j_query) AS query_text
  FROM j
  GROUP BY pattern_id
  ORDER BY SUM(IF(j_res, 0, j_bytes)) / POW(1024, 4) * 6.25
         + SUM(IF(j_res, j_slot_ms, 0)) / 3600000 * 0.06 DESC
  LIMIT 2000
)
UNION ALL
SELECT
  'total' AS row_type,
  'all' AS item,
  COUNT(*) AS runs,
  COUNT(DISTINCT j_user) AS users,
  SUM(IF(j_res, 0, j_bytes)) AS od_bytes,
  SUM(j_slot_ms) AS slot_ms,
  SUM(IF(j_res, j_slot_ms, 0)) AS res_slot_ms,
  COUNTIF(j_cache) AS cache_hits,
  COUNTIF(j_failed) AS failed_runs,
  SUM(IF(j_failed, j_slot_ms, 0)) AS failed_slot_ms,
  COUNT(DISTINCT DATE(j_time)) AS active_days,
  FORMAT_TIMESTAMP('%Y-%m-%d', MIN(j_time)) AS first_day,
  FORMAT_TIMESTAMP('%Y-%m-%d', MAX(j_time)) AS last_day,
  APPROX_QUANTILES(j_ms, 2)[OFFSET(1)] AS median_ms,
  MAX(j_bytes) AS max_bytes,
  CAST(NULL AS STRING) AS statement_type,
  CAST(NULL AS STRING) AS src,
  CAST(NULL AS STRING) AS top_user,
  CAST(NULL AS STRING) AS tables,
  CAST(NULL AS STRING) AS query_text
FROM j
UNION ALL
SELECT
  'source' AS row_type,
  j_source AS item,
  COUNT(*) AS runs,
  COUNT(DISTINCT j_user) AS users,
  SUM(IF(j_res, 0, j_bytes)) AS od_bytes,
  SUM(j_slot_ms) AS slot_ms,
  SUM(IF(j_res, j_slot_ms, 0)) AS res_slot_ms,
  COUNTIF(j_cache) AS cache_hits,
  COUNTIF(j_failed) AS failed_runs,
  SUM(IF(j_failed, j_slot_ms, 0)) AS failed_slot_ms,
  COUNT(DISTINCT DATE(j_time)) AS active_days,
  FORMAT_TIMESTAMP('%Y-%m-%d', MIN(j_time)) AS first_day,
  FORMAT_TIMESTAMP('%Y-%m-%d', MAX(j_time)) AS last_day,
  APPROX_QUANTILES(j_ms, 2)[OFFSET(1)] AS median_ms,
  MAX(j_bytes) AS max_bytes,
  CAST(NULL AS STRING) AS statement_type,
  CAST(NULL AS STRING) AS src,
  CAST(NULL AS STRING) AS top_user,
  CAST(NULL AS STRING) AS tables,
  CAST(NULL AS STRING) AS query_text
FROM j
GROUP BY j_source
UNION ALL
SELECT * FROM (
  SELECT
    'user' AS row_type,
    j_user AS item,
    COUNT(*) AS runs,
    COUNT(DISTINCT j_user) AS users,
    SUM(IF(j_res, 0, j_bytes)) AS od_bytes,
    SUM(j_slot_ms) AS slot_ms,
    SUM(IF(j_res, j_slot_ms, 0)) AS res_slot_ms,
    COUNTIF(j_cache) AS cache_hits,
    COUNTIF(j_failed) AS failed_runs,
    SUM(IF(j_failed, j_slot_ms, 0)) AS failed_slot_ms,
    COUNT(DISTINCT DATE(j_time)) AS active_days,
    FORMAT_TIMESTAMP('%Y-%m-%d', MIN(j_time)) AS first_day,
    FORMAT_TIMESTAMP('%Y-%m-%d', MAX(j_time)) AS last_day,
    APPROX_QUANTILES(j_ms, 2)[OFFSET(1)] AS median_ms,
    MAX(j_bytes) AS max_bytes,
    CAST(NULL AS STRING) AS statement_type,
    CAST(NULL AS STRING) AS src,
    CAST(NULL AS STRING) AS top_user,
    CAST(NULL AS STRING) AS tables,
    CAST(NULL AS STRING) AS query_text
  FROM j
  GROUP BY j_user
  ORDER BY SUM(IF(j_res, 0, j_bytes)) DESC, SUM(j_slot_ms) DESC
  LIMIT 25
)

{{ config(materialized='table') }}
SELECT date_trunc('month', start_time) as month, count(*) AS rides
FROM {{ ref('rides_clean') }}
GROUP BY month
ORDER BY month
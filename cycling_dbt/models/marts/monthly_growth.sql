{{ config(materialized='table') }}

-- Each month compared with the previous month.
-- The first month has no previous month, so its change and growth are empty.
WITH monthly AS (
    SELECT month,
           rides,
           LAG(rides) OVER (ORDER BY month) AS previous_rides
    FROM {{ ref('rides_per_month') }}
)
SELECT month,
       rides,
       previous_rides,
       rides - previous_rides AS change,
       ROUND((rides - previous_rides)::numeric / previous_rides * 100, 1) AS growth_pct
FROM monthly
ORDER BY month
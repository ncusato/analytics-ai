WITH target AS (
    SELECT TRIM(:instance_ocid) AS id FROM dual
), bounds AS (
    SELECT SYS_EXTRACT_UTC(SYSTIMESTAMP) AS now_utc,
           SYS_EXTRACT_UTC(SYSTIMESTAMP) - INTERVAL '15' MINUTE AS oldest_utc
    FROM dual
), sample AS (
    SELECT MAX(m.collection_time) AS last_cpu_utc
    FROM oci_compute_metrics m JOIN target t ON m.instance_id = t.id
    WHERE m.cpu_utilization_pct BETWEEN 0 AND 100
)
SELECT t.id AS instance_ocid, s.last_cpu_utc,
       CASE
         WHEN t.id IS NULL OR t.id NOT LIKE 'ocid1.instance.%' THEN 'CHECK_OCID'
         WHEN NOT EXISTS (SELECT 1 FROM compute_wingmate_overlay_v v
                          WHERE v.instance_id = t.id) THEN 'NOT_IN_INVENTORY'
         WHEN s.last_cpu_utc IS NULL THEN 'NO_CPU_SAMPLE'
         WHEN s.last_cpu_utc > b.now_utc THEN 'FUTURE_SAMPLE'
         WHEN s.last_cpu_utc < b.oldest_utc THEN 'STALE_SAMPLE'
         ELSE 'PASS'
       END AS data_status
FROM target t CROSS JOIN sample s CROSS JOIN bounds b;

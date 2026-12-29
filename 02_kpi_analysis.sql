-- ============================================================
-- Engine Warranty & Supply Chain Analytics: 5 Core KPI & Root-Cause Queries
-- Dialect: MySQL 8.0+
-- ============================================================

USE engine_warranty_analytics;

-- Q1: Supplier OTIF % & Average Delay Days
SELECT
    supplier_id,
    COUNT(*) AS total_shipments,
    ROUND(
        AVG(
            CASE
                WHEN actual_delivery_date <= promised_date
                 AND qty_received >= qty_ordered
                THEN 1.0 ELSE 0.0
            END
        ) * 100,
        2
    ) AS otif_pct,
    ROUND(
        AVG(GREATEST(0, DATEDIFF(actual_delivery_date, promised_date))),
        2
    ) AS avg_delay_days,
    ROUND(
        AVG(DATEDIFF(actual_delivery_date, promised_date)),
        2
    ) AS avg_net_variance_days
FROM shipments
GROUP BY supplier_id
ORDER BY otif_pct ASC;


-- Q2: Plant x Shift Claim Rate %
WITH claims_per_engine AS (
    SELECT engine_id, COUNT(*) AS claim_cnt
    FROM warranty_claims
    GROUP BY engine_id
)
SELECT
    b.plant_location,
    b.shift,
    COUNT(e.engine_id) AS engines_built,
    COALESCE(SUM(c.claim_cnt), 0) AS total_claims,
    ROUND(
        COALESCE(SUM(c.claim_cnt), 0)
        / NULLIF(COUNT(e.engine_id), 0) * 100,
        2
    ) AS claim_rate_pct
FROM production_batches b
JOIN engine_telematics e      ON b.batch_id = e.batch_id
LEFT JOIN claims_per_engine c ON e.engine_id = c.engine_id
GROUP BY b.plant_location, b.shift
ORDER BY claim_rate_pct DESC;


-- Q3: Mean Time Between Failures (MTBF in Hours) by Plant & Shift
WITH claims_per_engine AS (
    SELECT engine_id, COUNT(*) AS claim_cnt
    FROM warranty_claims
    GROUP BY engine_id
)
SELECT
    b.plant_location,
    b.shift,
    SUM(e.operating_hours) AS total_operating_hours,
    COALESCE(SUM(c.claim_cnt), 0) AS total_failures,
    ROUND(
        SUM(e.operating_hours)
        / NULLIF(COALESCE(SUM(c.claim_cnt), 0), 0),
        1
    ) AS mtbf_hours
FROM production_batches b
JOIN engine_telematics e      ON b.batch_id = e.batch_id
LEFT JOIN claims_per_engine c ON e.engine_id = c.engine_id
GROUP BY b.plant_location, b.shift
ORDER BY mtbf_hours ASC;


-- Q4: Cost of Poor Quality (COPQ) by Component & Region
WITH copq_summary AS (
    SELECT
        component_failed,
        region,
        COUNT(*) AS total_claims,
        SUM(repair_cost_inr) AS total_copq_inr,
        ROUND(AVG(repair_cost_inr), 2) AS avg_repair_cost_inr
    FROM warranty_claims
    GROUP BY component_failed, region
)
SELECT
    component_failed,
    region,
    total_claims,
    total_copq_inr,
    avg_repair_cost_inr,
    ROUND(
        total_copq_inr / NULLIF(SUM(total_copq_inr) OVER (), 0) * 100,
        2
    ) AS copq_share_pct
FROM copq_summary
ORDER BY total_copq_inr DESC;


-- Q5: Top 10 Worst Batches (JOINs + CTEs + RANK() Window)
WITH batch_engines AS (
    SELECT
        batch_id,
        COUNT(*) AS engines_built,
        ROUND(AVG(avg_exhaust_temp_c), 1) AS avg_temp_c,
        ROUND(AVG(oil_pressure_psi), 1) AS avg_oil_psi
    FROM engine_telematics
    GROUP BY batch_id
),
batch_claims AS (
    SELECT
        e.batch_id,
        COUNT(w.claim_id) AS claim_count,
        COALESCE(SUM(w.repair_cost_inr), 0) AS batch_copq_inr
    FROM engine_telematics e
    LEFT JOIN warranty_claims w ON e.engine_id = w.engine_id
    GROUP BY e.batch_id
),
ranked_batches AS (
    SELECT
        b.batch_id,
        s.supplier_id,
        b.plant_location,
        b.shift,
        be.engines_built,
        bc.claim_count,
        ROUND(bc.claim_count / NULLIF(be.engines_built, 0) * 100, 1) AS claim_rate_pct,
        be.avg_temp_c,
        be.avg_oil_psi,
        bc.batch_copq_inr,
        RANK() OVER (
            ORDER BY
                (bc.claim_count / NULLIF(be.engines_built, 0)) DESC,
                bc.batch_copq_inr DESC
        ) AS worst_batch_rank
    FROM production_batches b
    JOIN shipments s      ON b.shipment_id = s.shipment_id
    JOIN batch_engines be ON b.batch_id = be.batch_id
    JOIN batch_claims bc  ON b.batch_id = bc.batch_id
)
SELECT *
FROM ranked_batches
WHERE worst_batch_rank <= 10
ORDER BY worst_batch_rank, batch_id;
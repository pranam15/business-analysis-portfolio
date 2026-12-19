-- Retail Sales Analysis | SQL starter pack
-- Source: Online Retail.xlsx
-- Table expected: online_retail
-- Suggested types: InvoiceNo TEXT, StockCode TEXT, Description TEXT,
-- Quantity INTEGER, InvoiceDate TIMESTAMP, UnitPrice DECIMAL(12,2),
-- CustomerID INTEGER NULL, Country TEXT
--
-- IMPORTANT:
-- 1) Do not delete missing CustomerID rows from all analyses.
-- 2) Treat invoice numbers beginning with 'C' as cancellation/credit indicators
--    for investigation; confirm source semantics before final KPI definitions.
-- 3) Negative quantities may represent returns/adjustments. Review before classifying.
-- 4) The following "positive sales" queries exclude C-prefixed invoices and
--    retain positive-quantity rows. This is a transparent working definition.

-- 1. Dataset size and date range
SELECT COUNT(*) AS row_count,
       MIN(InvoiceDate) AS first_transaction,
       MAX(InvoiceDate) AS last_transaction
FROM online_retail;

-- 2. Missing values
SELECT
  SUM(CASE WHEN CustomerID IS NULL THEN 1 ELSE 0 END) AS missing_customer_id,
  SUM(CASE WHEN Description IS NULL OR TRIM(Description) = '' THEN 1 ELSE 0 END) AS missing_description
FROM online_retail;

-- 3. Transaction anomalies
SELECT
  SUM(CASE WHEN Quantity < 0 THEN 1 ELSE 0 END) AS negative_quantity_rows,
  SUM(CASE WHEN Quantity = 0 THEN 1 ELSE 0 END) AS zero_quantity_rows,
  SUM(CASE WHEN UnitPrice < 0 THEN 1 ELSE 0 END) AS negative_price_rows,
  SUM(CASE WHEN UnitPrice = 0 THEN 1 ELSE 0 END) AS zero_price_rows,
  SUM(CASE WHEN InvoiceNo LIKE 'C%' THEN 1 ELSE 0 END) AS cancellation_indicator_rows
FROM online_retail;

-- 4. Exact duplicate check across source columns
SELECT InvoiceNo, StockCode, Description, Quantity, InvoiceDate, UnitPrice,
       CustomerID, Country, COUNT(*) AS duplicate_count
FROM online_retail
GROUP BY InvoiceNo, StockCode, Description, Quantity, InvoiceDate, UnitPrice,
         CustomerID, Country
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC;

-- 5. Positive sales value by month (working definition)
SELECT
  EXTRACT(YEAR FROM InvoiceDate) AS sales_year,
  EXTRACT(MONTH FROM InvoiceDate) AS sales_month,
  SUM(Quantity * UnitPrice) AS sales_value
FROM online_retail
WHERE Quantity > 0
  AND InvoiceNo NOT LIKE 'C%'
GROUP BY EXTRACT(YEAR FROM InvoiceDate), EXTRACT(MONTH FROM InvoiceDate)
ORDER BY sales_year, sales_month;

-- 6. Top countries by positive sales value
SELECT Country,
       SUM(Quantity * UnitPrice) AS sales_value
FROM online_retail
WHERE Quantity > 0
  AND InvoiceNo NOT LIKE 'C%'
GROUP BY Country
ORDER BY sales_value DESC
FETCH FIRST 10 ROWS ONLY;

-- 7. Top stock descriptions by positive sales value
SELECT Description,
       SUM(Quantity * UnitPrice) AS sales_value,
       SUM(Quantity) AS units_sold
FROM online_retail
WHERE Quantity > 0
  AND InvoiceNo NOT LIKE 'C%'
  AND Description IS NOT NULL
GROUP BY Description
ORDER BY sales_value DESC
FETCH FIRST 20 ROWS ONLY;

-- 8. Customer contribution (only rows with known CustomerID)
SELECT CustomerID,
       COUNT(DISTINCT InvoiceNo) AS invoice_count,
       SUM(Quantity * UnitPrice) AS sales_value
FROM online_retail
WHERE Quantity > 0
  AND InvoiceNo NOT LIKE 'C%'
  AND CustomerID IS NOT NULL
GROUP BY CustomerID
ORDER BY sales_value DESC;

-- 9. Average order value (define order as InvoiceNo; exclude unidentified customers
--    only if this is the agreed business definition)
WITH invoice_sales AS (
  SELECT InvoiceNo, SUM(Quantity * UnitPrice) AS invoice_value
  FROM online_retail
  WHERE Quantity > 0
    AND InvoiceNo NOT LIKE 'C%'
  GROUP BY InvoiceNo
)
SELECT AVG(invoice_value) AS average_order_value
FROM invoice_sales;

-- 10. Return/credit review: inspect negative quantity rows
SELECT InvoiceNo, StockCode, Description, Quantity, InvoiceDate,
       UnitPrice, CustomerID, Country, (Quantity * UnitPrice) AS line_value
FROM online_retail
WHERE Quantity < 0 OR InvoiceNo LIKE 'C%'
ORDER BY InvoiceDate DESC;

-- 11. Data quality: zero/negative prices
SELECT *
FROM online_retail
WHERE UnitPrice <= 0
ORDER BY InvoiceDate;

-- 12. Repeat customer analysis (known customers only)
WITH customer_orders AS (
  SELECT CustomerID, COUNT(DISTINCT InvoiceNo) AS order_count,
         SUM(Quantity * UnitPrice) AS customer_sales
  FROM online_retail
  WHERE Quantity > 0
    AND InvoiceNo NOT LIKE 'C%'
    AND CustomerID IS NOT NULL
  GROUP BY CustomerID
)
SELECT
  COUNT(*) AS identified_customers,
  SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) AS repeat_customers,
  AVG(customer_sales) AS average_customer_sales
FROM customer_orders;

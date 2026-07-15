create database customers_transaction;
update customers set Gender = null where Gender = '';
update customers set Age = null where Age = '';
alter table customers modify Age int null;
select * from customers;

create table transactions
(date_new date,
Id_check int,
ID_client int,
Count_products decimal(10,3),
Sum_payment decimal(10,2));

load data infile "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\TRANSACTIONS.csv"
into table transactions
fields terminated by ','
lines terminated by '\n'
ignore 1 rows;

show variables like 'secure_file_priv';

# 1.
SELECT 
    ID_client,
    COUNT(DISTINCT Id_check) AS total_transactions,
	SUM(Sum_payment) / COUNT(DISTINCT Id_check) AS avg_check,
	SUM(Sum_payment) / 12 AS avg_monthly_spending
FROM customers_transaction.transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY ID_client
HAVING COUNT(DISTINCT DATE_FORMAT(date_new, '%Y-%m')) = 12;

# 2.
# A)
SELECT 
    DATE_FORMAT(date_new, '%Y-%m') AS `Месяц`,
    ROUND(SUM(Sum_payment) / COUNT(DISTINCT Id_check), 2) AS `Средняя сумма чека`
FROM customers_transaction.transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY DATE_FORMAT(date_new, '%Y-%m')
ORDER BY `Месяц`;
---------------------------------------------------------
# B)
SELECT 
    DATE_FORMAT(date_new, '%Y-%m') AS `Месяц`,
    ROUND(COUNT(DISTINCT Id_check) / COUNT(DISTINCT ID_client), 2) AS `Среднее кол-во операций`
FROM customers_transaction.transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY DATE_FORMAT(date_new, '%Y-%m')
ORDER BY `Месяц`;
---------------------------------------------------------
# C)
SELECT 
    DATE_FORMAT(date_new, '%Y-%m') AS `Месяц`,
    COUNT(DISTINCT ID_client) AS `Количество клиентов`
FROM customers_transaction.transactions
WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
GROUP BY DATE_FORMAT(date_new, '%Y-%m')
ORDER BY `Месяц`;
---------------------------------------------------------
# D)
WITH monthly_sums AS (
    SELECT 
        DATE_FORMAT(date_new, '%Y-%m') AS `Месяц`,
        COUNT(DISTINCT Id_check) AS month_checks,
        SUM(Sum_payment) AS month_sum
    FROM customers_transaction.transactions
    WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m')
)
SELECT 
    `Месяц`,
    ROUND((month_checks / SUM(month_checks) OVER()) * 100, 2) AS `Доля операций от года (%)`,
    ROUND((month_sum / SUM(month_sum) OVER()) * 100, 2) AS `Доля суммы от года (%)`
FROM monthly_sums
ORDER BY `Месяц`;
---------------------------------------------------------
# E)
WITH raw_data AS (
    SELECT 
        DATE_FORMAT(t.date_new, '%Y-%m') AS month_key,
        t.Id_check,
        t.Sum_payment,
        COALESCE(NULLIF(TRIM(c.Gender), ''), 'NA') AS gender_clean
    FROM customers_transaction.transactions t
    LEFT JOIN customers_transaction.customers c ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
),
monthly_aggregates AS (
    SELECT 
        month_key,
        COUNT(DISTINCT Id_check) AS total_checks,
        SUM(Sum_payment) AS total_sum,
        
        COUNT(DISTINCT CASE WHEN gender_clean = 'M' THEN Id_check END) AS checks_m,
        COUNT(DISTINCT CASE WHEN gender_clean = 'F' THEN Id_check END) AS checks_f,
        COUNT(DISTINCT CASE WHEN gender_clean = 'NA' THEN Id_check END) AS checks_na,
        
        SUM(CASE WHEN gender_clean = 'M' THEN Sum_payment ELSE 0 END) AS sum_m,
        SUM(CASE WHEN gender_clean = 'F' THEN Sum_payment ELSE 0 END) AS sum_f,
        SUM(CASE WHEN gender_clean = 'NA' THEN Sum_payment ELSE 0 END) AS sum_na
    FROM raw_data
    GROUP BY month_key
)
SELECT 
    month_key AS `Месяц`,
    
    ROUND((checks_m / total_checks) * 100, 2) AS `Доля операций Мужчин (%)`,
    ROUND((checks_f / total_checks) * 100, 2) AS `Доля операций Женщин (%)`,
    ROUND((checks_na / total_checks) * 100, 2) AS `Доля операций NA (%)`,
    
    ROUND((sum_m / total_sum) * 100, 2) AS `Доля затрат Мужчин (%)`,
    ROUND((sum_f / total_sum) * 100, 2) AS `Доля затрат Женщин (%)`,
    ROUND((sum_na / total_sum) * 100, 2) AS `Доля затрат NA (%)`
FROM monthly_aggregates
ORDER BY `Месяц`;

# 3.
WITH client_ages AS (
    SELECT 
        t.Id_check,
        t.Sum_payment,
        t.date_new,
        CONCAT(YEAR(t.date_new), ' Q', QUARTER(t.date_new)) AS quarter_key,
        CASE 
            WHEN c.Age IS NULL THEN 'NA'
            WHEN c.Age < 20 THEN '<20'
            WHEN c.Age BETWEEN 20 AND 29 THEN '20-29'
            WHEN c.Age BETWEEN 30 AND 39 THEN '30-39'
            WHEN c.Age BETWEEN 40 AND 49 THEN '40-49'
            WHEN c.Age BETWEEN 50 AND 59 THEN '50-59'
            WHEN c.Age BETWEEN 60 AND 69 THEN '60-69'
            ELSE '70+'
        END AS age_group
    FROM customers_transaction.transactions t
    LEFT JOIN customers_transaction.customers c ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
),
total_yearly AS (
    SELECT 
        COUNT(DISTINCT Id_check) AS total_checks_year,
        SUM(Sum_payment) AS total_sum_year
    FROM client_ages
),
quarter_totals AS (
    SELECT 
        quarter_key,
        COUNT(DISTINCT Id_check) AS total_checks_q,
        SUM(Sum_payment) AS total_sum_q,
        COUNT(DISTINCT DATE_FORMAT(date_new, '%Y-%m')) AS active_months_q
    FROM client_ages
    GROUP BY quarter_key
)

SELECT 
    'Весь период' AS `Период/Квартал`,
    a.age_group AS `Возрастная группа`,
    COUNT(DISTINCT a.Id_check) AS `Количество операций`,
    ROUND(SUM(a.Sum_payment), 2) AS `Сумма операций`,
    NULL AS `Ср. количество в месяц`,
    NULL AS `Ср. сумма в месяц`,
    ROUND((COUNT(DISTINCT a.Id_check) / y.total_checks_year) * 100, 2) AS `Доля от операций (%)`,
    ROUND((SUM(a.Sum_payment) / y.total_sum_year) * 100, 2) AS `Доля от суммы (%)`
FROM client_ages a
CROSS JOIN total_yearly y
GROUP BY a.age_group, y.total_checks_year, y.total_sum_year
UNION ALL
SELECT 
    a.quarter_key AS `Период/Квартал`,
    a.age_group AS `Возрастная группа`,
    COUNT(DISTINCT a.Id_check) AS `Количество операций`,
    ROUND(SUM(a.Sum_payment), 2) AS `Сумма операций`,
    ROUND(COUNT(DISTINCT a.Id_check) / q.active_months_q, 2) AS `Ср. количество в месяц`,
    ROUND(SUM(a.Sum_payment) / q.active_months_q, 2) AS `Ср. сумма в месяц`,
    ROUND((COUNT(DISTINCT a.Id_check) / q.total_checks_q) * 100, 2) AS `Доля от операций (%)`,
    ROUND((SUM(a.Sum_payment) / q.total_sum_q) * 100, 2) AS `Доля от суммы (%)`
FROM client_ages a
JOIN quarter_totals q ON a.quarter_key = q.quarter_key
GROUP BY a.quarter_key, a.age_group, q.total_checks_q, q.total_sum_q, q.active_months_q
ORDER BY 
    CASE WHEN `Период/Квартал` = 'Весь период' THEN 0 ELSE 1 END, 
    `Период/Квартал`, 
    `Возрастная группа`;
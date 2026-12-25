-- Databricks notebook source
-- MAGIC %md
-- MAGIC # The 5 questions
-- MAGIC Each query answers one project question from the `workspace.curated` star schema.

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 1. Which countries won the most medals in history?
-- MAGIC Summer and Winter Games, 1896 to 2016. Historical countries count with the country that came after them (for example the Soviet Union with Russia).

-- COMMAND ----------

WITH medals AS (
  -- a team medal has one row per athlete: count it once per country
  SELECT DISTINCT f.games, g.year, g.season, f.event, f.medal, f.country_code,
         COALESCE(c.region, f.noc) AS country
  FROM workspace.curated.fact_results f
  JOIN workspace.curated.dim_games g ON f.games = g.games
  JOIN workspace.curated.dim_country c ON f.noc = c.noc
  WHERE f.is_medal = 1
)
SELECT country,
       COUNT_IF(medal = 'Gold') AS gold,
       COUNT_IF(medal = 'Silver') AS silver,
       COUNT_IF(medal = 'Bronze') AS bronze,
       COUNT(*) AS total_medals
FROM medals
GROUP BY country
ORDER BY total_medals DESC
LIMIT 10

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 2. Do richer countries win more medals?
-- MAGIC Summer Games from 1960. In each Games the countries are split into four equal groups, once by GDP per capita and once by population, so the two can be compared.

-- COMMAND ----------

WITH medals AS (
  -- a team medal has one row per athlete: count it once per country
  SELECT DISTINCT f.games, g.year, g.season, f.event, f.medal, f.country_code,
         COALESCE(c.region, f.noc) AS country
  FROM workspace.curated.fact_results f
  JOIN workspace.curated.dim_games g ON f.games = g.games
  JOIN workspace.curated.dim_country c ON f.noc = c.noc
  WHERE f.is_medal = 1
),
participants AS (
  SELECT DISTINCT f.games, g.year, f.country_code
  FROM workspace.curated.fact_results f
  JOIN workspace.curated.dim_games g ON f.games = g.games
  WHERE g.season = 'Summer' AND f.country_code IS NOT NULL
),
country_games AS (
  -- countries that took part but won nothing stay with 0 medals
  SELECT p.games, p.year, p.country_code, COUNT(m.medal) AS medals
  FROM participants p
  LEFT JOIN medals m ON m.games = p.games AND m.country_code = p.country_code
  GROUP BY p.games, p.year, p.country_code
),
ranked AS (
  SELECT c.games, c.medals,
         NTILE(4) OVER (PARTITION BY c.games ORDER BY e.gdp_per_capita) AS gdp_group,
         NTILE(4) OVER (PARTITION BY c.games ORDER BY e.population) AS population_group
  FROM country_games c
  JOIN workspace.curated.dim_country_economy e ON e.country_code = c.country_code AND e.year = c.year
  WHERE e.gdp_per_capita IS NOT NULL AND e.population IS NOT NULL
),
measures AS (
  SELECT 'GDP per capita' AS measure, gdp_group AS quarter, medals FROM ranked
  UNION ALL
  SELECT 'Population' AS measure, population_group AS quarter, medals FROM ranked
)
SELECT measure,
       CASE quarter WHEN 1 THEN '1 - lowest' WHEN 2 THEN '2' WHEN 3 THEN '3' ELSE '4 - highest' END AS country_group,
       ROUND(AVG(medals), 1) AS avg_medals_per_games,
       ROUND(100 * AVG(CASE WHEN medals > 0 THEN 1 ELSE 0 END), 1) AS pct_won_a_medal
FROM measures
GROUP BY measure, quarter
ORDER BY measure, quarter

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 3. How did women's participation change over the years?
-- MAGIC Each athlete is counted once per Games.

-- COMMAND ----------

SELECT g.year, g.season,
       COUNT(DISTINCT CASE WHEN a.sex = 'F' THEN f.athlete_id END) AS women,
       COUNT(DISTINCT f.athlete_id) AS athletes,
       ROUND(100 * COUNT(DISTINCT CASE WHEN a.sex = 'F' THEN f.athlete_id END)
             / COUNT(DISTINCT f.athlete_id), 1) AS pct_women
FROM workspace.curated.fact_results f
JOIN workspace.curated.dim_games g ON f.games = g.games
JOIN workspace.curated.dim_athlete a ON f.athlete_id = a.athlete_id
GROUP BY g.year, g.season
ORDER BY g.year, g.season

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 4. What is the average age and height of medal winners in each sport?
-- MAGIC Height is split by sex, because mixing men and women hides the difference between sports. Sports with fewer than 30 winners of known height are left out.

-- COMMAND ----------

SELECT e.sport,
       COUNT(*) AS winners,
       ROUND(AVG(f.age), 1) AS avg_age,
       ROUND(AVG(CASE WHEN a.sex = 'M' THEN f.height END), 1) AS avg_height_men,
       ROUND(AVG(CASE WHEN a.sex = 'F' THEN f.height END), 1) AS avg_height_women
FROM workspace.curated.fact_results f
JOIN workspace.curated.dim_event e ON f.event = e.event
JOIN workspace.curated.dim_athlete a ON f.athlete_id = a.athlete_id
WHERE f.is_medal = 1
GROUP BY e.sport
HAVING COUNT(f.height) >= 30
ORDER BY avg_age DESC

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 5. Does the host country win more medals in the year it hosts?
-- MAGIC The host's share of all medals is compared with its average share in the Games just before and just after (same season). A share is used because the number of events grew over time. Yugoslavia (1984 Winter) appears as Serbia.

-- COMMAND ----------

WITH hosts AS (
  SELECT * FROM VALUES
    ('1896 Summer', 'Greece'), ('1900 Summer', 'France'), ('1904 Summer', 'USA'),
    ('1906 Summer', 'Greece'), ('1908 Summer', 'UK'), ('1912 Summer', 'Sweden'),
    ('1920 Summer', 'Belgium'), ('1924 Summer', 'France'), ('1924 Winter', 'France'),
    ('1928 Summer', 'Netherlands'), ('1928 Winter', 'Switzerland'), ('1932 Summer', 'USA'),
    ('1932 Winter', 'USA'), ('1936 Summer', 'Germany'), ('1936 Winter', 'Germany'),
    ('1948 Summer', 'UK'), ('1948 Winter', 'Switzerland'), ('1952 Summer', 'Finland'),
    ('1952 Winter', 'Norway'), ('1956 Summer', 'Australia'), ('1956 Winter', 'Italy'),
    ('1960 Summer', 'Italy'), ('1960 Winter', 'USA'), ('1964 Summer', 'Japan'),
    ('1964 Winter', 'Austria'), ('1968 Summer', 'Mexico'), ('1968 Winter', 'France'),
    ('1972 Summer', 'Germany'), ('1972 Winter', 'Japan'), ('1976 Summer', 'Canada'),
    ('1976 Winter', 'Austria'), ('1980 Summer', 'Russia'), ('1980 Winter', 'USA'),
    ('1984 Summer', 'USA'), ('1984 Winter', 'Serbia'), ('1988 Summer', 'South Korea'),
    ('1988 Winter', 'Canada'), ('1992 Summer', 'Spain'), ('1992 Winter', 'France'),
    ('1994 Winter', 'Norway'), ('1996 Summer', 'USA'), ('1998 Winter', 'Japan'),
    ('2000 Summer', 'Australia'), ('2002 Winter', 'USA'), ('2004 Summer', 'Greece'),
    ('2006 Winter', 'Italy'), ('2008 Summer', 'China'), ('2010 Winter', 'Canada'),
    ('2012 Summer', 'UK'), ('2014 Winter', 'Russia'), ('2016 Summer', 'Brazil')
  AS t(games, country)
),
medals AS (
  -- a team medal has one row per athlete: count it once per country
  SELECT DISTINCT f.games, g.year, g.season, f.event, f.medal, f.country_code,
         COALESCE(c.region, f.noc) AS country
  FROM workspace.curated.fact_results f
  JOIN workspace.curated.dim_games g ON f.games = g.games
  JOIN workspace.curated.dim_country c ON f.noc = c.noc
  WHERE f.is_medal = 1
),
all_games AS (
  SELECT games, season, ROW_NUMBER() OVER (PARTITION BY season ORDER BY year) AS n
  FROM workspace.curated.dim_games
),
totals AS (
  SELECT games, COUNT(*) AS all_medals FROM medals GROUP BY games
),
host_shares AS (
  -- offset 0 = the Games it hosted, -1 = the one before, 1 = the one after
  SELECT h.games, h.country, o.n - g.n AS offset_games,
         COUNT(m.medal) AS medals,
         100 * COUNT(m.medal) / MAX(t.all_medals) AS share
  FROM hosts h
  JOIN all_games g ON g.games = h.games
  JOIN all_games o ON o.season = g.season AND o.n BETWEEN g.n - 1 AND g.n + 1
  JOIN totals t ON t.games = o.games
  LEFT JOIN medals m ON m.games = o.games AND m.country = h.country
  GROUP BY h.games, h.country, o.n, g.n
)
SELECT games, country,
       MAX(CASE WHEN offset_games = 0 THEN medals END) AS medals_as_host,
       ROUND(MAX(CASE WHEN offset_games = 0 THEN share END), 1) AS share_as_host_pct,
       ROUND(AVG(CASE WHEN offset_games <> 0 THEN share END), 1) AS share_before_after_pct,
       ROUND(MAX(CASE WHEN offset_games = 0 THEN share END)
             - AVG(CASE WHEN offset_games <> 0 THEN share END), 1) AS difference_points
FROM host_shares
GROUP BY games, country
ORDER BY games

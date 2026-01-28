#stg_tables:

#harvey_stg_airports  

select * from airports as a

select * from regions as r

CREATE TABLE harvey_stg_airports AS
SELECT 
    a.faa,
    a.name,
    a.lat,
    a.lon,
    a.alt,
    a.tz,
    a.dst,
    a.city,
    a.country,
    r.region
FROM airports AS a
JOIN regions AS r
  ON a.country = r.country

# harvey_stg_flights

select * from harvey_flights_all

CREATE TABLE harvey_stg_flights AS
SELECT 
    *
FROM harvey_flights_all as f
WHERE f.flight_date::DATE BETWEEN '2017-07-28' AND '2017-09-28'
ORDER BY f.flight_date

# harvey_stg_weather_daily

select * from harvey_weather_daily_raw

CREATE TABLE harvey_stg_weather_daily AS
WITH daily_raw AS (
    SELECT airport_code,
           station_id,
           JSON_ARRAY_ELEMENTS(extracted_data -> 'data') AS json_data
    FROM harvey_weather_daily_raw
),
daily_flattened AS (
    SELECT airport_code,
           station_id,
           (json_data ->> 'date')::DATE AS date,
           (json_data ->> 'tavg')::NUMERIC AS avg_temp_c,
           (json_data ->> 'tmin')::NUMERIC AS min_temp_c,
           (json_data ->> 'tmax')::NUMERIC AS max_temp_c,
           (json_data ->> 'prcp')::NUMERIC AS precipitation_mm,
           (json_data ->> 'snow')::NUMERIC::INTEGER AS max_snow_mm,
           (json_data ->> 'wdir')::NUMERIC::INTEGER AS avg_wind_direction,
           (json_data ->> 'wspd')::NUMERIC AS avg_wind_speed_kmh,
           (json_data ->> 'wpgt')::NUMERIC AS wind_peakgust_kmh,
           (json_data ->> 'pres')::NUMERIC AS avg_pressure_hpa,
           (json_data ->> 'tsun')::NUMERIC::INTEGER AS sun_minutes
    FROM daily_raw
)
SELECT *
FROM daily_flattened
WHERE date BETWEEN '2017-07-28' AND '2017-09-28'

# harvey_stg_weather_hourly

select * from harvey_weather_hourly_raw


CREATE TABLE harvey_stg_weather_hourly AS
WITH hourly_raw AS (
					SELECT airport_code
							,station_id
							,JSON_ARRAY_ELEMENTS(extracted_data -> 'data') AS json_data
					FROM harvey_weather_hourly_raw		
),
hourly_flattened AS (
					SELECT airport_code
							,station_id
							,(json_data ->> 'time')::timestamp  AS timestamp
							,(json_data ->> 'temp')::NUMERIC AS avg_temp_c
							,(json_data ->> 'dwpt')::NUMERIC AS dew_point_in_c
							,(json_data ->> 'rhum')::NUMERIC AS humidity_in_percent
							,(json_data ->> 'prcp')::NUMERIC AS precipitation_mm
							,(json_data ->> 'snow')::NUMERIC::INTEGER AS max_snow_mm
							,(json_data ->> 'wdir')::NUMERIC::INTEGER AS avg_wind_direction
							,(json_data ->> 'wspd')::NUMERIC AS avg_wind_speed
							,(json_data ->> 'wpgt')::NUMERIC AS avg_peakgust
							,(json_data ->> 'pres')::NUMERIC AS avg_pressure_hpa
							,(json_data ->> 'tsun')::NUMERIC::INTEGER AS sun_minutes
							,(json_data ->> 'coco')::NUMERIC::INTEGER AS weather_condition_code
						FROM hourly_raw
)
SELECT * 
FROM hourly_flattened
WHERE timestamp::DATE BETWEEN '2017-07-28' AND '2017-09-28';

# prep_tables

# harvey_prep_airports

select * from harvey_stg_airports 

CREATE TABLE harvey_prep_airports AS
WITH airports AS (
    SELECT * FROM harvey_stg_airports 
)
SELECT
   faa, 
   name, 
   city, 
   country, 
   region, 
   lat, 
   lon, 
   alt, 
   tz, 
   dst
FROM airports

# harvey_prep_flights

select * from harvey_stg_flights

CREATE TABLE harvey_prep_flights as
WITH flights_adjustment AS (
       SELECT 
           hsf.*,
           (dep_delay * '1 minute'::interval) AS dep_delay_interval,
           (arr_delay * '1 minute'::interval) AS arr_delay_interval,
           (distance / 0.621371) AS distance_km,
           flight_date + ( (sched_dep_time / 100)::int * interval '1 hour' ) + ( (sched_dep_time % 100)::int * interval '1 minute' ) AS flight_datetime,
           flight_date + ( (sched_dep_time / 100)::int * interval '1 hour' ) AS flight_datetime_hour
       FROM harvey_stg_flights as hsf
)
SELECT *
FROM flights_adjustment AS fa

# harvey_prep_departure_flights

select * from harvey_stg_flights

CREATE TABLE harvey_prep_depature_flights as
WITH flights_adjustment AS (
       SELECT 
           hsf.*,
           (dep_delay * '1 minute'::interval) AS dep_delay_interval,
           (arr_delay * '1 minute'::interval) AS arr_delay_interval,
           (distance / 0.621371) AS distance_km,
           flight_date + ( (sched_dep_time / 100)::int * interval '1 hour' ) + ( (sched_dep_time % 100)::int * interval '1 minute' ) AS flight_datetime,
           flight_date + ( (sched_dep_time / 100)::int * interval '1 hour' ) AS flight_datetime_hour
       FROM harvey_stg_flights as hsf
)
SELECT *
FROM flights_adjustment AS fa
WHERE fa.origin IN ('IAH', 'HOU', 'CRP', 'LCH', 'BPT')
order by origin, flight_datetime_hour

# harvey_prep_arrival_flights

CREATE TABLE harvey_prep_arrival_flights as
WITH flights_adjustment AS (
       SELECT 
           hsf.*,
           (dep_delay * '1 minute'::interval) AS dep_delay_interval,
           (arr_delay * '1 minute'::interval) AS arr_delay_interval,
           (distance / 0.621371) AS distance_km,
           flight_date + ( (sched_dep_time / 100)::int * interval '1 hour' ) + ( (sched_dep_time % 100)::int * interval '1 minute' ) AS flight_datetime,
           flight_date + ( (sched_dep_time / 100)::int * interval '1 hour' ) AS flight_datetime_hour
       FROM harvey_stg_flights as hsf
)
SELECT *
FROM flights_adjustment AS fa
WHERE fa.dest IN ('IAH', 'HOU', 'CRP', 'LCH', 'BPT')
order by dest, flight_datetime_hour

# harvey_prep_weather_daily

select * from harvey_stg_weather_daily

CREATE TABLE harvey_prep_weather_daily as

WITH date_part AS (
       SELECT 
           hswd.*,
           DATE_PART('day', date) AS day,
           DATE_PART('week', date) AS week,
           DATE_PART('month', date) AS month,
           DATE_PART('year', date) AS year
       FROM harvey_stg_weather_daily AS hswd
),
day_month_part AS (
       SELECT 
          dp.*,
          TO_CHAR(dp.date, 'FMday') AS day_name,
          TO_CHAR(dp.date, 'FMweek') AS week_name,
          TO_CHAR(dp.date, 'FMmonth') AS month_name
       FROM date_part AS dp
 ),
 season_part AS (
        SELECT 
            dmp.*,
            (CASE
                WHEN month_name IN ('march','april','may') THEN 'spring'
                WHEN month_name IN ('june','july','august') THEN 'summer'
                WHEN month_name IN ('september','october','november') THEN 'autumn'
                WHEN month_name IN ('december','january','february') THEN 'winter'
            END) AS season
        FROM day_month_part AS dmp
)
SELECT *
FROM season_part AS sp
ORDER BY sp.season

# harvey_prep_weather_hourly

select * from harvey_stg_weather_hourly

CREATE TABLE harvey_prep_weather_hourly as
WITH time_reorder AS (
       SELECT 
           hswh.*,
           timestamp::DATE AS date,
           DATE_PART('day', timestamp) AS day,
           DATE_PART('week', timestamp) AS week,
           DATE_PART('month', timestamp) AS month,
           DATE_PART('year', timestamp) AS year,
           TO_CHAR(timestamp, 'FMday') AS day_name,
           TO_CHAR(timestamp, 'FMweek') AS week_name,
           TO_CHAR(timestamp, 'FMmonth') AS month_name,
           timestamp::TIME AS time,
           TO_CHAR(timestamp,'HH24:MI') AS time_in_hour_minute,
           (CASE
	          WHEN timestamp::TIME >= '00:00:00' AND timestamp::TIME < '06:00:00' THEN 'night'
              WHEN timestamp::TIME >= '06:00:00' AND timestamp::TIME < '18:00:00' THEN 'day'
              WHEN timestamp::TIME >= '18:00:00' AND timestamp::TIME < '24:00:00' THEN 'evening'
            END) AS day_part
FROM harvey_stg_weather_hourly AS hswh
)
SELECT *
FROM time_reorder AS tr

# mart

# harvey_mart_weather_hourly_to_daily

select * from harvey_prep_weather_hourly

CREATE TABLE harvey_mart_weather_hourly_to_daily as
WITH daily_aggregation AS (
    SELECT 
        airport_code,
        DATE(timestamp) AS date,
        AVG(avg_temp_c)::NUMERIC(4,2) AS avg_temp_c,
        AVG(humidity_in_percent)::NUMERIC(4,2) AS avg_humidity_in_percent,
        SUM(precipitation_mm) AS total_prec_mm,
        AVG(avg_wind_direction)::NUMERIC(5,2) AS avg_wind_direction,
        AVG(avg_wind_speed)::NUMERIC(5,2) AS avg_wind_speed_kmh,
        AVG(avg_pressure_hpa)::NUMERIC(6,2) AS avg_pressure_hpa
    FROM harvey_prep_weather_hourly
    GROUP BY airport_code, DATE(timestamp)
)
SELECT *
FROM daily_aggregation
ORDER BY airport_code, date

# harvey_mart_route_stats

CREATE TABLE harvey_mart_route_stats as
WITH flights_stats AS (
       SELECT 
          origin,
          dest,
          COUNT(flight_number) AS total_flights,
          COUNT(DISTINCT tail_number) AS total_unique_airplanes,
          COUNT(DISTINCT airline) AS total_unique_airlines,
          (AVG(actual_elapsed_time)::INTEGER * INTERVAL '1 second') AS avg_actual_elapsed_time,
          (AVG(arr_delay)::INTEGER * INTERVAL '1 second') AS avg_arr_delay,
          (MIN(arr_delay)::INTEGER * INTERVAL '1 second') AS min_arr_delay,
          (MAX(arr_delay)::INTEGER * INTERVAL '1 second') AS max_arr_delay,
          SUM(cancelled) AS total_cancelled,
	      SUM(diverted) AS total_diverted
       FROM harvey_prep_flights
       GROUP BY origin, dest
),
add_names AS (
        SELECT 
            hpa.name AS origin_name,
			hpas.name AS dest_name,
            hpa.city AS origin_city,
			hpas.city AS dest_city,
			hpa.country AS origin_country,
			hpas.country AS dest_country,
			fstats.*
	    FROM flights_stats AS fstats
	    LEFT JOIN harvey_prep_airports as hpa
	           ON fstats.origin = hpa.faa
	    LEFT JOIN harvey_prep_airports as hpas
	           ON fstats.dest = hpas.faa    
)
SELECT 
    origin,
    origin_name,
    origin_city,
    origin_country,
    dest,
    dest_name,
    dest_city,
    dest_country,
    total_flights,
    total_cancelled,
    total_diverted,
    total_unique_airlines,
    total_unique_airplanes,
    avg_actual_elapsed_time,
    avg_arr_delay,
    min_arr_delay,
    max_arr_delay
FROM add_names
ORDER BY origin, dest

# harvey_mart_depature_flights_airport_hourly

select * from harvey_prep_flights

select * from harvey_prep_airports hpa

CREATE TABLE harvey_mart_depature_flights_airport_hourly as
WITH departures AS ( 
    SELECT 
        origin AS airport_code,
        flight_datetime_hour,
        COUNT(sched_dep_time) AS total_planned_departure_flights,
        SUM(cancelled) AS total_cancelled_departure_flights,
        SUM(diverted) AS total_diverted_departure_flights,
        COUNT(dep_time) AS total_actual_departure_flights,
		COUNT(DISTINCT tail_number) AS total_unique_departure_airplanes,
	    COUNT(DISTINCT airline) AS total_unique_departure_airlines,
        AVG(dep_delay) as avg_dep_delay
    FROM harvey_prep_flights as hpf
    WHERE hpf.origin IN ('IAH', 'HOU', 'CRP', 'LCH', 'BPT')
    GROUP BY hpf.origin, hpf.flight_datetime_hour
),
add_names AS (
    SELECT 
        d.airport_code,
        d.flight_datetime_hour,
        hpa.name,
        hpa.city,
        hpa.country,
        d.total_planned_departure_flights,
        d.total_cancelled_departure_flights,
        d.total_diverted_departure_flights,
        d.total_actual_departure_flights,
        d.total_unique_departure_airplanes,
        d.total_unique_departure_airlines,
        d.avg_dep_delay 
    FROM departures as d
    LEFT JOIN harvey_prep_airports hpa
      ON d.airport_code = hpa.faa
)
SELECT 
    an.airport_code,
    an.flight_datetime_hour,
    an.name,
    an.city,
    an.country,
    an.total_planned_departure_flights,
    an.total_cancelled_departure_flights,
    an.total_diverted_departure_flights,
    an.total_actual_departure_flights,
    an.total_unique_departure_airplanes,
    an.total_unique_departure_airlines,
    an.avg_dep_delay
FROM add_names an
ORDER BY an.airport_code, an.flight_datetime_hour

# harvey_mart_arrival_flights_airport_hourly

select * from harvey_prep_flights

select * from harvey_prep_airports hpa

CREATE TABLE harvey_mart_arrival_flights_airport_hourly as
WITH arrivals AS ( 
    SELECT 
        dest AS airport_code,
        flight_datetime_hour,
        COUNT(sched_arr_time) AS total_planned_arrival_flights,
        SUM(cancelled) AS total_cancelled_arrival_flights,
        SUM(diverted) AS total_diverted_arrival_flights,
        COUNT(arr_time) AS total_actual_arrival_flights,
		COUNT(DISTINCT tail_number) AS total_unique_arrival_airplanes,
		COUNT(DISTINCT airline) AS total_unique_arrival_airlines,
        AVG(arr_delay) as avg_arr_delay
    FROM harvey_prep_flights as hpf
    WHERE hpf.dest IN ('IAH', 'HOU', 'CRP', 'LCH', 'BPT')
    GROUP BY dest, flight_datetime_hour
),
add_names AS (
    SELECT 
        a.airport_code,
        a.flight_datetime_hour,
        hpa.name,
        hpa.city,
        hpa.country,
        a.total_planned_arrival_flights,
        a.total_cancelled_arrival_flights,
        a.total_diverted_arrival_flights,
        a.total_actual_arrival_flights,
        a.total_unique_arrival_airplanes,
        a.total_unique_arrival_airlines,
        a.avg_arr_delay 
    FROM arrivals as a
    LEFT JOIN harvey_prep_airports hpa
      ON a.airport_code = hpa.faa
)
SELECT 
    an.airport_code,
    an.flight_datetime_hour,
    an.name,
    an.city,
    an.country,
    an.total_planned_arrival_flights,
    an.total_cancelled_arrival_flights,
    an.total_diverted_arrival_flights,
    an.total_actual_arrival_flights,
    an.total_unique_arrival_airplanes,
    an.total_unique_arrival_airlines,
    an.avg_arr_delay
FROM add_names an
ORDER BY an.airport_code, an.flight_datetime_hour

# harvey_mart_depature_flights_airport_daily

select * from harvey_prep_flights

select * from harvey_prep_airports hpa

CREATE TABLE harvey_mart_depature_flights_airport_daily as
WITH departures AS ( 
    SELECT 
        origin AS airport_code,
        DATE(flight_date) as flight_date,
        COUNT(sched_dep_time) AS total_planned_departure_flights,
        SUM(cancelled) AS total_cancelled_departure_flights,
        SUM(diverted) AS total_diverted_departure_flights,
        COUNT(dep_time) AS total_actual_departure_flights,
		COUNT(DISTINCT tail_number) AS total_unique_departure_airplanes,
	    COUNT(DISTINCT airline) AS total_unique_departure_airlines,
        AVG(dep_delay) as avg_dep_delay
    FROM harvey_prep_flights as hpf
    WHERE hpf.origin IN ('IAH', 'HOU', 'CRP', 'LCH', 'BPT')
    GROUP BY hpf.origin, hpf.flight_date
),
add_names AS (
    SELECT 
        d.airport_code,
        d.flight_date,
        hpa.name,
        hpa.city,
        hpa.country,
        d.total_planned_departure_flights,
        d.total_cancelled_departure_flights,
        d.total_diverted_departure_flights,
        d.total_actual_departure_flights,
        d.total_unique_departure_airplanes,
        d.total_unique_departure_airlines,
        d.avg_dep_delay 
    FROM departures as d
    LEFT JOIN harvey_prep_airports hpa
      ON d.airport_code = hpa.faa
)
SELECT 
    an.airport_code,
    an.flight_date,
    an.name,
    an.city,
    an.country,
    an.total_planned_departure_flights,
    an.total_cancelled_departure_flights,
    an.total_diverted_departure_flights,
    an.total_actual_departure_flights,
    an.total_unique_departure_airplanes,
    an.total_unique_departure_airlines,
    an.avg_dep_delay
FROM add_names an
ORDER BY an.airport_code, an.flight_date

# harvey_mart_arrival_flights_airport_daily

select * from harvey_prep_flights

select * from harvey_prep_airports hpa

CREATE TABLE harvey_mart_arrival_flights_airport_daily as
WITH arrivals AS ( 
    SELECT 
        dest AS airport_code,
        DATE(flight_date) AS flight_date,
        COUNT(sched_arr_time) AS total_planned_arrival_flights,
        SUM(cancelled) AS total_cancelled_arrival_flights,
        SUM(diverted) AS total_diverted_arrival_flights,
        COUNT(arr_time) AS total_actual_arrival_flights,
		COUNT(DISTINCT tail_number) AS total_unique_arrival_airplanes,
		COUNT(DISTINCT airline) AS total_unique_arrival_airlines,
        AVG(arr_delay) as avg_arr_delay
    FROM harvey_prep_flights as hpf
    WHERE hpf.dest IN ('IAH', 'HOU', 'CRP', 'LCH', 'BPT')
    GROUP BY hpf.dest, hpf.flight_date
),
add_names AS (
    SELECT 
        a.airport_code,
        a.flight_date,
        hpa.name,
        hpa.city,
        hpa.country,
        a.total_planned_arrival_flights,
        a.total_cancelled_arrival_flights,
        a.total_diverted_arrival_flights,
        a.total_actual_arrival_flights,
        a.total_unique_arrival_airplanes,
        a.total_unique_arrival_airlines,
        a.avg_arr_delay
    FROM arrivals as a
    LEFT JOIN harvey_prep_airports hpa
      ON a.airport_code = hpa.faa
)
SELECT 
    an.airport_code,
    an.flight_date,
    an.name,
    an.city,
    an.country,
    an.total_planned_arrival_flights,
    an.total_cancelled_arrival_flights,
    an.total_diverted_arrival_flights,
    an.total_actual_arrival_flights,
    an.total_unique_arrival_airplanes,
    an.total_unique_arrival_airlines,
    an.avg_arr_delay
FROM add_names an
ORDER BY an.airport_code, an.flight_date

#harvey_mart_flights_airport_hourly

select * harvey_mart_depature_flights_airport

select * harvey_mart_arrival_flights_airport

CREATE TABLE harvey_mart_flights_airport_hourly as
WITH departures_arrivals AS (
    SELECT
        COALESCE(d.airport_code, a.airport_code) AS airport_code,
        COALESCE(d.flight_datetime_hour, a.flight_datetime_hour) AS flight_datetime_hour,
        COALESCE(d.name, a.name) AS name,
        COALESCE(d.city, a.city) AS city,
        COALESCE(d.country, a.country) AS country,
        -- departure metrics
        d.total_planned_departure_flights,
        d.total_cancelled_departure_flights,
        d.total_diverted_departure_flights,
        d.total_actual_departure_flights,
        d.total_unique_departure_airplanes,
        d.total_unique_departure_airlines,
        d.avg_dep_delay,
        -- arrival metrics
        a.total_planned_arrival_flights,
        a.total_cancelled_arrival_flights,
        a.total_diverted_arrival_flights,
        a.total_actual_arrival_flights,
        a.total_unique_arrival_airplanes,
        a.total_unique_arrival_airlines,
        a.avg_arr_delay,
        -- combined totals
        COALESCE(d.total_planned_departure_flights,0) + COALESCE(a.total_planned_arrival_flights,0) AS total_planned_flights,
        COALESCE(d.total_cancelled_departure_flights,0) + COALESCE(a.total_cancelled_arrival_flights,0) AS total_cancelled_flights,
        COALESCE(d.total_diverted_departure_flights,0) + COALESCE(a.total_diverted_arrival_flights,0) AS total_diverted_flights,
        COALESCE(d.total_actual_departure_flights,0) + COALESCE(a.total_actual_arrival_flights,0) AS total_actual_flights,
        -- cancellation percentages
        (COALESCE(d.total_cancelled_departure_flights,0) + COALESCE(a.total_cancelled_arrival_flights,0))::numeric
            / NULLIF(COALESCE(d.total_planned_departure_flights,0) + COALESCE(a.total_planned_arrival_flights,0), 0) * 100 AS total_cancellation_percentage,
        COALESCE(d.total_cancelled_departure_flights,0)::numeric
            / NULLIF(d.total_planned_departure_flights,0) * 100 AS departure_cancellation_percentage,
        COALESCE(a.total_cancelled_arrival_flights,0)::numeric
            / NULLIF(a.total_planned_arrival_flights,0) * 100 AS arrival_cancellation_percentage,
        -- diversion percentages
        (COALESCE(d.total_diverted_departure_flights,0) + COALESCE(a.total_diverted_arrival_flights,0))::numeric
            / NULLIF(COALESCE(d.total_planned_departure_flights,0) + COALESCE(a.total_planned_arrival_flights,0),0) * 100 AS total_diversion_percentage,
        COALESCE(d.total_diverted_departure_flights,0)::numeric
            / NULLIF(d.total_planned_departure_flights,0) * 100 AS departure_diversion_percentage,
        COALESCE(a.total_diverted_arrival_flights,0)::numeric
            / NULLIF(a.total_planned_arrival_flights,0) * 100 AS arrival_diversion_percentage
    FROM harvey_mart_depature_flights_airport_hourly d
    FULL OUTER JOIN harvey_mart_arrival_flights_airport_hourly a
        USING (airport_code, flight_datetime_hour)
)
SELECT
    airport_code,
    flight_datetime_hour,
    name,
    city,
    country,
    total_planned_flights,
    total_planned_departure_flights,
    total_planned_arrival_flights,
    total_cancelled_flights,
    total_cancelled_departure_flights,
    total_cancelled_arrival_flights,
    total_diverted_flights,
    total_diverted_departure_flights,
    total_diverted_arrival_flights,
    total_actual_flights,
    total_actual_departure_flights,
    total_actual_arrival_flights,
    total_cancellation_percentage,
    departure_cancellation_percentage,
    arrival_cancellation_percentage,
    total_diversion_percentage,
    departure_diversion_percentage,
    arrival_diversion_percentage,
    total_unique_departure_airplanes,
    total_unique_arrival_airplanes,
    total_unique_departure_airlines,
    total_unique_arrival_airlines,
    avg_dep_delay,
    avg_arr_delay
FROM departures_arrivals
ORDER BY airport_code, flight_datetime_hour;
 
#harvey_mart_flights_airport_daily

select * harvey_mart_depature_flights_airport

select * harvey_mart_arrival_flights_airport

CREATE TABLE harvey_mart_flights_airport_daily as

# version 1:
# Daily data was complete, so INNER JOIN kept all rows.
# No NULLs or missing data, so numeric calculations didn’t break.
# All columns are uniquely named and selected, so no SQL errors.
# Totals + percentages are valid because all planned flights > 0.

WITH departures_arrivals AS (
   SELECT
    airport_code,
    flight_date,
    d.name,
    d.city,
    d.country,
    -- departure metrics
    d.total_planned_departure_flights,
    d.total_cancelled_departure_flights,
    d.total_diverted_departure_flights,
    d.total_actual_departure_flights,
    d.total_unique_departure_airplanes,
    d.total_unique_departure_airlines,
    d.avg_dep_delay,
    -- arrival metrics
    a.total_planned_arrival_flights,
    a.total_cancelled_arrival_flights,
    a.total_diverted_arrival_flights,
    a.total_actual_arrival_flights,
    a.total_unique_arrival_airplanes,
    a.total_unique_arrival_airlines,
    a.avg_arr_delay,
     -- ✅ combined totals (arrivals + departures)
    d.total_planned_departure_flights + a.total_planned_arrival_flights AS total_planned_flights,
    d.total_cancelled_departure_flights + a.total_cancelled_arrival_flights AS total_cancelled_flights,
    d.total_diverted_departure_flights + a.total_diverted_arrival_flights AS total_diverted_flights,
    d.total_actual_departure_flights + a.total_actual_arrival_flights AS total_actual_flights,
    -- cancellation percentage
    (d.total_cancelled_departure_flights + a.total_cancelled_arrival_flights)::NUMERIC/(d.total_planned_departure_flights + a.total_planned_arrival_flights)::numeric*100 AS total_cancellation_percentage,
    d.total_cancelled_departure_flights::NUMERIC/d.total_planned_departure_flights::numeric*100 AS departure_cancellation_percentage,
    a.total_cancelled_arrival_flights::NUMERIC/a.total_planned_arrival_flights::numeric*100 AS arrival_cancellation_percentage,
    -- diversion percentage
    (d.total_diverted_departure_flights + a.total_diverted_arrival_flights)::NUMERIC/(d.total_planned_departure_flights + a.total_planned_arrival_flights)::numeric*100 AS total_diversion_percentage,
    d.total_diverted_departure_flights::NUMERIC/d.total_planned_departure_flights::numeric*100 AS departure_diversion_percentage,
    a.total_diverted_arrival_flights::NUMERIC/a.total_planned_arrival_flights::numeric*100 AS arrival_diversion_percentage
  FROM harvey_mart_depature_flights_airport_daily d
  JOIN harvey_mart_arrival_flights_airport_daily a
  USING (airport_code, flight_date)
)
select
    airport_code,
    flight_date,
    name,
    city,
    country,
    total_planned_flights,
    total_planned_departure_flights,
    total_planned_arrival_flights,
    total_cancelled_flights,
    total_cancelled_departure_flights,
    total_cancelled_arrival_flights,
    total_diverted_flights,
    total_diverted_departure_flights,
    total_diverted_arrival_flights,
    total_actual_flights,
    total_actual_departure_flights,
    total_actual_arrival_flights,
    total_cancellation_percentage,
    departure_cancellation_percentage,
    arrival_cancellation_percentage,
    total_diversion_percentage,
    departure_diversion_percentage,
    arrival_diversion_percentage,
    total_unique_departure_airplanes,
    total_unique_arrival_airplanes,
    total_unique_departure_airlines,
    total_unique_arrival_airlines,
    avg_dep_delay,
    avg_arr_delay
from departures_arrivals as da

# version 2:

CREATE TABLE harvey_mart_flights_airport_daily as
WITH departures_arrivals AS (
    SELECT
        COALESCE(d.airport_code, a.airport_code) AS airport_code,
        COALESCE(d.flight_date, a.flight_date) AS flight_date,
        COALESCE(d.name, a.name) AS name,
        COALESCE(d.city, a.city) AS city,
        COALESCE(d.country, a.country) AS country,
        -- departure metrics
        d.total_planned_departure_flights,
        d.total_cancelled_departure_flights,
        d.total_diverted_departure_flights,
        d.total_actual_departure_flights,
        d.total_unique_departure_airplanes,
        d.total_unique_departure_airlines,
        d.avg_dep_delay,
        -- arrival metrics
        a.total_planned_arrival_flights,
        a.total_cancelled_arrival_flights,
        a.total_diverted_arrival_flights,
        a.total_actual_arrival_flights,
        a.total_unique_arrival_airplanes,
        a.total_unique_arrival_airlines,
        a.avg_arr_delay,
        -- combined totals
        COALESCE(d.total_planned_departure_flights,0) + COALESCE(a.total_planned_arrival_flights,0) AS total_planned_flights,
        COALESCE(d.total_cancelled_departure_flights,0) + COALESCE(a.total_cancelled_arrival_flights,0) AS total_cancelled_flights,
        COALESCE(d.total_diverted_departure_flights,0) + COALESCE(a.total_diverted_arrival_flights,0) AS total_diverted_flights,
        COALESCE(d.total_actual_departure_flights,0) + COALESCE(a.total_actual_arrival_flights,0) AS total_actual_flights,
        -- cancellation percentages
        (COALESCE(d.total_cancelled_departure_flights,0) + COALESCE(a.total_cancelled_arrival_flights,0))::numeric
          / NULLIF(COALESCE(d.total_planned_departure_flights,0) + COALESCE(a.total_planned_arrival_flights,0),0) * 100 AS total_cancellation_percentage,
        COALESCE(d.total_cancelled_departure_flights,0)::numeric
          / NULLIF(d.total_planned_departure_flights,0) * 100 AS departure_cancellation_percentage,
        COALESCE(a.total_cancelled_arrival_flights,0)::numeric
          / NULLIF(a.total_planned_arrival_flights,0) * 100 AS arrival_cancellation_percentage,
        -- diversion percentages
        (COALESCE(d.total_diverted_departure_flights,0) + COALESCE(a.total_diverted_arrival_flights,0))::numeric
          / NULLIF(COALESCE(d.total_planned_departure_flights,0) + COALESCE(a.total_planned_arrival_flights,0),0) * 100 AS total_diversion_percentage,
        COALESCE(d.total_diverted_departure_flights,0)::numeric
          / NULLIF(d.total_planned_departure_flights,0) * 100 AS departure_diversion_percentage,
        COALESCE(a.total_diverted_arrival_flights,0)::numeric
          / NULLIF(a.total_planned_arrival_flights,0) * 100 AS arrival_diversion_percentage
    FROM harvey_mart_depature_flights_airport_daily d
    FULL OUTER JOIN harvey_mart_arrival_flights_airport_daily a
        USING (airport_code, flight_date)
)
SELECT
    airport_code,
    flight_date,
    name,
    city,
    country,
    total_planned_flights,
    total_planned_departure_flights,
    total_planned_arrival_flights,
    total_cancelled_flights,
    total_cancelled_departure_flights,
    total_cancelled_arrival_flights,
    total_diverted_flights,
    total_diverted_departure_flights,
    total_diverted_arrival_flights,
    total_actual_flights,
    total_actual_departure_flights,
    total_actual_arrival_flights,
    total_cancellation_percentage,
    departure_cancellation_percentage,
    arrival_cancellation_percentage,
    total_diversion_percentage,
    departure_diversion_percentage,
    arrival_diversion_percentage,
    total_unique_departure_airplanes,
    total_unique_arrival_airplanes,
    total_unique_departure_airlines,
    total_unique_arrival_airlines,
    avg_dep_delay,
    avg_arr_delay
FROM departures_arrivals
ORDER BY airport_code, flight_date;

#harvey_mart_flights_airport_hourly_weather

select * from harvey_mart_flights_airport_hourly

select * from harvey_prep_weather_hourly

CREATE TABLE harvey_mart_flights_airport_hourly_weather as
SELECT 
    hmdfah.airport_code,
    hmdfah.flight_datetime_hour,
    hmdfah.name,
    hmdfah.city,
    hmdfah.country,
    hmdfah.total_planned_flights,
    hmdfah.total_planned_departure_flights,
    hmdfah.total_planned_arrival_flights,
    hmdfah.total_cancelled_flights,
    hmdfah.total_cancelled_departure_flights,
    hmdfah.total_cancelled_arrival_flights,
    hmdfah.total_diverted_flights,
    hmdfah.total_diverted_departure_flights,
    hmdfah.total_diverted_arrival_flights,
    hmdfah.total_actual_flights,
    hmdfah.total_actual_departure_flights,
    hmdfah.total_actual_arrival_flights,
    hmdfah.total_cancellation_percentage,
    hmdfah.departure_cancellation_percentage,
    hmdfah.arrival_cancellation_percentage,
    hmdfah.total_diversion_percentage,
    hmdfah.departure_diversion_percentage,
    hmdfah.arrival_diversion_percentage,
    hmdfah.total_unique_departure_airplanes,
    hmdfah.total_unique_arrival_airplanes,
    hmdfah.total_unique_departure_airlines,
    hmdfah.total_unique_arrival_airlines,
    hmdfah.avg_dep_delay,
    hmdfah.avg_arr_delay,
    hpwh.avg_temp_c,
    hpwh.precipitation_mm,
    hpwh.avg_wind_speed,
    hpwh.avg_wind_direction,
    hpwh.avg_pressure_hpa
FROM harvey_mart_flights_airport_hourly as hmdfah
join harvey_prep_weather_hourly as hpwh
on hmdfah.flight_datetime_hour = hpwh.timestamp
order by airport_code, flight_datetime_hour

#harvey_mart_flights_airport_daily_weather

select * from harvey_mart_flights_airport_daily

select * from harvey_mart_weather_hourly_to_daily

CREATE TABLE harvey_mart_flights_airport_hourly_to_daily_aggregation_weather as
SELECT 
    hmdfad.airport_code,
    hmdfad.flight_date,
    hmdfad.name,
    hmdfad.city,
    hmdfad.country,
    hmdfad.total_planned_flights,
    hmdfad.total_planned_departure_flights,
    hmdfad.total_planned_arrival_flights,
    hmdfad.total_cancelled_flights,
    hmdfad.total_cancelled_departure_flights,
    hmdfad.total_cancelled_arrival_flights,
    hmdfad.total_diverted_flights,
    hmdfad.total_diverted_departure_flights,
    hmdfad.total_diverted_arrival_flights,
    hmdfad.total_actual_flights,
    hmdfad.total_actual_departure_flights,
    hmdfad.total_actual_arrival_flights,
    hmdfad.total_cancellation_percentage,
    hmdfad.departure_cancellation_percentage,
    hmdfad.arrival_cancellation_percentage,
    hmdfad.total_diversion_percentage,
    hmdfad.departure_diversion_percentage,
    hmdfad.arrival_diversion_percentage,
    hmdfad.total_unique_departure_airplanes,
    hmdfad.total_unique_arrival_airplanes,
    hmdfad.total_unique_departure_airlines,
    hmdfad.total_unique_arrival_airlines,
    hmdfad.avg_dep_delay,
    hmdfad.avg_arr_delay,
    hmwhtd.avg_temp_c,
    hmwhtd.total_prec_mm,
    hmwhtd.avg_wind_speed_kmh,
    hmwhtd.avg_wind_direction,
    hmwhtd.avg_pressure_hpa
FROM harvey_mart_flights_airport_daily AS hmdfad
LEFT JOIN harvey_mart_weather_hourly_to_daily AS hmwhtd
     ON hmdfad.airport_code = hmwhtd.airport_code
    AND hmdfad.flight_date = hmwhtd.date
ORDER BY airport_code, flight_date;


#harvey_mart_flights_airport_daily_weather

select * from harvey_mart_flights_airport_daily

select * from harvey_prep_weather_daily

CREATE TABLE harvey_mart_flights_airport_daily_weather as
SELECT 
    hmdfad.airport_code,
    hmdfad.flight_date,
    hmdfad.name,
    hmdfad.city,
    hmdfad.country,
    hmdfad.total_planned_flights,
    hmdfad.total_planned_departure_flights,
    hmdfad.total_planned_arrival_flights,
    hmdfad.total_cancelled_flights,
    hmdfad.total_cancelled_departure_flights,
    hmdfad.total_cancelled_arrival_flights,
    hmdfad.total_diverted_flights,
    hmdfad.total_diverted_departure_flights,
    hmdfad.total_diverted_arrival_flights,
    hmdfad.total_actual_flights,
    hmdfad.total_actual_departure_flights,
    hmdfad.total_actual_arrival_flights,
    hmdfad.total_cancellation_percentage,
    hmdfad.departure_cancellation_percentage,
    hmdfad.arrival_cancellation_percentage,
    hmdfad.total_diversion_percentage,
    hmdfad.departure_diversion_percentage,
    hmdfad.arrival_diversion_percentage,
    hmdfad.total_unique_departure_airplanes,
    hmdfad.total_unique_arrival_airplanes,
    hmdfad.total_unique_departure_airlines,
    hmdfad.total_unique_arrival_airlines,
    hmdfad.avg_dep_delay,
    hmdfad.avg_arr_delay,
    hpwd.avg_temp_c,
    hpwd.precipitation_mm,
    hpwd.avg_wind_speed_kmh,
    hpwd.avg_wind_direction,
    hpwd.avg_pressure_hpa
FROM harvey_mart_flights_airport_daily AS hmdfad
LEFT JOIN harvey_prep_weather_daily AS hpwd
     ON hmdfad.airport_code = hpwd.airport_code
    AND hmdfad.flight_date = hpwd.date
ORDER BY airport_code, flight_date;

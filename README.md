# Flight & Weather Analytics — Hurricane Harvey

## 📌 Project Overview

This project investigates how Hurricane Harvey's weather conditions impacted flight performance across 5 US airports — analysing the relationship between weather parameters and flight cancellations, delays and diversions.

Flight and weather data were extracted from public sources, loaded into a PostgreSQL database and transformed using a full 3-layer dbt pipeline. Findings were explored through EDA and delivered via an interactive Tableau dashboard and technical presentation.

---

## 🛠️ Tools & Tech Stack

| Tool | Purpose |
|---|---|
| Python | Core programming language |
| Pandas | Data wrangling, cleaning and EDA |
| SQLAlchemy | Python-PostgreSQL database connection |
| PostgreSQL | Relational database for storing raw and transformed data |
| AWS RDS | Cloud-hosted PostgreSQL instance |
| dbt | Modular, testable transformation pipeline (staging → prep → mart) |
| Meteostat API | Weather data retrieval |
| Matplotlib | Data visualisation |
| Seaborn | Statistical visualisation |
| Jupyter Notebooks | Interactive analysis environment |
| GitHub | Version control |

---

## 🗂️ Data Sources

| Source | Description | Files |
|---|---|---|
| **BTS Transtats Portal** | Flight on-time performance data including cancellations, delays and diversions | `harvey_flights_all.csv` |
| **Meteostat API** | Historical hourly and daily weather observations for airport weather stations | `harvey_weather_hourly_raw_data.csv`, `harvey_weather_daily_raw_data.csv` |
| **Airport Metadata** | Airport details including location, region and timezone | `airports.csv` |

### Flight Data Download Process
1. Visit https://transtats.bts.gov/PREZIP/
2. Select the desired time period covering the Hurricane Harvey event
3. Download ZIP files named `On_Time_Reporting_Carrier_On_Time_Performance_1987_present_####_##.zip`
4. Extract CSV files into the `downloads/extracted/` folder
5. Run the data loading notebook to import into PostgreSQL

### Meteostat Weather Data Retrieval Process

Meteostat is accessed via **RapidAPI** and requires an API key included in request headers:
```
x-rapidapi-key: YOUR_API_KEY
x-rapidapi-host: meteostat.p.rapidapi.com
```

Two endpoints were used:

| Endpoint | Max Range | Required Parameters | Key Fields |
|---|---|---|---|
| `GET /point/hourly` | 30 days per request | `lat`, `lon`, `start`, `end`, `tz` | `temp`, `dwpt`, `rhum`, `prcp` |
| `GET /point/daily` | 10 years per request | `lat`, `lon`, `start`, `end` | `tavg`, `tmin`, `tmax`, `prcp` |

**Implementation example:**
```python
import requests

url = "https://meteostat.p.rapidapi.com/point/daily"

querystring = {
    "lat": "40.7128",
    "lon": "-74.0060",
    "start": "2017-08-01",
    "end": "2017-09-30"
}

headers = {
    "x-rapidapi-key": "YOUR_API_KEY",
    "x-rapidapi-host": "meteostat.p.rapidapi.com"
}

response = requests.get(url, headers=headers, params=querystring)
data = response.json()
print(data['data'])
```

> 💡 Coordinates (`lat`, `lon`) correspond to the nearest weather station to each airport. Meteostat provides full documentation on table structure, column definitions and data types.

---

## 🏗️ dbt Pipeline Architecture

The dbt pipeline follows a full 3-layer architecture:

### Staging Layer (`harvey_stg_*`)
First layer after raw sources — flattens, standardises and prepares clean canonical tables:
- `harvey_stg_flights` — canonical flight table combining flights and airport info
- `harvey_stg_weather_hourly` — flattened hourly weather data
- `harvey_stg_weather_daily` — flattened daily weather data
- `harvey_stg_airports` — standardised airport metadata

### Prep Layer (`harvey_prep_*`)
Enriches staging data with derived metrics and temporal attributes:
- `harvey_prep_flights` — all flights with derived metrics (distance km, delay intervals, temporal dimensions)
- `harvey_prep_departure_flights` — departure flights only
- `harvey_prep_arrival_flights` — arrival flights only
- `harvey_prep_weather_hourly` — hourly weather with temporal attributes
- `harvey_prep_weather_daily` — daily weather aggregated from hourly

### Mart Layer (`harvey_mart_*`)
Analysis-ready, aggregated datasets for reporting and dashboards:
- **Flight Performance** — hourly and daily aggregations by airport (departures & arrivals)
- **Flight × Weather Integration** — combined flight and weather metrics for correlation analysis
- **Route Statistics** — aggregated metrics by origin-destination routes
- **Weather Aggregations** — hourly to daily weather summaries

### dbt Features
- **Testing** — not-null, unique and logical tests applied to key fields
- **Documentation** — all models and columns documented in `schema.yml`
- **Modular Design** — reusable models organised across layers

---

## ▶️ How to Run the Project

1. **Clone the repository**
   ```bash
   git clone <your-repo-url>
   cd flight-weather-analytics-harvey
   ```

2. **Install Python dependencies**
   ```bash
   pip install pandas sqlalchemy psycopg2 jupyter meteostat python-dotenv
   ```

3. **Set up environment variables**
   - Create a `.env` file with your PostgreSQL credentials and RapidAPI key:
     ```
     DB_HOST=your_host
     DB_NAME=your_database
     DB_USER=your_user
     DB_PASSWORD=your_password
     RAPIDAPI_KEY=your_rapidapi_key
     ```
   - Never push credentials to GitHub (listed in `.gitignore`)

4. **Download flight data**
   - Visit https://transtats.bts.gov/PREZIP/
   - Download the relevant ZIP files for the Hurricane Harvey period
   - Extract CSV files into `downloads/extracted/`

5. **Retrieve weather data via Meteostat API**
   - Sign up for a RapidAPI key at https://meteostat.net/en/
   - Identify the coordinates (`lat`, `lon`) of the nearest weather stations to each of the 5 airports
   - Run `02_weather_api.ipynb` to extract hourly and daily weather data and load into PostgreSQL
   - Note: hourly requests are limited to 30 days per API call

6. **Run the notebooks in order**
   - `01_flights_data_wrangling.ipynb` — load and clean flight data into PostgreSQL
   - `02_weather_api.ipynb` — retrieve weather data via Meteostat API and load into PostgreSQL
   - `03_eda.ipynb` — exploratory data analysis and visualisation

7. **Run the dbt pipeline**
   ```bash
   cd dbt/
   dbt run
   dbt test
   ```

---

## 📈 Key Findings & Insights

- **Weather Impact on Airports** — investigated how Hurricane Harvey's weather conditions (precipitation, wind speed, pressure) directly affected flight cancellations, delays and diversions across the 5 airports
- **Flight Cancellation Rates** — significant spike in cancellation rates observed during the hurricane period compared to baseline traffic
- **Weather-Flight Correlations** — strong correlation identified between adverse weather parameters and flight performance metrics
- **Airport Comparison** — variation in weather impact severity across the 5 airports, identifying which airports were most affected and why

> 📝 Detailed findings and visualisations are available in the EDA notebook and technical presentation.

---

## 📁 Project Structure

```
flight-weather-analytics-harvey/
│
├── downloads/
│   └── extracted/             # Raw flight CSV files (not pushed to GitHub)
├── notebooks/
│   ├── 01_flights_data_wrangling.ipynb   # Flight data loading & cleaning
│   ├── 02_weather_api_daily.ipynb        # Meteostat API calls & data loading
│   ├── 04_weather_api_hourly.ipynb 
│   └── 03_eda.ipynb                      # EDA, visualisation & findings
├── dbt/
│   ├── models/
│   │   ├── staging/           # harvey_stg_* models
│   │   ├── prep/              # harvey_prep_* models
│   │   └── mart/              # harvey_mart_* models
│   ├── schema.yml             # Model documentation and tests
│   └── dbt_project.yml        # dbt project configuration
├── report/                    # Technical presentation (Google Slides)
├── .env                       # Database credentials (not pushed to GitHub)
├── .gitignore
└── README.md
```

---

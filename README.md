# Finland Electricity Consumption Forecasting

## Overview

In this project, I applied statistical methods learned during my Time Series Analysis course to Finnish electricity consumption data. The aim was to explore consumption patterns and compare the forecasting performance of ARIMA and SARIMA models.

## Dataset

The data was obtained from Fingrid's open data platform.

- Source: [Fingrid Open Data](https://data.fingrid.fi/en/)
- Dataset ID: 124
- Period: 2019–2025
- Original observations: 128,462
- Observations after preprocessing: 61,368
- Training data: 2019–2024
- Test data: 2025

Since the original data contained different measurement intervals, the observations were converted into hourly intervals. Missing values were filled using linear interpolation.

## Exploratory Data Analysis

I started by exploring electricity consumption over time and examining how consumption varies by hour, weekday and month.

### Daily Electricity Consumption

![Daily consumption](figures/daily_consumption.png)

### Hourly Consumption

![Hourly profile](figures/hourly_profile.png)

### Weekly Consumption

![Weekly profile](figures/weekly_profile.png)

### Monthly Consumption

![Monthly profile](figures/monthly_profile.png)

The plots show clear seasonal patterns. Electricity consumption is generally higher during winter, lower during summer and lower on weekends than on weekdays.

## Time Series Decomposition

I used MSTL decomposition to separate the time series into trend, seasonal and remainder components.

Three seasonal periods were considered:

- Daily: 24 hours
- Weekly: 168 hours
- Annual: approximately 8,766 hours

![Decomposition](figures/decomposition.png)

## Model Development

Before fitting the models, I examined autocorrelation and partial autocorrelation using ACF and PACF plots. First-order and seasonal differencing were also applied to examine the behaviour of the time series.

Two models were selected for comparison:

| Model | Specification |
|---|---|
| ARIMA | (1,1,0) |
| SARIMA | (1,1,0)(0,1,1)[24] |

Model residuals were examined using ACF, PACF and the Ljung–Box test.

## Forecasting and Results

Both models were used to forecast electricity consumption over two different forecast horizons.

### 24-hour Forecast

![24-hour forecast](figures/forecast_24h.png)

### 168-hour Forecast

![168-hour forecast](figures/forecast_168h.png)

### Model Comparison

Forecast accuracy was evaluated using Mean Absolute Error (MAE) and Root Mean Squared Error (RMSE).

| Forecast Horizon | Model | MAE | RMSE |
|---|---|---:|---:|
| 24 hours | ARIMA | **390.38** | **467.75** |
| 24 hours | SARIMA | 726.01 | 807.98 |
| 168 hours | ARIMA | **613.80** | **745.92** |
| 168 hours | SARIMA | 780.49 | 901.11 |

Although SARIMA captured daily consumption patterns better, ARIMA produced lower forecast errors over both evaluated forecast horizons.

## Conclusion

This project helped me understand how seasonal patterns affect time series modelling and forecasting. One interesting observation was that including seasonality in a model did not necessarily lead to better forecast accuracy.

Both models still showed residual autocorrelation, suggesting that some patterns remained unexplained.

The evaluation was limited to the first week of 2025. In the future, the analysis could be extended by evaluating forecasts over different periods and including variables such as temperature and public holidays.

## Tools and Libraries

- R and RStudio
- tidyverse
- ggplot2
- forecast
- tseries
- tsibble
- feasts
- fable

## Author

Amin Mahad

[Portfolio](https://aminos24.github.io)

# Finland Electricity Consumption Forecasting

# 1. Load Libraries ----

library(tidyverse)
library(forecast)
library(tseries)
library(tsibble)
library(feasts)
library(fable)
library(fabletools)


# 2. Data Import ----

electricity <- read_delim(
  "data/124_2019-01-01T0000_2026-01-01T0000.csv",
  delim = ";"
)

View(electricity)


# 3. Data Preprocessing ----

# Rename columns and sort observations by time
electricity <- electricity %>%
  rename(
    start_time = startTime,
    end_time = endTime,
    consumption = `Sähkönkulutus Suomessa`
  ) %>%
  arrange(start_time)

colSums(is.na(electricity))
sum(duplicated(electricity))

# Calculate the duration of each measurement in minutes
electricity <- electricity %>%
  mutate(
    interval_minutes = as.numeric(
      difftime(end_time, start_time, units = "mins")
    )
  )

electricity %>%
  count(interval_minutes)

# Identify when the measurement intervals changed
electricity %>%
  group_by(interval_minutes) %>%
  summarise(
    first_date = min(start_time),
    last_date = max(end_time)
  )

# Remove overlapping and irregular hourly observations
electricity_clean <- electricity %>%
  filter(!(interval_minutes == 15 &
             start_time < ymd_hms("2023-06-13 13:00:00"))) %>%
  filter(!(interval_minutes == 60 &
             minute(start_time) != 0))

# Aggregate electricity consumption to hourly intervals
electricity_hourly <- electricity_clean %>%
  mutate(hour = floor_date(start_time, unit = "hour")) %>%
  group_by(hour) %>%
  summarise(
    consumption = weighted.mean(consumption, interval_minutes),
    total_minutes = sum(interval_minutes),
    .groups = "drop"
  )

# Mark incomplete or overlapping hours as missing
electricity_hourly <- electricity_hourly %>%
  mutate(
    consumption = if_else(
      total_minutes == 60, consumption, NA_real_
    )
  )

# Create a continuous hourly time series
electricity_hourly <- electricity_hourly %>%
  complete(hour = seq(min(hour), max(hour), by = "hour"))

sum(is.na(electricity_hourly$consumption))

summary(electricity_hourly)
dim(electricity_hourly)

# Fill missing values using linear interpolation
electricity_hourly$consumption <- forecast::na.interp(
  electricity_hourly$consumption
)

sum(is.na(electricity_hourly$consumption))


# 4. Exploratory Data Analysis ----

ggplot(data = electricity_hourly, aes(x = hour, y = consumption)) +
  geom_line()

electricity_hourly <- electricity_hourly %>%
  mutate(date = as.Date(hour, tz = "Europe/Helsinki"))

# Calculate daily average electricity consumption
electricity_daily <- electricity_hourly %>%
  group_by(date) %>%
  summarise(consumption = mean(consumption))

head(electricity_daily)
dim(electricity_daily)

ggplot(data = electricity_daily, aes(x = date, y = consumption)) +
  geom_line()


electricity_hourly <- electricity_hourly %>%
  mutate(hour_of_day = hour(with_tz(hour, "Europe/Helsinki")))

# Calculate average electricity consumption by hour of day
electricity_daily_profile <- electricity_hourly %>%
  group_by(hour_of_day) %>%
  summarise(consumption = mean(consumption))

print(electricity_daily_profile, n = 24)
dim(electricity_daily_profile)

ggplot(data = electricity_daily_profile,
       aes(x = hour_of_day, y = consumption)) +
  geom_line() +
  geom_point()


electricity_hourly <- electricity_hourly %>%
  mutate(day_of_week = wday(date, label = TRUE, week_start = 1))

# Calculate average electricity consumption by day of week
electricity_weekly_profile <- electricity_hourly %>%
  group_by(day_of_week) %>%
  summarise(consumption = mean(consumption))

electricity_weekly_profile
dim(electricity_weekly_profile)

ggplot(data = electricity_weekly_profile,
       aes(x = day_of_week, y = consumption)) +
  geom_col()


electricity_hourly <- electricity_hourly %>%
  mutate(month_of_year = month(date, label = TRUE))

# Calculate average electricity consumption by month
electricity_monthly_profile <- electricity_hourly %>%
  group_by(month_of_year) %>%
  summarise(consumption = mean(consumption))

electricity_monthly_profile
dim(electricity_monthly_profile)

ggplot(data = electricity_monthly_profile,
       aes(x = month_of_year, y = consumption, group = 1)) +
  geom_line() +
  geom_point()


# 5. Time Series Decomposition ----

# Create a time series with daily and weekly seasonal periods
electricity_msts <- msts(
  data = electricity_hourly$consumption,
  seasonal.periods = c(24, 168)
)

head(electricity_msts)
class(electricity_msts)

mstl(electricity_msts) |> autoplot()

# Create a time series with daily, weekly and annual seasonal periods
electricity_msts <- msts(
  data = electricity_hourly$consumption,
  seasonal.periods = c(24, 168, 8766)
)

electricity_decomposition <- mstl(electricity_msts)

autoplot(electricity_decomposition)


# 6. Stationarity and Autocorrelation ----

head(electricity_decomposition)

electricity_remainder <- electricity_decomposition[, "Remainder"]

head(electricity_remainder)

autoplot(electricity_remainder)

acf(as.numeric(electricity_remainder), lag.max = 168)
pacf(as.numeric(electricity_remainder), lag.max = 168)

electricity_diff <- diff(electricity_remainder)

plot(electricity_diff, main = "First-order differenced series")

acf(as.numeric(electricity_diff), lag.max = 168)
pacf(as.numeric(electricity_diff), lag.max = 168)

Box.test(electricity_diff, lag = 168, type = "Ljung-Box")


# 7. Model Development ----

electricity_train <- electricity_hourly %>%
  filter(date < as.Date("2025-01-01"))

electricity_test <- electricity_hourly %>%
  filter(date >= as.Date("2025-01-01"))

dim(electricity_train)
dim(electricity_test)

sum(is.na(electricity_train$total_minutes) |
      electricity_train$total_minutes != 60)

# Restore missing values in the training dataset
electricity_train$consumption[
  is.na(electricity_train$total_minutes) |
    electricity_train$total_minutes != 60
] <- NA

# Interpolate missing training observations
electricity_train$consumption <- na.interp(
  electricity_train$consumption
)

acf(electricity_train$consumption, lag.max = 168)
pacf(electricity_train$consumption, lag.max = 168)

train_diff <- diff(electricity_train$consumption)

plot(train_diff)

acf(train_diff, lag.max = 168)
pacf(train_diff, lag.max = 168)

train_seasonal_diff <- diff(train_diff, lag = 24)

plot(train_seasonal_diff)

acf(train_seasonal_diff, lag.max = 168)
pacf(train_seasonal_diff, lag.max = 168)


# 7.1 ARIMA Model ----

# Fit the ARIMA(1,1,0) model
mod_arima <- arima(electricity_train$consumption,
                   order = c(1, 1, 0))

mod_arima

plot(residuals(mod_arima))

acf(residuals(mod_arima), lag.max = 168)
pacf(residuals(mod_arima), lag.max = 168)

Box.test(residuals(mod_arima), lag = 168,
         type = "Ljung-Box", fitdf = 1)


# 7.2 SARIMA Model ----

# Fit the SARIMA(1,1,0)(0,1,1)[24] model
mod_sarima <- arima(electricity_train$consumption,
                    order = c(1, 1, 0),
                    seasonal = list(order = c(0, 1, 1),
                                    period = 24))

mod_sarima

plot(residuals(mod_sarima))

acf(residuals(mod_sarima), lag.max = 168)
pacf(residuals(mod_sarima), lag.max = 168)

Box.test(residuals(mod_sarima), lag = 168,
         type = "Ljung-Box", fitdf = 2)


# 8. Forecasting and Evaluation ----

# 8.1 24-hour Forecast ----

pred_arima <- predict(mod_arima, n.ahead = 24)
pred_sarima <- predict(mod_sarima, n.ahead = 24)

mean_arima <- pred_arima$pred
mean_sarima <- pred_sarima$pred

sd_arima <- pred_arima$se
sd_sarima <- pred_sarima$se

# 95% prediction intervals
upper_arima <- mean_arima + 1.96 * sd_arima
lower_arima <- mean_arima - 1.96 * sd_arima

upper_sarima <- mean_sarima + 1.96 * sd_sarima
lower_sarima <- mean_sarima - 1.96 * sd_sarima

actual <- electricity_test$consumption[1:24]

# Exclude interpolated test observations
actual[is.na(electricity_test$total_minutes[1:24]) |
         electricity_test$total_minutes[1:24] != 60] <- NA

error_arima <- actual - as.numeric(mean_arima)
error_sarima <- actual - as.numeric(mean_sarima)

mae_arima <- mean(abs(error_arima), na.rm = TRUE)
mae_sarima <- mean(abs(error_sarima), na.rm = TRUE)

rmse_arima <- sqrt(mean(error_arima^2, na.rm = TRUE))
rmse_sarima <- sqrt(mean(error_sarima^2, na.rm = TRUE))

mae_arima
mae_sarima
rmse_arima
rmse_sarima

# Visualize actual consumption and forecasts
plot(1:24, actual,
     type = "l",
     col = "black",
     lwd = 2,
     ylim = range(c(actual, mean_arima, mean_sarima),
                  na.rm = TRUE),
     main = "24-hour Electricity Consumption Forecast",
     xlab = "Hour",
     ylab = "Electricity Consumption")

lines(1:24, mean_arima, col = "blue", lwd = 2)
lines(1:24, mean_sarima, col = "red", lwd = 2)

legend("topleft",
       legend = c("Actual", "ARIMA", "SARIMA"),
       col = c("black", "blue", "red"),
       lty = 1,
       lwd = 2)


# 8.2 168-hour Forecast ----

pred_arima_week <- predict(mod_arima, n.ahead = 168)
pred_sarima_week <- predict(mod_sarima, n.ahead = 168)

mean_arima_week <- pred_arima_week$pred
mean_sarima_week <- pred_sarima_week$pred

actual_week <- electricity_test$consumption[1:168]

# Exclude interpolated test observations
actual_week[is.na(electricity_test$total_minutes[1:168]) |
              electricity_test$total_minutes[1:168] != 60] <- NA

error_arima_week <- actual_week - as.numeric(mean_arima_week)
error_sarima_week <- actual_week - as.numeric(mean_sarima_week)

mae_arima_week <- mean(abs(error_arima_week), na.rm = TRUE)
mae_sarima_week <- mean(abs(error_sarima_week), na.rm = TRUE)

rmse_arima_week <- sqrt(mean(error_arima_week^2, na.rm = TRUE))
rmse_sarima_week <- sqrt(mean(error_sarima_week^2, na.rm = TRUE))

mae_arima_week
mae_sarima_week
rmse_arima_week
rmse_sarima_week

# Visualize actual consumption and forecasts
plot(1:168, actual_week,
     type = "l",
     col = "black",
     lwd = 2,
     ylim = range(c(actual_week, mean_arima_week,
                    mean_sarima_week), na.rm = TRUE),
     main = "168-hour Electricity Consumption Forecast",
     xlab = "Hour",
     ylab = "Electricity Consumption")

lines(1:168, mean_arima_week, col = "blue", lwd = 2)
lines(1:168, mean_sarima_week, col = "red", lwd = 2)

legend("topleft",
       legend = c("Actual", "ARIMA", "SARIMA"),
       col = c("black", "blue", "red"),
       lty = 1,
       lwd = 2)
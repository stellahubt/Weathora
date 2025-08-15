# WeatherNet - Decentralized Weather Data Oracle

A robust, decentralized weather monitoring system built on the Stacks blockchain using Clarity smart contracts. WeatherNet enables a network of bonded weather stations to submit and aggregate temperature, humidity, and atmospheric data with built-in validation and reliability scoring.

## 🌟 Features

- **Decentralized Weather Network**: Multiple weather stations can register and contribute data
- **Bond-Based Security**: Stations must stake STX tokens to participate, ensuring data quality
- **Data Validation**: Comprehensive input validation and variance checking
- **Aggregated Readings**: Smart aggregation with median, average, min/max calculations
- **Reliability Scoring**: Stations earn reputation based on consistent, accurate reporting
- **Staleness Protection**: Automatic detection and rejection of outdated data
- **Location Whitelisting**: Optional monitoring of specific geographic locations
- **Confidence Levels**: Data quality indicators for consuming applications


## 🏗️ Architecture

WeatherNet operates as a decentralized oracle network where:

1. **Weather Stations** register by bonding STX tokens
2. **Data Submission** occurs through validated readings
3. **Aggregation** combines multiple readings for accuracy
4. **Consumers** access reliable weather data through read-only functions

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│  Weather        │    │  WeatherNet     │    │  Data           │
│  Station A      │───▶│  Smart Contract │◀───│  Consumers      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
┌─────────────────┐           │
│  Weather        │           │
│  Station B      │───────────┘
└─────────────────┘
```

## 🔧 Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `MIN-STATION-BOND` | 1,000,000 µSTX (1 STX) | Minimum bond required to register |
| `MAX-READING-AGE` | 144 blocks (~24 hours) | Maximum age for valid data |
| `MAX-VARIANCE` | 2000 basis points (20%) | Maximum allowed reading variance |
| `MAX-PRECISION` | 18 | Maximum decimal precision places |

## 📊 Data Structures

### Weather Stations
```clarity
{
    is-operational: bool,
    bond-amount: uint,
    reliability-score: uint,
    total-readings: uint,
    last-report-height: uint
}
```

### Weather Readings
```clarity
{
    reading: uint,
    precision: uint,
    last-update: uint,
    reading-count: uint,
    station: principal
}
```

### Aggregated Data
```clarity
{
    median-reading: uint,
    average-reading: uint,
    min-reading: uint,
    max-reading: uint,
    precision: uint,
    last-aggregation: uint,
    data-points: uint,
    confidence-level: uint
}
```

## 🔍 Functions

### Read-Only Functions

#### `get-station-info (station principal)`
Returns comprehensive information about a registered weather station.

#### `get-weather-reading (location string-ascii)`
Retrieves the latest weather reading for a specific location.

#### `get-aggregated-reading (location string-ascii)`
Gets aggregated weather data combining multiple station readings.

#### `get-latest-reading (location string-ascii)`
Returns the most recent valid reading with staleness checking.

#### `is-network-operational`
Checks if the WeatherNet system is currently accepting data.

#### `is-valid-station (station principal)`
Validates if a station is operational and properly bonded.

### Public Functions

#### `register-station`
Allows a new weather station to join the network by bonding STX tokens.

**Requirements:**
- Network must be operational
- Station must not already exist
- Must have sufficient STX balance (≥1 STX)

#### `decommission-station`
Removes a station from the network and returns bonded tokens.

#### `submit-reading (location string-ascii) (reading uint) (precision uint)`
Submits a weather reading with comprehensive validation.

**Validation Includes:**
- Location validity
- Reading range checks
- Precision limits
- Variance analysis against previous readings
- Station operational status

### Admin Functions

#### `add-monitored-location (location string-ascii)`
Adds a location to the whitelist of monitored areas (operator only).

#### `remove-monitored-location (location string-ascii)`
Removes a location from monitoring (operator only).

## 🚀 Getting Started

### Prerequisites

- Stacks wallet with STX tokens
- Access to Stacks blockchain (mainnet/testnet)
- Weather monitoring equipment (for station operators)

### Becoming a Weather Station

1. **Acquire STX**: Ensure you have at least 1 STX for bonding
2. **Register**: Call `register-station` function
3. **Start Reporting**: Submit readings using `submit-reading`
4. **Maintain Operations**: Regularly submit data to maintain reliability score

### Consuming Weather Data

1. **Check Network Status**: Use `is-network-operational`
2. **Get Data**: Use `get-latest-reading` for current data
3. **Verify Quality**: Check confidence levels in aggregated data
4. **Handle Errors**: Implement proper error handling for stale data

## 💻 Usage Examples

### Registering a Weather Station
```clarity
;; Register as a weather station (requires 1 STX bond)
(contract-call? .weathernet register-station)
```

### Submitting Weather Data
```clarity
;; Submit temperature reading: 25.5°C with 1 decimal precision
(contract-call? .weathernet submit-reading "NYC_TEMP" u255 u1)

;; Submit humidity reading: 68.2% with 1 decimal precision  
(contract-call? .weathernet submit-reading "NYC_HUMID" u682 u1)
```

### Reading Weather Data
```clarity
;; Get latest validated reading for New York temperature
(contract-call? .weathernet get-latest-reading "NYC_TEMP")

;; Get aggregated data for comprehensive view
(contract-call? .weathernet get-aggregated-reading "NYC_TEMP")
```

## ⚠️ Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 200 | ERR-ACCESS-DENIED | Insufficient permissions |
| 201 | ERR-STATION-EXISTS | Station already registered |
| 202 | ERR-STATION-OFFLINE | Station not found or inactive |
| 203 | ERR-INVALID-READING | Reading value out of valid range |
| 204 | ERR-OUTDATED-DATA | Data too old to be reliable |
| 205 | ERR-INSUFFICIENT-BOND | Not enough STX for bonding |
| 206 | ERR-STATION-INACTIVE | Station not operational |
| 207 | ERR-EXTREME-VARIANCE | Reading differs too much from previous |
| 208 | ERR-INVALID-LOCATION | Location code not valid |
| 209 | ERR-INVALID-PRECISION | Precision value out of range |

## 🔒 Security Features

### Input Validation
- **Location Codes**: Alphanumeric validation and whitelist checking
- **Reading Values**: Range validation to prevent overflow
- **Precision**: Limited to prevent manipulation
- **Variance Checking**: Extreme readings are rejected

### Economic Security
- **Bonding Requirements**: Stations must stake tokens
- **Reliability Scoring**: Poor performance affects reputation
- **Slashing Protection**: Future versions may implement penalties

### Data Integrity
- **Staleness Detection**: Old data is automatically flagged
- **Aggregation**: Multiple readings improve accuracy
- **Confidence Scoring**: Quality indicators for consumers

## 🌍 Deployment

### Testnet Deployment
```bash
# Deploy to Stacks testnet
clarinet deployments apply --devnet
```

### Mainnet Deployment
```bash
# Deploy to Stacks mainnet (ensure thorough testing first)
clarinet deployments apply --mainnet
```

### Configuration
1. Set `WEATHER-STATION-OPERATOR` to your principal
2. Configure monitored locations
3. Adjust constants for your use case
4. Test thoroughly on testnet

## 🤝 Contributing

We welcome contributions to WeatherNet! Please consider:

### Areas for Improvement
- **Aggregation Algorithms**: More sophisticated data combination
- **Slashing Mechanisms**: Economic penalties for bad actors
- **Oracle Integration**: Connection to external weather APIs
- **Mobile Interface**: User-friendly station management
- **Analytics Dashboard**: Real-time network monitoring

### Development Process
1. Fork the repository
2. Create a feature branch
3. Write comprehensive tests
4. Submit a pull request
5. Participate in code review

### Testing
```bash
# Run all tests
clarinet test

# Run specific test
clarinet test tests/weathernet_test.ts
```

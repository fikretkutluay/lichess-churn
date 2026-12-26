# ADR-001: Data scope and player sampling

- Status: Accepted
- Date: 2026-12-27

## Context

Lichess publishes every rated game as one compressed PGN file per month (CC0). The last 12 months (December 2025 to November 2026) hold 1.09 billion games in 356 GB.

Measured on the first 62 MB of the November 2026 file (about 200,000 games):

| Measurement | Result |
|---|---|
| Header parsing, one laptop core | ~67,000 games/s, ~24 min per month |
| Download from Lichess | 2-3 MB/s, ~3-4 h per month, 32-45 h for 12 months |
| Parquet size, headers only | ~23 bytes per game |

The slice covers less than three hours of play, so the totals derived from it are estimates. Download speed has not been measured from Google Cloud yet.

## Decision

1. **Keep a sample of players, not everyone.** All games would take about 25 GB of Parquet, over the 5 GB Cloud Storage free tier. A sample is enough to estimate how the approach behaves on the full data; going from there to every player is a scaling problem.
2. **Sample players by a hash of their username, not games at random.** Random sampling throws away games a player really played. Someone who plays 20 games a month would keep 0.2 on average in a 1% sample of games, and would look churned while still active. With `hash(username) % 100 < k`, a player's games are either all kept or all dropped, in every month.
3. **Store 5% of players, develop on 1%.** 5% is about 107 million games and 2.5 GB. Every file is downloaded in full whatever the rate, so 5% costs almost no extra time. The 1% group is a subset of the 5% group.
4. **Use 12 months.** Each cutoff date needs 90 days of history before it and 30 days of outcome after it. That leaves 9 monthly cutoffs, 1 March to 1 November 2026. Twelve cutoffs would need 15 months of data.

## Consequences

- Reducing the sample is a filter. Increasing it past 5% means downloading everything again.
- Results are estimates, with more uncertainty in small groups such as very highly rated players.
- Opponents outside the sample appear only in games against sampled players, so their histories are incomplete and must not be used as training examples.
- Downloads last hours, so ingestion must resume after a dropped connection.
- Bots appeared in about 0.7% of the measured games and must be excluded from the player population.

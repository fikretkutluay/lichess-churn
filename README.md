# lichess-churn

End-to-end player churn prediction and retention analytics on [Lichess open data](https://database.lichess.org) (CC0).

> 🚧 Work in progress.

## Development

Requires [uv](https://docs.astral.sh/uv/).

```sh
uv sync
uv run ruff check .
uv run ruff format --check .
uv run pytest
```

Settings are read from environment variables prefixed with `LICHESS_CHURN_`, or from a local `.env` file. See `.env.example`.

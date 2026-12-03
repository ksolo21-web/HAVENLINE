# Reproducing the independent verdicts

Download the following files into one directory in numbered order. Each part belongs to the same ZIP archive.

- [Independent-replay.zip.part01](Independent-replay.zip.part01) · SHA-256 `f29b88bbe45d2e80d6750ffe8bda7698f8dd6f8d376e6e172085037f8787bb1f`
- [Independent-replay.zip.part02](Independent-replay.zip.part02) · SHA-256 `1699bbd0eb0323c0dea96ab68254f45e679a3e1592f916dc3e56b00aebdfab5e`
- [Independent-replay.zip.part03](Independent-replay.zip.part03) · SHA-256 `0c401c3b28ff0eca6bf02f0bff5ce1fb567be6b9f8a16fed6226b3ba54a0566e`
- [Independent-replay.zip.part04](Independent-replay.zip.part04) · SHA-256 `39e4a4df065b002503d80957b1a0fc7275ac5134b1e6728174079ffa08472aee`
- [Independent-replay.zip.part05](Independent-replay.zip.part05) · SHA-256 `071a254fbbf80427ffae56f448f31f51ae246f8bb3adec224c1d9bc8ab509184`
- [Independent-replay.zip.part06](Independent-replay.zip.part06) · SHA-256 `84a08632ea3fbf92559b082c7f561cc234dd1980ee4fb7de7beb0f7e4b6e7ed8`

```sh
cat Independent-replay.zip.part* > Independent-replay.zip
sha256sum Independent-replay.zip
unzip Independent-replay.zip
```

The full ZIP has SHA-256 `cb6034e2c76c0c7a985aba730fadc4c04c21b046ca7aa4c83ecd704010b004c3`. Open [Replay-review.md](Replay-review.md) for the commands that validate each original result.

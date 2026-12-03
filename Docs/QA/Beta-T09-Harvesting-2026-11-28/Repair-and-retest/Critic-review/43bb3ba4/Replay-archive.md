# Reproducing the independent verdicts

Download the following files into one directory in numbered order. Each part belongs to the same ZIP archive.

- [Independent-replay.zip.part01](Independent-replay.zip.part01) · SHA-256 `615aa660690c1cd9b8d7ae5ace30551d1c4513708c79434a4b6aac1a93ead343`
- [Independent-replay.zip.part02](Independent-replay.zip.part02) · SHA-256 `19a559055146776ad9cd70b6c745568871275c029fb86f0c34ddd87032429694`
- [Independent-replay.zip.part03](Independent-replay.zip.part03) · SHA-256 `3f5aa8b21b336ce0b06d86d2dcd802cae4c70c7bbe0179d8a46c21f5720392c2`
- [Independent-replay.zip.part04](Independent-replay.zip.part04) · SHA-256 `aae579d379c3d5965fec446d4f4be4a83f7e861f425051c6f87b5a39f294bc03`

```sh
cat Independent-replay.zip.part* > Independent-replay.zip
sha256sum Independent-replay.zip
unzip Independent-replay.zip
```

The full ZIP has SHA-256 `615630562d16904985a812f5b753d08fbcd2fa81263b9b269d95d4dd18a0c616`. Open [Replay-review.md](Replay-review.md) for the commands that validate each original result.

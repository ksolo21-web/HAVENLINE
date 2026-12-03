# Reproducing the independent verdicts

Download the following files into one directory in numbered order. Each part belongs to the same ZIP archive.

- [Independent-replay.zip.part01](Independent-replay.zip.part01) · SHA-256 `519e9c5c632f1e664d1cdecdb2c180479799431fe70699278ee4d53244794a6b`
- [Independent-replay.zip.part02](Independent-replay.zip.part02) · SHA-256 `b427ee29865f2a39305caec14bc6f8d345739edbcf3356aa6600b43f1855708e`
- [Independent-replay.zip.part03](Independent-replay.zip.part03) · SHA-256 `b3ce34b8d10964381a74380d10af70c566fd54b2bd4e617cc5f4124f17031a6c`
- [Independent-replay.zip.part04](Independent-replay.zip.part04) · SHA-256 `7d11c562d8ec5a7131f287bbb9505f7760056eb28f126fe763e584fca6fffac9`

```sh
cat Independent-replay.zip.part* > Independent-replay.zip
sha256sum Independent-replay.zip
unzip Independent-replay.zip
```

The full ZIP has SHA-256 `002f85ec05f48c0bd881469161fb34f523007a0d94fc7ef59c111cd114b45eb2`. Open [Replay-review.md](Replay-review.md) for the commands that validate each original result.

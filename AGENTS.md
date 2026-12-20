# Repository instructions

## Swift releases

Before dispatching [Release](.github/workflows/release.yml), check the [Apakabar macOS runner rules](https://wikilayer.org/smee-again/codestyle/1239-github-i-ci-proekta#block-82927). This workflow uses `actions/setup-python`, so it runs on `macos-latest` under the [Python setup exception](https://wikilayer.org/smee-again/codestyle/79679-mashiny#block-82930). If GitHub cancels the job before assigning a runner, check the job annotation and follow the [library release rules](https://wikilayer.org/smee-again/codestyle/42685-nashi-biblioteki#block-56874).

# Changelog

All notable changes to Vellum are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html) once it reaches `1.0.0`.

## [Unreleased]

### Added

- `:VellumBuild [name ...]` runs a plugin's build step on demand, including Blink's native fuzzy matcher (`:VellumBuild blink-cmp`).

### Changed

- Build failures are reported as warnings instead of aborting the `PackChanged` handler.

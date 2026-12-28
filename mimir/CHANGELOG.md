## [0.9.2] - 2026-12-28

### Added
- Update dependencies

## [0.9.1] - 2026-12-24

### Changed
- Upgraded Grafana Mimir core component from `3.2.5` to `3.2.7`.
- Enhanced dependency management by adding renovate as second dependency tool and pinnin base image for faster updates.

### Added
- Added description for network port `9009/tcp`.

## [0.9.0] - 2026-11-17

### Added
- Added periodic Mimir database storage tracking (90-day history) exposed via Nginx ingress. Enhanced the web dashboard with current DB size, daily growth averages, active TSDB series, and a 30-day storage bar chart.

### Changed
- Upgraded Grafana Mimir core component to `3.2.5`.

## [0.8.4] - 2026-11-12

### Changed
- Upgraded Grafana Mimir core component from `3.2.3` to `3.2.4`.

## [0.8.3] - 2026-10-30

### Changed
- Upgraded Grafana Mimir core component from `3.2.1` to `3.2.3`.
- Configured `index_header` lazy loading with an idle timeout (`13h`) to prevent premature cache eviction and eliminate spurious disk-stat warning logs.
- Standardized CI and Lint workflow triggers to consistently run on `push` and `pull_request` for `main` and `dev` branches.

### Fixed
- Fixed missing permission definitions in GitHub Actions CI workflows to resolve CodeQL security scanning alerts.

## [0.8.2] - 2026-09-10

### Added
- Initial release of the Grafana Mimir Home Assistant App.

[0.9.1]: https://github.com/mastertomspirit/ha_apps_spiritscorp/compare/mimir-v0.9.0...mimir-v0.9.1
[0.9.0]: https://github.com/mastertomspirit/ha_apps_spiritscorp/compare/mimir-v0.8.4...mimir-v0.9.0
[0.8.4]: https://github.com/mastertomspirit/ha_apps_spiritscorp/compare/mimir-v0.8.3...mimir-v0.8.4
[0.8.3]: https://github.com/mastertomspirit/ha_apps_spiritscorp/compare/mimir-v0.8.2...mimir-v0.8.3
[0.8.2]: https://github.com/mastertomspirit/ha_apps_spiritscorp/releases/tag/mimir-v0.8.2

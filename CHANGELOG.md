# Changelog

All notable changes to omarchy-bluetooth-soft-off. Versions follow [Semantic Versioning](https://semver.org/).

## 1.0.0 – 2026-12-19

### Added

- Initial release: headless service that follows `rfkill event` and, when Bluetooth is turned off, moves the block from the platform switch (e.g. ThinkPad `tpacpi_bluetooth_sw`) to the adapter's own `hciN` switch, so the adapter and the bar's Bluetooth widget stay visible. Bundled `omarchy-bluetooth-soft-off` script with `reconcile` and `status`.

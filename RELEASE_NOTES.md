# Release Notes

## 3.0.0+9 - 2026-05-04

### Added
- Added support for Firebase Analytics event logging.
- Added purchase analytics events:
  - `purchase_success`
  - `purchase_restore`
  - `purchase_failed`
- Added navigation analytics events:
  - `page_view`
- Added central analytics helper and route observer for consistent event logging across app navigation.
- Added Meta Audience Network integration as an ad provider option.

### Changed
- Updated ad provider architecture to allow switching between AdMob and Meta Audience Network using a configuration flag.
- Updated app startup to initialize Firebase and enable analytics logging.
- Updated privacy policy to include:
  - Meta Audience Network data usage disclosure
  - Firebase Analytics data usage disclosure
  - Purchase and page-view event disclosure

### Fixed
- Added Meta banner reload throttling to reduce frequent reload errors (for example, error code 1002).

### Notes
- Ad provider can be switched using the boolean provider flag in the ads configuration.
- No sensitive personal data is intentionally included in custom analytics event parameters.

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-12-18

This release has breaking changes.

### Upgrade notes
- Your existing public IDs can change if your initializer sets `hashid_salt`, `hashid_min_length`
  or `hashid_alphabet` to a value that differs from what 1.x used. In 1.x these settings were
  ignored (see Fixed). Before you upgrade, compare `User.first.public_id` before and after.
  To keep the old IDs, set the values that 1.x used: the salt from credentials, `ENV["HASHID_SALT"]`
  or `secret_key_base` (in that order), a minimum length of 8 and the default alphabet.
- `find` no longer accepts a raw integer ID in a string (`User.find("123")`). Set
  `config.allow_raw_ids = true` or `set_public_id_prefix :usr, allow_raw_ids: true` to keep the
  old behaviour. Integer arguments (`User.find(123)`) still work.
- The gem no longer installs `hashid-rails`. If your app uses `Hashid::Rails` itself (other
  models with `include Hashid::Rails`, or `Hashid::Rails.configure`), add `hashid-rails` to your
  Gemfile. `Hashid::Rails.configure` has no effect on EncodedIds models: use `EncodedIds.configure`.
- `hashid_config` and `reset_hashid_config` are gone from EncodedIds models.

### Added
- `allow_raw_ids` setting, global and per model.
- `valid_public_id?` for hashid models.
- `find` on relations and associations accepts public IDs and encoded IDs, and keeps the scope.
- `find` accepts an array of public IDs or encoded IDs.
- `EncodedIds::MissingPrefixError`, raised by both concerns when no prefix is set.
- Test suite with an in-memory SQLite database.

### Changed
- The gem now depends on `hashids` in place of `hashid-rails`, and on `activerecord` and
  `activesupport` in place of `rails`. The hash output is the same as hashid-rails 1.x.
- The salt is resolved on first use, not in an initializer.
- `public_id` returns nil for an unsaved record (was `"usr_"`).
- `decode_to_uuid` rejects input that `encode_uuid` cannot produce: leading zero digits and input
  longer than a 128-bit value.
- The `Hashids` instance is built once per model and settings, not on every encode and decode.
  Encoding is about 2 times faster.
- Requires Ruby 3.3+ and Active Record 7.2+. CI tests Ruby 3.3, 3.4 and 4.0 against Rails 7.2,
  8.0 and 8.1.

### Fixed
- `hashid_salt`, `hashid_min_length` and `hashid_alphabet` set in `config/initializers` were
  ignored, because the Railtie copied the settings before the app's initializers ran.
- `find` on a UUID model returned nil, not `ActiveRecord::RecordNotFound`, for an encoded ID with
  no record.
- The global `hashid_min_length` was ignored for models that call `set_public_id_prefix`.
- A raw UUID failed in `find` when the separator was `-`.
- STI subclasses of a hashid model with a per-model salt or length got different hashes than
  the parent.

## [1.1.0] - 2026-02-12

### Added
- Per-model salt override support via `salt:` parameter in `set_public_id_prefix`
- Environment variable support (`ENV["HASHID_SALT"]`) in salt fallback chain
- Development warning when no custom salt is configured
- Enhanced security documentation in README
- Security examples in models.rb showing salt override patterns

### Changed
- Improved salt fallback chain: config → credentials → ENV → secret_key_base
- Enhanced initializer example with better security guidance
- Updated documentation to emphasize importance of using a unique salt

### Security
- **IMPORTANT**: Without a unique salt, hash IDs can be calculated by anyone who knows your database IDs
- Per-model salts allow for better security isolation between models
- Empty salt option (`salt: ""`) available for backward compatibility with legacy systems

## [1.0.0] - 2026-02-09

### Added
- Initial stable release
- `HashidIdentifiable` concern for integer primary keys
- `UuidIdentifiable` concern for UUID primary keys
- Automatic `to_param` override for Rails URL generation
- Overridden `find` method to accept both internal and public IDs
- `find_by_public_id` and `find_by_public_id!` class methods
- Controller helpers: `find_by_any_id` and `find_by_any_id!`
- Compositional prefix support with `add_public_id_segment`
- Configurable hash length for hashids
- Global configuration via `EncodedIds.configure`
- Automatic Rails integration via Railtie

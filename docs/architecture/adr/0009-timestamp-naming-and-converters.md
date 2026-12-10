# 0009: Timestamp naming and converters
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: data

**In short:** Dates are named `createdAt` / `updatedAt` and always read and written through one shared converter.

## Decision
Freezed entities use `@TimestampConverter()` / `@NullableTimestampConverter()` from `apps/app/lib/data/helpers/timestamp_converter.dart`. Server-set times use `request.time` in rules and `FieldValue.serverTimestamp()` in functions.

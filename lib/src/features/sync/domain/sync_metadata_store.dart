/// Small key-value store for sync bookkeeping: the last sync time, and the
/// base version of each mutable record.
///
/// The base is what makes conflict detection possible at all: without a
/// record of what both sides last agreed on, every difference looks like a
/// conflict.
abstract interface class SyncMetadataStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

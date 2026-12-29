import 'dart:async';
import 'dart:js_interop';

import 'package:oaks_legacy/data/key_value.dart';
import 'package:web/web.dart' as web;

const _store = 'data';

class DeviceKeyValue implements KeyValue {
  Future<web.IDBDatabase>? _opened;

  Future<web.IDBDatabase> _open() {
    final done = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open('oaks_legacy', 1);
    request.onupgradeneeded = ((web.Event _) {
      (request.result as web.IDBDatabase).createObjectStore(_store);
    }).toJS;
    request.onsuccess = ((web.Event _) {
      done.complete(request.result as web.IDBDatabase);
    }).toJS;
    request.onerror = ((web.Event _) {
      _opened = null;
      done.completeError(
          Exception("This browser isn't letting the app save on this device."));
    }).toJS;
    return done.future;
  }

  /// Runs [work] in one transaction and waits until it is safely stored.
  Future<T> _transaction<T>(
      String mode,
      void Function(web.IDBObjectStore store, void Function(T) finish,
              void Function(Object, StackTrace) fail)
          work) async {
    final db = await (_opened ??= _open());
    final done = Completer<T>();
    final transaction = db.transaction(_store.toJS, mode);
    late T result;
    void fail(Object error, StackTrace trace) {
      if (!done.isCompleted) done.completeError(error, trace);
    }

    transaction.oncomplete = ((web.Event _) {
      if (!done.isCompleted) done.complete(result);
    }).toJS;
    transaction.onabort = ((web.Event _) {
      final full = transaction.error?.name == 'QuotaExceededError';
      fail(
          Exception(full
              ? 'This device has no space left for the app.'
              : "Couldn't save on this device."),
          StackTrace.current);
    }).toJS;
    work(transaction.objectStore(_store), (value) => result = value,
        (error, trace) {
      fail(error, trace);
      transaction.abort();
    });
    return done.future;
  }

  void _then(web.IDBRequest request, void Function(JSAny?) use) =>
      request.onsuccess = ((web.Event _) => use(request.result)).toJS;

  @override
  Future<T> run<T>(
      Iterable<String> keys,
      T Function(Map<String, String> values, Map<String, String?> writes)
          body) {
    final wanted = keys.toList();
    return _transaction('readwrite', (store, finish, fail) {
      final values = <String, String>{};
      void write() {
        try {
          final writes = <String, String?>{};
          finish(body(values, writes));
          writes.forEach((key, value) => value == null
              ? store.delete(key.toJS)
              : store.put(value.toJS, key.toJS));
        } catch (error, trace) {
          fail(error, trace);
        }
      }

      if (wanted.isEmpty) return write();
      var left = wanted.length;
      for (final key in wanted) {
        _then(store.get(key.toJS), (value) {
          if (value != null) values[key] = (value as JSString).toDart;
          if (--left == 0) write();
        });
      }
    });
  }

  web.IDBKeyRange _range(String prefix) =>
      web.IDBKeyRange.bound(prefix.toJS, '$prefix\uffff'.toJS);

  @override
  Future<Map<String, String>> all(String prefix) =>
      _transaction('readonly', (store, finish, fail) {
        _then(store.getAllKeys(_range(prefix)), (keys) {
          _then(store.getAll(_range(prefix)), (values) {
            final names = (keys as JSArray<JSString>).toDart;
            final texts = (values as JSArray<JSString>).toDart;
            finish({
              for (var i = 0; i < names.length; i++)
                names[i].toDart: texts[i].toDart
            });
          });
        });
      });

  @override
  Future<void> deleteAll(String prefix) =>
      _transaction<void>('readwrite', (store, finish, fail) {
        store.delete(_range(prefix));
        finish(null);
      });

  @override
  Future<void> keep() async {
    try {
      await web.window.navigator.storage.persist().toDart;
    } catch (_) {
      // Not offered by every browser, and the data is saved either way.
    }
  }
}

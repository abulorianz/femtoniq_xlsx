import 'dart:typed_data' show BytesBuilder;

import 'package:archive/archive.dart' show Deflate;

/// A sink that keeps everything and hands [emit] the compressed bytes when it
/// closes. Used where there is no `dart:io`, such as the web.
Sink<List<int>> deflateSink(void Function(List<int> bytes) emit) =>
    _Buffered(emit);

final class _Buffered implements Sink<List<int>> {
  _Buffered(this._emit);

  final void Function(List<int> bytes) _emit;
  final BytesBuilder _data = BytesBuilder(copy: false);

  @override
  void add(List<int> data) => _data.add(data);

  @override
  void close() => _emit(Deflate(_data.takeBytes()).getBytes());
}

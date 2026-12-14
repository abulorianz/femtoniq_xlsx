import 'dart:io' show ZLibCodec;

/// A sink that hands [emit] compressed bytes as they become ready.
Sink<List<int>> deflateSink(void Function(List<int> bytes) emit) =>
    ZLibCodec(raw: true).encoder.startChunkedConversion(_Forward(emit));

final class _Forward implements Sink<List<int>> {
  _Forward(this._emit);

  final void Function(List<int> bytes) _emit;

  @override
  void add(List<int> data) => _emit(data);

  @override
  void close() {}
}

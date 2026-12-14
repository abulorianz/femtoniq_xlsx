/// A link from the cell [cell], such as `A1`, to [url].
///
/// Only `http`, `https` and `mailto` addresses are taken. The cell keeps its
/// own value and style.
final class XlsxHyperlink {
  const XlsxHyperlink(this.cell, this.url);

  final String cell;
  final String url;
}

/// A note shown on the cell [cell], such as `A1`.
final class XlsxComment {
  const XlsxComment(this.cell, this.text, {this.author = ''});

  final String cell;
  final String text;
  final String author;
}
